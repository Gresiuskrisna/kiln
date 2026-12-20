extends Node
## Headless runtime test. Builds the game scene, checks the navmesh and that
## every pickup / note / hiding spot can be reached, then plays the story by
## teleporting the player and calling the same handlers the interact button
## calls. Prints "ok"/"FAIL" lines and a RUNTIME summary, then quits.

var w: Node
var fails := 0
var checks := 0
var _ghost_states := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.new_state()
	Game.delete_save()
	w = load("res://scenes/game.tscn").instantiate()
	get_tree().root.add_child.call_deferred(w)
	_run.call_deferred()


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("ok   ", msg)
	else:
		fails += 1
		print("FAIL ", msg)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func tp(p: Vector3, yaw := 0.0) -> void:
	var pl: Player = w.player
	pl.global_position = p + Vector3(0, 0.05, 0)
	pl.velocity = Vector3.ZERO
	pl.set_look(yaw, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame


func _wait_built(node: Node) -> bool:
	var t0 := Time.get_ticks_msec()
	while not (is_instance_valid(node) and node.built and node.nav_ready):
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 180000:
			return false
	print("built+baked in %d ms" % (Time.get_ticks_msec() - t0))
	return true


func _run() -> void:
	get_tree().current_scene = w  # Game.goto frees the world, not this node
	var ok: bool = await _wait_built(w)
	check(ok, "world built within 180 s")
	if not ok:
		_finish()
		return
	print("doors %d lights %d hide %d pickups %d notes %d inspect %d" % [w.doors.size(), w.lights.size(), w.hide_spots.size(), w.pickups.size(), w.notes.size(), w.inspectables.size()])
	_check_nav()
	_check_reach()
	await _ui_smoke()
	await _story()
	_finish()


func _finish() -> void:
	Engine.time_scale = 1.0
	print("RUNTIME checks %d FAIL %d" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


# ---------------------------------------------------------------- nav
func _nav_point_in(map: RID, rc: Array, y0: float) -> Variant:
	for gx in 6:
		for gz in 6:
			var p := Vector3(lerpf(rc[0] + 0.5, rc[2] - 0.5, gx / 5.0), y0, lerpf(rc[1] + 0.5, rc[3] - 0.5, gz / 5.0))
			var q := NavigationServer3D.map_get_closest_point(map, p)
			if q.x > rc[0] and q.x < rc[2] and q.z > rc[1] and q.z < rc[3] and absf(q.y - y0) < 0.45:
				return q
	return null


func _reaches(map: RID, a: Vector3, b: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(map, a, b, true)
	return path.size() > 0 and path[path.size() - 1].distance_to(b) < 0.4


func _check_nav() -> void:
	var map: RID = w.nav_map()
	var start := NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, 7))
	check(start.distance_to(Vector3(start.x, 0, 7)) < 1.0 and absf(start.z - 7) < 1.0, "navmesh in the foyer")
	for r in HouseData.ROOMS:
		var y0: float = HouseData.FLOOR_Y[r["f"]]
		var q: Variant = _nav_point_in(map, r["rect"], y0)
		if r.get("safe", false):
			check(q == null, "safe room %s has no navmesh" % r["id"])
			continue
		if r["f"] == "AT":
			check(q == null, "no navmesh in the attic (ghost cannot climb)")
			continue
		check(q != null, "navmesh in %s" % r["id"])
		if q == null:
			continue
		check(_reaches(map, start, q), "path foyer -> %s" % r["id"])


# ---------------------------------------------------------------- reach
func _shape_center(a: Area3D) -> Vector3:
	for c in a.get_children():
		if c is CollisionShape3D:
			return (c as CollisionShape3D).global_position
	return a.global_position


## Can the player's capsule stand here (feet at p)? Returns the floor y, or NAN.
func _stand_y(space: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	var rq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.9, 0), p + Vector3(0, -0.6, 0), 1)
	var hit := space.intersect_ray(rq)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return NAN
	var fy: float = (hit["position"] as Vector3).y
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = cap
	sq.collision_mask = 1 | 2
	sq.transform = Transform3D(Basis(), Vector3(p.x, fy + 0.875 + 0.03, p.z))
	if not space.intersect_shape(sq, 1).is_empty():
		return NAN
	return fy


## Is there a spot the player can stand on from which the eye ray hits this area?
func _can_reach(a: Area3D) -> bool:
	var c := _shape_center(a)
	var fy0: float = HouseData.FLOOR_Y[HouseData.floor_of_y(c.y - 0.2)]
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	for ring in [0.0, 0.5, 0.8, 1.1, 1.4, 1.7]:
		var n := 1 if ring == 0.0 else 16
		for i in n:
			var ang := TAU * i / float(n)
			var fy := _stand_y(space, Vector3(c.x + cos(ang) * ring, fy0, c.z + sin(ang) * ring))
			if is_nan(fy):
				continue
			var q := Vector3(c.x + cos(ang) * ring, fy, c.z + sin(ang) * ring)
			for eh in [1.6, 1.0]:
				var eye := q + Vector3(0, eh, 0)
				if eye.distance_to(c) > 2.25:
					continue
				var qp := PhysicsRayQueryParameters3D.create(eye, c, 1 | 2 | 8)
				qp.collide_with_areas = true
				qp.hit_from_inside = true
				var hit := space.intersect_ray(qp)
				if hit and hit["collider"] == a:
					return true
	return false


func _check_reach() -> void:
	for pid in w.pickups.keys():
		check(_can_reach(w.pickups[pid]), "reach pickup %s" % pid)
	for nid in w.notes.keys():
		check(_can_reach(w.notes[nid]), "reach note %s" % nid)
	for a in w.hide_spots:
		check(_can_reach(a), "reach hide %s" % a.data["id"])
		var ex: Vector3 = a.data["exit"]
		check(not is_nan(_stand_y(w.get_world_3d().direct_space_state, ex)), "player fits at hide exit %s" % a.data["id"])
	for k in w.inspectables.keys():
		var a2: Area3D = w.inspectables[k]
		if k == "hatch":
			continue
		if a2.get_parent() == w.floors.get("yard"):
			continue
		check(_can_reach(a2), "reach inspect %s" % k)


# ---------------------------------------------------------------- UI
func _ui_smoke() -> void:
	var hud: HUD = w.hud
	hud.open_pause()
	await wait(0.4)
	check(get_tree().paused, "pause menu pauses")
	hud.open_settings()
	await wait(0.3)
	hud.open_inventory()
	await wait(0.3)
	Game.read_note("laras_log")
	hud.open_note("laras_log")
	await wait(0.3)
	for i in 6:
		hud._close_top()
		await wait(0.2)
	check(not get_tree().paused, "closing all panels unpauses")
	hud.hint("tes", 1.0)
	hud.add_toast("tes", "battery")
	hud.show_subtitle("tes", 1.0)
	Game.state["notes"].erase("laras_log")


# ---------------------------------------------------------------- story
## Walk forward (as if the stick were pushed) for a while, real physics.
func walk(from: Vector3, yaw: float, seconds: float) -> void:
	await tp(from, yaw)
	var pl: Player = w.player
	pl.touch_move = Vector2(0, -1)
	await wait(seconds)
	pl.touch_move = Vector2.ZERO
	await wait(0.3)


func close_panels() -> void:
	var hud: HUD = w.hud
	for i in 6:
		if hud.panels.is_empty():
			break
		hud._close_top()
		await wait(0.25)
	if get_tree().paused:
		print("     (tree still paused, panels %d)" % hud.panels.size())


func pick(pid: String) -> void:
	var a: Interactable = w.pickups.get(pid)
	if a == null:
		check(false, "pickup exists: " + pid)
		return
	var q := NavigationServer3D.map_get_closest_point(w.nav_map(), a.global_position)
	await tp(q)
	a.interact(w.player)
	await wait(0.3)
	check(Game.is_picked(pid), "picked " + pid)
	await wait(1.0)
	await close_panels()


func use_door(id: String) -> void:
	var d: Door = w.doors[id]
	var q := NavigationServer3D.map_get_closest_point(w.nav_map(), d.global_position + d.global_transform.basis.z * 1.0)
	await tp(q)
	# The ghost opens doors on her rounds: only use one that is shut.
	if d.lock != "" or not d.is_open:
		d.interact(w.player)
	await wait(1.0)
	check(d.lock == "" and d.is_open, "door %s unlocked and open" % id)


func _track_ghost() -> void:
	var g: Ghost = w.ghost
	var s: String = Ghost.S.keys()[g.state]
	_ghost_states[s] = int(_ghost_states.get(s, 0)) + 1


func soak(seconds: float, label: String) -> void:
	_ghost_states.clear()
	var t := 0.0
	while t < seconds:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		_track_ghost()
	print("     soak %s: ghost states %s, ghost at %s, player at %s wounded=%s" % [label, _ghost_states, w.ghost.global_position, w.player.global_position, w.player.is_wounded()])


func _story() -> void:
	Engine.time_scale = 3.0
	var pl: Player = w.player
	var g: Ghost = w.ghost
	pl.caught_signal.connect(func(fatal): print("     CAUGHT fatal=%s wounded_until=%.1f now=%.1f state=%s" % [fatal, pl.wounded_until, Time.get_ticks_msec() / 1000.0, Ghost.S.keys()[g.state]]))
	check(not Game.flag("entered"), "start outside, not yet entered")
	await tp(Vector3(0, 0, 6.5))
	await wait(7.0)
	check(Game.flag("entered"), "foyer trigger sets entered")
	check(w.doors["front"].lock == "front", "front door locked behind the player")
	check(Game.has_save(), "autosave after entering")
	await pick("p_camera")
	await wait(1.5)
	check(Game.has_note("laras_log"), "camera opens Laras' log")
	pl.toggle_nv()
	await wait(0.5)
	check(pl.nv_on, "night vision on")
	pl.toggle_nv()
	await pick("bat_1")
	await pick("p_melati")
	await wait(9.0)
	check(g.active, "ghost wakes after the melati key")
	await soak(45.0, "dining, ghost awake")
	pl.wounded_until = -1000.0
	await _wait_free(pl)
	# hide in a wardrobe while the ghost searches
	var spot: Interactable = null
	for a in w.hide_spots:
		if a.data["kind"] == "lemari" and a.data["room"] == "living":
			spot = a
	if spot:
		await tp(spot.data["exit"])
		spot.interact(pl)
		for i in 4:
			await wait(0.25)
			print("     hide: hiding=%s pos=%s locked=%s climbing=%s dead=%s" % [pl.is_hiding, pl.global_position, pl.controls_locked, pl.climbing, pl.dead])
		check(pl.is_hiding, "hid in living wardrobe")
		await soak(15.0, "hiding")
		pl.exit_hide()
		for i in 4:
			await wait(0.25)
			print("     exit: hiding=%s pos=%s locked=%s" % [pl.is_hiding, pl.global_position, pl.controls_locked])
		check(not pl.is_hiding and not pl.controls_locked, "left the wardrobe")
	pl.wounded_until = -1000.0
	await _wait_free(pl)
	await use_door("library")
	await tp(Vector3(-10.5, 0, -3.0))
	await wait(4.0)
	check(Game.flag("trig_library"), "library trigger")
	# the gandhok, across the covered walkway from the lower hall (ghost away,
	# so a catch does not freeze the walk)
	g.deactivate()
	pl.wounded_until = -1000.0
	await _wait_free(pl)
	await use_door("gandhok")
	await walk(Vector3(-15.7, 0, 1.5), PI * 0.5, 2.5)
	check(HouseData.on_walkway(pl.global_position), "walked out onto the walkway (%s)" % pl.global_position)
	check(w.outside, "the walkway is outdoors")
	await wait(1.0)
	check(Game.flag("trig_selasar"), "walkway trigger")
	await use_door("gandhok_in")
	await tp(Vector3(-27.0, 0, 1.5))
	await wait(0.6)
	check(not w.outside, "the gandhok counts as indoors")
	check((w.floors["exterior"] as Node3D).visible, "yard and walkway shown from the gandhok")
	await use_door("mirah")
	await tp(Vector3(-31.0, 0, -2.6))
	await wait(1.0)
	check(Game.flag("trig_mirah_room"), "Mirah's room trigger")
	await pick("p_kamboja")
	check(Game.objective().find("storeroom") >= 0, "objective moves on to the storeroom")
	g.activate(false)
	await use_door("gudang")
	await use_door("putri_hall")
	await pick("p_crank")
	await tp(Vector3(-11.5, 3.6, 1.5))
	await use_door("storage2")
	var hatch: Interactable = w.inspectables["hatch"]
	check(_can_reach(hatch), "attic hatch can be reached (looking up)")
	await tp(Vector3(w.hatch_pos.x, 3.6, w.hatch_pos.y + 1.0))
	hatch.interact(pl)
	await wait(2.0)
	check(Game.flag("ladder_down"), "crank lowers the attic ladder")
	check(_can_reach(hatch), "lowered ladder can be reached")
	hatch.interact(pl)
	await wait(2.5)
	check(pl.global_position.y > 7.0, "climbed into the attic (y=%.2f)" % pl.global_position.y)
	await soak(1.0, "attic")
	check(HouseData.floor_of_y(pl.global_position.y + 0.3) == "AT", "player stands in the attic")
	await pick("p_tungku")
	var down: Interactable = null
	for c in w.floors["AT"].get_children():
		if c is Interactable and c.kind == "hatch_down":
			down = c
	g.deactivate()
	down.interact(pl)
	await wait(2.5)
	check(absf(pl.global_position.y - 3.6) < 0.4, "climbed back down (y=%.2f)" % pl.global_position.y)
	# up the grand stairs on foot, then down the cellar stairs (ghost away)
	pl.wounded_until = -1000.0
	await walk(Vector3(4.0, 0, 10.6), 0.0, 4.5)
	check(pl.global_position.y > 3.4, "walked up the grand stairs (y=%.2f z=%.2f)" % [pl.global_position.y, pl.global_position.z])
	await walk(Vector3(1.0, 0, -2.3), 0.0, 5.0)
	check(pl.global_position.y < -3.3, "walked down the cellar stairs (y=%.2f z=%.2f)" % [pl.global_position.y, pl.global_position.z])
	await wait(1.0)
	check(Game.flag("trig_basement"), "basement trigger")
	g.activate(false)
	await pick("p_kenanga")
	await use_door("cell")
	await pick("bat_11")
	await use_door("nursery")
	await tp(Vector3(7.5, 3.6, 7.0))
	await wait(1.0)
	check(Game.flag("trig_nursery"), "nursery trigger")
	pl.wounded_until = -1000.0
	await pick("p_bedong")
	await wait(4.0)
	check(g.is_chasing(), "bedong starts a chase (state %s)" % Ghost.S.keys()[g.state])
	await soak(25.0, "bedong chase, standing still")
	check(pl.is_wounded() or pl.dead, "the ghost catches a player who stands still")
	pl.wounded_until = -1000.0
	await _wait_free(pl)
	await use_door("kiln")
	await tp(Vector3(-5.5, -3.5, -2.0))
	await wait(1.0)
	var kiln: Interactable = w.inspectables["kiln"]
	kiln.interact(pl)
	var t := 0.0
	while not Game.flag("finale_done") and t < 40.0:
		await wait(0.5)
		t += 0.5
	check(Game.flag("finale_done"), "finale completes")
	check(w.doors["back"].lock == "", "back door unlocked after the finale")
	await wait(1.0)
	# reload from the save: state must come back
	Game.continue_game()
	await wait(2.5)
	var w2: Node = get_tree().current_scene
	check(w2 != w and w2 != null, "continue loads a fresh game scene")
	w = w2
	ok_built(await _wait_built(w))
	await wait(1.0)
	check(w.doors["back"].lock == "" and w.doors["front"].lock == "front", "doors restored from save")
	check((w.dyn["kiln_fire"] as Node3D).visible, "kiln still burning after reload")
	check(w.pickups.size() < HouseData.PICKUPS.size(), "picked items stay picked")
	pl = w.player
	await use_door("back")
	await tp(Vector3(10, -0.3, -14.0))
	await wait(1.5)
	check(w.outside, "player is outside at the back")
	check(Game.flag("trig_back_yard"), "back yard trigger")
	await tp(Vector3(10, -0.3, -18.6))
	await wait(4.0)
	var cs := get_tree().current_scene
	check(cs != null and cs.scene_file_path == "res://scenes/ending.tscn", "well leads to the ending (%s)" % (cs.scene_file_path if cs else "null"))
	Engine.time_scale = 4.0
	await wait(20.0)
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
	await wait(3.0)
	cs = get_tree().current_scene
	check(cs != null and cs.scene_file_path == "res://scenes/menu.tscn", "menu loads")
	await wait(4.0)


func ok_built(b: bool) -> void:
	check(b, "reloaded world built")


func _wait_free(pl: Player) -> void:
	var t := 0.0
	while (pl.controls_locked or pl.is_hiding or pl.climbing) and t < 20.0:
		await wait(0.25)
		t += 0.25
