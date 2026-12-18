extends Control
## Kontrol sentuh: stick virtual di kiri (jalan), geser di kanan (lihat),
## tombol senter di pojok kanan bawah.

signal flashlight_pressed

const STICK_RADIUS := 110.0
const BUTTON_RADIUS := 60.0

var move_vector := Vector2.ZERO

var _look_accum := Vector2.ZERO
var _move_touch := -1
var _look_touch := -1
var _move_origin := Vector2.ZERO
var _move_pos := Vector2.ZERO
var _button_center := Vector2.ZERO
var _flashlight_on := true


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var vp := get_viewport_rect().size
	_button_center = vp - Vector2(130, 130)
	queue_redraw()


func set_flashlight_state(on: bool) -> void:
	_flashlight_on = on
	queue_redraw()


## Mengambil total geseran "lihat" sejak panggilan terakhir, lalu mereset.
func consume_look() -> Vector2:
	var d := _look_accum
	_look_accum = Vector2.ZERO
	return d


func _input(event: InputEvent) -> void:
	var vp := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.distance_to(_button_center) <= BUTTON_RADIUS * 1.3:
				flashlight_pressed.emit()
			elif touch.position.x < vp.x * 0.5 and _move_touch == -1:
				_move_touch = touch.index
				_move_origin = touch.position
				_move_pos = touch.position
			elif touch.position.x >= vp.x * 0.5 and _look_touch == -1:
				_look_touch = touch.index
		else:
			if touch.index == _move_touch:
				_move_touch = -1
				move_vector = Vector2.ZERO
			elif touch.index == _look_touch:
				_look_touch = -1
		queue_redraw()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _move_touch:
			_move_pos = drag.position
			move_vector = (_move_pos - _move_origin).limit_length(STICK_RADIUS) / STICK_RADIUS
		elif drag.index == _look_touch:
			_look_accum += drag.relative
		queue_redraw()


func _draw() -> void:
	# Tombol senter
	var fill := Color(0.85, 0.75, 0.45, 0.35) if _flashlight_on else Color(0.3, 0.3, 0.3, 0.3)
	draw_circle(_button_center, BUTTON_RADIUS, fill)
	draw_arc(_button_center, BUTTON_RADIUS, 0.0, TAU, 32, Color(1, 1, 1, 0.4), 3.0)
	# Stick virtual (hanya tampil saat disentuh)
	if _move_touch != -1:
		draw_circle(_move_origin, STICK_RADIUS, Color(1, 1, 1, 0.08))
		draw_arc(_move_origin, STICK_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.3), 3.0)
		var knob := _move_origin + (_move_pos - _move_origin).limit_length(STICK_RADIUS)
		draw_circle(knob, 38.0, Color(1, 1, 1, 0.3))
