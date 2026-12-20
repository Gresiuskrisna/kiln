class_name HUD
extends CanvasLayer
## In-game interface: post-processing, prompts, subtitles, toasts, hints,
## battery/stamina, camcorder and hiding overlays, touch controls, and the
## stack of pause / bag / note / settings / game-over panels.

var world: Node
var player: Player
var post: ShaderMaterial
var root: Control
var touch: TouchControls
var reticle: Control
var prompt_lbl: Label
var key_lbl: Label
var objective_lbl: Label
var subtitle_lbl: Label
var hint_panel: PanelContainer
var hint_lbl: Label
var toast_box: VBoxContainer
var status: Control
var fps_lbl: Label
var nv_overlay: Control
var hide_overlay: Control
var breath_lbl: Label
var loading: Control
var loading_fill: ColorRect
var loading_tip: Label
var saving_lbl: Label
var panel_layer: Control
var panels: Array[Control] = []
var _sub_t := 0.0
var _hint_t := 0.0
var _obj_t := 0.0
var _obj_key := ""  # the objective in English, as Game gives it
var _fear := 0.0
var _dread := 0.0
var _haunt := 0.0
var _haunt_target := 0.0
var _damage := 0.0
var _nv := 0.0
var _nv_target := 0.0
var _save_t := 0.0
var _game_over := false
var _prompt_t := 0.0
var _batt_shown := 0.0
var _sharpen_scale := -1.0
var _glitch := 0.0


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var post_layer := CanvasLayer.new()
	post_layer.layer = 1
	add_child(post_layer)
	var pr := ColorRect.new()
	UITheme.full_rect(pr)
	pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = load("res://shaders/post.gdshader")
	pr.material = post
	post_layer.add_child(pr)
	root = Control.new()
	UITheme.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.theme()
	add_child(root)
	_build_overlays()
	_build_info()
	Lang.changed.connect(_on_lang_changed)
	touch = TouchControls.new()
	touch.hud = self
	touch.visible = false
	touch.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(touch)
	panel_layer = Control.new()
	UITheme.full_rect(panel_layer)
	panel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel_layer)
	_build_loading()
	Game.toast.connect(add_toast)
	Game.subtitle.connect(show_subtitle)
	Game.objective_changed.connect(set_objective)
	Game.note_opened.connect(open_note)
	Settings.changed.connect(_apply_settings)
	_apply_settings()


func bind(w: Node) -> void:
	world = w
	player = w.player
	touch.player = player
	touch.visible = player.use_touch
	player.target_changed.connect(_on_target)
	player.hide_changed.connect(_on_hide)
	if not player.use_touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_settings() -> void:
	post.set_shader_parameter("brightness", Settings.brightness)
	_apply_grain()
	post.set_shader_parameter("ca_base", Settings.tier().get("ca", 0.0))
	_sharpen_scale = -1.0
	if fps_lbl:
		fps_lbl.visible = Settings.show_fps


# ---------------------------------------------------------------- building
func _build_overlays() -> void:
	nv_overlay = Control.new()
	UITheme.full_rect(nv_overlay)
	nv_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nv_overlay.visible = false
	nv_overlay.draw.connect(_draw_nv)
	root.add_child(nv_overlay)
	hide_overlay = Control.new()
	UITheme.full_rect(hide_overlay)
	hide_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide_overlay.visible = false
	hide_overlay.draw.connect(_draw_hide)
	root.add_child(hide_overlay)


func _build_info() -> void:
	reticle = Control.new()
	UITheme.full_rect(reticle)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reticle.draw.connect(_draw_reticle)
	root.add_child(reticle)
	prompt_lbl = UITheme.shadow(UITheme.label("", 30, UITheme.INK, "serif", HORIZONTAL_ALIGNMENT_CENTER))
	prompt_lbl.set_anchors_preset(Control.PRESET_CENTER)
	prompt_lbl.size = Vector2(800, 40)
	prompt_lbl.position = Vector2(-400, 34)
	root.add_child(prompt_lbl)
	key_lbl = UITheme.shadow(UITheme.label("", 22, UITheme.GOLD, "sc", HORIZONTAL_ALIGNMENT_CENTER))
	key_lbl.set_anchors_preset(Control.PRESET_CENTER)
	key_lbl.size = Vector2(800, 30)
	key_lbl.position = Vector2(-400, 72)
	root.add_child(key_lbl)
	objective_lbl = UITheme.shadow(UITheme.label("", 24, UITheme.INK, "italic"))
	objective_lbl.position = Vector2(36, 24)
	objective_lbl.size = Vector2(720, 80)
	objective_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_lbl.modulate.a = 0.0
	root.add_child(objective_lbl)
	subtitle_lbl = UITheme.shadow(UITheme.label("", 30, Color(0.95, 0.93, 0.88), "serif", HORIZONTAL_ALIGNMENT_CENTER), 2)
	subtitle_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle_lbl.size = Vector2(1000, 90)
	subtitle_lbl.position = Vector2(-500, -150)
	subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	subtitle_lbl.modulate.a = 0.0
	root.add_child(subtitle_lbl)
	hint_panel = PanelContainer.new()
	hint_panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.03, 0.03, 0.03, 0.78), Color(0.85, 0.7, 0.42, 0.4), 1, 6, 18))
	hint_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hint_panel.custom_minimum_size = Vector2(760, 0)
	hint_panel.position = Vector2(-380, 96)
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.modulate.a = 0.0
	root.add_child(hint_panel)
	hint_lbl = UITheme.label("", 24, UITheme.INK, "serif", HORIZONTAL_ALIGNMENT_CENTER)
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.custom_minimum_size.x = 720
	hint_panel.add_child(hint_lbl)
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast_box.position = Vector2(-470, 120)
	toast_box.size = Vector2(440, 300)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_theme_constant_override("separation", 8)
	root.add_child(toast_box)
	status = Control.new()
	status.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	status.position = Vector2(30, -70)
	status.size = Vector2(260, 50)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.draw.connect(_draw_status)
	root.add_child(status)
	breath_lbl = UITheme.shadow(UITheme.label("", 30, Color(1, 0.4, 0.35), "sc", HORIZONTAL_ALIGNMENT_CENTER))
	breath_lbl.set_anchors_preset(Control.PRESET_CENTER)
	breath_lbl.size = Vector2(700, 40)
	breath_lbl.position = Vector2(-350, 150)
	root.add_child(breath_lbl)
	fps_lbl = UITheme.label("", 18, UITheme.DIM)
	fps_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fps_lbl.position = Vector2(-120, -30)
	root.add_child(fps_lbl)
	saving_lbl = UITheme.shadow(UITheme.label(tr("Saving..."), 22, UITheme.GOLD, "italic", HORIZONTAL_ALIGNMENT_RIGHT))
	saving_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	saving_lbl.position = Vector2(-330, -64)
	saving_lbl.size = Vector2(300, 30)
	saving_lbl.modulate.a = 0.0
	root.add_child(saving_lbl)


func _build_loading() -> void:
	loading = Control.new()
	UITheme.full_rect(loading)
	loading.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	UITheme.full_rect(bg)
	loading.add_child(bg)
	var title := UITheme.label("LULLABY OF ASH", 84, Color(0.7, 0.16, 0.12), "sc", HORIZONTAL_ALIGNMENT_CENTER)
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.size = Vector2(1100, 120)
	title.position = Vector2(-550, -170)
	loading.add_child(title)
	loading_tip = UITheme.label(Game.random_tip(), 26, UITheme.DIM, "italic", HORIZONTAL_ALIGNMENT_CENTER)
	loading_tip.set_anchors_preset(Control.PRESET_CENTER)
	loading_tip.size = Vector2(900, 80)
	loading_tip.position = Vector2(-450, 0)
	loading_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loading.add_child(loading_tip)
	var bar := ColorRect.new()
	bar.color = Color(1, 1, 1, 0.08)
	bar.set_anchors_preset(Control.PRESET_CENTER)
	bar.size = Vector2(500, 4)
	bar.position = Vector2(-250, 120)
	loading.add_child(bar)
	loading_fill = ColorRect.new()
	loading_fill.color = Color(0.75, 0.2, 0.15)
	loading_fill.size = Vector2(0, 4)
	bar.add_child(loading_fill)
	root.add_child(loading)


# ---------------------------------------------------------------- API
func show_loading(on: bool, p: float) -> void:
	if loading == null:
		return
	loading_fill.size.x = 500.0 * clampf(p, 0.0, 1.0)
	if on:
		loading.visible = true
		loading.modulate.a = 1.0
	else:
		var tw := create_tween()
		tw.tween_property(loading, "modulate:a", 0.0, 1.2)
		tw.tween_callback(func(): loading.visible = false)


func set_fear(f: float) -> void:
	_fear = f


## 0..1, how far into the night: the vignette closes in, the grain thickens.
func set_dread(d: float) -> void:
	_dread = d
	_apply_grain()


func _apply_grain() -> void:
	if post:
		post.set_shader_parameter("grain", [0.03, 0.045, 0.05, 0.05][clampi(Settings.quality, 0, 3)] + _dread * 0.025)


## How close and plain she is (0..1): the picture tears in dark bars.
func set_haunt(v: float) -> void:
	_haunt_target = v


func set_nv(on: bool) -> void:
	_nv_target = 1.0 if on else 0.0


func flash_damage(fatal := false) -> void:
	_damage = 1.6 if fatal else 1.2


func show_saving() -> void:
	_save_t = 2.2


func hint(text: String, seconds := 4.0) -> void:
	hint_lbl.text = text
	_hint_t = seconds


func show_subtitle(text: String, seconds := 3.0) -> void:
	if not Settings.subtitles and text.begins_with("("):
		return
	subtitle_lbl.text = text
	subtitle_lbl.add_theme_font_override("font", UITheme.font("italic" if text.begins_with("(") or text.begins_with("\"") else "serif"))
	_sub_t = seconds


func set_objective(text: String) -> void:
	if text == "" or text == _obj_key:
		return
	_obj_key = text
	objective_lbl.text = tr("Objective: %s") % tr(text)
	_obj_t = 8.0


## The player switched language mid-game (pause menu).
func _on_lang_changed() -> void:
	if _obj_key != "":
		objective_lbl.text = tr("Objective: %s") % tr(_obj_key)
	saving_lbl.text = tr("Saving...")


func add_toast(text: String, icon: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.04, 0.035, 0.03, 0.85), Color(0.85, 0.7, 0.42, 0.45), 1, 6, 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	p.add_child(h)
	var path := "res://textures/icons/%s.png" % icon
	if icon != "" and ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.custom_minimum_size = Vector2(52, 52)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(tr)
	var l := UITheme.label(text, 26, UITheme.INK)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	toast_box.add_child(p)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.25)
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)
	while toast_box.get_child_count() > 4:
		toast_box.get_child(0).queue_free()
		break


# ---------------------------------------------------------------- panels
func _push(p: Control) -> void:
	panels.append(p)
	panel_layer.add_child(p)
	_update_pause()


func _popped(p: Control) -> void:
	panels.erase(p)
	_update_pause()


func _update_pause() -> void:
	var any := not panels.is_empty() or _game_over
	get_tree().paused = any
	if player:
		touch.visible = player.use_touch and not any
		if not player.use_touch:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if any else Input.MOUSE_MODE_CAPTURED
		Audio.set_muffle(0.6 if any else (0.35 if player.is_hiding else 0.0))
	for c in [reticle, prompt_lbl, key_lbl, status]:
		c.visible = not any


func open_pause() -> void:
	if not panels.is_empty() or _game_over or player == null or player.dead:
		return
	Audio.ui("ui_back")
	var pm := PauseMenu.new()
	pm.closed.connect(_popped.bind(pm))
	pm.want_inventory.connect(open_inventory)
	pm.want_settings.connect(open_settings)
	_push(pm)


func open_settings() -> void:
	var sp := SettingsPanel.new()
	sp.closed.connect(_popped.bind(sp))
	_push(sp)


func open_inventory() -> void:
	if _game_over or player == null or player.dead:
		return
	for p in panels:
		if p is InventoryPanel:
			return
	Audio.play("paper", -12.0, "UI", 0.8)
	var ip := InventoryPanel.new()
	ip.closed.connect(_popped.bind(ip))
	ip.open_note.connect(open_note)
	_push(ip)


func open_note(id: String) -> void:
	if _game_over or not Game.NOTES.has(id):
		return
	var nr := NoteReader.new()
	nr.note_id = id
	nr.closed.connect(_popped.bind(nr))
	_push(nr)


func show_game_over() -> void:
	for p in panels.duplicate():
		p.queue_free()
	panels.clear()
	_game_over = true
	panel_layer.add_child(GameOverPanel.new())
	_update_pause()
	Audio.stop_layers(1.5)


func _close_top() -> void:
	if panels.is_empty():
		return
	var top: Control = panels[-1]
	if top.has_method("close"):
		top.close()


func _unhandled_input(event: InputEvent) -> void:
	if player == null or _game_over:
		return
	if not panels.is_empty():
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		open_pause()
	elif event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		open_inventory()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _game_over:
			return
		if panels.is_empty():
			open_pause()
		else:
			_close_top()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if world and world.built and panels.is_empty() and not _game_over and player and not player.dead:
			open_pause()


## Screen tear for a scare; seconds of glitch (fades over the last 0.4 s).
func glitch(seconds: float) -> void:
	_glitch = maxf(_glitch, seconds)
	post.set_shader_parameter("glitch", clampf(_glitch * 2.5, 0.0, 1.0))


# ---------------------------------------------------------------- per frame
func _process(delta: float) -> void:
	# post-processing
	_damage = maxf(0.0, _damage - delta * 0.9)
	var wound := 0.0
	if player and player.is_wounded():
		wound = 0.12 + 0.08 * sin(Time.get_ticks_msec() / 1000.0 * 2.4) * player.wound_left()
	_nv = move_toward(_nv, _nv_target, delta * 4.0)
	post.set_shader_parameter("fear", _fear)
	post.set_shader_parameter("damage", clampf(maxf(_damage, wound), 0.0, 1.0))
	post.set_shader_parameter("nv", _nv)
	post.set_shader_parameter("vignette", 0.55 + _dread * 0.12 + _fear * 0.15)
	# Sharpen at the size of a 3D pixel, which grows as the view renders smaller.
	var rs: float = Settings.render_scale()
	if absf(rs - _sharpen_scale) > 0.001:
		_sharpen_scale = rs
		post.set_shader_parameter("sharpen_px", clampf(1.0 / maxf(rs, 0.3), 1.0, 1.8))
		# At (nearly) full resolution there is no softness to undo: skip the
		# four extra full-screen samples.
		post.set_shader_parameter("sharpen", Settings.tier()["sharpen"] if rs < 0.97 else 0.0)
	if _glitch > 0.0:
		_glitch = maxf(0.0, _glitch - delta)
		post.set_shader_parameter("glitch", clampf(_glitch * 2.5, 0.0, 1.0))
	if _haunt != _haunt_target:
		_haunt = move_toward(_haunt, _haunt_target, delta * (3.0 if _haunt_target > _haunt else 1.2))
		post.set_shader_parameter("haunt", _haunt)
	nv_overlay.visible = _nv > 0.5
	if nv_overlay.visible:
		nv_overlay.queue_redraw()
	# texts
	_sub_t -= delta
	subtitle_lbl.modulate.a = clampf(_sub_t * 2.0, 0.0, 1.0)
	_hint_t -= delta
	hint_panel.modulate.a = clampf(_hint_t * 2.0, 0.0, 1.0)
	_obj_t -= delta
	objective_lbl.modulate.a = clampf(_obj_t * 0.8, 0.0, 1.0)
	_save_t -= delta
	saving_lbl.modulate.a = clampf(_save_t * 2.0, 0.0, 1.0) * (0.6 + 0.4 * sin(Time.get_ticks_msec() / 160.0))
	if fps_lbl.visible:
		fps_lbl.text = "%d FPS" % Engine.get_frames_per_second()
	if player == null:
		return
	_prompt_t -= delta
	if _prompt_t <= 0.0:
		_prompt_t = 0.2
		_refresh_prompt()
	# breath
	if player.is_hiding:
		var checking: bool = world.ghost.is_checking_player_spot()
		var near: bool = world.ghost.visible and world.ghost.distance_to_player() < 7.0
		if checking:
			breath_lbl.text = tr("HOLD YOUR BREATH!") if not player.holding_breath else tr("...don't make a sound...")
			breath_lbl.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 90.0)
		elif near:
			breath_lbl.text = tr("She's close. Hold your breath when she stops in front of you.") if not player.holding_breath else ""
			breath_lbl.modulate.a = 0.8
		else:
			breath_lbl.text = ""
		hide_overlay.queue_redraw()
	else:
		breath_lbl.text = ""
	status.queue_redraw()
	reticle.queue_redraw()


func _refresh_prompt() -> void:
	var t := player.target
	if t and is_instance_valid(t) and not player.is_hiding:
		prompt_lbl.text = t.get_prompt()
		key_lbl.text = "" if player.use_touch else "[E]  " + t.get_action()
	elif player.is_hiding:
		prompt_lbl.text = ""
		key_lbl.text = "" if player.use_touch else tr("[E] LEAVE    [SPACE] HOLD BREATH")
	else:
		prompt_lbl.text = ""
		key_lbl.text = ""


func _on_target(_t: Interactable) -> void:
	_prompt_t = 0.0


func _on_hide(on: bool) -> void:
	hide_overlay.visible = on
	_prompt_t = 0.0


# ---------------------------------------------------------------- drawing
func _draw_reticle() -> void:
	if player == null or player.is_hiding:
		return
	var c := reticle.size * 0.5
	if player.target:
		reticle.draw_arc(c, 13.0, 0, TAU, 32, Color(0.95, 0.9, 0.8, 0.8), 2.0, true)
		reticle.draw_circle(c, 2.5, Color(0.95, 0.9, 0.8, 0.9))
	else:
		reticle.draw_circle(c, 2.2, Color(0.95, 0.92, 0.86, 0.35))


func _draw_status() -> void:
	if player == null:
		return
	var b: float = Game.state["battery"]
	var low := b < 20.0
	var col := Color(0.9, 0.86, 0.78, 0.75) if not low else Color(0.95, 0.3, 0.25, 0.6 + 0.4 * sin(Time.get_ticks_msec() / 200.0))
	# battery body
	var r := Rect2(0, 10, 64, 28)
	status.draw_rect(r, col, false, 2.0)
	status.draw_rect(Rect2(64, 18, 6, 12), col)
	var fill_w := 58.0 * clampf(b / 100.0, 0.0, 1.0)
	status.draw_rect(Rect2(3, 13, fill_w, 22), Color(col.r, col.g, col.b, 0.55))
	var font := UITheme.font("sc")
	var spare := Game.item_count("battery")
	status.draw_string(font, Vector2(84, 34), "%d%%" % roundi(b), HORIZONTAL_ALIGNMENT_LEFT, 80, 22, col)
	if spare > 0:
		status.draw_string(font, Vector2(150, 34), "+%d" % spare, HORIZONTAL_ALIGNMENT_LEFT, 60, 22, Color(0.85, 0.7, 0.42, 0.85))
	# light state dot
	status.draw_circle(Vector2(-12, 24), 5, Color(1, 0.9, 0.6, 0.85) if player.flashlight_on else Color(0.4, 0.4, 0.4, 0.5))
	# stamina
	if player.stamina < 0.999:
		var sc := Color(0.85, 0.85, 0.85, 0.6) if not player.exhausted else Color(0.95, 0.35, 0.3, 0.8)
		status.draw_rect(Rect2(0, -6, 200, 5), Color(0, 0, 0, 0.4))
		status.draw_rect(Rect2(0, -6, 200.0 * player.stamina, 5), sc)
	# breath meter while hiding
	if player.is_hiding:
		status.draw_rect(Rect2(0, -22, 200, 5), Color(0, 0, 0, 0.4))
		status.draw_rect(Rect2(0, -22, 200.0 * player.breath, 5), Color(0.55, 0.75, 0.95, 0.8))
		status.draw_string(font, Vector2(206, -14), tr("BREATH"), HORIZONTAL_ALIGNMENT_LEFT, 90, 16, Color(0.55, 0.75, 0.95, 0.8))


func _draw_nv() -> void:
	var s := nv_overlay.size
	var c := Color(0.75, 1.0, 0.78, 0.85)
	var m := 40.0
	var l := 70.0
	for corner in [Vector2(m, m), Vector2(s.x - m, m), Vector2(m, s.y - m), Vector2(s.x - m, s.y - m)]:
		var sx := 1.0 if corner.x < s.x * 0.5 else -1.0
		var sy := 1.0 if corner.y < s.y * 0.5 else -1.0
		nv_overlay.draw_line(corner, corner + Vector2(l * sx, 0), c, 3.0)
		nv_overlay.draw_line(corner, corner + Vector2(0, l * sy), c, 3.0)
	var font := UITheme.font("type")
	var t := Time.get_ticks_msec() / 1000.0
	if fmod(t, 1.0) < 0.6:
		nv_overlay.draw_circle(Vector2(m + 30, m + 38), 9, Color(1, 0.15, 0.1, 0.95))
	nv_overlay.draw_string(font, Vector2(m + 48, m + 48), "REC", HORIZONTAL_ALIGNMENT_LEFT, 100, 30, c)
	nv_overlay.draw_string(font, Vector2(m + 30, m + 84), tr("NIGHT MODE"), HORIZONTAL_ALIGNMENT_LEFT, 300, 20, c)
	var secs := int(float(Game.state.get("time", 0.0)))
	nv_overlay.draw_string(font, Vector2(s.x - m - 260, s.y - m - 16), "00:%02d:%02d:%02d" % [secs / 3600, (secs / 60) % 60, secs % 60], HORIZONTAL_ALIGNMENT_RIGHT, 240, 26, c)
	nv_overlay.draw_string(font, Vector2(s.x - m - 260, m + 48), "BAT %d%%" % roundi(float(Game.state["battery"])), HORIZONTAL_ALIGNMENT_RIGHT, 240, 26, c)
	var cc := s * 0.5
	nv_overlay.draw_line(cc + Vector2(-16, 0), cc + Vector2(-6, 0), c, 2.0)
	nv_overlay.draw_line(cc + Vector2(6, 0), cc + Vector2(16, 0), c, 2.0)
	nv_overlay.draw_line(cc + Vector2(0, -16), cc + Vector2(0, -6), c, 2.0)
	nv_overlay.draw_line(cc + Vector2(0, 6), cc + Vector2(0, 16), c, 2.0)


func _draw_hide() -> void:
	if player == null or not player.is_hiding or player.hide_spot == null:
		return
	var s := hide_overlay.size
	var lemari: bool = player.hide_spot.data["kind"] == "lemari"
	if lemari:
		# louvred wardrobe door: dark slats with thin gaps of light
		var top := s.y * 0.18
		var bottom := s.y * 0.86
		hide_overlay.draw_rect(Rect2(0, 0, s.x, top), Color(0.0, 0.0, 0.0, 0.97))
		hide_overlay.draw_rect(Rect2(0, bottom, s.x, s.y - bottom), Color(0.0, 0.0, 0.0, 0.97))
		var n := 9
		var step := (bottom - top) / n
		for i in n:
			var y := top + i * step
			hide_overlay.draw_rect(Rect2(0, y, s.x, step * 0.62), Color(0.015, 0.012, 0.01, 0.96))
			hide_overlay.draw_rect(Rect2(0, y + step * 0.62, s.x, 2), Color(0.18, 0.13, 0.09, 0.6))
		hide_overlay.draw_rect(Rect2(s.x * 0.5 - 6, 0, 12, s.y), Color(0.01, 0.01, 0.01, 0.98))
		hide_overlay.draw_rect(Rect2(0, 0, s.x * 0.08, s.y), Color(0, 0, 0, 0.9))
		hide_overlay.draw_rect(Rect2(s.x * 0.92, 0, s.x * 0.08, s.y), Color(0, 0, 0, 0.9))
	else:
		hide_overlay.draw_rect(Rect2(0, 0, s.x, s.y * 0.22), Color(0, 0, 0, 0.55))
		hide_overlay.draw_rect(Rect2(0, s.y * 0.82, s.x, s.y * 0.18), Color(0, 0, 0, 0.4))
