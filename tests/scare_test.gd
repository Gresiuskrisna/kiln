extends Node
## Scripted scares once she is awake: she stands behind you (turn round and
## she screams; keep still and she gives up), she peers round an open door,
## the lights and the flashlight die. Also the blood writing on the walls.
## With a real renderer (not --headless) it also saves screenshots to
## user://shots/scare_*.png.

var w: Node
var pl: Player
var g: Ghost
var d: Director
var fails := 0
var seen_kinds: Array[String] = []
var missed_kinds: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		fails += 1


func wait(s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	get_viewport().get_texture().get_image().save_png("user://shots/scare_%s.png" % name)
	print("  shot scare_" + name)


func look_at_pt(p: Vector3) -> void:
	var to := p - pl.cam.global_position
	pl.set_look(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))


func place(p: Vector3, yaw_deg: float) -> void:
	pl.global_position = p + Vector3(0, 0.05, 0)
	pl.velocity = Vector3.ZERO
	pl.set_look(deg_to_rad(yaw_deg), 0.0)


func park_ghost() -> void:
	g._set_state(Ghost.S.VANISHED)
	g._set_shown(false)
	g._vanish_t = 9999.0


func _run() -> void:
	Game.new_state()
	Game.state["flags"]["entered"] = true
	Game.state["flags"]["ghost_active"] = true
	Game.state["items"]["camera"] = 1
	Game.state["items"]["key_melati"] = 1
	w = load("res://scenes/game.tscn").instantiate()
	get_tree().root.add_child(w)
	get_tree().current_scene = w
	while not (w.built and w.nav_ready):
		await get_tree().process_frame
	Settings.dynamic_active = false
	Settings.apply()
	pl = w.player
	g = w.ghost
	d = w.director
	d._scare_t = 9999.0
	d._stalk_t = 9999.0
	d._event_t = 9999.0
	# no one-off scripted scenes in the way (the hall apparition)
	Game.set_flag("trig_hall1")
	d._hall_watch = 0.0
	g.lurk_seen.connect(func(k): seen_kinds.append(k))
	g.lurk_missed.connect(func(k): missed_kinds.append(k))
	seed(7)
	await wait(1.0)
	check(is_equal_approx(d.dread(), 1.0 / 6.0), "dread with one key = 1/6 (%.2f)" % d.dread())

	# 1. Behind you, and you turn round.
	print("-- behind you: turn round")
	park_ghost()
	place(Vector3(-6.0, 0.0, 1.5), -90.0)
	await wait(0.5)
	check(d._behind_you(), "she can stand behind the player")
	check(g.state == Ghost.S.SCRIPTED and g._lurk == "jolt", "she lurks (jolt)")
	var dist := g.global_position.distance_to(pl.global_position)
	check(dist > 1.2 and dist < 2.7, "she is a step behind (%.2f m)" % dist)
	check(not pl.cam.is_position_in_frustum(g.global_position + Vector3(0, 1.5, 0)), "she is out of view")
	# walk on a few metres: she keeps up
	for i in 60:
		pl.global_position += Vector3(0.04, 0, 0)
		await get_tree().physics_frame
	await wait(0.6)
	dist = g.global_position.distance_to(pl.global_position)
	check(g.visible and g._lurk == "jolt" and dist < 3.2, "she follows a step behind (%.2f m)" % dist)
	look_at_pt(g.global_position + Vector3(0, 1.5, 0))
	await wait(0.15)
	check(seen_kinds.has("jolt"), "turning round sets off the jolt")
	await shot("jolt")
	check(g.model._scream_target > 0.5, "her jaw drops")
	await wait(1.5)
	check(not g.visible, "she is gone after the scream")
	await wait(5.5)
	check(g.state in [Ghost.S.INVESTIGATE, Ghost.S.WANDER, Ghost.S.CHASE, Ghost.S.SEARCH], "afterwards she comes looking (%s)" % Ghost.S.keys()[g.state])

	# 2. Behind you, and you keep still: she gives up.
	print("-- behind you: do not turn")
	park_ghost()
	place(Vector3(-8.0, 0.0, 1.5), -90.0)
	await wait(0.5)
	check(d._behind_you(), "she stands behind the player again")
	for i in 9:
		pl.set_look(deg_to_rad(-90.0), 0.0)
		await wait(1.0)
	check(missed_kinds.has("jolt"), "not looking: the lurk runs out")
	check(not g.visible, "and she is gone")

	# 3. She peers round an open door.
	print("-- peek")
	park_ghost()
	# (not the music room: that is a safe room, she never goes in there)
	(w.doors["kitchen"] as Door).set_open_instant(true, true)
	place(Vector3(4.0, 0.0, 2.5), 0.0)
	look_at_pt(Vector3(10.0, 1.4, 0.0))
	await wait(0.6)
	var ok_peek := d._peek()
	check(ok_peek, "she can peek round the kitchen door")
	if ok_peek:
		check(g._lurk == "peek", "peek pose (lean %.2f)" % g.model._lean_target)
		await wait(0.35)
		await shot("peek")
		await wait(1.0)
		check(seen_kinds.has("peek"), "seen: she draws back")
	await wait(1.0)

	# 4. Blackout in the foyer, by the candle ring.
	print("-- blackout")
	park_ghost()
	place(Vector3(0.5, 0.0, 8.5), 180.0)
	look_at_pt(Vector3(0.6, 0.4, 6.0))
	await wait(1.0)
	var burning: Array = w.burning_near(pl.global_position, "L1", 15.0)
	print("   burning near: %d" % burning.size())
	check(burning.size() > 0, "lights and candles burn near the foyer")
	await shot("before_blackout")
	d._blackout()
	await wait(2.0)
	var dimmed := 0
	for e in burning:
		var n: Node3D = e[1]
		if (n is FlickerLight and (n as FlickerLight)._dim < 0.01) or (not (n is FlickerLight) and not n.visible):
			dimmed += 1
	check(dimmed > 0, "the lights die one by one (%d of %d)" % [dimmed, burning.size()])
	var dark_seen := false
	for i in 40:
		await wait(0.1)
		if pl.in_blackout() and not pl.flashlight.visible:
			dark_seen = true
			break
	check(dark_seen, "the flashlight dies too")
	await shot("blackout")
	await wait(14.0)
	var back_on := 0
	for e in burning:
		var n2: Node3D = e[1]
		if (n2 is FlickerLight and (n2 as FlickerLight)._dim > 0.99) or (not (n2 is FlickerLight) and n2.visible):
			back_on += 1
	check(back_on == burning.size(), "everything lights itself again (%d of %d)" % [back_on, burning.size()])
	check(not d._blackout_running, "blackout finished")

	# 5. Blood writing.
	print("-- writing")
	park_ghost()
	w.add_writing("anakku", 0.5)
	check(w.writings.has("anakku") and Game.flag("writing_anakku"), "writing added and remembered")
	place(Vector3(6.2, 0.0, 2.7), 0.0)
	pl.flashlight_on = true
	look_at_pt(w.writing_pos("anakku"))
	await wait(1.2)
	check(Game.flag("seen_writing_anakku"), "the beam finds the writing")
	await shot("writing")

	print("SCARE RESULT fails=%d" % fails)
	get_tree().quit(0 if fails == 0 else 1)
