class_name PauseMenu
extends Control
## Pause: resume, bag & notes, settings, back to the main menu.

signal closed
signal want_inventory
signal want_settings

var _confirm: Control


func _ready() -> void:
	UITheme.full_rect(self)
	theme = UITheme.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UITheme.dim_bg(0.8))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.custom_minimum_size = Vector2(560, 0)
	v.position = Vector2(-280, -300)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 16)
	add_child(v)
	var title := UITheme.shadow(UITheme.label("JEDA", 64, UITheme.INK, "sc", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(title)
	var obj := Game.objective()
	if obj != "":
		var o := UITheme.label("Tujuan: " + obj, 24, UITheme.DIM, "italic", HORIZONTAL_ALIGNMENT_CENTER)
		o.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		o.custom_minimum_size.x = 560
		v.add_child(o)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	v.add_child(gap)
	var resume := UITheme.button("LANJUTKAN", close, 32, 560)
	v.add_child(resume)
	v.add_child(UITheme.button("TAS & CATATAN", func(): want_inventory.emit(), 32, 560))
	v.add_child(UITheme.button("PENGATURAN", func(): want_settings.emit(), 32, 560))
	v.add_child(UITheme.button("MENU UTAMA", _ask_menu, 32, 560))
	var t := int(float(Game.state.get("time", 0.0)))
	var info := UITheme.label("Waktu bermain %d:%02d   •   Catatan %d/%d" % [t / 60, t % 60, Game.notes_found(), Game.NOTES.size()], 22, UITheme.DIM, "serif", HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(info)
	resume.grab_focus.call_deferred()


func _ask_menu() -> void:
	_confirm = Control.new()
	UITheme.full_rect(_confirm)
	_confirm.add_child(UITheme.dim_bg(0.7))
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(700, 260)
	p.position = Vector2(-350, -130)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	_confirm.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var l := UITheme.label("Kembali ke menu utama?\nKemajuan sejak terakhir disimpan akan hilang.", 28, UITheme.INK, "serif", HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var no := UITheme.button("BATAL", func(): _close_confirm(), 28, 240)
	h.add_child(no)
	h.add_child(UITheme.button("YA, KELUAR", func():
		get_tree().paused = false
		Game.goto(Game.MENU_SCENE), 28, 240))
	add_child(_confirm)
	no.grab_focus.call_deferred()


func _close_confirm() -> void:
	if _confirm:
		_confirm.queue_free()
		_confirm = null


func close() -> void:
	if _confirm:
		_close_confirm()
		return
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
