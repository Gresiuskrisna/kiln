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
	_build()
	Lang.changed.connect(_build)


## (Again when the language changes from the settings opened over it.)
func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_child(UITheme.dim_bg(0.8))
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(560, 0)
	UITheme.center(v)
	v.add_theme_constant_override("separation", 16)
	add_child(v)
	var title := UITheme.shadow(UITheme.label(tr("PAUSED"), 64, UITheme.INK, "sc", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(title)
	var obj := Game.objective()
	if obj != "":
		var o := UITheme.label(tr("Objective: %s") % tr(obj), 24, UITheme.DIM, "italic", HORIZONTAL_ALIGNMENT_CENTER)
		o.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		o.custom_minimum_size.x = 560
		v.add_child(o)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	v.add_child(gap)
	var resume := UITheme.button(tr("RESUME"), close, 32, 560)
	v.add_child(resume)
	v.add_child(UITheme.button(tr("BAG & NOTES"), func(): want_inventory.emit(), 32, 560))
	v.add_child(UITheme.button(tr("SETTINGS"), func(): want_settings.emit(), 32, 560))
	v.add_child(UITheme.button(tr("MAIN MENU"), _ask_menu, 32, 560))
	var t := int(float(Game.state.get("time", 0.0)))
	var info := UITheme.label(tr("Play time %d:%02d   •   Notes %d/%d") % [t / 60, t % 60, Game.notes_found(), Game.NOTES.size()], 22, UITheme.DIM, "serif", HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(info)
	resume.grab_focus.call_deferred()


func _ask_menu() -> void:
	_confirm = Control.new()
	UITheme.full_rect(_confirm)
	_confirm.add_child(UITheme.dim_bg(0.7))
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(700, 260)
	UITheme.center(p)
	_confirm.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var l := UITheme.label(tr("Return to the main menu?\nProgress since your last save will be lost."), 28, UITheme.INK, "serif", HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var no := UITheme.button(tr("CANCEL"), func(): _close_confirm(), 28, 240)
	h.add_child(no)
	h.add_child(UITheme.button(tr("YES, QUIT"), func():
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
