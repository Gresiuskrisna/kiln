extends Node

var w: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.new_state()
	await get_tree().process_frame
	w = load("res://scenes/game.tscn").instantiate()
	get_tree().root.add_child(w)
	while not (w.built and w.nav_ready):
		await get_tree().process_frame
	await get_tree().physics_frame
	var pl: Player = w.player
	pl.global_position = Vector3(1.0, 0.05, -2.3)
	pl.set_look(0.0, 0.0)
	await get_tree().physics_frame
	pl.touch_move = Vector2(0, -1)
	for i in 28:
		await get_tree().create_timer(0.25).timeout
		print("t=%.2f pos=%s vel=%s floor=%s wall=%s ceil=%s" % [i * 0.25, pl.global_position, pl.velocity, pl.is_on_floor(), pl.is_on_wall(), pl.is_on_ceiling()])
	get_tree().quit()
