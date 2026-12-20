class_name SettingsPanel
extends Control
## Settings, shared by the main menu and the pause menu.

signal closed

var _brightness_preview: TextureRect


func _ready() -> void:
	UITheme.full_rect(self)
	theme = UITheme.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	# deferred: the language button that fired this is still in its handler
	Lang.changed.connect(func(): _build.call_deferred())


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_child(UITheme.dim_bg(0.82))
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 620)
	UITheme.center(panel)
	add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	var title := UITheme.label(tr("SETTINGS"), 44, UITheme.GOLD, "sc", HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 14)
	scroll.add_child(rows)
	# Both names, so a wrong choice can always be undone.
	_choice(rows, "Language / Bahasa", Lang.NAMES, Settings.lang_index(), func(i): Settings.language = i, 250)
	_section(rows, tr("Sound"))
	_slider(rows, tr("Master volume"), Settings.master_volume, 0.0, 1.0, func(x): Settings.master_volume = x)
	_slider(rows, tr("Music"), Settings.music_volume, 0.0, 1.0, func(x): Settings.music_volume = x)
	_slider(rows, tr("Effects & ambience"), Settings.sfx_volume, 0.0, 1.0, func(x): Settings.sfx_volume = x)
	_section(rows, tr("Controls"))
	_slider(rows, tr("Look sensitivity"), Settings.sensitivity, 0.3, 2.5, func(x): Settings.sensitivity = x)
	_toggle(rows, tr("Invert vertical look"), Settings.invert_y, func(x): Settings.invert_y = x)
	_toggle(rows, tr("Vibration"), Settings.vibration, func(x): Settings.vibration = x)
	_section(rows, tr("Display"))
	_slider(rows, tr("Brightness"), Settings.brightness, 0.6, 1.6, func(x): Settings.brightness = x)
	_choice(rows, tr("Graphics quality"), Settings.QUALITY_NAMES, Settings.quality, func(i): Settings.quality = i)
	rows.add_child(_note(tr("High & Ultra: smooth edges (anti-aliasing); Ultra: full resolution and a lens effect. The resolution adjusts itself to keep the game smooth.")))
	_choice(rows, tr("FPS limit"), ["60", "30"], Settings.fps_cap, func(i): Settings.fps_cap = i)
	rows.add_child(_note(tr("30 FPS: steadier, and the phone stays cooler through long sessions.")))
	_toggle(rows, tr("Subtitles"), Settings.subtitles, func(x): Settings.subtitles = x)
	_toggle(rows, tr("Show FPS"), Settings.show_fps, func(x): Settings.show_fps = x)
	var back := UITheme.button(tr("BACK"), close, 30, 300)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(back)
	back.grab_focus.call_deferred()


func close() -> void:
	Settings.save_settings()
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()



func _note(text: String) -> Label:
	var l := UITheme.label(text, 20, UITheme.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(780, 0)
	return l


func _section(parent: Control, text: String) -> void:
	var l := UITheme.label(text.to_upper(), 24, UITheme.DIM, "sc")
	parent.add_child(l)


func _row(parent: Control, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.custom_minimum_size.y = 60
	var l := UITheme.label(text, 28)
	l.custom_minimum_size.x = 360
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	parent.add_child(h)
	return h


func _slider(parent: Control, text: String, value: float, lo: float, hi: float, setter: Callable) -> void:
	var h := _row(parent, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(300, 48)
	var val := UITheme.label("%d%%" % roundi(value / hi * 100.0) if hi <= 1.0 else "%.1f" % value, 24, UITheme.DIM)
	val.custom_minimum_size.x = 80
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(x):
		setter.call(x)
		Settings.apply()
		val.text = "%d%%" % roundi(x / hi * 100.0) if hi <= 1.0 else "%.1f" % x)
	h.add_child(s)
	h.add_child(val)


func _toggle(parent: Control, text: String, value: bool, setter: Callable) -> void:
	var h := _row(parent, text)
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = value
	b.text = tr("ON") if value else tr("OFF")
	b.custom_minimum_size = Vector2(180, 56)
	b.add_theme_font_size_override("font_size", 26)
	b.toggled.connect(func(on):
		Audio.ui("ui_click")
		b.text = tr("ON") if on else tr("OFF")
		setter.call(on)
		Settings.apply())
	h.add_child(b)


## options are English (or names that stay as they are) and are shown through tr().
func _choice(parent: Control, text: String, options: Array, current: int, setter: Callable, w := 0) -> void:
	var h := _row(parent, text)
	var g := ButtonGroup.new()
	for i in options.size():
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = g
		b.text = tr(options[i])
		b.button_pressed = i == current
		b.custom_minimum_size = Vector2(w if w > 0 else (150 if options.size() <= 3 else 118), 56)
		b.add_theme_font_size_override("font_size", 24 if options.size() <= 3 else 22)
		var idx: int = i
		b.pressed.connect(func():
			Audio.ui("ui_click")
			setter.call(idx)
			Settings.apply())
		h.add_child(b)
