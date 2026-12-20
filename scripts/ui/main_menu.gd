extends Node3D
## Main menu: a dark hallway in the rain. Lightning shows her standing at the
## far end, and each flash she is a little closer.

var cam: Camera3D
var ghost: GhostModel
var lamp: FlickerLight
var env: Environment
var ui: Control
var menu_box: VBoxContainer
var sub_lbl: Label
var ver_lbl: Label
var overlay: Control
var _t := 0.0
var _flash := 0.0
var _next_flash := 4.0
var _ghost_z := -13.0
var _thunder_t := -1.0


func _ready() -> void:
	get_tree().paused = false
	Player.ensure_actions()
	_build_scene()
	_build_ui()
	Lang.changed.connect(_on_lang_changed)
	Audio.stop_layers(0.5)
	Audio.music("menu_music", -8.0, 3.0)
	Audio.layer("rain", "rain_inside", -12.0, 2.0)
	Audio.set_room("house")
	Audio.set_muffle(0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Settings.first_run:
		_first_run()


func _build_scene() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.42, 0.56)
	env.ambient_light_energy = 0.05
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.01, 0.012, 0.018)
	env.fog_density = 0.07
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var k := MeshKit.new()
	var L := 16.0
	k.rect("wood_floor", "y", 0.0, 1, [-1.5, -L, 1.5, 1.0])
	k.rect("plaster", "y", 3.0, -1, [-1.5, -L, 1.5, 1.0])
	k.rect("wallpaper_green", "x", -1.5, 1, [-L, 1.0, 1.0, 3.0], Transform3D.IDENTITY, Vector2(0, 0.0))
	k.rect("wallpaper_green", "x", 1.5, -1, [-L, 1.0, 1.0, 3.0])
	k.rect("wood_dark", "x", -1.5, 1, [-L, 0.0, 1.0, 1.0])
	k.rect("wood_dark", "x", 1.5, -1, [-L, 0.0, 1.0, 1.0])
	k.rect("wallpaper_green", "z", -L, 1, [-1.5, 0.0, 1.5, 3.0])
	k.color = Color(0.55, 0.47, 0.42)
	for sx in [-1.0, 1.0]:
		k.box("wood_trim", Vector3(sx * 1.47, 1.0, -L * 0.5 + 0.5), Vector3(0.06, 0.06, L + 1.0))
		k.box("wood_trim", Vector3(sx * 1.47, 2.95, -L * 0.5 + 0.5), Vector3(0.06, 0.1, L + 1.0))
	k.color = Color.WHITE
	# door frames along the hall
	for i in 3:
		var z := -3.0 - i * 4.0
		var sx2 := -1.0 if i % 2 == 0 else 1.0
		k.color = Color(0.3, 0.25, 0.22)
		k.box("wood_dark", Vector3(sx2 * 1.49, 1.1, z), Vector3(0.04, 2.2, 1.0))
		k.color = Color(0.55, 0.47, 0.42)
		k.box("wood_trim", Vector3(sx2 * 1.47, 2.25, z), Vector3(0.08, 0.1, 1.2))
		k.box("wood_trim", Vector3(sx2 * 1.47, 1.1, z - 0.55), Vector3(0.08, 2.2, 0.1))
		k.box("wood_trim", Vector3(sx2 * 1.47, 1.1, z + 0.55), Vector3(0.08, 2.2, 0.1))
	k.color = Color.WHITE
	# window at the end
	k.quad("glass", Vector3(-0.6, 1.0, -L + 0.02), Vector3(0.6, 1.0, -L + 0.02), Vector3(0.6, 2.4, -L + 0.02), Vector3(-0.6, 2.4, -L + 0.02))
	k.color = Color(0.5, 0.42, 0.36)
	k.box("wood_trim", Vector3(0, 1.7, -L + 0.04), Vector3(0.06, 1.4, 0.05))
	k.box("wood_trim", Vector3(0, 1.7, -L + 0.04), Vector3(1.2, 0.05, 0.05))
	k.color = Color.WHITE
	var ctx := {"rng": RandomNumberGenerator.new(), "ceil_h": 3.0, "flames": []}
	Props.build(k, "rug", Transform3D(Basis(), Vector3(0, 0, -6.0)), {"s": [1.2, 12.0], "mat": "fabric_red"}, ctx)
	Props.build(k, "side_table", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-1.2, 0, -1.6)), {}, ctx)
	Props.build(k, "painting", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-1.48, 1.75, -5.0)), {"tex": "painting_woman", "s": [0.7, 0.95]}, ctx)
	Props.build(k, "clock", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(1.3, 0, -8.5)), {}, ctx)
	Props.build(k, "candle", Transform3D(Basis(), Vector3(-1.2, 0.62, -1.6)), {}, ctx)
	k.commit(self, "Hall", 0)
	for fp in ctx["flames"]:
		var fk := MeshKit.new()
		fk.lathe("flame", [Vector2(0.0, -0.005), Vector2(0.011, 0.008), Vector2(0.012, 0.018), Vector2(0.007, 0.034), Vector2(0.0, 0.05)], 7)
		var mi := MeshInstance3D.new()
		mi.mesh = fk.to_mesh()
		mi.position = fp
		add_child(mi)
	var candle := FlickerLight.new()
	candle.light_color = Color(1.0, 0.6, 0.28)
	candle.omni_range = 5.0
	candle.base = 0.9
	candle.position = Vector3(-1.2, 0.95, -1.6)
	add_child(candle)
	lamp = FlickerLight.new()
	lamp.light_color = Color(1.0, 0.72, 0.45)
	lamp.omni_range = 6.0
	lamp.base = 0.9
	lamp.mode = "broken"
	lamp.position = Vector3(0, 2.12, -7.0)
	add_child(lamp)
	var lamp_mesh := Props.make_node("hang_lamp", {}, {"rng": RandomNumberGenerator.new(), "ceil_h": 3.0})
	lamp_mesh.position = Vector3(0, 0, -7.0)
	add_child(lamp_mesh)
	ghost = GhostModel.new()
	ghost.position = Vector3(0.2, 0.0, _ghost_z)
	ghost.rotation.y = PI
	add_child(ghost)
	ghost.visible = false
	cam = Camera3D.new()
	cam.position = Vector3(0.25, 1.55, 0.2)
	cam.fov = 62.0
	add_child(cam)
	cam.current = true


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	ui = Control.new()
	UITheme.full_rect(ui)
	ui.theme = UITheme.theme()
	layer.add_child(ui)
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.88))
	grad.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 760
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)
	var title := UITheme.shadow(UITheme.label("LULLABY OF ASH", 88, Color(0.72, 0.13, 0.1), "sc"), 3)
	title.position = Vector2(76, 40)
	ui.add_child(title)
	sub_lbl = UITheme.shadow(UITheme.label("", 30, UITheme.DIM, "italic"))
	sub_lbl.position = Vector2(84, 146)
	ui.add_child(sub_lbl)
	menu_box = VBoxContainer.new()
	menu_box.position = Vector2(80, 218)
	menu_box.add_theme_constant_override("separation", 10)
	ui.add_child(menu_box)
	ver_lbl = UITheme.label("", 20, Color(0.5, 0.48, 0.45), "italic")
	ver_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver_lbl.position = Vector2(80, -48)
	ui.add_child(ver_lbl)
	_fill_menu()
	ui.modulate.a = 0.0
	create_tween().tween_property(ui, "modulate:a", 1.0, 1.5).set_delay(0.4)


## The menu's words, again whenever the language changes.
func _fill_menu() -> void:
	sub_lbl.text = tr("The Holloway House, 1932")
	ver_lbl.text = "v%s  •  %s" % [Game.VERSION, tr("Best played in the dark, with headphones")]
	for c in menu_box.get_children():
		menu_box.remove_child(c)
		c.queue_free()
	var first: Button = null
	if Game.has_save():
		first = _menu_button(tr("CONTINUE"), _continue)
	var nb := _menu_button(tr("NEW GAME"), _new_game)
	if first == null:
		first = nb
	_menu_button(tr("SETTINGS"), _settings)
	_menu_button(tr("HOW TO PLAY"), _how_to)
	_menu_button(tr("CREDITS"), _credits)
	if not OS.has_feature("web"):
		_menu_button(tr("QUIT"), func(): get_tree().quit())
	if overlay == null:
		first.grab_focus.call_deferred()


func _on_lang_changed() -> void:
	_fill_menu()


func _menu_button(text: String, cb: Callable) -> Button:
	var b := UITheme.button(text, cb, 28, 380)
	b.custom_minimum_size.y = 58
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	menu_box.add_child(b)
	return b


func _continue() -> void:
	Audio.ui("ui_confirm")
	Game.continue_game()


func _new_game() -> void:
	if Game.has_save():
		_confirm(tr("Start a new game?\nYour old save will be deleted."), func():
			Audio.ui("ui_confirm")
			Game.start_new_game())
	else:
		Audio.ui("ui_confirm")
		Game.start_new_game()


func _settings() -> void:
	var sp := SettingsPanel.new()
	sp.closed.connect(_overlay_closed)
	_open_overlay(sp)


func _open_overlay(c: Control) -> void:
	overlay = c
	menu_box.visible = false
	ui.add_child(c)


func _overlay_closed() -> void:
	overlay = null
	menu_box.visible = true
	if menu_box.get_child_count() > 0:
		(menu_box.get_child(0) as Button).grab_focus()


func _text_panel(title: String, text: String, font_size := 26) -> void:
	var c := Control.new()
	UITheme.full_rect(c)
	c.theme = UITheme.theme()
	c.add_child(UITheme.dim_bg(0.85))
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(1000, 620)
	UITheme.center(p)
	c.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(UITheme.label(title, 44, UITheme.GOLD, "sc", HORIZONTAL_ALIGNMENT_CENTER))
	# Scrolled by a ScrollContainer so a finger can drag it on a phone.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.text = text
	rt.fit_content = true
	rt.scroll_active = false
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.mouse_filter = Control.MOUSE_FILTER_PASS
	rt.add_theme_font_override("normal_font", UITheme.font("serif"))
	rt.add_theme_font_override("italics_font", UITheme.font("italic"))
	rt.add_theme_font_override("bold_font", UITheme.font("sc"))
	rt.add_theme_font_size_override("normal_font_size", font_size)
	rt.add_theme_font_size_override("italics_font_size", font_size)
	rt.add_theme_font_size_override("bold_font_size", font_size + 2)
	rt.add_theme_color_override("default_color", UITheme.INK)
	scroll.add_child(rt)
	var close := func():
		c.queue_free()
		_overlay_closed()
	c.set_meta("close", close)
	var b := UITheme.button(tr("BACK"), close, 28, 260)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)
	_open_overlay(c)
	b.grab_focus.call_deferred()


func _how_to() -> void:
	var touch := DisplayServer.is_touchscreen_available()
	var ctrl := ""
	if touch:
		ctrl = tr("[b]Controls[/b]\n• Swipe the left side of the screen to walk. Push far forward to run.\n• Swipe the right side to look around.\n• Round buttons: interact, RUN, CROUCH, LIGHT, CAMERA, BAG and pause.\n\n")
	else:
		ctrl = tr("[b]Controls[/b]\n• WASD to walk, mouse to look, Shift to run, C to crouch.\n• E to interact, F flashlight, Q camera night mode, Tab bag, Esc pause.\n• Space holds your breath while hiding.\n\n")
	_text_panel(tr("HOW TO PLAY"), ctrl + tr("""[b]Staying alive[/b]
• You cannot fight back. Your only weapons are silence and a place to hide.
• She sees light. Your flashlight makes you easy to find — switch it off when she is near.
• She hears footsteps. Running is loud; crouching is almost silent.
• Hide in a wardrobe or under a bed. When she stops in front of you, [i]hold your breath[/i].
• If she sees you climb into a hiding place, she will know.
• Shut doors behind you when she gives chase: a door holds her back for a moment.
• Rooms with an old radio are safe. She never comes in. Radios also save your game.
• Get caught once and you are hurt. Get caught again before you recover and you die.

[b]Mrs. Hale once wrote:[/b]
[i]"If her laughter sounds far away, run. It means she is close."[/i]"""))


func _credits() -> void:
	var fell := FileAccess.get_file_as_string("res://fonts/LICENSE-IMFell-OFL.txt")
	var elite := FileAccess.get_file_as_string("res://fonts/LICENSE-SpecialElite-Apache2.txt")
	var godot_lic := Engine.get_license_text()
	var text := tr("""[center][b]LULLABY OF ASH[/b]
[i]A horror game about the Holloway House[/i]

Design, code, models, textures, sound and music were all made procedurally for this game.

Made with [b]Godot Engine[/b] (godotengine.org)

Font: [b]IM Fell English[/b] by Igino Marini (SIL Open Font License 1.1)
Font: [b]Special Elite[/b] by Astigmatic (Apache License 2.0)

The story and all of its characters are fictional.
[/center]

""") + tr("[b]Godot Engine licence[/b]") + "\n" + godot_lic.replace("[", "[lb]") + "\n\n" + tr("[b]IM Fell English licence[/b]") + "\n" + fell.replace("[", "[lb]") + "\n\n" + tr("[b]Special Elite licence[/b]") + "\n" + elite.replace("[", "[lb]")
	_text_panel(tr("CREDITS"), text, 22)


func _confirm(text: String, yes: Callable) -> void:
	var c := Control.new()
	UITheme.full_rect(c)
	c.theme = UITheme.theme()
	c.add_child(UITheme.dim_bg(0.75))
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(700, 260)
	UITheme.center(p)
	c.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var l := UITheme.label(text, 28, UITheme.INK, "serif", HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var close := func():
		c.queue_free()
		_overlay_closed()
	c.set_meta("close", close)
	var no := UITheme.button(tr("CANCEL"), close, 28, 240)
	h.add_child(no)
	h.add_child(UITheme.button(tr("YES"), func():
		c.queue_free()
		yes.call(), 28, 240))
	_open_overlay(c)
	no.grab_focus.call_deferred()


## First launch: brightness calibration and a headphone note.
func _first_run() -> void:
	var c := Control.new()
	UITheme.full_rect(c)
	c.theme = UITheme.theme()
	var bg := UITheme.dim_bg(1.0)
	c.add_child(bg)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(900, 0)
	UITheme.center(v)
	v.add_theme_constant_override("separation", 20)
	c.add_child(v)
	# language first: the phone's is chosen already, another is one tap away
	var langs := HBoxContainer.new()
	langs.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(langs)
	for i in Lang.NAMES.size():
		var lb := Button.new()
		lb.toggle_mode = true
		lb.text = Lang.NAMES[i]
		lb.button_pressed = i == Settings.lang_index()
		lb.custom_minimum_size = Vector2(300, 56)
		lb.add_theme_font_size_override("font_size", 24)
		var li: int = i
		lb.pressed.connect(func():
			Audio.ui("ui_click")
			Settings.language = li
			Settings.apply()
			c.queue_free()
			overlay = null
			_first_run())
		langs.add_child(lb)
	v.add_child(UITheme.label(tr("BEFORE YOU BEGIN"), 48, UITheme.GOLD, "sc", HORIZONTAL_ALIGNMENT_CENTER))
	var l := UITheme.label(tr("Adjust the brightness until the left square is barely visible and the right one is clearly visible."), 28, UITheme.INK, "serif", HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 900
	v.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 120)
	v.add_child(row)
	var dark := ColorRect.new()
	dark.custom_minimum_size = Vector2(150, 150)
	var bright := ColorRect.new()
	bright.custom_minimum_size = Vector2(150, 150)
	row.add_child(dark)
	row.add_child(bright)
	var apply := func():
		var g: float = 1.0 / Settings.brightness
		dark.color = Color(pow(0.035, g), pow(0.035, g), pow(0.04, g))
		bright.color = Color(pow(0.16, g), pow(0.16, g), pow(0.17, g))
	apply.call()
	var s := HSlider.new()
	s.min_value = 0.6
	s.max_value = 1.6
	s.step = 0.01
	s.value = Settings.brightness
	s.custom_minimum_size = Vector2(700, 50)
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(x):
		Settings.brightness = x
		apply.call())
	v.add_child(s)
	var hp := UITheme.label(tr("This game is scariest played in the dark, with headphones."), 26, UITheme.DIM, "italic", HORIZONTAL_ALIGNMENT_CENTER)
	hp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hp.custom_minimum_size.x = 900
	v.add_child(hp)
	var ok := UITheme.button(tr("CONTINUE"), func():
		Settings.first_run = false
		Settings.apply()
		Settings.save_settings()
		c.queue_free()
		_overlay_closed(), 30, 300)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ok)
	_open_overlay(c)
	ok.grab_focus.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if overlay and is_instance_valid(overlay):
			if overlay.has_method("close"):
				overlay.close()
			elif overlay.has_meta("close"):
				(overlay.get_meta("close") as Callable).call()


func _process(delta: float) -> void:
	_t += delta
	cam.position = Vector3(0.25 + sin(_t * 0.21) * 0.06, 1.55 + sin(_t * 0.37) * 0.02, 0.2 - fmod(_t * 0.05, 1.0) * 0.0)
	cam.rotation = Vector3(sin(_t * 0.17) * 0.015 - 0.02, 0.03 + sin(_t * 0.13) * 0.03, sin(_t * 0.23) * 0.006)
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = randf_range(7.0, 15.0)
		_strike()
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.6)
	RenderingServer.global_shader_parameter_set("lightning", _flash)
	env.ambient_light_energy = 0.05 + _flash * 0.55
	# Her eyes are always there in the dark; the lightning shows the rest.
	ghost.visible = _ghost_z > -15.5
	ghost.eyes_only(_flash <= 0.25)
	if _thunder_t > 0.0:
		_thunder_t -= delta
		if _thunder_t <= 0.0:
			Audio.play("thunder%d" % (randi() % 2 + 1), -6.0, "Ambience")


func _strike() -> void:
	_flash = 1.0
	_thunder_t = randf_range(0.4, 1.6)
	# Each time she is a bit closer. When too close, she is gone again.
	_ghost_z += randf_range(1.2, 2.2)
	if _ghost_z > -5.5:
		_ghost_z = -13.5
	ghost.position = Vector3(randf_range(-0.3, 0.4), 0.0, _ghost_z)
	ghost.rotation.y = PI + randf_range(-0.2, 0.2)
	lamp.flicker_burst(0.6)
	var tw := create_tween()
	tw.tween_interval(0.12)
	tw.tween_callback(func(): _flash = maxf(_flash, 0.85))
