class_name Director
extends Node
## Pacing: ambience layers, tension and chase music, heartbeat, lightning,
## scripted scares tied to triggers and pickups, prop animation, the finale
## and the endings.

var world: Node
var player: Player
var ghost: Ghost
var hud: HUD
var fear := 0.0
var _beat_t := 0.0
var _chase_music := false
var _chase_end_t := 0.0
var _event_t := 30.0
var _lightning_t := 6.0
var _flash := 0.0
var _flash_seq: Array = []
var _thunder_t := -1.0
var _thunder_vol := 0.0
var _t := 0.0
var _hall_watch := 0.0
var _window_watch := true
var _seen_stinger_t := 0.0
var _was_on_screen := false
var _mannequin_turned := false
var _rock := {}
var _music_box: AudioStreamPlayer3D
var _clock: AudioStreamPlayer3D
var _fire_snd: AudioStreamPlayer3D
var _finale_running := false
var _outside := true
## The player is in the gandhok: one storey, the rain is right overhead.
var _annex := false
var _floor := ""
var _ending_started := false
## Before she wakes for good: brief glimpses of her, then she wakes anyway.
var _stalk_t := 25.0
var _asleep_t := 0.0
const WAKE_AFTER := 210.0
## Once she is awake: scripted scares (she stands behind you, peers round a
## door frame, the lights die), more often as the story darkens.
var _scare_t := 50.0
var _scare_cd := {"behind": 0.0, "peek": 0.0, "blackout": 0.0}
var _behind_n := 0
var _blackout_running := false
const DREAD_ITEMS := ["key_melati", "key_kamboja", "key_kenanga", "bedong", "crank", "key_tungku"]
## What Ryan says the first time the beam finds each blood writing.
const WRITING_LINES := {
	"anakku": "Ryan: \"Where is my baby\"... Is this written in blood?",
	"atas": "Ryan: \"Crying upstairs\"... The nursery upstairs?",
	"kembalikan": "(The blood is still wet...)",
	"dingin": "Ryan: \"So cold\"... The baby. That kiln...",
}
var _writing_t := 0.0
var atmosphere: Atmosphere


func setup(w: Node) -> void:
	world = w
	player = w.player
	ghost = w.ghost
	hud = w.hud
	ghost.lurk_seen.connect(_on_lurk_seen)
	ghost.lurk_missed.connect(_on_lurk_missed)


func start() -> void:
	Audio.music("", 0.0, 1.0)
	if atmosphere == null:
		atmosphere = Atmosphere.new()
		atmosphere.name = "Atmosphere"
		add_child(atmosphere)
		atmosphere.setup(self)
	# clock in the foyer
	for d in HouseData.PROPS["foyer"]:
		if d["t"] == "clock":
			_clock = Audio.play_3d("clock_tick", Vector3(d["p"][0], 1.4, d["p"][1]), -14.0, world, 1.5, 9.0)
	if not Game.flag("entered"):
		Game.subtitle.emit(tr("Ryan: Laura... are you still in there?"), 4.0)
		hud.hint(tr("Swipe the left side of the screen to walk and the right side to look around.") if player.use_touch else tr("WASD to walk, mouse to look. E to interact."), 6.0)
	else:
		hud.hint(tr("Game resumed."), 2.5)
	Game.objective_changed.emit(Game.objective())
	if Game.flag("finale_done"):
		world._set_kiln_burning(true)
		_start_fire_sound()


# ---------------------------------------------------------------- per frame
func _process(delta: float) -> void:
	if world == null or not world.built:
		return
	_t += delta
	Game.state["time"] = float(Game.state.get("time", 0.0)) + delta
	_update_fear(delta)
	_update_music(delta)
	_update_lightning(delta)
	_update_props(delta)
	_update_watchers(delta)
	_update_stalker(delta)
	_update_scares(delta)
	_update_writings(delta)
	_update_floor_ambience()
	if not _outside:
		_event_t -= delta
		if _event_t <= 0.0:
			var dr := dread()
			_event_t = randf_range(lerpf(22.0, 12.0, dr), lerpf(55.0, 30.0, dr))
			_random_event()


## 0..1: how far into the story (and so how bad things are).
func dread() -> float:
	var n := 0
	for it in DREAD_ITEMS:
		if Game.has_item(it) or (it == "bedong" and Game.flag("bedong_chase")):
			n += 1
	return n / float(DREAD_ITEMS.size())


func _update_fear(delta: float) -> void:
	var target := 0.0
	if ghost.visible and (ghost.active or ghost.state == Ghost.S.SCRIPTED):
		var d := ghost.distance_to_player()
		target = clampf(1.0 - (d - 2.0) / 14.0, 0.0, 1.0) * 0.8
		if ghost.on_screen:
			target = maxf(target, 0.55 + 0.4 * clampf(1.0 - d / 12.0, 0.0, 1.0))
	if ghost.state == Ghost.S.CHASE:
		target = maxf(target, 0.75)
	if ghost.is_checking_player_spot():
		target = 1.0
	if player.is_wounded():
		target = maxf(target, 0.25)
	fear = lerpf(fear, target, 1.0 - exp(-(3.0 if target > fear else 0.6) * delta))
	player.fear = fear
	hud.set_fear(fear)
	# Near her the picture breaks up: plainly when she is in view, faintly
	# when she is right behind you.
	var haunt := 0.0
	if ghost.visible and (ghost.active or ghost.state == Ghost.S.SCRIPTED) and not player.dead:
		var hd := ghost.distance_to_player()
		if ghost.on_screen:
			haunt = clampf(1.0 - (hd - 1.5) / 7.5, 0.0, 1.0)
		elif hd < 4.0:
			haunt = 0.25 * clampf(1.0 - (hd - 1.0) / 3.0, 0.0, 1.0)
	hud.set_haunt(haunt)
	# heartbeat
	if fear > 0.18:
		_beat_t -= delta
		if _beat_t <= 0.0:
			_beat_t = lerpf(1.05, 0.42, fear)
			Audio.play("heartbeat", lerpf(-16.0, -3.0, fear), "UI", 1.0 + fear * 0.1)
	# first time she is on screen up close: stinger
	_seen_stinger_t -= delta
	if ghost.on_screen and not _was_on_screen and _seen_stinger_t <= 0.0 and ghost.state != Ghost.S.KILL:
		var d2 := ghost.distance_to_player()
		if d2 < 16.0:
			Audio.play("stinger_violin" if d2 > 6.0 else "stinger_hit", -4.0, "Music")
			_seen_stinger_t = 25.0
			player.shake(0.25)
	_was_on_screen = ghost.on_screen
	Audio.layer("breath", "breath_heavy", lerpf(-40.0, -10.0, clampf((fear - 0.5) * 2.0, 0.0, 1.0)) if fear > 0.5 or player.exhausted else -60.0, 0.8, "Voice")


func _update_music(delta: float) -> void:
	var chasing := ghost.state == Ghost.S.CHASE or ghost.state == Ghost.S.KILL
	if chasing:
		_chase_end_t = 4.0
		if not _chase_music:
			_chase_music = true
			Audio.layer("chase", "chase_loop", -3.0, 0.4, "Music")
			Audio.layer("tension", "", -60.0, 1.0, "Music")
	else:
		_chase_end_t -= delta
		if _chase_music and _chase_end_t <= 0.0:
			_chase_music = false
			Audio.layer("chase", "", -60.0, 3.5, "Music")
	if not _chase_music:
		var near := ghost.active and ghost.visible and ghost.distance_to_player() < 16.0
		var tv := lerpf(-26.0, -9.0, clampf(1.0 - ghost.distance_to_player() / 16.0, 0.0, 1.0)) if near else -60.0
		Audio.layer("tension", "tension_loop", tv, 2.5, "Music")


func _update_floor_ambience() -> void:
	var out: bool = world.outside
	var f: String = world.player_floor
	var annex := HouseData.in_annex(player.global_position)
	if out == _outside and f == _floor and annex == _annex:
		return
	_outside = out
	_floor = f
	_annex = annex
	if out:
		Audio.layer("rain", "rain_outside", -4.0, 1.5)
		Audio.layer("house", "amb_house", -60.0, 1.5)
		Audio.layer("base", "amb_basement", -60.0, 1.5)
		Audio.layer("roof", "rain_inside", -60.0, 1.5)
	else:
		Audio.layer("rain", "rain_outside", -60.0 if f == "B" else -24.0, 1.5)
		Audio.layer("house", "amb_house", -60.0 if f == "B" else -7.0, 2.0)
		Audio.layer("base", "amb_basement", -5.0 if f == "B" else -60.0, 2.0)
		var roof := -9.0 if (f == "L2" or f == "AT" or annex) else (-16.0 if f == "L1" else -60.0)
		Audio.layer("roof", "rain_inside", roof, 2.0)


func on_outside_changed(out: bool) -> void:
	_floor = "?"
	_update_floor_ambience()


# ---------------------------------------------------------------- lightning
func _update_lightning(delta: float) -> void:
	_lightning_t -= delta
	if _lightning_t <= 0.0:
		_lightning_t = randf_range(18.0, 45.0)
		strike(randf_range(0.5, 1.0))
	if not _flash_seq.is_empty():
		var e: Array = _flash_seq[0]
		e[0] -= delta
		if e[0] <= 0.0:
			_flash = maxf(_flash, e[1])
			_flash_seq.pop_front()
	if _flash > 0.001:
		_flash = maxf(0.0, _flash - delta * 3.2)
		world.flash(_flash)
	if _thunder_t > 0.0:
		_thunder_t -= delta
		if _thunder_t <= 0.0:
			var muffled: bool = not world.outside
			Audio.play("thunder%d" % (randi() % 2 + 1), _thunder_vol - (6.0 if muffled else 0.0), "Ambience", randf_range(0.9, 1.05))


func strike(power := 1.0) -> void:
	_flash_seq = [[0.0, power], [0.12, power * 0.4], [0.2, power * 0.9]]
	_thunder_t = randf_range(0.3, 2.2)
	_thunder_vol = lerpf(-8.0, 0.0, power)
	if world.outside or randf() < 0.3:
		Audio.play("wind_gust", -12.0, "Ambience")


# ---------------------------------------------------------------- props
func _update_props(delta: float) -> void:
	var dyn: Dictionary = world.dyn
	for key in dyn.keys():
		var n: Node3D = dyn[key]
		if not is_instance_valid(n) or not n.is_visible_in_tree():
			continue
		var pv := n.get_node_or_null("Pivot") as Node3D
		if pv:
			var amp := 0.02
			if key.begins_with("swing_bulb"):
				amp = 0.12
			elif key.begins_with("lantern"):
				# out in the wind under the walkway roof
				amp = 0.09 + 0.05 * sin(_t * 0.31)
			elif key == "chandelier":
				amp = 0.015 + 0.05 * float(_rock.get("chandelier", 0.0))
			pv.rotation.x = sin(_t * 0.9 + n.get_instance_id() % 5) * amp
			pv.rotation.z = sin(_t * 0.67 + 1.3) * amp * 0.7
		var rk := n.get_node_or_null("Rock") as Node3D
		if rk:
			var k: float = _rock.get(key, 0.0)
			if key.begins_with("cradle"):
				# Roll on the rockers: turn round the arc's centre and move
				# along the floor as far as the arc rolls.
				var th := sin(_t * 1.6) * 0.16 * k
				var c := Vector3(0, 0.72, 0)
				var b := Basis(Vector3.BACK, th)
				rk.transform = Transform3D(b, c - b * c + Vector3(-0.72 * th, 0, 0))
			else:
				rk.rotation.x = sin(_t * 1.6) * 0.16 * k
				rk.position.y = 0.0
	_rock["chandelier"] = maxf(0.0, float(_rock.get("chandelier", 0.0)) - delta * 0.1)


func _update_watchers(delta: float) -> void:
	# The figure in the lit window, when you first look at the house.
	if _window_watch and not Game.flag("entered"):
		var wp := Vector3(-8.0, 5.0, 11.2)
		if player.global_position.distance_to(wp) < 26.0 and player.cam.is_position_in_frustum(wp):
			var to := (wp - player.cam.global_position).normalized()
			if -player.cam.global_transform.basis.z.dot(to) > 0.93:
				_window_watch = false
				_window_figure()
	# Hall apparition: wait until the player looks west down the hallway.
	if _hall_watch > 0.0 and ghost.state != Ghost.S.SCRIPTED:
		_hall_watch -= delta
		var hp := Vector3(-14.2, 1.3, 1.5)
		if player.cam.is_position_in_frustum(hp) and player.global_position.distance_to(hp) > 7.0:
			var q := PhysicsRayQueryParameters3D.create(player.cam.global_position, hp, 1 | 2)
			if world.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				_hall_watch = 0.0
				ghost.appear_at(Vector3(-14.2, 0.0, 1.5), player.global_position, 2.6, 7.0)
				var lamp: FlickerLight = world.light_by_name.get("hall1_lamp_a")
				if lamp:
					lamp.flicker_burst(2.4)
				Game.set_flag("hall_apparition")
	# The mannequin turns while you are not looking.
	if Game.flag("ghost_active") and not _mannequin_turned:
		var m: Node3D = world.dyn.get("mannequin")
		if m and is_instance_valid(m) and m.is_visible_in_tree():
			var mp := m.global_position + Vector3(0, 1.2, 0)
			if player.global_position.distance_to(mp) < 8.0 and not player.cam.is_position_in_frustum(mp):
				var turn := m.get_node("Turn") as Node3D
				var to2 := player.global_position - m.global_position
				turn.global_rotation.y = atan2(to2.x, to2.z)
				_mannequin_turned = true


func _window_figure() -> void:
	var mat := Mats.get_mat("glass_lit") as ShaderMaterial
	strike(1.0)
	mat.set_shader_parameter("figure", 1.0)
	Audio.play("stinger_swell", -6.0, "Music")
	await get_tree().create_timer(1.6).timeout
	strike(0.7)
	await get_tree().create_timer(0.15).timeout
	mat.set_shader_parameter("figure", 0.0)
	mat.set_shader_parameter("glow", 0.0)
	await get_tree().create_timer(2.0).timeout
	Game.subtitle.emit(tr("Ryan: ...Laura? Is that you?"), 3.0)


func _random_event() -> void:
	if ghost.state == Ghost.S.CHASE or player.is_hiding:
		return
	var p := player.global_position
	var roll := randi() % 7
	match roll:
		0:
			var off := Vector3(randf_range(-6, 6), 1.0, randf_range(-6, 6))
			Audio.play_3d("creak%d" % (randi() % 3 + 1), p + off, -6.0)
		1:
			if world.player_floor == "L1" or world.player_floor == "L2":
				Audio.play("footsteps_above", -10.0, "Far")
		2:
			Audio.play("knock_distant", -10.0, "Far")
		3:
			if world.player_floor == "B":
				Audio.play_3d("drip%d" % (randi() % 2 + 1), p + Vector3(randf_range(-3, 3), 2.5, randf_range(-3, 3)), -8.0)
			else:
				Audio.play_3d("scratch", p + Vector3(randf_range(-4, 4), 1.0, randf_range(-4, 4)), -12.0)
		4:
			for l in world.lights:
				if is_instance_valid(l) and not l.culled and l.mode == "broken" and l.global_position.distance_to(p) < 10.0:
					l.flicker_burst(randf_range(0.6, 1.6))
					break
		5:
			_creepy_door(p)
		6:
			strike(randf_range(0.6, 1.0))


## She wakes and starts hunting: after the Melati key, or after a while anyway.
func _wake_ghost() -> void:
	if Game.flag("ghost_active"):
		return
	Game.set_flag("ghost_active")
	await get_tree().create_timer(1.2).timeout
	Audio.play("furniture_fall", -4.0, "Far")
	await get_tree().create_timer(1.8).timeout
	Audio.play("ghost_laugh", -6.0, "Voice")
	strike(0.8)
	ghost.activate(true)
	world.add_writing("anakku", 4.0)
	await get_tree().create_timer(2.5).timeout
	Game.subtitle.emit(tr("Ryan: There's someone else in this house..."), 3.0)
	hud.hint(tr("She's awake. If she chases you, run, and hide in a wardrobe or under a bed."), 6.0)


## Until she wakes, she shows herself now and then: at the end of a hall or
## in a doorway ahead, a few seconds, gone if you come close.
func _update_stalker(delta: float) -> void:
	if _outside or Game.flag("ghost_active") or not Game.has_item("camera") or not world.nav_ready:
		return
	_asleep_t += delta
	if _asleep_t > WAKE_AFTER:
		_wake_ghost()
		return
	if ghost.state == Ghost.S.SCRIPTED or player.is_hiding or player.controls_locked:
		return
	_stalk_t -= delta
	if _stalk_t <= 0.0:
		var shown := _peek() if randf() < 0.4 else false
		if not shown:
			shown = _glimpse()
		_stalk_t = randf_range(30.0, 50.0) if shown else 2.0


func _glimpse() -> bool:
	var cam := player.cam
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.2:
		return false
	fwd = fwd.normalized()
	var me := player.global_position
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for i in 12:
		var want := me + fwd.rotated(Vector3.UP, randf_range(-0.45, 0.45)) * randf_range(7.0, 13.0)
		var p: Vector3 = ghost.nav_point(want)
		if absf(p.y - me.y) > 0.8:
			continue
		var d := p.distance_to(me)
		if d < 6.0 or d > 15.0:
			continue
		var head := p + Vector3(0, 1.5, 0)
		if not cam.is_position_in_frustum(head):
			continue
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, head, 1 | 2)
		q.exclude = [player.get_rid()]
		if not space.intersect_ray(q).is_empty():
			continue
		ghost.appear_at(p, me, randf_range(1.8, 3.0), 5.0)
		Audio.play_3d("ghost_sob" if randf() < 0.5 else "ghost_hum", head, -8.0)
		for l in world.lights:
			if is_instance_valid(l) and not l.culled and l.global_position.distance_to(p) < 6.0:
				l.flicker_burst(1.5)
		return true
	return false


## The first time the flashlight finds a blood writing: a sting and a line.
func _update_writings(delta: float) -> void:
	_writing_t -= delta
	if _writing_t > 0.0 or world.writings.is_empty() or player.dead:
		return
	_writing_t = 0.2
	for id in world.writings.keys():
		if Game.flag("seen_writing_" + id):
			continue
		var c: Vector3 = world.writing_pos(id)
		var d := c.distance_to(player.cam.global_position)
		if d > 8.0 or not player.cam.is_position_in_frustum(c):
			continue
		if not (player.light_shining_at(c, 8.0) or player.nv_on or d < 3.0):
			continue
		var q := PhysicsRayQueryParameters3D.create(player.cam.global_position, c, 1 | 2)
		q.exclude = [player.get_rid()]
		var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and (hit["position"] as Vector3).distance_to(c) > 0.4:
			continue
		Game.set_flag("seen_writing_" + id)
		Audio.play("stinger_violin", -8.0, "Music")
		player.shake(0.15)
		Game.subtitle.emit(tr(WRITING_LINES.get(id, "")), 4.0)
		return


# ---------------------------------------------------------------- scares
func _update_scares(delta: float) -> void:
	for k in _scare_cd.keys():
		_scare_cd[k] = maxf(0.0, float(_scare_cd[k]) - delta)
	if _outside or not Game.flag("ghost_active") or Game.flag("finale_done") or not world.nav_ready:
		return
	_scare_t -= delta
	if _scare_t > 0.0:
		return
	if not _scare_ok():
		_scare_t = 3.0
		return
	var dr := dread()
	var kinds := ["behind", "peek", "blackout"]
	kinds.shuffle()
	for kind in kinds:
		if float(_scare_cd[kind]) > 0.0:
			continue
		var ok := false
		match kind:
			"behind":
				ok = _behind_you()
			"peek":
				ok = _peek()
			"blackout":
				ok = _blackout()
		if ok:
			_scare_cd[kind] = lerpf(120.0, 75.0, dr)
			_scare_t = randf_range(lerpf(60.0, 32.0, dr), lerpf(95.0, 55.0, dr))
			return
	_scare_t = 4.0


## Quiet moment: she is not hunting, not in view, and the player is free.
func _scare_ok() -> bool:
	if _blackout_running or _finale_running or player.dead or player.is_hiding or player.controls_locked or player.climbing:
		return false
	if world.is_safe_room(player.global_position):
		return false
	if not (ghost.state == Ghost.S.WANDER or ghost.state == Ghost.S.VANISHED):
		return false
	return not ghost.on_screen and ghost.distance_to_player() > 9.0


## She stands right behind you. Turn round and she screams in your face;
## keep walking and she follows a step behind until she loses interest.
func _behind_you() -> bool:
	var me := player.global_position
	var back := player.global_transform.basis.z
	back.y = 0.0
	if back.length() < 0.1:
		return false
	back = back.normalized()
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for i in 10:
		var want := me + back.rotated(Vector3.UP, randf_range(-0.5, 0.5)) * randf_range(1.6, 2.1)
		var p: Vector3 = ghost.nav_point(want)
		if absf(p.y - me.y) > 0.5:
			continue
		var dist := Vector2(p.x - me.x, p.z - me.z).length()
		if dist < 1.3 or dist > 2.6 or world.is_safe_room(p):
			continue
		var head := p + Vector3(0, 1.5, 0)
		if player.cam.is_position_in_frustum(head):
			continue
		var q := PhysicsRayQueryParameters3D.create(player.cam.global_position, head, 1 | 2)
		q.exclude = [player.get_rid()]
		if not space.intersect_ray(q).is_empty():
			continue
		ghost.lurk(p, me, 7.0, "jolt")
		_behind_n += 1
		var ear := player.cam.global_position + (head - player.cam.global_position).normalized() * 0.5
		Audio.play_3d("ghost_breath", ear, -2.0, null, 1.2, 8.0, "Voice")
		if _behind_n <= 2:
			Game.subtitle.emit(tr("(Lilies... right behind you. Don't turn around.)"), 4.0)
		else:
			Game.subtitle.emit(tr("(Cold breath on the back of your neck...)"), 3.0)
		return true
	return false


## She peers round the frame of an open door ahead, then draws back.
func _peek() -> bool:
	var cam := player.cam
	var me := player.global_position
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var cands := []
	for dn in world.door_list():
		var d: Door = dn
		if d.is_closed() or d.lock != "" or d.ext or d.kind == "double":
			continue
		var dp := d.global_position
		if absf(dp.y - me.y) > 0.6:
			continue
		var dist := Vector2(dp.x - me.x, dp.z - me.z).length()
		if dist < 4.5 or dist > 13.0:
			continue
		if not cam.is_position_in_frustum(dp + Vector3(0, 1.3, 0)):
			continue
		cands.append(d)
	cands.shuffle()
	for dn2 in cands:
		var d2: Door = dn2
		var p := _peek_spot(d2, 0.55)
		if p == Vector3.INF:
			continue
		var chest := p + Vector3(0, 1.3, 0)
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, chest, 1 | 2)
		q.exclude = [player.get_rid()]
		if not space.intersect_ray(q).is_empty() or world.is_safe_room(p):
			continue
		ghost.lurk(p, me, 6.0, "peek")
		# Lean her head out toward the middle of the doorway, if that is sideways for her.
		var toward := -d2.global_transform.basis.x
		var side := toward.dot(ghost.global_transform.basis.x)
		if absf(side) > 0.3:
			ghost.model.set_lean(-signf(side) * 0.42 * clampf(absf(side) * 1.4, 0.0, 1.0))
		if randf() < 0.5:
			Audio.play_3d("whisper_mybaby", chest, -12.0, null, 2.0, 16.0, "Voice")
		return true
	return false


## Where she can stand `depth` metres beyond an open doorway so that she is
## half behind the free-edge jamb, as seen from the camera. INF if none.
func _peek_spot(d: Door, depth: float) -> Vector3:
	var c := d.to_local(player.cam.global_position)
	var sgn := 1.0 if c.z > 0.0 else -1.0
	var px := c.x
	var pz := c.z * sgn
	if pz < 0.6:
		return Vector3.INF
	var hw := d.width * 0.5
	var t := HouseBuilder.T
	# The band of x visible at that depth runs between the rays grazing
	# the jamb corners.
	var lo := -INF
	var hi := INF
	for cz in [t, -t]:
		lo = maxf(lo, px + (-hw - px) * (pz + depth) / (pz - cz))
		hi = minf(hi, px + (hw - px) * (pz + depth) / (pz - cz))
	var x := hi - 0.06
	if x < lo + 0.15:
		return Vector3.INF
	var want := d.to_global(Vector3(x, 0.0, -depth * sgn))
	var p: Vector3 = ghost.nav_point(want)
	if Vector2(p.x - want.x, p.z - want.z).length() > 0.3 or absf(p.y - d.global_position.y) > 0.4:
		return Vector3.INF
	return p


## The lights nearby die one by one, then the flashlight. When it comes
## back, she may be standing right in front of you.
func _blackout() -> bool:
	_blackout_seq()
	return true


func _blackout_seq() -> void:
	_blackout_running = true
	var me := player.global_position
	var near: Array = world.burning_near(me, world.player_floor, 15.0)
	var dead_lights: Array[FlickerLight] = []
	var dead_flames: Array[Node3D] = []
	var bulbs := false
	if not near.is_empty():
		Audio.play("wind_gust", -12.0, "Ambience")
	var n := 0
	for e in near:
		var node: Node3D = e[1]
		if node is FlickerLight:
			var l := node as FlickerLight
			l.set_dim(0.0)
			dead_lights.append(l)
			if l.mode == "candle":
				Audio.play_3d("candle_snuff", l.global_position, -6.0, null, 1.5, 10.0)
			else:
				bulbs = true
				Audio.play_3d("bulb_pop", l.global_position, -4.0, null, 2.0, 18.0)
			await get_tree().create_timer(0.4).timeout
		else:
			node.visible = false
			dead_flames.append(node)
			n += 1
			if n % 3 == 1:
				Audio.play_3d("candle_snuff", node.global_position, -9.0, null, 1.0, 8.0, "SFX", randf_range(0.9, 1.15))
			await get_tree().create_timer(0.12).timeout
	if bulbs:
		Audio.play("power_down", -8.0)
	await get_tree().create_timer(0.4).timeout
	var dark := randf_range(3.4, 4.4)
	player.blackout(dark)
	Audio.play("flashlight_click", -10.0, "SFX", 0.8)
	await get_tree().create_timer(1.2).timeout
	# In the dark, close: breathing, or her bare feet on the boards.
	var around := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 1.4
	if randf() < 0.5:
		Audio.play_3d("ghost_breath", player.cam.global_position + around, -4.0, null, 1.5, 10.0, "Voice")
	else:
		Audio.play_3d("whisper_close", player.cam.global_position + around, -6.0, null, 1.5, 10.0, "Voice")
	await get_tree().create_timer(maxf(0.3, dark - 1.2 - 0.6)).timeout
	# The beam stutters back...
	if ghost.active and ghost.state != Ghost.S.CHASE and ghost.state != Ghost.S.KILL and not player.is_hiding and randf() < 0.6:
		var p := _front_point(2.4, 3.4)
		if p != Vector3.INF:
			ghost.lurk(p, player.global_position, 3.0, "jolt")
	await get_tree().create_timer(5.0).timeout
	# ...and the house lights itself again, by itself.
	for l in dead_lights:
		if is_instance_valid(l):
			l.set_dim(1.0)
			l.flicker_burst(0.6)
		await get_tree().create_timer(0.3).timeout
	var relit := false
	for f in dead_flames:
		if is_instance_valid(f):
			f.visible = true
			relit = true
		await get_tree().create_timer(0.05).timeout
	if relit:
		Game.subtitle.emit(tr("(The candles flare up again... by themselves.)"), 3.0)
	_blackout_running = false


## A spot in plain view straight ahead, on the player's floor, or INF.
func _front_point(dmin: float, dmax: float) -> Vector3:
	var me := player.global_position
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for i in 8:
		var want := me + fwd.rotated(Vector3.UP, randf_range(-0.25, 0.25)) * randf_range(dmin, dmax)
		var p: Vector3 = ghost.nav_point(want)
		if absf(p.y - me.y) > 0.5 or world.is_safe_room(p):
			continue
		var d := Vector2(p.x - me.x, p.z - me.z).length()
		if d < dmin * 0.7 or d > dmax * 1.2:
			continue
		var q := PhysicsRayQueryParameters3D.create(player.cam.global_position, p + Vector3(0, 1.3, 0), 1 | 2)
		q.exclude = [player.get_rid()]
		if space.intersect_ray(q).is_empty():
			return p
	return Vector3.INF


func _on_lurk_seen(kind: String) -> void:
	if kind != "jolt":
		return
	# You turned round: now she knows where you are.
	await get_tree().create_timer(randf_range(3.0, 5.0)).timeout
	if ghost.active and not player.dead and not world.is_safe_room(player.global_position):
		ghost.close_in(player.global_position)
		Game.subtitle.emit(tr("(She knows you're here.)"), 3.0)


func _on_lurk_missed(kind: String) -> void:
	if kind == "jolt":
		Audio.play_3d("whisper_mybaby", player.cam.global_position + player.global_transform.basis.z * 1.5, -10.0, null, 1.5, 10.0, "Voice")
		Game.subtitle.emit(tr("(...my baby...  The smell of lilies fades.)"), 3.5)


## A nearby unlocked door the player is not looking at swings open slowly.
func _creepy_door(p: Vector3) -> void:
	for dn in world.door_list():
		var d: Door = dn
		if d.lock != "" or not d.is_closed():
			continue
		var dist := d.global_position.distance_to(p)
		if dist < 3.0 or dist > 10.0:
			continue
		if absf(d.global_position.y - p.y) > 1.5:
			continue
		if player.cam.is_position_in_frustum(d.global_position + Vector3(0, 1, 0)):
			continue
		d.open_from(d.global_position + d.global_transform.basis.z * (1.0 if randf() < 0.5 else -1.0), false, true)
		d.speed = 0.5
		Audio.play_3d("creak%d" % (randi() % 3 + 1), d.global_position + Vector3(0, 1.2, 0), -2.0)
		return


# ---------------------------------------------------------------- triggers
func on_trigger(id: String) -> void:
	var key := "trig_" + id
	match id:
		"enter_foyer":
			if Game.flag("entered"):
				return
			Game.set_flag("entered")
			await get_tree().create_timer(1.4).timeout
			var front: Door = world.doors["front"]
			front.close(true)
			front.lock_with("front")
			strike(1.0)
			player.shake(0.5)
			Audio.play("stinger_hit", -6.0, "Music")
			await get_tree().create_timer(1.6).timeout
			Game.subtitle.emit(tr("Ryan: Hey! Who's there?! The door... it's locked."), 3.5)
			autosave()
			await get_tree().create_timer(3.0).timeout
			hud.hint(tr("There's something by the ring of candles. Point the centre of the screen at an object to interact."), 5.0)
		"hall1":
			if Game.flag(key) or not Game.has_item("camera"):
				return
			Game.set_flag(key)
			_hall_watch = 25.0
		"library":
			if Game.flag(key):
				return
			Game.set_flag(key)
			await get_tree().create_timer(2.5).timeout
			_drop_books()
		"stairs_top":
			if Game.flag(key):
				return
			Game.set_flag(key)
			Audio.play("footsteps_above", -4.0, "Far")
			await get_tree().create_timer(2.5).timeout
			var dd: Door = world.doors.get("darsono")
			if dd and dd.is_closed() and dd.lock == "":
				dd.open_from(dd.global_position + Vector3(0, 0, -1), true)
				await get_tree().create_timer(0.9).timeout
				dd.close(true)
			else:
				Audio.play("door_slam", -4.0, "Far")
		"nursery":
			if Game.flag(key):
				return
			Game.set_flag(key)
			_rock["rocking_chair"] = 1.0
			var mb: Node3D = world.dyn.get("music_box")
			if mb:
				_music_box = Audio.play_3d("music_box", mb.global_position + Vector3(0, 0.1, 0), -6.0, null, 2.0, 14.0, "SFX")
			Game.subtitle.emit(tr("(The music box starts to play by itself...)"), 3.0)
		"basement":
			if Game.flag(key):
				return
			Game.set_flag(key)
			Game.subtitle.emit(tr("Ryan: It's freezing down here..."), 3.0)
			Audio.play("drip1", -6.0)
		"kiln_room":
			if Game.flag(key):
				return
			Game.set_flag(key)
			if not Game.flag("finale_done"):
				Audio.play_3d("ghost_sob", Vector3(-6.0, -2.5, -3.6), -2.0, null, 3.0, 20.0, "Voice")
				Game.subtitle.emit(tr("(Sobbing... from inside the kiln?)"), 3.5)
		"attic":
			if Game.flag(key):
				return
			Game.set_flag(key)
			_rock["cradle"] = 1.0
			Audio.play("whisper_close", -6.0, "Voice")
			Game.subtitle.emit(tr("(The cradle is moving by itself...)"), 3.0)
		"back_yard":
			if Game.flag("finale_done") and not Game.flag(key):
				Game.set_flag(key)
				Game.subtitle.emit(tr("Ryan: The rain's easing off... Laura! LAURA!"), 4.0)
				Audio.play("whisper_laura", -8.0, "Far")
		"well":
			if Game.flag("finale_done"):
				_ending()
		"selasar":
			if Game.flag(key):
				return
			Game.set_flag(key)
			await get_tree().create_timer(0.9).timeout
			# Lightning: for a moment someone stands under the yew tree.
			var free_ghost: bool = not ghost.is_hunting_player() and ghost.state != Ghost.S.SCRIPTED and not Game.flag("finale_done")
			if free_ghost:
				ghost.appear_at(Vector3(-20.9, HouseData.GROUND_Y, 5.4), player.global_position, 1.1, 0.0)
			strike(1.0)
			Audio.play("wind_gust", -6.0, "Ambience")
			await get_tree().create_timer(2.2).timeout
			if free_ghost:
				Game.subtitle.emit(tr("Ryan: ...Was someone standing under that yew tree?"), 3.5)
			else:
				Game.subtitle.emit(tr("Ryan: The servants' wing... where the staff used to live."), 3.5)
		"mirah_room":
			if Game.flag(key):
				return
			Game.set_flag(key)
			await get_tree().create_timer(1.2).timeout
			if Game.flag("finale_done"):
				return
			_rock["cradle_mirah"] = 1.0
			var cr: Node3D = world.dyn.get("cradle_mirah")
			if cr:
				Audio.play_3d("ghost_hum", cr.global_position + Vector3(0, 0.6, 0), -7.0, null, 2.0, 14.0, "Voice")
			var cl: FlickerLight = world.light_by_name.get("mirah_candle")
			if cl:
				cl.flicker_burst(2.5)
			Game.subtitle.emit(tr("(The cradle rocks. Someone is humming beside it...)"), 4.0)


func _drop_books() -> void:
	var fb: Node3D = world.dyn.get("falling_books")
	if fb == null:
		return
	Audio.play_3d("books_fall", fb.global_position, 0.0)
	Game.make_noise(fb.global_position, 9.0)
	player.shake(0.2)
	for c in fb.get_children():
		if c is RigidBody3D:
			var rb := c as RigidBody3D
			rb.freeze = false
			rb.apply_central_impulse(fb.global_transform.basis.z * randf_range(0.6, 1.2) + Vector3(randf_range(-0.2, 0.2), 0.2, 0))
			rb.apply_torque_impulse(Vector3(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05), randf_range(-0.05, 0.05)))
	Game.subtitle.emit(tr("Ryan: ...Who's there?!"), 2.5)


# ---------------------------------------------------------------- pickups & notes
func on_pickup(item: String, _pid: String) -> void:
	match item:
		"camera":
			await get_tree().create_timer(0.6).timeout
			Game.read_note("laras_log")
			hud.hint(tr("Laura's camera has a night mode. Press the camera button to see in the dark (it drains the battery).") if player.use_touch else tr("Press Q for the camera's night mode (it drains the battery)."), 6.0)
		"battery":
			if Game.item_count("battery") == 1 and not Game.flag("battery_hint"):
				Game.set_flag("battery_hint")
				hud.hint(tr("A spare battery is fitted automatically when the battery runs out."), 4.0)
		"key_melati":
			autosave()
			_wake_ghost()
		"key_kamboja", "crank":
			autosave()
		"key_kenanga":
			world.add_writing("atas", 3.0)
			autosave()
		"key_tungku":
			world.add_writing("dingin", 3.0)
			autosave()
		"bedong":
			_rock["rocking_chair"] = 0.0
			if _music_box and is_instance_valid(_music_box):
				_music_box.stop()
			Audio.play("baby_cry", -2.0, "Voice")
			await get_tree().create_timer(2.0).timeout
			Game.subtitle.emit(tr("\"GIVE ME BACK MY BABY!\""), 2.5)
			world.add_writing("kembalikan", 2.5)
			strike(1.0)
			for l in world.lights:
				if is_instance_valid(l) and l.global_position.distance_to(player.global_position) < 14.0:
					l.flicker_burst(2.0)
			ghost.force_chase(9.0)
			Game.set_flag("bedong_chase")


func on_note(nid: String, first: bool) -> void:
	if not first:
		return
	if nid == "darmi_note":
		Game.set_flag("darmi")
	if Game.notes_found() == Game.NOTES.size():
		Game.toast.emit(tr("All notes found"), "note")


func on_inspect(key: String, a: Interactable) -> void:
	match key:
		"gong":
			Audio.play_3d("gong", a.global_position + Vector3(0, 1, 0), -2.0, null, 4.0, 40.0)
			Game.make_noise(a.global_position, 18.0)
		"piano":
			Audio.play_3d("stinger_hit", a.global_position, -14.0, null, 3.0, 20.0, "SFX", 0.5)
			Game.make_noise(a.global_position, 8.0)
		"vanity":
			if randf() < 0.5 and ghost.active and ghost.state == Ghost.S.WANDER and not ghost.on_screen:
				Audio.play("whisper_close", -6.0, "Voice")
		"sesajen":
			if randf() < 0.3:
				Audio.play("whisper_gohome", -10.0, "Voice")
		"bathtub":
			Audio.play_3d("drip1", a.global_position + Vector3(0, 0.6, 0), -4.0)
		"rocking_chair":
			_rock["rocking_chair"] = 1.0


func on_caught(fatal: bool) -> void:
	hud.flash_damage(fatal)
	if fatal:
		Game.state["deaths"] = int(Game.state.get("deaths", 0)) + 1
		Audio.layer("chase", "", -60.0, 0.5, "Music")
		Audio.layer("tension", "", -60.0, 0.5, "Music")
		await get_tree().create_timer(2.4).timeout
		hud.show_game_over()
	else:
		Game.subtitle.emit(tr("Ryan: Argh...! Run... I have to run!"), 3.0)
		hud.hint(tr("You're hurt. If she catches you again too soon, you won't survive."), 5.0)


func autosave() -> void:
	if ghost.is_hunting_player() or player.dead:
		return
	Game.save_game(player.save_data())
	hud.show_saving()


# ---------------------------------------------------------------- finale & ending
func finale() -> void:
	if _finale_running or Game.flag("finale_done"):
		return
	_finale_running = true
	player.controls_locked = true
	Game.remove_item("bedong")
	var kiln_ia: Interactable = world.inspectables["kiln"]
	var mouth := kiln_ia.global_transform * Vector3(0, 0.8, 2.0)
	player.look_at_point(mouth, 2.0)
	Game.subtitle.emit(tr("Ryan: This... is yours. Go home now."), 3.0)
	Audio.layer("chase", "", -60.0, 1.0, "Music")
	Audio.layer("tension", "", -60.0, 1.0, "Music")
	ghost.deactivate()
	await get_tree().create_timer(2.5).timeout
	Audio.play("kiln_roar", 0.0)
	world._set_kiln_burning(true)
	_start_fire_sound()
	player.shake(0.6)
	await get_tree().create_timer(2.0).timeout
	# She comes for her child one last time.
	var behind := player.global_position - player.global_transform.basis.z * -4.0
	ghost.global_position = ghost.nav_point(behind)
	ghost.banish()
	ghost._set_shown(true)
	ghost._face(mouth, 1.0)
	ghost.model.set_glow(0.2)
	Audio.play("ghost_sob", -2.0, "Voice")
	player.look_at_point(ghost.global_position + Vector3(0, 1.5, 0), 3.0)
	await get_tree().create_timer(3.0).timeout
	var tw := create_tween()
	tw.tween_property(ghost, "global_position", mouth - Vector3(0, 0.8, 0) + (ghost.global_position - mouth).normalized() * 0.8, 4.0)
	player.look_at_point(mouth, 6.0)
	Audio.music("ending_music", -6.0, 4.0)
	await tw.finished
	Game.subtitle.emit(tr("\"...My baby.\""), 3.5)
	var tw2 := create_tween().set_parallel()
	tw2.tween_method(ghost.model.set_glow, 0.2, 1.6, 4.0)
	tw2.tween_method(ghost.model.set_dissolve, 0.0, 1.0, 4.5)
	await tw2.finished
	ghost._set_shown(false)
	Game.set_flag("finale_done")
	var back: Door = world.doors["back"]
	back.lock_with("")
	Game.unlock("back")
	player.controls_locked = false
	Game.subtitle.emit(tr("(Upstairs, a lock clicks open... the kitchen's back door.)"), 4.0)
	autosave()
	_finale_running = false


func _start_fire_sound() -> void:
	var fire: Node3D = world.dyn.get("kiln_fire")
	if fire and (_fire_snd == null or not is_instance_valid(_fire_snd)):
		_fire_snd = Audio.play_3d("fire_loop", fire.global_position + Vector3(0, 0.8, 0), -4.0, null, 3.0, 22.0)


func _ending() -> void:
	if _ending_started:
		return
	_ending_started = true
	player.controls_locked = true
	Game.set_flag("ending")
	Game.state["true_ending"] = Game.notes_found() >= Game.NOTES.size()
	Game.save_game(player.save_data())
	Audio.music("", 0.0, 3.0)
	Audio.stop_layers(3.0)
	Game.goto("res://scenes/ending.tscn", 2.5)
