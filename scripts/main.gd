extends Node3D
## Membangun seluruh level lewat kode: ruangan gelap, senter, baterai pickup.
## Tujuan prototipe ini: menguji pipeline build ke HP dan rasa gelap + senter.

const WALL_COLOR := Color(0.18, 0.16, 0.15)
const FLOOR_COLOR := Color(0.12, 0.10, 0.09)
const FURNITURE_COLOR := Color(0.22, 0.14, 0.09)

var _player: CharacterBody3D
var _battery_label: Label
var _hint_label: Label


func _ready() -> void:
	_build_environment()
	_build_level()
	_build_player()
	_build_hud()
	_spawn_battery(Vector3(8.0, 0.2, -5.0))
	_spawn_battery(Vector3(-8.5, 0.2, -5.5))


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.005, 0.005, 0.008)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.06, 0.07, 0.09)
	env.ambient_light_energy = 0.25
	env.fog_enabled = true
	env.fog_light_color = Color(0.015, 0.015, 0.02)
	env.fog_density = 0.06
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_level() -> void:
	# Lantai dan langit-langit: area 20 x 14, tinggi 3
	_box(Vector3(0, -0.1, 0), Vector3(20, 0.2, 14), FLOOR_COLOR)
	_box(Vector3(0, 3.1, 0), Vector3(20, 0.2, 14), WALL_COLOR)
	# Dinding luar
	_box(Vector3(0, 1.5, -7), Vector3(20, 3, 0.3), WALL_COLOR)
	_box(Vector3(0, 1.5, 7), Vector3(20, 3, 0.3), WALL_COLOR)
	_box(Vector3(-10, 1.5, 0), Vector3(0.3, 3, 14), WALL_COLOR)
	_box(Vector3(10, 1.5, 0), Vector3(0.3, 3, 14), WALL_COLOR)
	# Dinding pemisah #1 (x=-2), pintu di z -1..1
	_box(Vector3(-2, 1.5, -4), Vector3(0.3, 3, 6), WALL_COLOR)
	_box(Vector3(-2, 1.5, 4), Vector3(0.3, 3, 6), WALL_COLOR)
	_box(Vector3(-2, 2.5, 0), Vector3(0.3, 1, 2), WALL_COLOR)
	# Dinding pemisah #2 (x=5), pintu di z 3..5
	_box(Vector3(5, 1.5, -2), Vector3(0.3, 3, 10), WALL_COLOR)
	_box(Vector3(5, 1.5, 6), Vector3(0.3, 3, 2), WALL_COLOR)
	_box(Vector3(5, 2.5, 4), Vector3(0.3, 1, 2), WALL_COLOR)
	# Perabot
	_box(Vector3(-6, 0.4, -3), Vector3(2, 0.8, 1), FURNITURE_COLOR)  # meja
	_box(Vector3(-9, 1.0, 3), Vector3(1, 2, 2), FURNITURE_COLOR)  # lemari
	_box(Vector3(3, 0.3, -5), Vector3(2, 0.6, 1), FURNITURE_COLOR)  # ranjang
	_box(Vector3(7.5, 0.5, 2), Vector3(1, 1, 1), FURNITURE_COLOR)  # peti


func _box(pos: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	bm.material = mat
	mesh.mesh = bm
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	add_child(body)
	return body


func _build_player() -> void:
	_player = preload("res://scripts/player.gd").new()
	_player.position = Vector3(-7.0, 0.05, 3.0)
	add_child(_player)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var touch_hud: Control = preload("res://scripts/touch_hud.gd").new()
	layer.add_child(touch_hud)
	_player.touch_hud = touch_hud
	touch_hud.flashlight_pressed.connect(_player.toggle_flashlight)

	_battery_label = Label.new()
	_battery_label.position = Vector2(24, 18)
	_battery_label.add_theme_font_size_override("font_size", 28)
	_battery_label.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6, 0.85))
	layer.add_child(_battery_label)
	_player.battery_changed.connect(_on_battery_changed)
	_on_battery_changed(_player.battery)

	_hint_label = Label.new()
	_hint_label.text = "Cari baterai. Jangan sampai gelap."
	_hint_label.position = Vector2(24, 62)
	_hint_label.add_theme_font_size_override("font_size", 22)
	_hint_label.add_theme_color_override("font_color", Color(0.7, 0.2, 0.2, 0.9))
	layer.add_child(_hint_label)
	var tween := create_tween()
	tween.tween_interval(6.0)
	tween.tween_property(_hint_label, "modulate:a", 0.0, 2.0)


func _on_battery_changed(percent: float) -> void:
	_battery_label.text = "BATERAI %d%%" % int(round(percent))


func _spawn_battery(pos: Vector3) -> void:
	var area := Area3D.new()
	area.position = pos
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.7
	shape.shape = sphere
	area.add_child(shape)

	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.3, 0.12)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.8, 0.3)
	mat.emission_enabled = true
	mat.emission = Color(0.9, 0.7, 0.2)
	mat.emission_energy_multiplier = 0.6
	bm.material = mat
	mesh.mesh = bm
	area.add_child(mesh)

	area.body_entered.connect(func(body: Node3D) -> void:
		if body == _player:
			_player.add_battery(40.0)
			area.queue_free())
	add_child(area)
