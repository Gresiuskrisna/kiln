extends Node
## Screenshot tour for visual review (run with a real renderer, e.g. under
## Xvfb): menu, a walk through the house, night vision, hiding, the ghost,
## the in-game panels and the ending. PNGs go to user://shots/.

const SHOTS := [
	# name, pos, yaw deg (0 = facing -z), pitch deg
	["outside", Vector3(0, -0.3, 31.5), 0.0, 2.0],
	["porch", Vector3(1.5, -0.3, 17.0), 8.0, 6.0],
	["foyer", Vector3(0.5, 0.0, 10.0), 0.0, 6.0],
	["foyer_up", Vector3(-2.0, 0.0, 9.6), -20.0, 38.0],
	["living", Vector3(-6.0, 0.0, 9.5), 55.0, -4.0],
	["dining", Vector3(6.0, 0.0, 9.5), -60.0, -4.0],
	["hall1", Vector3(-14.0, 0.0, 1.5), -90.0, 0.0],
	["library", Vector3(-7.0, 0.0, -0.8), 50.0, -6.0],
	["kitchen", Vector3(6.0, 0.0, -1.0), -130.0, -6.0],
	["galeri", Vector3(-4.2, 3.6, 4.0), 180.0, -8.0],
	["hall2", Vector3(14.2, 3.6, 1.5), 90.0, 0.0],
	["nursery", Vector3(7.5, 3.6, 4.2), 180.0, -12.0],
	["putri", Vector3(-6.0, 3.6, 4.0), 135.0, -6.0],
	["attic", Vector3(1.2, 7.2, -4.0), 80.0, -4.0],
	["cellar", Vector3(3.0, -3.5, -10.2), 160.0, 4.0],
	["kiln", Vector3(-5.5, -3.5, 1.8), 0.0, -2.0],
]

var w: Node
var dir := "user://shots/"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(dir)
	_run.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + name + ".png")
	print("shot ", name)


## Like change_scene_to_file, but this node survives (it is not the current scene).
func goto_scene(path: String) -> Node:
	var old := get_tree().current_scene
	if old and old != self:
		old.queue_free()
		await get_tree().process_frame
	var n: Node = load(path).instantiate()
	get_tree().root.add_child(n)
	get_tree().current_scene = n
	return n


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _run() -> void:
	# menu
	await goto_scene("res://scenes/menu.tscn")
	await wait(4.0)
	await shot("menu")
	# game
	Game.new_state()
	Game.state["flags"]["entered"] = true
	Game.state["items"]["camera"] = 1
	Game.state["items"]["battery"] = 2
	w = await goto_scene("res://scenes/game.tscn")
	await wait(0.5)
	await shot("loading")
	while not (w.built and w.nav_ready):
		await get_tree().process_frame
	await wait(1.0)
	var pl: Player = w.player
	var g: Ghost = w.ghost
	g.deactivate()
	w.director.set_process(false)
	for s in SHOTS:
		pl.global_position = s[1] + Vector3(0, 0.05, 0)
		pl.velocity = Vector3.ZERO
		pl.set_look(deg_to_rad(s[2]), deg_to_rad(s[3]))
		await wait(1.2)
		await shot(s[0])
	# lightning from outside
	pl.global_position = Vector3(-3, -0.25, 24)
	pl.set_look(deg_to_rad(-8.0), deg_to_rad(8.0))
	await wait(1.0)
	w.director.strike(1.0)
	await wait(0.05)
	w.director._update_lightning(0.016)
	await shot("lightning")
	await wait(2.0)
	# night vision in the hall
	pl.global_position = Vector3(-14.0, 0.05, 1.5)
	pl.set_look(deg_to_rad(-90.0), 0.0)
	pl.toggle_nv()
	await wait(1.5)
	await shot("nv")
	pl.toggle_nv()
	# the ghost, close
	pl.global_position = Vector3(-12.0, 0.05, 1.5)
	pl.set_look(deg_to_rad(-90.0), 0.0)
	await wait(0.6)
	g.appear_at(Vector3(-9.6, 0.0, 1.5), pl.global_position, 30.0, 0.0)
	await wait(1.2)
	await shot("ghost_far")
	g.global_position = Vector3(-10.9, 0.0, 1.5)
	g.model.reveal_face(true)
	g.model.set_pose("reach")
	await wait(1.0)
	await shot("ghost_close")
	g.deactivate()
	# hiding in a wardrobe
	for a in w.hide_spots:
		if a.data["kind"] == "lemari" and a.data["room"] == "living":
			pl.global_position = a.data["exit"]
			pl.enter_hide(a)
	await wait(1.5)
	await shot("hide_lemari")
	pl.exit_hide(true)
	await wait(0.5)
	for a in w.hide_spots:
		if a.data["kind"] == "kolong" and a.data["room"] == "putri":
			pl.global_position = a.data["exit"]
			pl.enter_hide(a)
	await wait(1.5)
	await shot("hide_kolong")
	pl.exit_hide(true)
	await wait(0.5)
	# HUD with a prompt + panels
	pl.global_position = Vector3(0.6, 0.05, 7.4)
	pl.set_look(0.0, deg_to_rad(-40.0))
	Game.objective_changed.emit(Game.objective())
	await wait(1.0)
	await shot("hud_prompt")
	w.hud.open_pause()
	await wait(0.8)
	await shot("pause")
	w.hud._close_top()
	await wait(0.6)
	Game.read_note("family_photo")
	Game.read_note("laras_log")
	w.hud.open_inventory()
	await wait(0.8)
	await shot("inventory")
	w.hud._close_top()
	await wait(0.6)
	w.hud.open_note("laras_log")
	await wait(0.8)
	await shot("note")
	w.hud._close_top()
	await wait(0.6)
	w.hud.open_settings()
	await wait(0.8)
	await shot("settings")
	w.hud._close_top()
	await wait(0.6)
	w.hud.show_game_over()
	await wait(1.6)
	await shot("game_over")
	get_tree().paused = false
	# ending
	Game.state["true_ending"] = true
	await goto_scene("res://scenes/ending.tscn")
	await wait(5.0)
	await shot("ending")
	print("SHOTS DONE ", ProjectSettings.globalize_path(dir))
	get_tree().quit()
