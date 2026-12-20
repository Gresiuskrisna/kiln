class_name Atmosphere
extends Node
## The house itself, between her visits: steps that stop a beat after yours,
## your name breathed from just behind you, a baby crying somewhere upstairs,
## knocking inside the walls, candles that go out one by one, and a low drone
## that thickens as the night goes on. Sound and a little post-processing
## only: nothing here costs the GPU anything.

var director: Node
var world: Node
var player: Player
var ghost: Ghost
var hud: HUD

var _walk_t := 0.0
var _steps_cd := 30.0
var _name_cd := 90.0
var _knock_cd := 70.0
var _cry_t := 60.0
var _candle_t := 1.0
var _age := 0.0
var _dread := -1.0
## Candles that go out as the night wears on: [light, flames near it, threshold].
var _candles: Array = []

const NURSERY := Vector3(7.5, 4.8, 7.0)
## Rooms whose candles stay lit: the safe rooms, and the story's own fires.
const KEEP_LIT := ["music", "guest", "darmi", "kiln", "attic"]


func setup(d: Node) -> void:
	director = d
	world = d.world
	player = d.player
	ghost = d.ghost
	hud = d.hud
	_collect_candles()


## Every candle in an ordinary room, each with a fixed share of the night it
## lasts (so a loaded game has the same ones out).
func _collect_candles() -> void:
	for l in world.lights:
		var fl := l as FlickerLight
		if fl == null or world.light_type.get(fl, "") not in ["candle", "sesajen"]:
			continue
		var r := HouseData.room_at(fl.global_position)
		if r.is_empty() or r["id"] in KEEP_LIT or r.get("safe", false):
			continue
		var near: Array = []
		for m in world.flames:
			var mi := m as MeshInstance3D
			var dv: Vector3 = mi.global_position - fl.global_position
			if Vector2(dv.x, dv.z).length() < 0.7 and absf(dv.y) < 1.0:
				near.append(mi)
		var h := float(hash(String(fl.name)) % 1000) / 1000.0
		_candles.append([fl, near, 0.2 + h * 0.8])


func _process(delta: float) -> void:
	if world == null or not world.built or player == null:
		return
	_age += delta
	var dr: float = director.dread()
	if absf(dr - _dread) > 0.001:
		_dread = dr
		hud.set_dread(dr)
	_update_drone()
	_candle_t -= delta
	if _candle_t <= 0.0:
		_candle_t = 1.5
		_update_candles(dr)
	if _quiet():
		_walk_t = 0.0
		return
	_steps_cd -= delta
	_name_cd -= delta
	_knock_cd -= delta
	_cry_t -= delta
	_update_steps(dr, delta)
	if _name_cd <= 0.0:
		_name_cd = randf_range(lerpf(160.0, 75.0, dr), lerpf(260.0, 130.0, dr))
		if dr >= 0.16:
			_name_behind()
	if _knock_cd <= 0.0:
		_knock_cd = randf_range(lerpf(130.0, 60.0, dr), lerpf(230.0, 120.0, dr))
		_knock_in_wall()
	if _cry_t <= 0.0:
		_cry_t = randf_range(80.0, 150.0)
		_distant_cry()


## Leave the stage to her: nothing from the house while she is near, hunting
## or in a scripted scene, or while the player hides, climbs or is outside.
func _quiet() -> bool:
	if player.dead or player.is_hiding or player.controls_locked or player.climbing or world.outside:
		return true
	if ghost.state == Ghost.S.CHASE or ghost.state == Ghost.S.KILL or ghost.state == Ghost.S.SCRIPTED or ghost.state == Ghost.S.INVESTIGATE:
		return true
	if ghost.visible and ghost.active and ghost.distance_to_player() < 14.0:
		return true
	return world.is_safe_room(player.global_position)


# ---------------------------------------------------------------- drone
func _update_drone() -> void:
	var db := -60.0
	if not world.outside and not player.dead:
		db = lerpf(-30.0, -13.0, _dread)
		if world.is_safe_room(player.global_position):
			db -= 8.0
	Audio.layer("dread", "dread_drone", db, 4.0)


# ---------------------------------------------------------------- candles
func _update_candles(dr: float) -> void:
	# Out of sight, a share of the candles gutters out as the night goes on;
	# within earshot you hear the last one hiss.
	# Just after a load every candle that should be out goes at once, unheard.
	var settled := _age > 4.0
	var cut := dr * 0.75
	for c in _candles:
		var fl: FlickerLight = c[0]
		if not is_instance_valid(fl) or fl.mode == "dead" or float(c[2]) > cut:
			continue
		var p := fl.global_position
		var d := p.distance_to(player.global_position)
		if settled and (d < 4.0 or (d < 14.0 and player.cam.is_position_in_frustum(p))):
			continue
		fl.kill()
		for m in c[1]:
			if is_instance_valid(m):
				(m as Node3D).visible = false
		if settled:
			if d < 12.0:
				Audio.play_3d("candle_snuff", p, -10.0, null, 1.5, 12.0)
			return


# ---------------------------------------------------------------- steps
## Walk a while, then stop: a step or two more come from behind you.
func _update_steps(dr: float, delta: float) -> void:
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 1.0
	if moving:
		_walk_t += delta
		return
	if _walk_t > 2.5 and _steps_cd <= 0.0 and randf() < lerpf(0.25, 0.55, dr):
		_steps_cd = randf_range(lerpf(80.0, 40.0, dr), lerpf(140.0, 80.0, dr))
		_phantom_steps()
	_walk_t = 0.0


func _phantom_steps() -> void:
	var surf: String = player.surface()
	var back := player.global_transform.basis.z
	back.y = 0.0
	if back.length() < 0.1:
		return
	back = back.normalized().rotated(Vector3.UP, randf_range(-0.4, 0.4))
	var p := player.global_position + back * randf_range(3.0, 4.5) + Vector3(0, 0.1, 0)
	var n := 2 if randf() < 0.6 else 3
	await get_tree().create_timer(randf_range(0.2, 0.35)).timeout
	for i in n:
		if not is_instance_valid(player) or player.dead:
			return
		var snd := "step_wood%d" % (randi() % 4 + 1) if surf == "wood" else "step_stone%d" % (randi() % 3 + 1)
		Audio.play_3d(snd, p, -9.0 - i * 2.0, null, 2.0, 16.0, "SFX", randf_range(0.86, 0.96))
		p += back * -0.55
		await get_tree().create_timer(randf_range(0.5, 0.62)).timeout


# ---------------------------------------------------------------- voices
## "Ryan..." from right behind your shoulder. Nothing is there.
func _name_behind() -> void:
	var back := player.global_transform.basis.z
	back.y = 0.0
	if back.length() < 0.1:
		return
	var ear := player.cam.global_position + back.normalized() * 1.1 + Vector3(0, 0.1, 0)
	Audio.play_3d("whisper_ryan", ear, -8.0, null, 1.2, 8.0, "Voice")
	if randf() < 0.5:
		Game.subtitle.emit(tr("(Someone says your name. Right behind you.)"), 3.0)


## A baby crying, far off upstairs, through the floors.
func _distant_cry() -> void:
	if not Game.has_item("key_melati") or Game.flag("finale_done") or Game.has_item("bedong"):
		return
	var me := player.global_position
	if HouseData.in_annex(me) or me.distance_to(NURSERY) < 7.0:
		return
	Audio.play_3d("baby_cry", NURSERY, -12.0, null, 6.0, 60.0, "Far")


## Three slow knocks from inside the wall beside you.
func _knock_in_wall() -> void:
	var cam := player.cam
	var side := cam.global_transform.basis.x * (1.0 if randf() < 0.5 else -1.0)
	side.y = 0.0
	if side.length() < 0.1:
		return
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + side.normalized() * 3.0, 1)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var p: Vector3 = hit["position"] - side.normalized() * 0.05 + Vector3(0, randf_range(-0.5, 0.1), 0)
	for i in 3:
		Audio.play_3d("knock_distant", p, -4.0, null, 1.5, 12.0, "SFX", randf_range(0.95, 1.05))
		await get_tree().create_timer(randf_range(0.9, 1.3)).timeout
		if not is_instance_valid(player) or player.dead or player.is_hiding:
			return
