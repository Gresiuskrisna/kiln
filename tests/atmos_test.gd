extends Node
## The house's own atmosphere (scripts/gameplay/atmosphere.gd): phantom steps
## after you stop, your name from behind, knocking in the wall, the baby
## upstairs, candles going out as the night deepens, the drone and the
## vignette. Prints ATMOS RESULT fails=N.

var w: Node
var pl: Player
var g: Ghost
var d: Director
var a: Atmosphere
var fails := 0
var played: Array[String] = []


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


func place(p: Vector3, yaw_deg: float) -> void:
	pl.global_position = p + Vector3(0, 0.05, 0)
	pl.velocity = Vector3.ZERO
	pl.set_look(deg_to_rad(yaw_deg), 0.0)


## Every 3D sound started, as {name, pos}: recorded when the player is added,
## so a short sound that has already finished and freed itself still counts.
var heard: Array[Dictionary] = []


func _on_node_added(n: Node) -> void:
	if n is AudioStreamPlayer3D:
		var e := {"name": "", "pos": Vector3.ZERO}
		heard.append(e)
		_fill.call_deferred(n, e)


## Audio.play_3d places the player after adding it, so read it a moment later.
func _fill(n: Node, e: Dictionary) -> void:
	if is_instance_valid(n) and (n as AudioStreamPlayer3D).stream:
		e["name"] = (n as AudioStreamPlayer3D).stream.resource_path.get_file().get_basename()
		e["pos"] = (n as Node3D).global_position


## Names of the sounds started since `mark` (an index into `heard`).
func sounds_since(mark: int) -> Array[String]:
	var out: Array[String] = []
	for e in heard.slice(mark):
		out.append(String(e["name"]))
	return out


func _run() -> void:
	get_tree().node_added.connect(_on_node_added)
	Game.new_state()
	Game.state["flags"]["entered"] = true
	Game.state["items"]["camera"] = 1
	w = load("res://scenes/game.tscn").instantiate()
	get_tree().root.add_child(w)
	get_tree().current_scene = w
	while not (w.built and w.nav_ready):
		await get_tree().process_frame
	Settings.dynamic_active = false
	pl = w.player
	g = w.ghost
	d = w.director
	d._scare_t = 9999.0
	d._stalk_t = 9999.0
	d._event_t = 9999.0
	g.deactivate()
	await wait(0.5)
	a = d.atmosphere
	check(a != null, "the director starts the atmosphere")
	check(a._candles.size() >= 4, "candles that can go out: %d" % a._candles.size())
	# nothing is out at the start of the night
	var lit := 0
	for c in a._candles:
		if (c[0] as FlickerLight).mode != "dead":
			lit += 1
	check(lit == a._candles.size(), "all candles lit at dread 0")

	# in the hall: walk, stop, and steps come from behind
	place(Vector3(-8.0, 0.0, 1.5), 90.0)
	await wait(0.3)
	check(not a._quiet(), "the house is not quiet in the hall with her asleep")
	var mark := heard.size()
	a._phantom_steps()
	await wait(1.6)
	var s := sounds_since(mark)
	check(s.any(func(n): return n.begins_with("step_")), "phantom steps behind you: %s" % [s])
	# where were they? behind the player
	var behind := 0
	for e in heard.slice(mark):
		if String(e["name"]).begins_with("step_"):
			var to: Vector3 = e["pos"] - pl.global_position
			if to.dot(pl.global_transform.basis.z) > 1.5:
				behind += 1
	check(behind >= 1, "the steps are behind the player (%d)" % behind)

	mark = heard.size()
	a._name_behind()
	await wait(0.2)
	s = sounds_since(mark)
	check("whisper_ryan" in s, "your name, whispered: %s" % [s])

	# a wall right beside you: knocking inside it
	place(Vector3(-8.0, 0.0, 0.5), 90.0)
	await wait(0.2)
	mark = heard.size()
	a._knock_in_wall()
	await wait(3.5)
	s = sounds_since(mark)
	var knocks := s.count("knock_distant")
	check(knocks >= 1, "knocks in the wall: %d" % knocks)
	# the drone is under everything, quietly while the night is young
	var dv := Audio.layer_volume("dread")
	check(dv > -40.0 and dv < -20.0, "the drone plays low at first (%.1f dB)" % dv)
	await wait(27.0)
	check(Audio.layer_volume("dread") > -40.0, "the drone loops (%.1f dB after its length)" % Audio.layer_volume("dread"))

	# the baby upstairs: only once the story has begun
	mark = heard.size()
	a._distant_cry()
	await wait(0.2)
	check(not ("baby_cry" in sounds_since(mark)), "no crying before the lily key")
	Game.state["items"]["key_melati"] = 1
	mark = heard.size()
	a._distant_cry()
	await wait(0.2)
	check("baby_cry" in sounds_since(mark), "a baby crying upstairs after the lily key")

	# late in the night: candles go out, out of sight, one at a time
	for it in ["key_kamboja", "key_kenanga", "crank"]:
		Game.state["items"][it] = 1
	var dr := d.dread()
	check(dr > 0.6, "dread rises with the story (%.2f)" % dr)
	place(Vector3(0.0, 0.0, 31.0), 0.0)
	await wait(0.2)
	# outside the house: quiet, but candles may still go out
	check(a._quiet(), "the house holds its tongue while you are outside")
	await wait(5.0)
	check(Audio.layer_volume("dread") < -70.0, "no drone outside (%.1f dB)" % Audio.layer_volume("dread"))
	a._age = 10.0
	for i in 40:
		a._update_candles(dr)
	var out := 0
	var should := 0
	for c in a._candles:
		if float(c[2]) <= dr * 0.75:
			should += 1
		if (c[0] as FlickerLight).mode == "dead":
			out += 1
			for m in c[1]:
				check(not (m as Node3D).visible, "its flame is out too")
				break
	check(out == should and out > 0, "candles out late in the night: %d of %d (expected %d)" % [out, a._candles.size(), should])
	var safe_lit := true
	for l in w.lights:
		var r := HouseData.room_at((l as Node3D).global_position)
		if not r.is_empty() and r.get("safe", false) and (l as FlickerLight).mode == "dead" and w.light_type.get(l, "") == "candle":
			safe_lit = false
	check(safe_lit, "safe-room candles stay lit")
	# the vignette closes in
	await wait(0.3)
	check(absf(a._dread - dr) < 0.01, "the HUD hears how late it is")
	print("ATMOS RESULT fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)

