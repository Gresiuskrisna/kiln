class_name Door
extends Node3D
## Hinged door (single, double or iron). Swings away from whoever opens it.
## Collision (layer 2) only while fully closed; navigation ignores doors.

const OPEN_ANGLE := 1.75

var id := ""
var kind := "door"
var lock := ""
var width := 1.2
var height := 2.2
var is_open := false
var ext := false
var angle := 0.0
var target := 0.0
var speed := 2.2
var area: Interactable
var _hinges: Array[Node3D] = []
var _signs: Array[float] = []
var _shape: CollisionShape3D
var _last_sound := 0.0


func setup(d: Dictionary) -> void:
	id = d["id"]
	kind = d["kind"]
	lock = d.get("lock", "")
	width = d["w"]
	ext = d.get("ext", false)
	height = HouseBuilder.DOOR_H[kind]
	name = "Door_" + id
	var y0: float = HouseData.FLOOR_Y[d["f"]]
	position = Vector3(d["x"], y0, d["z"])
	rotation.y = 0.0 if d["axis"] == "x" else -PI * 0.5
	if Game.is_unlocked(id):
		lock = ""
	if kind == "double":
		_add_panel(Vector3(-width * 0.5, 0, 0), width * 0.5, false, 1.0)
		_add_panel(Vector3(width * 0.5, 0, 0), width * 0.5, true, -1.0)
	else:
		_add_panel(Vector3(-width * 0.5, 0, 0), width, false, 1.0)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 2
	body.collision_mask = 0
	add_child(body)
	_shape = CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(width, height, 0.12)
	_shape.shape = sh
	_shape.position = Vector3(0, height * 0.5, 0)
	body.add_child(_shape)
	area = Interactable.new()
	area.name = "Area"
	area.kind = "door"
	area.target = self
	area.add_box(Vector3(width, height, 0.42), Vector3(0, height * 0.5, 0))
	add_child(area)
	add_to_group("doors")


func _add_panel(hinge_pos: Vector3, pw: float, flip: bool, sgn: float) -> void:
	var h := Node3D.new()
	h.position = hinge_pos
	add_child(h)
	var mi := MeshInstance3D.new()
	mi.mesh = _panel_mesh(pw, height - 0.01, flip)
	h.add_child(mi)
	_hinges.append(h)
	_signs.append(sgn)


func _panel_mesh(pw: float, ph: float, flip: bool) -> ArrayMesh:
	var k := MeshKit.new()
	k.bevel = 0.008
	var sx := -1.0 if flip else 1.0
	var cx := sx * pw * 0.5
	if kind == "iron":
		k.color = Color(0.32, 0.3, 0.28)
		if id == "cell":
			k.box("iron", Vector3(cx, 0.05, 0), Vector3(pw, 0.08, 0.06))
			k.box("iron", Vector3(cx, ph - 0.05, 0), Vector3(pw, 0.08, 0.06))
			k.box("iron", Vector3(cx, ph * 0.5, 0), Vector3(pw, 0.06, 0.06))
			k.box("iron", Vector3(sx * 0.03, ph * 0.5, 0), Vector3(0.06, ph, 0.06))
			k.box("iron", Vector3(sx * (pw - 0.03), ph * 0.5, 0), Vector3(0.06, ph, 0.06))
			var n := int(pw / 0.12)
			for i in n:
				var bx := sx * (0.09 + i * (pw - 0.12) / maxf(n - 1, 1))
				k.rod("iron", Vector3(bx, 0.05, 0), Vector3(bx, ph - 0.05, 0), 0.014, 5)
		else:
			k.box("metal_rust", Vector3(cx, ph * 0.5, 0), Vector3(pw - 0.01, ph, 0.07))
			for ry in [0.15, ph * 0.5, ph - 0.15]:
				k.box("iron", Vector3(cx, ry, 0), Vector3(pw - 0.02, 0.08, 0.09))
				for i in 5:
					k.sphere("iron", Vector3(sx * (0.1 + i * (pw - 0.2) / 4.0), ry, 0.048), 0.014, 3, 6)
					k.sphere("iron", Vector3(sx * (0.1 + i * (pw - 0.2) / 4.0), ry, -0.048), 0.014, 3, 6)
		k.color = Color.WHITE
		k.box("iron", Vector3(sx * (pw - 0.1), 1.05, 0.06), Vector3(0.06, 0.2, 0.05))
		if lock != "" and HouseData.LOCK_COLORS.has(lock):
			k.color = HouseData.LOCK_COLORS[lock]
			k.disc("plain", Vector3(sx * (pw - 0.1), 1.25, 0.075), 0.035, Vector3.BACK, 8)
			k.disc("plain", Vector3(sx * (pw - 0.1), 1.25, -0.075), 0.035, Vector3.FORWARD, 8)
			k.color = Color.WHITE
		return k.to_mesh()
	var dark := Color(0.5, 0.42, 0.37) if not ext else Color(0.38, 0.3, 0.26)
	k.color = dark
	k.box("wood_dark", Vector3(cx, ph * 0.5, 0), Vector3(pw - 0.01, ph, 0.05))
	k.color = dark.lightened(0.1)
	var pw2 := pw * 0.68
	for zs in [-1.0, 1.0]:
		k.box("wood_dark", Vector3(cx, ph * 0.72, zs * 0.03), Vector3(pw2, ph * 0.36, 0.014))
		k.box("wood_dark", Vector3(cx, ph * 0.27, zs * 0.03), Vector3(pw2, ph * 0.36, 0.014))
	k.color = Color.WHITE
	var kx := sx * (pw - 0.08)
	if kind == "double":
		kx = sx * (pw - 0.06)
	for zs2 in [-1.0, 1.0]:
		k.sphere("brass", Vector3(kx, 1.0, zs2 * 0.06), 0.028, 4, 8)
		k.box("brass", Vector3(kx, 0.97, zs2 * 0.03), Vector3(0.05, 0.14, 0.012))
	if lock != "" and HouseData.LOCK_COLORS.has(lock):
		var c: Color = HouseData.LOCK_COLORS[lock]
		k.color = c
		for zs3 in [-1.0, 1.0]:
			var p := Vector3(cx, ph * 0.72, zs3 * 0.04)
			for i in 5:
				var a := i * TAU / 5.0
				k.box("plain", p + Vector3(cos(a) * 0.05, sin(a) * 0.05, 0), Vector3(0.05, 0.05, 0.01))
			k.color = Color(0.85, 0.7, 0.25)
			k.box("plain", p + Vector3(0, 0, zs3 * 0.006), Vector3(0.035, 0.035, 0.01))
			k.color = c
		k.color = Color.WHITE
	return k.to_mesh()


func _process(delta: float) -> void:
	if is_equal_approx(angle, target):
		return
	angle = move_toward(angle, target, speed * delta)
	for i in _hinges.size():
		_hinges[i].rotation.y = angle * _signs[i]
	if is_equal_approx(angle, target) and absf(target) < 0.001:
		_shape.set_deferred("disabled", false)
		is_open = false


# ---------------------------------------------------------------- player API
func prompt() -> String:
	if lock != "":
		if HouseData.LOCK_KEYS.has(lock) and Game.has_item(HouseData.LOCK_KEYS[lock]):
			return tr("Unlock with %s") % tr(Game.ITEMS[HouseData.LOCK_KEYS[lock]]["name"])
		return tr("Locked")
	return tr("Close the door") if is_open else tr("Open the door")


func action_label() -> String:
	if lock != "":
		if HouseData.LOCK_KEYS.has(lock) and Game.has_item(HouseData.LOCK_KEYS[lock]):
			return tr("UNLOCK")
		return tr("EXAMINE")
	return tr("CLOSE") if is_open else tr("OPEN")


func locked_text() -> String:
	match lock:
		"front":
			return tr(Game.INSPECT["front_door"])
		"back":
			return tr(Game.INSPECT["back_door"])
		"tungku":
			return tr("A rusted iron door with a heavy padlock. The keyhole is black with soot.")
	if HouseData.LOCK_TEXT.has(lock):
		return tr(HouseData.LOCK_TEXT[lock])
	return tr("Locked.")


func interact(player: Node3D) -> void:
	if lock != "":
		if HouseData.LOCK_KEYS.has(lock) and Game.has_item(HouseData.LOCK_KEYS[lock]):
			var key: String = HouseData.LOCK_KEYS[lock]
			Game.unlock(id)
			lock = ""
			Audio.play_3d("door_unlock", global_position + Vector3(0, 1, 0), -2.0)
			Game.toast.emit(tr("Unlocked: %s") % tr(Game.ITEMS[key]["name"]), Game.ITEMS[key]["icon"])
			Game.make_noise(global_position, 5.0)
			await get_tree().create_timer(0.45).timeout
			open_from(player.global_position)
		else:
			_rattle()
			Game.subtitle.emit(locked_text(), 3.0)
		return
	if is_open:
		close()
	else:
		open_from(player.global_position)


func _rattle() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_sound < 0.4:
		return
	_last_sound = now
	Audio.play_3d("door_locked", global_position + Vector3(0, 1, 0), -3.0, null, 3.0, 25.0, "SFX", 0.7 if kind == "iron" else 1.0)
	Game.make_noise(global_position, 6.0)
	Settings.vibrate(30)


func open_from(from: Vector3, fast := false, silent := false) -> void:
	if lock != "":
		return
	var lp := to_local(from)
	var dir := 1.0 if lp.z > 0.0 else -1.0
	target = OPEN_ANGLE * dir
	speed = 6.0 if fast else 2.2
	is_open = true
	_shape.set_deferred("disabled", true)
	get_tree().call_group("world", "on_door_changed")
	if not silent:
		var snd := "door_slam" if fast else "door_open"
		Audio.play_3d(snd, global_position + Vector3(0, 1.2, 0), -2.0 if fast else -5.0, null, 3.0, 28.0, "SFX", randf_range(0.85, 1.05) * (0.7 if kind == "iron" else 1.0))
		Game.make_noise(global_position, 14.0 if fast else 6.0)


func close(slam := false, silent := false) -> void:
	if not is_open and absf(angle) < 0.01:
		return
	target = 0.0
	speed = 7.0 if slam else 2.4
	if not silent:
		Audio.play_3d("door_slam" if slam else "door_close", global_position + Vector3(0, 1.2, 0), 0.0 if slam else -5.0, null, 3.0, 30.0, "SFX", 0.7 if kind == "iron" else 1.0)
		Game.make_noise(global_position, 16.0 if slam else 6.0)


## Snap to a state without animation (loading saves / setup).
func set_open_instant(open: bool, toward_neg_z := true) -> void:
	is_open = open
	target = (OPEN_ANGLE * (1.0 if toward_neg_z else -1.0)) if open else 0.0
	angle = target
	for i in _hinges.size():
		_hinges[i].rotation.y = angle * _signs[i]
	_shape.disabled = open
	if is_inside_tree():
		get_tree().call_group("world", "on_door_changed")


func is_closed() -> bool:
	return absf(angle) < 0.05 and not is_open


func lock_with(l: String) -> void:
	lock = l
