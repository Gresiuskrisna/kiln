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


## Render load at the current spot, averaged over 20 frames: draw calls,
## objects, primitives, and the lights in use (positional, shadowed).
func perf_stats(name: String) -> void:
	var dc := 0.0
	var ob := 0.0
	var pr := 0.0
	var n := 20
	for i in n:
		await RenderingServer.frame_post_draw
		dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		ob += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var lit := 0
	var shad := 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		var lt := l as Light3D
		if lt is DirectionalLight3D or not lt.is_visible_in_tree() or lt.light_energy <= 0.0:
			continue
		lit += 1
		if lt.shadow_enabled:
			shad += 1
	var meshes := 0
	for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).is_visible_in_tree():
			meshes += 1
	print("PERF %-10s draws %5d  objects %4d  prims %7d  lights %2d  shadowed %d  visible_meshes %d" % [name, dc / n, ob / n, pr / n, lit, shad, meshes])
	if _arg("perf_top", "0") == "1":
		var tops := []
		for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.is_visible_in_tree() and mi.mesh:
				tops.append([mi.mesh.get_surface_count(), mi.get_parent().name + "/" + mi.name, mi.mesh.get_faces().size() / 3])
		tops.sort_custom(func(a, b): return a[0] > b[0])
		var names := {}
		for k in Mats._cache.keys():
			names[Mats._cache[k]] = k
		for i in mini(12, tops.size()):
			print("   surfaces %3d  tris %6d  %s" % [tops[i][0], tops[i][2], tops[i][1]])
		# materials of the biggest room meshes, with triangle counts
		var used := {}
		for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if not mi.is_visible_in_tree() or mi.mesh == null or not String(mi.get_parent().name).begins_with("chunk_"):
				continue
			for si in mi.mesh.get_surface_count():
				var nm: String = names.get(mi.mesh.surface_get_material(si), "?")
				used[nm] = used.get(nm, 0) + 1
		var ul := []
		for k in used.keys():
			ul.append([used[k], k])
		ul.sort_custom(func(a, b): return a[0] > b[0])
		print("   materials (surfaces using each): ", ul)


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


func close_all() -> void:
	var n := 0
	while not w.hud.panels.is_empty() and n < 10:
		w.hud._close_top()
		n += 1
		await wait(0.3)


## Stand `dist` metres from `target` (same floor) and look straight at it.
func look_at_from(pl: Player, target: Vector3, from: Vector3) -> void:
	pl.global_position = from + Vector3(0, 0.05, 0)
	pl.velocity = Vector3.ZERO
	await wait(0.2)
	var d := target - pl.cam.global_position
	pl.set_look(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))


func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.split("=")[1]
	return def


func _run() -> void:
	# Optional user args (after --): --quality=0..3 --only=house --prefix=x_
	Settings.quality = int(_arg("quality", str(Settings.quality)))
	Settings.apply()
	var only := _arg("only", "")
	var prefix := _arg("prefix", "")
	if only == "house":
		await _house_tour(prefix)
		get_tree().quit()
		return
	if only == "menu":
		Settings.first_run = false
		var m: Node = await goto_scene("res://scenes/menu.tscn")
		await wait(2.5)
		await shot(prefix + "menu_dark")
		m._strike()
		await wait(0.2)
		await shot(prefix + "menu_flash")
		get_tree().quit()
		return
	# menu: first launch (brightness check), then the real menu
	Settings.first_run = true
	await goto_scene("res://scenes/menu.tscn")
	await wait(3.0)
	await shot("menu_first")
	Settings.first_run = false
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
	g.global_position = Vector3(-9.8, 0.0, 1.5)
	g.model.set_pose("idle")
	await wait(1.0)
	await shot("ghost_mid")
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
	# HUD with a prompt + panels: stand in front of the living-room wardrobe
	for a in w.hide_spots:
		if a.data["kind"] == "lemari" and a.data["room"] == "living":
			await look_at_from(pl, a.global_position + Vector3(0, 0.2, 0), a.data["exit"])
	Game.objective_changed.emit(Game.objective())
	await wait(1.0)
	await shot("hud_prompt")
	w.hud.open_pause()
	await wait(0.8)
	await shot("pause")
	await close_all()
	Game.state["notes"].append("family_photo")
	Game.state["notes"].append("laras_log")
	w.hud.open_inventory()
	await wait(0.8)
	await shot("inventory")
	await close_all()
	w.hud.open_note("laras_log")
	await wait(0.8)
	await shot("note")
	await close_all()
	w.hud.open_settings()
	await wait(0.8)
	await shot("settings")
	await close_all()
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


## Just the walk through the house (for comparing graphics settings).
func _house_tour(prefix: String) -> void:
	Game.new_state()
	Game.state["flags"]["entered"] = true
	Game.state["items"]["camera"] = 1
	# --items=key_melati,crank: what you carry, and so how late in the night it is
	for it in _arg("items", "").split(",", false):
		Game.state["items"][it] = 1
	w = await goto_scene("res://scenes/game.tscn")
	while not (w.built and w.nav_ready):
		await get_tree().process_frame
	# A slow software renderer would drive dynamic resolution to its floor.
	Settings.dynamic_active = false
	Settings.apply()
	await wait(1.0)
	var pl: Player = w.player
	w.ghost.deactivate()
	w.director.set_process(false)
	var spots := _arg("spots", "")
	var gl := _arg("glow", "")
	if gl != "":
		var gp := gl.split(",")
		w.env.glow_enabled = true
		w.env.glow_hdr_threshold = float(gp[0])
		w.env.glow_intensity = float(gp[1])
	var t0 := Time.get_ticks_msec()
	for s in SHOTS:
		if spots != "" and not (s[0] in spots.split(",")):
			continue
		pl.global_position = s[1] + Vector3(0, 0.05, 0)
		pl.velocity = Vector3.ZERO
		pl.set_look(deg_to_rad(s[2]), deg_to_rad(s[3]))
		await wait(1.2)
		await shot(prefix + s[0])
	print("tour ms ", Time.get_ticks_msec() - t0)
	# --writings=1: every blood writing on the walls
	if _arg("writings", "") != "":
		for wid in HouseData.WRITINGS:
			w.add_writing(wid)
	# --ghost=x;y;z;face_x;face_z;pose;lean;scream[;glow]  (she stands there for the shots)
	var gh := _arg("ghost", "")
	if gh != "":
		var g := gh.split(";")
		var gp := Vector3(float(g[0]), float(g[1]), float(g[2]))
		w.ghost.appear_at(gp, Vector3(float(g[3]), gp.y, float(g[4])), 9999.0, 0.0)
		w.ghost.model.set_pose(g[5])
		w.ghost.model.set_lean(float(g[6]))
		if g.size() > 7 and g[7] == "1":
			w.ghost.model.reveal_face(true)
			w.ghost.model.scream(true)
		if g.size() > 8:
			w.ghost.model.set_glow(float(g[8]))
	# --haunt=0..1: the glitch bars of her presence
	if _arg("haunt", "") != "":
		w.hud.set_haunt(float(_arg("haunt", "0")))
	# --light=0: flashlight off (how she looks in the dark)
	if _arg("light", "") == "0":
		pl.flashlight_on = false
	# --open=id,id or --open=all: doors standing open (locks ignored)
	var op := _arg("open", "")
	if op != "":
		for did in w.doors.keys():
			if op == "all" or did in op.split(","):
				var dr: Door = w.doors[did]
				dr.lock = ""
				dr.set_open_instant(true)
	# --at=x;y;z;yaw;pitch;name;wait  (several separated by "|")
	var at := _arg("at", "")
	if at != "":
		for spec in at.split("|"):
			var a := spec.split(";")
			pl.global_position = Vector3(float(a[0]), float(a[1]), float(a[2])) + Vector3(0, 0.05, 0)
			pl.velocity = Vector3.ZERO
			pl.set_look(deg_to_rad(float(a[3])), deg_to_rad(float(a[4])))
			await wait(float(a[6]) if a.size() > 6 else 1.2)
			if _arg("noshadow", "0") == "1":
				pl.flashlight.shadow_enabled = false
			if _arg("perf", "0") == "1":
				await perf_stats(a[5])
			else:
				await shot(prefix + a[5])
