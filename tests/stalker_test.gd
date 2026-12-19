extends Node
## Before the Melati key: she must show herself, and wake on her own later.

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Game.new_state()
	Game.state["flags"]["entered"] = true
	Game.state["items"]["camera"] = 1
	var w: Node = load("res://scenes/game.tscn").instantiate()
	get_tree().root.add_child(w)
	get_tree().current_scene = w
	while not (w.built and w.nav_ready):
		await get_tree().process_frame
	var pl: Player = w.player
	var g: Ghost = w.ghost
	# stand at the east end of the ground-floor hall, looking west down it
	pl.global_position = Vector3(-4.0, 0.05, 1.5)
	Engine.time_scale = 4.0
	var seen := 0
	var first := -1.0
	var t := 0.0
	var woke := -1.0
	var was := false
	while t < 260.0:
		pl.set_look(deg_to_rad(90.0), 0.0)
		pl.velocity = Vector3.ZERO
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var now := g.state == Ghost.S.SCRIPTED and g.visible
		if now and not was:
			seen += 1
			if first < 0.0:
				first = t
			print("glimpse at %.0f s, %.1f m away" % [t, g.global_position.distance_to(pl.global_position)])
		was = now
		if woke < 0.0 and g.active:
			woke = t
			print("woke at %.0f s" % t)
	print("RESULT glimpses=%d first=%.0f woke=%.0f" % [seen, first, woke])
	Engine.time_scale = 1.0
	get_tree().quit(0 if seen >= 2 and woke > 0.0 else 1)
