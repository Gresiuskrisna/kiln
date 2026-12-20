class_name Ghost
extends Node3D
## Sumirah's AI. She wanders the house looking for her baby, comes to check
## noises, chases what she sees, searches hiding places, opens unlocked doors
## and passes through locked ones. Never enters the rooms with a radio.

enum S { DORMANT, WANDER, INVESTIGATE, CHASE, SEARCH, VANISHED, SCRIPTED, KILL }

const WALK_SPEED := 1.35
const INVESTIGATE_SPEED := 2.1
const CHASE_SPEED := 3.35
const KILL_DIST := 1.05
const EYE_H := 1.6
const VIEW_COS := 0.42
const SIGHT := 15.0
## Baked navmesh polygons sit about this far above the floor surface.
const NAV_LIFT := 0.2

var world: Node
var player: Player
var model: GhostModel
var state := S.DORMANT
var active := false
var path := PackedVector3Array()
var path_i := 0
var dest := Vector3.ZERO
var suspicion := 0.0
var last_seen := Vector3.ZERO
var last_seen_t := -100.0
var sees_player := false
var visibility := 0.0
var state_t := 0.0
var wait_t := 0.0
var search_spots: Array = []
var search_spot: Interactable
var search_stage := 0
var saw_hide: Interactable
var on_screen := false
var _repath_t := 0.0
var _hum_t := 6.0
var _laugh_t := 45.0
var _whisper_t := 12.0
var _phase := 0.0
var _door_wait := 0.0
var _door: Door
var _aura: AudioStreamPlayer3D
var _relocate_t := 80.0
var _lost_t := 0.0
var _jasmine_t := 20.0
var _blocked_t := 0.0
var _vanish_t := 0.0
var _scripted_t := 0.0
var _scripted_vanish_near := 0.0
var _look_t := 0.0
var _screen_t := 0.0
var _prev_hide := false
var _dissolve := 0.0
var _dissolve_target := 0.0
## Lurking (scripted): she reacts to being looked at. "jolt": she was behind
## you, lunges and is gone. "peek": she watches from a doorway and draws back.
var _lurk := ""
var _seen_hold := 0.0
## Chase: every few seconds she skips ahead like missing film frames.
var _skip_t := 2.0
signal lurk_seen(kind: String)
## A lurk ran out without the player ever looking at her.
signal lurk_missed(kind: String)


func setup(w: Node, p: Player) -> void:
	world = w
	player = p
	model = GhostModel.new()
	model.name = "Model"
	add_child(model)
	_aura = AudioStreamPlayer3D.new()
	_aura.stream = Audio.stream("ghost_whisper_loop")
	_aura.bus = "Voice"
	_aura.volume_db = -10.0
	_aura.unit_size = 1.6
	_aura.max_distance = 11.0
	_aura.position = Vector3(0, 1.5, 0)
	add_child(_aura)
	_set_shown(false)
	Game.noise.connect(_on_noise)
	player.hide_changed.connect(_on_player_hide)


func on_nav_ready() -> void:
	if Game.flag("ghost_active") and not Game.flag("finale_done"):
		activate(false)


# ---------------------------------------------------------------- public API
func activate(near_player := true) -> void:
	if Game.flag("finale_done"):
		return
	active = true
	Game.set_flag("ghost_active")
	_relocate(near_player)
	_set_state(S.WANDER)


func deactivate() -> void:
	active = false
	_set_state(S.DORMANT)
	_set_shown(false)


func is_hunting_player() -> bool:
	return state == S.CHASE or state == S.KILL or (state == S.SEARCH and global_position.distance_to(player.global_position) < 10.0)


func is_chasing() -> bool:
	return state == S.CHASE


func distance_to_player() -> float:
	if not visible:
		return 999.0
	return global_position.distance_to(player.global_position)


## The ghost is standing at the player's hiding spot, listening.
func is_checking_player_spot() -> bool:
	return state == S.SEARCH and search_spot != null and player.is_hiding and search_spot == player.hide_spot and search_stage == 1


## Stand still somewhere, watching, then vanish (seconds) or when the player comes near.
func appear_at(pos: Vector3, face: Vector3, seconds := 3.0, vanish_near := 4.0) -> void:
	_set_state(S.SCRIPTED)
	_lurk = ""
	path = PackedVector3Array()
	global_position = pos
	_face(face, 1.0)
	_set_shown(true)
	model.set_pose("idle")
	model.set_lean(0.0)
	_scripted_t = seconds
	_scripted_vanish_near = vanish_near
	path = PackedVector3Array()


## Stand at pos until the player looks at her, or until seconds run out.
## kind "jolt": she keeps a step behind the player and screams when seen.
## kind "peek": she peers round a door frame (lean, radians) and draws back.
func lurk(pos: Vector3, face: Vector3, seconds: float, kind: String, lean := 0.0) -> void:
	appear_at(pos, face, seconds, 0.0 if kind == "jolt" else 2.5)
	_lurk = kind
	_seen_hold = 0.0
	_repath_t = 0.0
	model.set_lean(lean)
	if kind == "jolt":
		model.set_pose("reach")
		model.reveal_face(true)


## She knows roughly where you are: back out of sight a little way off,
## then she comes to look.
func close_in(at: Vector3) -> void:
	if not active or state == S.CHASE or state == S.KILL:
		return
	_relocate(true)
	_investigate(at)


## Walk along a straight line (scripted crossing), then vanish.
func walk_across(a: Vector3, b: Vector3, spd := 1.6) -> void:
	_set_state(S.SCRIPTED)
	global_position = a
	_set_shown(true)
	model.set_pose("walk")
	path = PackedVector3Array([b])
	path_i = 0
	_scripted_t = a.distance_to(b) / spd + 0.5
	_scripted_vanish_near = 2.5
	wait_t = spd


## Start a chase right now. If spawn_dist > 0, appear that far behind the player first.
func force_chase(spawn_dist := 0.0) -> void:
	if spawn_dist > 0.0:
		var p := _spawn_point_near_player(spawn_dist)
		global_position = p
	_set_shown(true)
	active = true
	last_seen = player.global_position
	last_seen_t = _now()
	_start_chase(true)


func vanish(fast := false) -> void:
	if not visible:
		_set_state(S.VANISHED if active else S.DORMANT)
		return
	if not fast:
		Audio.play_3d("ghost_whisper_loop" if randf() < 0.5 else "whisper_close", global_position + Vector3(0, 1.5, 0), -10.0)
	_flicker_out()
	_set_state(S.VANISHED if active else S.DORMANT)
	_vanish_t = randf_range(20.0, 35.0)


## Finale: she gets her child back.
func banish() -> void:
	active = false
	_set_state(S.SCRIPTED)
	_scripted_t = 9999.0
	_scripted_vanish_near = 0.0
	model.set_pose("idle")


# ---------------------------------------------------------------- core loop
func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _set_state(s: int) -> void:
	state = s
	state_t = 0.0
	if s != S.SCRIPTED:
		_lurk = ""
		model.set_lean(0.0)
	match s:
		S.WANDER:
			model.set_pose("walk")
			wait_t = 0.0
			path = PackedVector3Array()
		S.CHASE:
			model.set_pose("chase")
		S.SEARCH:
			model.set_pose("walk")
		S.INVESTIGATE:
			model.set_pose("walk")


func _set_shown(on: bool) -> void:
	visible = on
	if on:
		if not _aura.playing:
			_aura.play()
		_dissolve = 0.0
		_dissolve_target = 0.0
		model.set_dissolve(0.0)
		model.reveal_face(false)
	else:
		_aura.stop()


func _flicker_out() -> void:
	_dissolve_target = 1.0
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_callback(_set_shown.bind(false))


func _physics_process(delta: float) -> void:
	if world == null or not world.nav_ready:
		return
	state_t += delta
	_update_dissolve(delta)
	match state:
		S.DORMANT:
			pass
		S.VANISHED:
			_vanish_t -= delta
			if _vanish_t <= 0.0 and active:
				_relocate(false)
				_set_state(S.WANDER)
		S.SCRIPTED:
			_tick_scripted(delta)
		S.KILL:
			pass
		_:
			_tick_ai(delta)


func _update_dissolve(delta: float) -> void:
	if _phase > 0.0:
		_phase -= delta
		model.set_dissolve(0.35 + 0.3 * sin(_now() * 40.0))
		if _phase <= 0.0:
			model.set_dissolve(_dissolve)
		return
	if not is_equal_approx(_dissolve, _dissolve_target):
		_dissolve = move_toward(_dissolve, _dissolve_target, delta * 1.8)
		model.set_dissolve(_dissolve)


func _tick_scripted(delta: float) -> void:
	if not visible:
		return
	_scripted_t -= delta
	if _lurk != "":
		if _tick_lurk(delta):
			return
	elif not path.is_empty() and path_i < path.size():
		var to := path[path_i] - global_position
		to.y = 0.0
		if to.length() < 0.1:
			path_i += 1
		else:
			var step := to.normalized() * wait_t * delta
			if step.length() > to.length():
				step = to
			global_position += step
			_face(global_position + to, delta * 6.0)
	if _scripted_vanish_near > 0.0 and global_position.distance_to(player.global_position) < _scripted_vanish_near:
		vanish(true)
		return
	if _scripted_t <= 0.0:
		if _lurk != "":
			lurk_missed.emit(_lurk)
			_lurk = ""
			path = PackedVector3Array()
		vanish(true)


## True when the lurk ended this frame.
func _tick_lurk(delta: float) -> bool:
	on_screen = _check_on_screen()
	var me := player.global_position
	if world.is_safe_room(me) or player.is_hiding:
		_lurk = ""
		path = PackedVector3Array()
		vanish(true)
		return true
	var flat := me - global_position
	flat.y = 0.0
	if _lurk == "jolt":
		# In a blackout she is only seen once the beam (or night vision) is back.
		var lit := not player.in_blackout() or player.flashlight.visible or player.nv_on
		if on_screen and lit:
			_seen_hold += delta
			if _seen_hold > 0.08:
				_jolt(false)
				return true
		elif on_screen:
			pass
		elif flat.length() < 0.95:
			# Backed right into her.
			_jolt(true)
			return true
		else:
			_seen_hold = 0.0
			_lurk_follow(delta, flat.length())
		return false
	if not on_screen:
		_seen_hold = maxf(0.0, _seen_hold - delta)
		return false
	_seen_hold += delta
	if _seen_hold > 0.7:
		_lurk = ""
		path = PackedVector3Array()
		lurk_seen.emit("peek")
		# She draws back out of sight with a breath.
		Audio.play_3d("ghost_breath", global_position + Vector3(0, 1.55, 0), -6.0, null, 2.0, 14.0, "Voice")
		model.set_lean(0.0)
		vanish(true)
		return true
	return false


## Keep a step behind the player, out of view.
func _lurk_follow(delta: float, dist: float) -> void:
	if dist > 2.1:
		_repath_t -= delta
		if _repath_t <= 0.0 or path.is_empty() or path_i >= path.size():
			_repath_t = 0.35
			_goto(player.global_position)
		_follow(delta, clampf((dist - 1.6) * 2.2, 0.6, 3.6))
	_face(player.global_position, delta * 8.0)


## Seen (or bumped into) up close: the jaw drops, a scream, and she is gone.
func _jolt(from_behind: bool) -> void:
	_lurk = ""
	path = PackedVector3Array()
	# Only the tween below makes her vanish, so the scream is seen.
	_scripted_vanish_near = 0.0
	_scripted_t = 2.0
	var me := player.global_position
	var dir := me - global_position
	dir.y = 0.0
	if dir.length() > 0.9:
		global_position += dir.normalized() * minf(0.5, dir.length() - 0.8)
	_face(me, 1.0)
	model.set_pose("reach")
	model.reveal_face(true)
	model.scream(true)
	if from_behind:
		player.look_at_point(global_position + Vector3(0, 1.55, 0), 0.7, 26.0)
	Audio.play("scare_hit", -2.0, "Music")
	Audio.play_3d("ghost_scream", global_position + Vector3(0, 1.6, 0), -8.0, null, 3.0, 20.0, "Voice", 1.15)
	player.shake(0.8)
	player.fov_punch(10.0, 1.2)
	Settings.vibrate(250)
	lurk_seen.emit("jolt")
	# Her face first; the picture only tears as she goes.
	var tw := create_tween()
	tw.tween_interval(0.55 if from_behind else 0.36)
	tw.tween_callback(func():
		model.scream(false)
		if world.hud:
			world.hud.glitch(0.35)
		if state == S.SCRIPTED:
			vanish(true))


func _tick_ai(delta: float) -> void:
	var dist := global_position.distance_to(player.global_position)
	_update_senses(delta, dist)
	_ambient_sounds(delta, dist)
	if _door_wait > 0.0:
		_door_wait -= delta
		if _door_wait <= 0.0 and _door and is_instance_valid(_door):
			_door.open_from(global_position, true)
			_door = null
		return
	match state:
		S.WANDER:
			_tick_wander(delta, dist)
		S.INVESTIGATE:
			_tick_investigate(delta)
		S.CHASE:
			_tick_chase(delta, dist)
		S.SEARCH:
			_tick_search(delta)


func _update_senses(delta: float, dist: float) -> void:
	visibility = _visibility(dist)
	sees_player = visibility > 0.0
	if sees_player:
		last_seen = player.global_position
		last_seen_t = _now()
		var gain := 1.6 if dist > 6.0 else 3.5
		suspicion = minf(1.5, suspicion + visibility * gain * delta)
	else:
		suspicion = maxf(0.0, suspicion - delta * 0.35)
	# She feels you when you are right behind her (unless you sneak).
	if dist < 1.7 and not player.is_hiding and not player.crouching and player.moving and not world.is_safe_room(player.global_position):
		suspicion = 1.5
		last_seen = player.global_position
		last_seen_t = _now()
	if state != S.CHASE and suspicion >= 1.0 and not world.is_safe_room(player.global_position):
		_start_chase(false)
	# is she on the player's screen?
	_screen_t -= delta
	if _screen_t <= 0.0:
		_screen_t = 0.15
		on_screen = _check_on_screen()


func _visibility(dist: float) -> float:
	if player.dead or player.is_hiding or player.climbing:
		return 0.0
	var light_on := player.flashlight.visible
	var max_d := SIGHT
	if light_on:
		max_d *= 1.45
	elif player.crouching:
		max_d *= 0.5
	if dist > max_d:
		return 0.0
	var eye := global_position + Vector3(0, EYE_H, 0)
	var pe := player.eye_pos()
	var to := pe - eye
	var flat := Vector3(to.x, 0, to.z)
	if flat.length() > 0.01:
		flat = flat.normalized()
	var fwd := -global_transform.basis.z
	var cone := fwd.dot(flat)
	var lit_at_me := player.light_shining_at(eye, 16.0)
	if dist > 2.2 and cone < VIEW_COS and not lit_at_me:
		return 0.0
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye, pe, 1 | 2)
	if not space.intersect_ray(q).is_empty():
		var q2 := PhysicsRayQueryParameters3D.create(eye, player.global_position + Vector3(0, 0.7, 0), 1 | 2)
		if not space.intersect_ray(q2).is_empty():
			return 0.0
	var f := 1.0 - dist / max_d
	if light_on:
		f += 0.3
	if lit_at_me:
		f += 0.6
	if player.moving:
		f += 0.15
	if player.crouching and not light_on:
		f *= 0.6
	return clampf(f, 0.05, 1.0)


func _check_on_screen() -> bool:
	if not visible:
		return false
	# Her chest, or failing that her head (it sticks out when she peers
	# round a door frame).
	var cam := player.cam
	for hp in [global_position + Vector3(0, 1.3, 0), model.head.global_position]:
		if not cam.is_position_in_frustum(hp):
			continue
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, hp, 1 | 2)
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return true
	return false


func _ambient_sounds(delta: float, dist: float) -> void:
	_hum_t -= delta
	if _hum_t <= 0.0:
		_hum_t = randf_range(7.0, 15.0)
		if state != S.CHASE and dist < 26.0:
			Audio.play_3d("ghost_hum", global_position + Vector3(0, 1.5, 0), -4.0, null, 2.5, 24.0, "Voice", randf_range(0.95, 1.05))
	_laugh_t -= delta
	if _laugh_t <= 0.0:
		_laugh_t = randf_range(35.0, 80.0)
		if state != S.CHASE:
			var snd := "ghost_laugh" if randf() < 0.6 else "ghost_laugh2"
			# Mbok Darmi was right: far-sounding means near.
			if dist < 9.0:
				Audio.play(snd, -9.0, "Far", randf_range(0.95, 1.03))
			elif dist < 32.0:
				Audio.play(snd, -6.0, "Voice", randf_range(0.97, 1.05))
	_whisper_t -= delta
	if _whisper_t <= 0.0:
		_whisper_t = randf_range(14.0, 30.0)
		if dist < 8.0 and not sees_player:
			var w: String = ["whisper_raka", "whisper_laras", "whisper_pulang", "whisper_close"][randi() % 4]
			Audio.play_3d(w, global_position + Vector3(0, 1.55, 0), -6.0, null, 2.0, 12.0, "Voice")
	_jasmine_t -= delta
	if _jasmine_t <= 0.0 and dist < 9.0 and not on_screen and state != S.CHASE:
		_jasmine_t = randf_range(50.0, 90.0)
		Game.subtitle.emit(tr("(A smell of lilies...)"), 3.0)


# ---------------------------------------------------------------- states
func _tick_wander(delta: float, dist: float) -> void:
	_relocate_t -= delta
	if _relocate_t <= 0.0:
		_relocate_t = randf_range(70.0, 120.0)
		if (dist > 24.0 or absf(player.global_position.y - global_position.y) > 2.5) and not on_screen and not player.is_hiding:
			_relocate(true)
			return
	if path.is_empty() or path_i >= path.size():
		wait_t -= delta
		if wait_t <= 0.0:
			if not _goto(_pick_wander()):
				wait_t = 1.0
		return
	if _follow(delta, WALK_SPEED):
		wait_t = randf_range(2.0, 6.0)
		path = PackedVector3Array()
		model.set_pose("idle")
	else:
		model.set_pose("walk")


func _tick_investigate(delta: float) -> void:
	if path.is_empty() or path_i >= path.size():
		wait_t -= delta
		rotation.y += sin(state_t * 1.3) * delta * 1.2
		if wait_t <= 0.0:
			var spots := _hide_spots_near(dest, 6.0)
			if not spots.is_empty() and randf() < 0.5:
				_start_search(dest)
			else:
				_set_state(S.WANDER)
		return
	if _follow(delta, INVESTIGATE_SPEED):
		wait_t = randf_range(2.5, 4.5)
		model.set_pose("idle")


func _tick_chase(delta: float, dist: float) -> void:
	var safe: bool = world.is_safe_room(player.global_position)
	if sees_player and not safe:
		_lost_t = 0.0
	else:
		_lost_t += delta
	if player.is_hiding:
		# Saw where she went?
		if saw_hide:
			_start_search(saw_hide.data["front"])
			return
		if _lost_t > 1.0:
			_start_search(last_seen)
			return
	if safe:
		_blocked_t += delta
		if _blocked_t > 1.0 and (path.is_empty() or path_i >= path.size()):
			Audio.play_3d("ghost_wail", global_position + Vector3(0, 1.6, 0), 0.0, null, 4.0, 40.0, "Voice")
			_blocked_t = -100.0
			get_tree().create_timer(2.2).timeout.connect(func(): if state == S.CHASE: vanish())
	else:
		_blocked_t = 0.0
	_repath_t -= delta
	if _repath_t <= 0.0:
		_repath_t = 0.3
		if safe:
			# She cannot go in: she waits at the door instead.
			_goto(world.safe_room_door(player.global_position, global_position))
		else:
			_goto(player.global_position if sees_player else last_seen)
	if dist < KILL_DIST and not player.is_hiding and not safe and not player.dead and not player.climbing:
		_catch()
		return
	_skip_t -= delta
	if _skip_t <= 0.0:
		_skip_t = randf_range(1.6, 3.4)
		if on_screen and dist > 4.5 and not safe:
			_skip_ahead(minf(randf_range(1.0, 1.7), dist - 3.2))
	if _follow(delta, CHASE_SPEED * (1.08 if dist > 12.0 else 1.0)) and not sees_player:
		_start_search(last_seen)
		return
	if _lost_t > 6.0:
		_start_search(last_seen)


func _tick_search(delta: float) -> void:
	if search_spot == null:
		if search_spots.is_empty():
			if state_t > 1.0:
				Audio.play_3d("ghost_sob", global_position + Vector3(0, 1.5, 0), -6.0, null, 3.0, 20.0, "Voice")
				saw_hide = null
				_set_state(S.WANDER)
			return
		search_spot = search_spots.pop_front()
		search_stage = 0
		_goto(search_spot.data["front"])
		return
	if search_stage == 0:
		if _follow(delta, INVESTIGATE_SPEED):
			search_stage = 1
			wait_t = randf_range(3.5, 5.0) if search_spot != saw_hide else 1.4
			model.set_pose("idle")
			Audio.play_3d("ghost_hum", global_position + Vector3(0, 1.5, 0), -8.0, null, 2.0, 14.0, "Voice", 0.9)
		return
	# stage 1: standing in front of the spot, listening
	var spot_pos: Vector3 = (search_spot.data["view"] as Transform3D).origin
	_face(spot_pos, delta * 4.0)
	wait_t -= delta
	var here := player.is_hiding and player.hide_spot == search_spot
	if here:
		var heard := not player.holding_breath and state_t > 0.5 and wait_t < 2.5
		if search_spot == saw_hide and wait_t <= 0.0:
			heard = true
		if heard or player.light_shining_at(global_position + Vector3(0, 1.4, 0), 3.0):
			_catch()
			return
	if wait_t <= 0.0:
		search_spot = null
		state_t = 0.0


## Jump `amount` metres along the current path in one frame, like a missing
## stretch of film: a flicker, a crackle, and she is suddenly closer.
func _skip_ahead(amount: float) -> void:
	if path.is_empty() or path_i >= path.size() or amount <= 0.2:
		return
	var left := amount
	var p := global_position
	while left > 0.0 and path_i < path.size():
		var tgt := path[path_i]
		var seg := tgt - p
		seg.y = 0.0
		var l := seg.length()
		if l <= left:
			p = Vector3(tgt.x, tgt.y, tgt.z)
			left -= l
			path_i += 1
		else:
			p += seg / l * left
			left = 0.0
	if _check_doors(global_position, p):
		return
	global_position = p
	_dissolve = 0.45
	Audio.play_3d("ghost_skip", global_position + Vector3(0, 1.4, 0), -4.0, null, 3.0, 22.0, "SFX", randf_range(0.9, 1.1))
	player.shake(0.12)


func _start_chase(silent: bool) -> void:
	_set_state(S.CHASE)
	_lost_t = 0.0
	_repath_t = 0.0
	_blocked_t = 0.0
	if not silent:
		Audio.play_3d("ghost_scream", global_position + Vector3(0, 1.6, 0), 2.0, null, 5.0, 50.0, "Voice")


func _start_search(at: Vector3) -> void:
	_set_state(S.SEARCH)
	search_spots = _hide_spots_near(at, 9.0)
	if saw_hide and not search_spots.has(saw_hide):
		search_spots.push_front(saw_hide)
	elif saw_hide:
		search_spots.erase(saw_hide)
		search_spots.push_front(saw_hide)
	search_spots = search_spots.slice(0, 3)
	search_spot = null
	if search_spots.is_empty():
		_investigate(at)


func _investigate(at: Vector3) -> void:
	_set_state(S.INVESTIGATE)
	if not _goto(at):
		_set_state(S.WANDER)
	dest = at


func _on_noise(pos: Vector3, radius: float) -> void:
	if not active or not visible:
		return
	if state == S.CHASE or state == S.KILL or state == S.SCRIPTED or state == S.VANISHED or state == S.DORMANT:
		return
	if state == S.SEARCH and search_stage == 1:
		return
	var r := radius
	if absf(pos.y - global_position.y) > 2.2:
		r *= 0.45
	if pos.distance_to(global_position) > r:
		return
	if world.is_safe_room(pos):
		return
	_investigate(pos)


func _on_player_hide(on: bool) -> void:
	if on:
		# Did she see you go in?
		if visible and active and (sees_player or (state == S.CHASE and _lost_t < 0.8)) and global_position.distance_to(player.global_position) < 14.0:
			saw_hide = player.hide_spot
		else:
			saw_hide = null


func _catch() -> void:
	_set_state(S.KILL)
	path = PackedVector3Array()
	var pp := player.global_position
	var dir := global_position - pp
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = -player.global_transform.basis.z
	dir = dir.normalized()
	global_position = Vector3(pp.x, pp.y, pp.z) + dir * 0.62
	_face(pp, 1.0)
	model.set_pose("reach")
	model.reveal_face(true)
	model.scream(true)
	Audio.play("ghost_scream", 3.0, "Voice", randf_range(0.95, 1.05))
	Audio.play("scare_hit", 0.0, "Music")
	Audio.play("death_sting", -2.0, "Music")
	if world.hud:
		world.hud.glitch(0.25)
	var fatal: bool = await player.caught(global_position)
	world.director.on_caught(fatal)
	if fatal:
		return
	await get_tree().create_timer(1.3).timeout
	model.scream(false)
	player.recover_from_catch(player.global_position - global_position)
	saw_hide = null
	suspicion = 0.0
	vanish(true)
	_vanish_t = randf_range(25.0, 40.0)


# ---------------------------------------------------------------- navigation
func _goto(p: Vector3) -> bool:
	var map: RID = world.nav_map()
	var from := NavigationServer3D.map_get_closest_point(map, global_position)
	var to := _closest_same_floor(p)
	path = NavigationServer3D.map_get_path(map, from, to, true)
	for i in path.size():
		path[i].y -= NAV_LIFT
	path_i = 0
	dest = to
	if path.size() > 1:
		path_i = 1
	return not path.is_empty()


func _follow(delta: float, spd: float) -> bool:
	if path.is_empty() or path_i >= path.size():
		return true
	var tgt := path[path_i]
	var to := tgt - global_position
	var flat := Vector3(to.x, 0.0, to.z)
	var fl := flat.length()
	if fl < 0.2:
		global_position.y = tgt.y
		path_i += 1
		return path_i >= path.size()
	var step_len := minf(spd * delta, fl)
	var step := flat / fl * step_len
	var next := global_position + step
	next.y = global_position.y + to.y * (step_len / fl)
	if _check_doors(global_position, global_position + flat / fl * 0.7):
		return false
	global_position = next
	_face(global_position + flat, delta * 7.0)
	return false


## Returns true if she has to stop for a door this frame.
func _check_doors(a: Vector3, b: Vector3) -> bool:
	for dn in world.door_list():
		var d: Door = dn
		if d.global_position.distance_squared_to(a) > 9.0:
			continue
		if not d.is_closed() and d.lock == "":
			continue
		var la := d.to_local(a)
		var lb := d.to_local(b)
		if (la.z > 0.0) == (lb.z > 0.0):
			continue
		var t := la.z / (la.z - lb.z)
		if absf(lerpf(la.x, lb.x, t)) > d.width * 0.5 + 0.35:
			continue
		var y := lerpf(la.y, lb.y, t)
		if y < -0.6 or y > 2.2:
			continue
		if d.lock != "":
			if _phase <= 0.0:
				_phase = 0.9
				Audio.play_3d("whisper_close", d.global_position + Vector3(0, 1.4, 0), -12.0)
			continue
		if state == S.CHASE:
			if _door != d:
				_door = d
				_door_wait = 0.55
				Audio.play_3d("door_locked", d.global_position + Vector3(0, 1.2, 0), 2.0, null, 4.0, 30.0, "SFX", 0.8)
				return true
			continue
		d.open_from(global_position, false)
		return false
	return false


func _face(p: Vector3, k: float) -> void:
	var to := p - global_position
	if Vector2(to.x, to.z).length() < 0.01:
		return
	var want := atan2(-to.x, -to.z)
	rotation.y = lerp_angle(rotation.y, want, clampf(k, 0.0, 1.0))


func _pick_wander() -> Vector3:
	var rooms: Array = HouseData.GHOST_ROOMS
	var pf: String = world.player_floor
	var near := []
	for r in rooms:
		if HouseData.room(r)["f"] == pf:
			near.append(r)
	var choice: String = rooms[randi() % rooms.size()]
	if not near.is_empty() and randf() < 0.6:
		var pp := player.global_position
		near.sort_custom(func(a, b): return HouseData.room_center(HouseData.room(a)).distance_to(pp) < HouseData.room_center(HouseData.room(b)).distance_to(pp))
		choice = near[randi() % mini(4, near.size())]
	return world.random_room_point(choice)


func _hide_spots_near(p: Vector3, r: float) -> Array:
	var out := []
	for a in world.hide_spots:
		var sp: Interactable = a
		var f: Vector3 = sp.data["front"]
		if f.distance_to(p) < r and absf(f.y - p.y) < 1.8:
			out.append(sp)
	out.sort_custom(func(a, b): return (a.data["front"] as Vector3).distance_to(p) < (b.data["front"] as Vector3).distance_to(p))
	return out


## Teleport somewhere plausible: on the player's floor, out of sight, not too close.
func _relocate(near_player: bool) -> void:
	var best := Vector3.ZERO
	var found := false
	for i in 24:
		var rooms: Array = HouseData.GHOST_ROOMS
		var rid: String = rooms[randi() % rooms.size()]
		if near_player and HouseData.room(rid)["f"] != world.player_floor and i < 16:
			continue
		var p: Vector3 = world.random_room_point(rid)
		var d := p.distance_to(player.global_position)
		if d < 11.0 or (near_player and d > 30.0):
			continue
		var hp := p + Vector3(0, 1.4, 0)
		if player.cam.is_position_in_frustum(hp):
			var q := PhysicsRayQueryParameters3D.create(player.cam.global_position, hp, 1 | 2)
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
		best = p
		found = true
		break
	if not found:
		best = world.random_room_point(HouseData.GHOST_ROOMS[randi() % HouseData.GHOST_ROOMS.size()])
	global_position = nav_point(best)
	path = PackedVector3Array()
	_set_shown(true)


func _spawn_point_near_player(d: float) -> Vector3:
	var map: RID = world.nav_map()
	var back := player.global_transform.basis.z
	back.y = 0.0
	back = back.normalized()
	for i in 8:
		var a := (i - 3.5) * 0.35
		var p := player.global_position + back.rotated(Vector3.UP, a) * d
		var q := NavigationServer3D.map_get_closest_point(map, p)
		if absf(q.y - player.global_position.y) < 1.0 and q.distance_to(player.global_position) > d * 0.5 and not world.is_safe_room(q):
			return q - Vector3(0, NAV_LIFT, 0)
	return nav_point(player.global_position + back * d)


## Closest navmesh point at the height of p. Plain closest-point can jump a
## floor (a spot in a safe room maps to the basement right below it).
func _closest_same_floor(p: Vector3) -> Vector3:
	var map: RID = world.nav_map()
	var q := NavigationServer3D.map_get_closest_point(map, p)
	if absf(q.y - NAV_LIFT - p.y) < 0.8:
		return q
	var best := q
	var best_d := INF
	for ring in [1.0, 2.0, 3.5, 5.0]:
		for i in 8:
			var a := TAU * i / 8.0
			var c := NavigationServer3D.map_get_closest_point(map, p + Vector3(cos(a), 0.0, sin(a)) * ring)
			if absf(c.y - NAV_LIFT - p.y) > 0.8:
				continue
			var d := Vector2(c.x - p.x, c.z - p.z).length()
			if d < best_d:
				best_d = d
				best = c
		if best_d < INF:
			break
	return best


## Closest point on the navmesh, dropped onto the floor surface.
func nav_point(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(world.nav_map(), p) - Vector3(0, NAV_LIFT, 0)
