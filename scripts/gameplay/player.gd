class_name Player
extends CharacterBody3D
## First-person player: walk / sprint / crouch, flashlight with battery,
## camcorder night vision, interaction, hiding, breath holding, being caught.

signal target_changed(target: Interactable)
signal hide_changed(on: bool)
signal caught_signal(fatal: bool)

const WALK := 2.3
const SPRINT := 4.4
const CROUCH := 1.2
const ACCEL := 9.0
const GRAVITY := 14.0
const HEAD_STAND := 1.6
const HEAD_CROUCH := 1.0
const REACH := 2.3
const DRAIN_LIGHT := 0.38
const DRAIN_NV := 0.75
const WOUND_TIME := 120.0
const BEAM_ENERGY := 4.2

var world: Node
var head: Node3D
var cam: Camera3D
var flashlight: SpotLight3D
var spill: OmniLight3D
## Wide, faint outer ring of the beam (no shadows): softens the edge of the
## light pool the way a real reflector torch does.
var halo: SpotLight3D
## Dust drifting in the air, only visible where the beam passes.
var motes: CPUParticles3D
var _motes_mat: ShaderMaterial
var ray: RayCast3D
var probe: ShapeCast3D
var col: CollisionShape3D
var capsule: CapsuleShape3D

var yaw := 0.0
var pitch := 0.0
var touch_move := Vector2.ZERO
var sprint_input := false
var breath_input := false
var flashlight_on := true
var nv_on := false
var crouching := false
var sprinting := false
var stamina := 1.0
var exhausted := false
var breath := 1.0
var holding_breath := false
var controls_locked := false
var is_hiding := false
var hide_spot: Interactable
var target: Interactable
var fear := 0.0
var wounded_until := -1000.0
## Game-time clock (stops while paused), for the wound timer.
var clock := 0.0
var dead := false
var climbing := false
var use_touch := false
var moving := false

var _head_h := HEAD_STAND
var _bounce_d := 6.0
var _step_phase := 0.0
var _last_step := 0
var _light_xf := Transform3D.IDENTITY
var _shake := 0.0
## Degrees taken off the field of view (a snap zoom for scares), and how
## fast it springs back.
var _fov_kick := 0.0
var _look_snap := 7.0
var _fov_back := 1.0
const BASE_FOV := 72.0
var _look_at := Vector3.ZERO
var _look_at_t := 0.0
var _hide_yaw := 0.0
var _hide_lim := Vector2(0.6, 0.38)
var _flicker := 0.0
var _flicker_next := 4.0
## The flashlight is dead for a while (director's blackout).
var _blackout := 0.0
var _blackout_len := 0.0
var _breath_cd := 0.0
var _target_t := 0.0
var _air_vel := 0.0
var _sprint_sound_t := 0.0


func _ready() -> void:
	add_to_group("player")
	ensure_actions()
	collision_layer = 4
	collision_mask = 1 | 2
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.35
	floor_constant_speed = true
	safe_margin = 0.02
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	col = CollisionShape3D.new()
	col.name = "Body"
	col.shape = capsule
	col.position.y = 0.875
	add_child(col)
	head = Node3D.new()
	head.name = "Head"
	head.position.y = HEAD_STAND
	add_child(head)
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.fov = 72.0
	cam.near = 0.05
	cam.far = 80.0
	head.add_child(cam)
	cam.current = true
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.collision_mask = 1 | 2 | 8
	ray.collide_with_areas = true
	ray.hit_from_inside = true
	cam.add_child(ray)
	probe = ShapeCast3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.17
	probe.shape = sp
	probe.target_position = Vector3(0, 0, -(REACH - 0.25))
	probe.collision_mask = 8
	probe.collide_with_areas = true
	probe.collide_with_bodies = false
	probe.max_results = 6
	cam.add_child(probe)
	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.top_level = true
	flashlight.spot_range = 21.0
	flashlight.spot_angle = 33.0
	# Below 1 the beam fades from a hot centre instead of ending in a hard disc.
	flashlight.spot_angle_attenuation = 0.5
	flashlight.spot_attenuation = 0.85
	flashlight.light_energy = BEAM_ENERGY
	flashlight.light_color = Color(1.0, 0.94, 0.82)
	flashlight.light_specular = 0.4
	flashlight.shadow_bias = 0.05
	add_child(flashlight)
	# Light bounced off whatever the beam lands on: a faint glow placed just
	# in front of the spot, so the room around it is not pitch black.
	spill = OmniLight3D.new()
	spill.name = "Bounce"
	spill.top_level = true
	spill.omni_range = 3.0
	spill.light_energy = 0.0
	spill.light_color = Color(1.0, 0.9, 0.76)
	spill.light_specular = 0.0
	add_child(spill)
	halo = SpotLight3D.new()
	halo.name = "Halo"
	halo.top_level = true
	halo.spot_range = 14.0
	halo.spot_angle = 46.0
	halo.spot_angle_attenuation = 1.6
	halo.spot_attenuation = 1.1
	halo.light_energy = 0.0
	halo.light_color = Color(1.0, 0.9, 0.76)
	halo.light_specular = 0.0
	halo.shadow_enabled = false
	add_child(halo)
	_build_motes()
	use_touch = DisplayServer.is_touchscreen_available()
	apply_settings()
	_light_xf = cam.global_transform
	_apply_look()


static func ensure_actions() -> void:
	var map := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT], "crouch": [KEY_C, KEY_CTRL], "flashlight": [KEY_F],
		"camera": [KEY_Q], "interact": [KEY_E], "pause": [KEY_ESCAPE, KEY_P],
		"inventory": [KEY_TAB, KEY_I], "hold_breath": [KEY_SPACE],
	}
	for a in map.keys():
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a)
		for k in map[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)


func apply_settings() -> void:
	flashlight.shadow_enabled = Settings.shadows_for("flashlight")
	spill.visible = Settings.quality >= 1 and flashlight_on
	var n: int = Settings.tier()["motes"]
	if motes:
		motes.emitting = n > 0
		motes.visible = n > 0
		if n > 0 and motes.amount != n:
			motes.amount = n


func _build_motes() -> void:
	motes = CPUParticles3D.new()
	motes.name = "Motes"
	# World-space particles that are spawned around the camera: the dust stays
	# put in the room while the player walks through it.
	motes.local_coords = false
	motes.amount = 60
	motes.lifetime = 7.0
	motes.preprocess = 7.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(2.6, 1.6, 3.2)
	motes.position = Vector3(0, 0, -3.6)
	motes.direction = Vector3(0, -1, 0)
	motes.spread = 180.0
	motes.gravity = Vector3(0, -0.012, 0)
	motes.initial_velocity_min = 0.005
	motes.initial_velocity_max = 0.05
	motes.damping_min = 0.0
	motes.damping_max = 0.02
	motes.scale_amount_min = 0.5
	motes.scale_amount_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.2, Color(1, 1, 1, 1))
	ramp.add_point(0.8, Color(1, 1, 1, 1))
	motes.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.015, 0.015)
	_motes_mat = ShaderMaterial.new()
	_motes_mat.shader = load("res://shaders/motes.gdshader")
	_motes_mat.set_shader_parameter("dot_tex", Mats.tex("soft_dot"))
	q.material = _motes_mat
	motes.mesh = q
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.extra_cull_margin = 8.0
	cam.add_child(motes)


func set_look(y: float, p: float) -> void:
	yaw = y
	pitch = p
	_apply_look()


func _apply_look() -> void:
	rotation.y = yaw
	if head:
		head.rotation.x = pitch


## Look input in radians-ish units (already scaled by the caller's DPI factor).
func add_look(d: Vector2) -> void:
	if dead or climbing or (controls_locked and not is_hiding):
		return
	var s: float = Settings.sensitivity
	yaw -= d.x * s
	pitch -= d.y * s * (-1.0 if Settings.invert_y else 1.0)
	if is_hiding:
		yaw = _hide_yaw + clampf(wrapf(yaw - _hide_yaw, -PI, PI), -_hide_lim.x, _hide_lim.x)
		pitch = clampf(pitch, -_hide_lim.y, _hide_lim.y)
	else:
		pitch = clampf(pitch, -1.45, 1.45)
	_apply_look()


func _unhandled_input(event: InputEvent) -> void:
	if dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		add_look((event as InputEventMouseMotion).relative * 0.0022)
	elif event is InputEventMouseButton and event.pressed and not use_touch:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("flashlight"):
		toggle_flashlight()
	elif event.is_action_pressed("camera"):
		toggle_nv()
	elif event.is_action_pressed("crouch"):
		toggle_crouch()


# ---------------------------------------------------------------- actions
func interact() -> void:
	if dead or climbing:
		return
	if is_hiding:
		exit_hide()
		return
	if controls_locked:
		return
	if target and is_instance_valid(target) and target.active:
		target.interact(self)
		_target_t = 0.0


func toggle_flashlight() -> void:
	if dead or climbing:
		return
	if not flashlight_on and Game.state["battery"] <= 0.0 and not Game.use_battery():
		Game.subtitle.emit(tr("The battery is dead."), 2.0)
		Audio.play("flashlight_click", -8.0, "SFX", 0.8)
		return
	flashlight_on = not flashlight_on
	Audio.play("flashlight_click", -6.0)
	spill.visible = Settings.quality >= 1 and flashlight_on


func toggle_nv() -> void:
	if dead or climbing:
		return
	if not Game.has_item("camera"):
		return
	if not nv_on and Game.state["battery"] <= 0.0 and not Game.use_battery():
		Game.subtitle.emit(tr("The battery is dead."), 2.0)
		return
	nv_on = not nv_on
	Audio.play("camera_beep", -6.0)
	if world:
		world.set_nv(nv_on)


func toggle_crouch() -> void:
	if dead or is_hiding or climbing:
		return
	if crouching:
		if _can_stand():
			crouching = false
	else:
		crouching = true


func _can_stand() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.9, 0), global_position + Vector3(0, 1.85, 0), 1 | 2)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---------------------------------------------------------------- frame
func _physics_process(delta: float) -> void:
	if dead or climbing:
		return
	if is_hiding:
		_hiding_physics(delta)
		return
	var inp := Vector2.ZERO
	if not controls_locked:
		inp = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if touch_move.length() > 0.08:
			inp = touch_move
	if inp.length() > 1.0:
		inp = inp.normalized()
	var want_sprint := (Input.is_action_pressed("sprint") or sprint_input) and not controls_locked
	if want_sprint and crouching and _can_stand():
		crouching = false
	sprinting = want_sprint and not crouching and not exhausted and inp.y < -0.35 and inp.length() > 0.5
	if sprinting:
		stamina = maxf(0.0, stamina - delta * 0.16)
		if stamina <= 0.0:
			exhausted = true
			Audio.play("breath_heavy", -6.0)
	else:
		stamina = minf(1.0, stamina + delta * (0.09 if exhausted else 0.13))
		if exhausted and stamina > 0.35:
			exhausted = false
	var speed := CROUCH if crouching else (SPRINT if sprinting else WALK)
	if is_wounded():
		speed *= 0.88
	speed *= clampf(inp.length(), 0.0, 1.0)
	var dir := transform.basis * Vector3(inp.x, 0.0, inp.y)
	dir.y = 0.0
	var tv := Vector3.ZERO
	if dir.length() > 0.01:
		tv = dir.normalized() * speed
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	hv = hv.lerp(tv, 1.0 - exp(-ACCEL * delta))
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		if _air_vel < -6.0:
			_land(_air_vel)
		_air_vel = 0.0
		velocity.y = minf(velocity.y, 0.0)
	else:
		velocity.y = maxf(velocity.y - GRAVITY * delta, -25.0)
		_air_vel = velocity.y
	move_and_slide()
	# crouch shape
	var target_h := HEAD_CROUCH if crouching else HEAD_STAND
	_head_h = lerpf(_head_h, target_h, 1.0 - exp(-10.0 * delta))
	var ch := 1.15 if crouching else 1.75
	if not is_equal_approx(capsule.height, ch):
		capsule.height = ch
		col.position.y = ch * 0.5
	# footsteps & bob
	var hs := Vector2(velocity.x, velocity.z).length()
	moving = hs > 0.3 and is_on_floor()
	if moving:
		var stride := 0.58 if crouching else (0.95 if sprinting else 0.74)
		_step_phase += hs * delta / stride
		var step_i := int(_step_phase)
		if step_i != _last_step:
			_last_step = step_i
			_footstep()
	if global_position.y < -12.0:
		_rescue_fall()


func _process(delta: float) -> void:
	if dead:
		# Keep the camera alive for the death scare: snap look, zoom, shake.
		_scare_cam(delta)
		return
	clock += delta
	var t := Time.get_ticks_msec() / 1000.0
	# camera offsets: bob + shake
	var hs := Vector2(velocity.x, velocity.z).length()
	var amp := 0.0
	if moving and not is_hiding:
		amp = 0.018 if crouching else (0.05 if sprinting else 0.03)
	var ph := _step_phase * PI
	var bob := Vector3(sin(ph) * amp * 0.6, -absf(cos(ph)) * amp + amp * 0.5, 0.0)
	_shake = maxf(0.0, _shake - delta * 1.6)
	var sh := Vector3.ZERO
	if _shake > 0.0:
		sh = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.04
	var tremble := fear * 0.004 * sin(t * 37.0)
	if not is_hiding:
		head.position.y = _head_h
	cam.position = cam.position.lerp(bob + sh, 1.0 - exp(-14.0 * delta)) + Vector3(tremble, 0, 0)
	cam.rotation.z = lerpf(cam.rotation.z, -velocity.dot(global_transform.basis.x) * 0.006 + sh.x * 0.3, 1.0 - exp(-8.0 * delta))
	_forced_look(delta)
	_update_fov(delta)
	_update_flashlight(delta)
	_update_battery(delta)
	_update_breath(delta)
	_target_t -= delta
	if _target_t <= 0.0:
		_target_t = 0.06
		_update_target()


func _update_flashlight(delta: float) -> void:
	var tx := cam.global_transform
	tx.origin += tx.basis * Vector3(0.14, -0.16, 0.05)
	var q0 := _light_xf.basis.get_rotation_quaternion()
	var q1 := tx.basis.get_rotation_quaternion()
	_light_xf = Transform3D(Basis(q0.slerp(q1, 1.0 - exp(-13.0 * delta))), tx.origin)
	flashlight.global_transform = _light_xf
	var batt: float = Game.state["battery"]
	var e := BEAM_ENERGY
	if batt < 20.0:
		e *= lerpf(0.45, 1.0, batt / 20.0)
		_flicker_next -= delta
		if _flicker_next <= 0.0:
			_flicker = randf_range(0.1, 0.5)
			_flicker_next = randf_range(2.0, 6.0) * (0.5 + batt / 20.0)
	if _flicker > 0.0:
		_flicker -= delta
		e *= 0.15 if fmod(_flicker * 31.0, 1.0) > 0.5 else 1.0
	if _blackout > 0.0:
		_blackout -= delta
		var since := _blackout_len - _blackout
		if since < 0.8:
			# stutters out...
			e *= 0.06 if fmod(since * since * 30.0 + since * 6.0, 1.0) > 0.6 - since * 0.6 else 1.0
		elif _blackout < 0.5:
			# ...and stutters back
			e *= 0.06 if fmod(_blackout * 19.0, 1.0) > 0.45 else 1.0
		else:
			e = 0.0
	var on := flashlight_on and not dead and e > 0.001
	flashlight.visible = on
	flashlight.light_energy = e
	halo.visible = on and Settings.quality >= 1
	if halo.visible:
		halo.global_transform = _light_xf
		halo.light_energy = e * 0.11
	if _motes_mat:
		# The particles test against the beam in view space; the beam lags the
		# camera a little, so hand them its current direction.
		var vdir := cam.global_transform.basis.inverse() * (-_light_xf.basis.z)
		_motes_mat.set_shader_parameter("beam_dir", vdir.normalized())
		_motes_mat.set_shader_parameter("intensity", (e / BEAM_ENERGY) if on and not nv_on else 0.0)
	spill.visible = on and Settings.quality >= 1
	if spill.visible:
		_update_bounce(delta, e)


func _update_bounce(delta: float, e: float) -> void:
	var from := _light_xf.origin
	var dir := -_light_xf.basis.z
	var far := 15.0
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * far, 1 | 2)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var d := far
	if hit:
		d = from.distance_to(hit["position"])
	var want := from + dir * (d - minf(0.55, d * 0.4))
	if spill.global_position.distance_to(want) > 3.0:
		spill.global_position = want
	else:
		spill.global_position = spill.global_position.lerp(want, 1.0 - exp(-24.0 * delta))
	_bounce_d = lerpf(_bounce_d, d, 1.0 - exp(-12.0 * delta))
	spill.omni_range = 2.0 + _bounce_d * 0.2
	# Nearer walls throw back more light; far away it is only a hint.
	spill.light_energy = 0.3 * (e / BEAM_ENERGY) * clampf(1.15 - _bounce_d / 14.0, 0.12, 1.0)


func _update_battery(delta: float) -> void:
	if not (flashlight_on or nv_on):
		return
	var b: float = Game.state["battery"]
	b -= delta * ((DRAIN_LIGHT if flashlight_on else 0.0) + (DRAIN_NV if nv_on else 0.0))
	if b <= 0.0:
		b = 0.0
		Game.state["battery"] = 0.0
		if not Game.use_battery():
			if flashlight_on:
				flashlight_on = false
				Audio.play("flashlight_click", -8.0, "SFX", 0.7)
			if nv_on:
				nv_on = false
				if world:
					world.set_nv(false)
			Game.subtitle.emit(tr("The battery is dead. Find a spare one."), 3.0)
		return
	Game.state["battery"] = b


func _update_breath(delta: float) -> void:
	holding_breath = is_hiding and (breath_input or Input.is_action_pressed("hold_breath")) and breath > 0.0
	_breath_cd = maxf(0.0, _breath_cd - delta)
	if holding_breath:
		breath = maxf(0.0, breath - delta / 9.0)
		if breath <= 0.0:
			_gasp()
	else:
		breath = minf(1.0, breath + delta / 5.0)


func _gasp() -> void:
	if _breath_cd > 0.0:
		return
	_breath_cd = 3.0
	holding_breath = false
	Audio.play("breath_heavy", -2.0, "Voice", 1.15)
	Game.make_noise(global_position, 7.0)
	shake(0.4)


func _update_target() -> void:
	if is_hiding or controls_locked or climbing:
		if target != null:
			target = null
			target_changed.emit(null)
		return
	var found: Interactable = null
	ray.force_raycast_update()
	var hit_d := REACH + 0.5
	if ray.is_colliding():
		var c := ray.get_collider()
		hit_d = cam.global_position.distance_to(ray.get_collision_point())
		if c is Interactable and (c as Interactable).active:
			found = c
		elif c is StaticBody3D and (c as Node).get_parent() is Door:
			found = ((c as Node).get_parent() as Door).area
	if found == null:
		probe.force_shapecast_update()
		var best := 99.0
		for i in probe.get_collision_count():
			var c2 := probe.get_collider(i)
			if c2 is Interactable and (c2 as Interactable).active and (c2 as Interactable).kind != "door":
				var d2 := cam.global_position.distance_to(probe.get_collision_point(i))
				if d2 <= hit_d + 0.2 and d2 < best:
					best = d2
					found = c2
	if found != target:
		target = found
		target_changed.emit(found)


func _footstep() -> void:
	var surf := _surface()
	var snd := ""
	match surf:
		"wood":
			snd = "step_wood%d" % (randi() % 4 + 1)
		"mud":
			snd = "step_mud%d" % (randi() % 3 + 1)
		_:
			snd = "step_stone%d" % (randi() % 3 + 1)
	var vol := -13.0
	var radius := 5.0
	if crouching:
		vol = -24.0
		radius = 1.5
	elif sprinting:
		vol = -6.0
		radius = 12.0
	Audio.play(snd, vol, "SFX", randf_range(0.9, 1.08))
	Game.make_noise(global_position, radius)
	if sprinting:
		_sprint_sound_t += 1.0
		if int(_sprint_sound_t) % 6 == 0:
			Audio.play("breath_heavy", -16.0, "Voice", randf_range(1.0, 1.1))


## What the player is standing on: "wood", "stone" or "mud".
func surface() -> String:
	return _surface()


func _surface() -> String:
	var p := global_position
	for s in HouseData.STAIRS:
		if p.x > s["x1"] - 0.1 and p.x < s["x2"] + 0.1 and p.z > minf(s["z_bot"], s["z_top"]) - 0.2 and p.z < maxf(s["z_bot"], s["z_top"]) + 0.2 and p.y > s["y_bot"] + 0.15 and p.y < s["y_top"] - 0.1:
			return "wood"
	if not HouseData.inside_house(p):
		if HouseData.on_walkway(p):
			return "wood"
		if p.z > 10.9 and p.z < 15.0 and absf(p.x) < 6.6:
			return "stone"
		if absf(p.x - 10.0) < 1.3 and p.z < -10.9 and p.z > -12.2:
			return "stone"
		if absf(p.x) < 1.3 and p.z > 14.0:
			return "stone"
		return "mud"
	var r := HouseData.room_at(p)
	if r.is_empty():
		return "wood"
	var f: String = r["floor"]
	return "wood" if f.begins_with("wood") else "stone"


func _land(v: float) -> void:
	Audio.play("step_wood%d" % (randi() % 4 + 1), -4.0, "SFX", 0.7)
	shake(clampf(-v / 20.0, 0.1, 0.6))
	Game.make_noise(global_position, 8.0)


func _rescue_fall() -> void:
	var s: Array = HouseData.PLAYER_START
	global_position = Vector3(s[0], HouseData.GROUND_Y + 0.1, s[1])
	velocity = Vector3.ZERO


# ---------------------------------------------------------------- hiding
func enter_hide(a: Interactable) -> void:
	if is_hiding or climbing or dead:
		return
	hide_spot = a
	is_hiding = true
	controls_locked = true
	crouching = false
	sprinting = false
	velocity = Vector3.ZERO
	col.disabled = true
	var view: Transform3D = a.data["view"]
	var exit_p: Vector3 = a.data["exit"]
	var lemari: bool = a.data["kind"] == "lemari"
	_hide_yaw = view.basis.get_euler().y
	_hide_lim = Vector2(0.62, 0.38) if lemari else Vector2(0.75, 0.22)
	var end_pos := Vector3(view.origin.x, exit_p.y, view.origin.z)
	var end_head := view.origin.y - exit_p.y
	Audio.play("wardrobe" if lemari else "creak%d" % (randi() % 3 + 1), -4.0 if lemari else -10.0)
	Game.make_noise(global_position, 4.0)
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "global_position", end_pos, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(head, "position:y", end_head, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_method(_lerp_yaw.bind(yaw, _hide_yaw), 0.0, 1.0, 0.5)
	tw.tween_property(self, "pitch", 0.0, 0.5)
	if lemari:
		tw.tween_property(cam, "near", 0.36, 0.5)
	Audio.set_muffle(0.35 if lemari else 0.2)
	hide_changed.emit(true)


func _lerp_yaw(k: float, a: float, b: float) -> void:
	yaw = lerp_angle(a, b, k)
	_apply_look()


func exit_hide(forced := false) -> void:
	if not is_hiding:
		return
	var a := hide_spot
	var exit_p: Vector3 = a.data["exit"]
	var lemari: bool = a.data["kind"] == "lemari"
	if not forced:
		Audio.play("wardrobe" if lemari else "creak%d" % (randi() % 3 + 1), -5.0 if lemari else -10.0, "SFX", 0.9)
		Game.make_noise(global_position, 4.0)
	cam.near = 0.05
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "global_position", exit_p + Vector3(0, 0.02, 0), 0.0 if forced else 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(head, "position:y", HEAD_STAND, 0.0 if forced else 0.45)
	await tw.finished
	_head_h = HEAD_STAND
	col.disabled = false
	is_hiding = false
	hide_spot = null
	controls_locked = false
	holding_breath = false
	Audio.set_muffle(0.0)
	hide_changed.emit(false)


func _hiding_physics(_delta: float) -> void:
	velocity = Vector3.ZERO


func is_hidden_from(_pos: Vector3) -> bool:
	return is_hiding


# ---------------------------------------------------------------- scripted
func climb_to(pos: Vector3, new_yaw: float, text := "") -> void:
	if climbing or dead:
		return
	climbing = true
	controls_locked = true
	velocity = Vector3.ZERO
	Audio.play("creak%d" % (randi() % 3 + 1), -4.0)
	var tw := Game.fade_out(0.45)
	await tw.finished
	if text != "":
		Game.subtitle.emit(text, 1.5)
	global_position = pos
	set_look(new_yaw, 0.0)
	_light_xf = cam.global_transform
	await get_tree().create_timer(0.35).timeout
	Audio.play("step_wood%d" % (randi() % 4 + 1), -8.0)
	Game.fade_in(0.5)
	climbing = false
	controls_locked = false


func look_at_point(p: Vector3, seconds := 1.2, snap := 7.0) -> void:
	_look_at = p
	_look_at_t = seconds
	_look_snap = snap


## Forced look (scripted scares, being caught).
func _forced_look(delta: float) -> void:
	if _look_at_t <= 0.0:
		return
	_look_at_t -= delta
	var to := _look_at - cam.global_position
	var want_yaw := atan2(-to.x, -to.z)
	var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
	var k := 1.0 - exp(-_look_snap * delta)
	yaw = lerp_angle(yaw, want_yaw, k)
	pitch = lerpf(pitch, clampf(want_pitch, -1.2, 1.2), k)
	_apply_look()


func _update_fov(delta: float) -> void:
	_fov_kick = move_toward(_fov_kick, 0.0, delta * _fov_back * maxf(_fov_kick, 4.0))
	cam.fov = BASE_FOV - _fov_kick


## Snap-zoom by deg degrees; it eases back at `back` (higher is faster).
func fov_punch(deg: float, back := 1.0) -> void:
	_fov_kick = maxf(_fov_kick, deg)
	_fov_back = back


func _scare_cam(delta: float) -> void:
	_forced_look(delta)
	_update_fov(delta)
	_shake = maxf(0.0, _shake - delta * 1.2)
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.05
	cam.position = cam.position.lerp(sh, 1.0 - exp(-20.0 * delta))


## Kill the flashlight for `seconds`: it stutters out, stays dark, comes back.
func blackout(seconds: float) -> void:
	_blackout = seconds
	_blackout_len = seconds


func in_blackout() -> bool:
	return _blackout > 0.0


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func is_wounded() -> bool:
	return clock < wounded_until


func wound_left() -> float:
	return maxf(0.0, wounded_until - clock) / WOUND_TIME


## Called by the ghost when it reaches the player. Returns true if fatal.
func caught(ghost_pos: Vector3) -> bool:
	if dead:
		return true
	var fatal := is_wounded()
	if is_hiding:
		await exit_hide(true)
	controls_locked = true
	look_at_point(ghost_pos + Vector3(0, 1.58, 0), 2.5, 22.0)
	shake(1.2)
	fov_punch(24.0, 0.35)
	Settings.vibrate(600)
	caught_signal.emit(fatal)
	if fatal:
		dead = true
		flashlight.visible = false
	else:
		wounded_until = clock + WOUND_TIME
	return fatal


func recover_from_catch(push_dir: Vector3) -> void:
	controls_locked = false
	velocity = push_dir.normalized() * 3.0
	shake(0.5)


func save_data() -> Dictionary:
	var p := global_position
	if is_hiding and hide_spot:
		p = hide_spot.data["exit"]
	return {"pos": [p.x, p.y + 0.05, p.z], "yaw": yaw, "pitch": pitch, "light": flashlight_on}


func eye_pos() -> Vector3:
	return cam.global_position


func light_shining_at(p: Vector3, max_dist := 14.0) -> bool:
	if not flashlight.visible:
		return false
	var to := p - flashlight.global_position
	var d := to.length()
	if d > max_dist:
		return false
	var fwd := -flashlight.global_transform.basis.z
	return fwd.dot(to / d) > cos(deg_to_rad(flashlight.spot_angle))


func noise_level() -> float:
	if is_hiding:
		return 0.0
	if sprinting:
		return 1.0
	if crouching:
		return 0.1
	return 0.45 if moving else 0.15
