class_name TouchControls
extends Control
## Multitouch controls: floating joystick (left), look by dragging (right),
## round drawn buttons. Handled in _input so several fingers work at once.

const JOY_R := 95.0
const LOOK_K := 0.0042

var player: Player
var hud: Node
var _joy_index := -1
var _joy_origin := Vector2.ZERO
var _joy_pos := Vector2.ZERO
var _look_index := -1
var _btn_touch := {}
var _held := {}
var _flash := {}
var _font: Font
var _font_b: Font


func _ready() -> void:
	UITheme.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UITheme.font("sc")
	_font_b = UITheme.font("serif")


func _buttons() -> Array:
	var w := size.x
	var h := size.y
	var out := []
	var hiding := player.is_hiding
	var tgt := player.target != null and not player.controls_locked
	if tgt or hiding:
		var lab: String = tr("LEAVE") if hiding else player.target.get_action()
		out.append({"id": "interact", "p": Vector2(w - 265, h - 285), "r": 82.0, "t": lab, "hi": true})
	if hiding:
		out.append({"id": "breath", "p": Vector2(w - 125, h - 135), "r": 76.0, "t": tr("HOLD\nBREATH"), "hi": player.holding_breath})
	else:
		out.append({"id": "sprint", "p": Vector2(w - 125, h - 135), "r": 72.0, "t": tr("RUN"), "hi": player.sprinting})
		out.append({"id": "crouch", "p": Vector2(w - 290, h - 100), "r": 56.0, "t": tr("CROUCH"), "hi": player.crouching})
	out.append({"id": "light", "p": Vector2(w - 100, h - 320), "r": 54.0, "t": tr("LIGHT"), "hi": player.flashlight_on})
	if Game.has_item("camera"):
		out.append({"id": "cam", "p": Vector2(w - 100, h - 452), "r": 54.0, "t": tr("CAMERA"), "hi": player.nv_on})
	out.append({"id": "pause", "p": Vector2(w - 62, 58), "r": 40.0, "t": "II", "hi": false})
	out.append({"id": "bag", "p": Vector2(w - 162, 58), "r": 40.0, "t": tr("BAG"), "hi": false})
	return out


func _button_at(pos: Vector2) -> String:
	for b in _buttons():
		if pos.distance_to(b["p"]) <= b["r"] * 1.12:
			return b["id"]
	return ""


func reset() -> void:
	_joy_index = -1
	_look_index = -1
	_btn_touch.clear()
	for id in _held.keys():
		_release(id)
	_held.clear()
	if player:
		player.touch_move = Vector2.ZERO
		player.sprint_input = false
		player.breath_input = false
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED or what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset()


func _input(event: InputEvent) -> void:
	if not visible or player == null or player.dead:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			var b := _button_at(e.position)
			if b != "":
				_btn_touch[e.index] = b
				_press(b)
			elif e.position.x < size.x * 0.42 and e.position.y > size.y * 0.2 and _joy_index == -1:
				_joy_index = e.index
				_joy_origin = e.position
				_joy_pos = e.position
			elif _look_index == -1:
				_look_index = e.index
		else:
			if _btn_touch.has(e.index):
				_release(_btn_touch[e.index])
				_btn_touch.erase(e.index)
			if e.index == _joy_index:
				_joy_index = -1
				player.touch_move = Vector2.ZERO
				if _held.has("joy_sprint"):
					_held.erase("joy_sprint")
					player.sprint_input = _held.has("sprint")
			if e.index == _look_index:
				_look_index = -1
		queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _joy_index:
			_joy_pos = d.position
			var off := _joy_pos - _joy_origin
			# Push far forward to run without the button.
			var run := off.y < -JOY_R * 1.35 and absf(off.x) < JOY_R
			if off.length() > JOY_R * 1.5:
				_joy_origin = _joy_pos - off.normalized() * JOY_R * 1.5
				off = _joy_pos - _joy_origin
			var v := off / JOY_R
			if v.length() > 1.0:
				v = v.normalized()
			player.touch_move = v
			if run and not _held.has("joy_sprint"):
				_held["joy_sprint"] = true
				player.sprint_input = true
			elif not run and _held.has("joy_sprint"):
				_held.erase("joy_sprint")
				player.sprint_input = _held.has("sprint")
			queue_redraw()
		elif d.index == _look_index or (_btn_touch.has(d.index) and _btn_touch[d.index] in ["sprint", "breath", "crouch"]):
			player.add_look(d.relative * LOOK_K)


func _press(id: String) -> void:
	_held[id] = true
	_flash[id] = 1.0
	Settings.vibrate(12)
	match id:
		"interact":
			player.interact()
		"sprint":
			player.sprint_input = true
		"breath":
			player.breath_input = true
		"crouch":
			player.toggle_crouch()
		"light":
			player.toggle_flashlight()
		"cam":
			player.toggle_nv()
		"pause":
			hud.open_pause()
		"bag":
			hud.open_inventory()


func _release(id: String) -> void:
	_held.erase(id)
	match id:
		"sprint":
			player.sprint_input = _held.has("joy_sprint")
		"breath":
			player.breath_input = false


func _process(delta: float) -> void:
	for k in _flash.keys():
		_flash[k] = maxf(0.0, _flash[k] - delta * 4.0)
	queue_redraw()


func _draw() -> void:
	if player == null:
		return
	# joystick
	var jo := _joy_origin if _joy_index != -1 else Vector2(200, size.y - 190)
	var active := _joy_index != -1
	draw_circle(jo, JOY_R, Color(0, 0, 0, 0.22 if active else 0.12))
	draw_arc(jo, JOY_R, 0, TAU, 48, Color(0.9, 0.86, 0.78, 0.35 if active else 0.16), 2.0, true)
	var kp := jo
	if active:
		var off := _joy_pos - _joy_origin
		kp = jo + off.limit_length(JOY_R)
	draw_circle(kp, 44, Color(0.9, 0.86, 0.78, 0.32 if active else 0.12))
	if active and _held.has("joy_sprint"):
		draw_string(_font, jo + Vector2(-40, -JOY_R - 18), tr("RUN"), HORIZONTAL_ALIGNMENT_CENTER, 80, 22, Color(1, 0.85, 0.7, 0.8))
	# buttons
	for b in _buttons():
		var p: Vector2 = b["p"]
		var r: float = b["r"]
		var hi: bool = b["hi"]
		var held := _held.has(b["id"])
		var fl: float = _flash.get(b["id"], 0.0)
		var fill := Color(0.05, 0.04, 0.04, 0.42)
		if hi:
			fill = Color(0.42, 0.1, 0.07, 0.5)
		if held:
			fill = fill.lightened(0.2)
		draw_circle(p, r, fill)
		draw_arc(p, r, 0, TAU, 48, Color(0.92, 0.86, 0.76, 0.42 + fl * 0.5), 2.0 + fl * 2.0, true)
		var t: String = b["t"]
		var fs := 22 if r >= 70 else (18 if r >= 50 else 22)
		if b["id"] == "interact":
			fs = 24
		var lines := t.split("\n")
		var lh := fs + 2
		var y0 := p.y - (lines.size() - 1) * lh * 0.5 + fs * 0.35
		for i in lines.size():
			draw_string(_font, Vector2(p.x - r, y0 + i * lh), lines[i], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(0.95, 0.92, 0.86, 0.92))
