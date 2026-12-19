extends Control
## Splash: a short headphone note, then the main menu. Tap to skip.

var _done := false


func _ready() -> void:
	UITheme.full_rect(self)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	UITheme.full_rect(bg)
	add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.custom_minimum_size = Vector2(900, 0)
	v.position = Vector2(-450, -90)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 18)
	add_child(v)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(900, 90)
	icon.draw.connect(func():
		var c := Vector2(450, 55)
		var col := Color(0.75, 0.72, 0.66)
		icon.draw_arc(c, 42, PI, TAU, 32, col, 5.0, true)
		icon.draw_rect(Rect2(c + Vector2(-50, -6), Vector2(18, 38)), col)
		icon.draw_rect(Rect2(c + Vector2(32, -6), Vector2(18, 38)), col))
	v.add_child(icon)
	v.add_child(UITheme.label("Gunakan headphone.", 34, UITheme.INK, "serif", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UITheme.label("Matikan lampu. Jangan bermain sendirian... atau justru bermainlah sendirian.", 24, UITheme.DIM, "italic", HORIZONTAL_ALIGNMENT_CENTER))
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 1.0)
	tw.tween_interval(2.2)
	tw.tween_callback(_next)


func _next() -> void:
	if _done:
		return
	_done = true
	Game.goto(Game.MENU_SCENE, 0.8)


func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
		_next()
