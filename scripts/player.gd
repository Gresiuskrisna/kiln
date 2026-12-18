extends CharacterBody3D
## Pemain first-person: kontrol sentuh (HP) dan keyboard+mouse (tes di PC).
## Senter punya baterai yang terkuras; saat hampir habis, cahayanya berkedip.

signal battery_changed(percent: float)

const WALK_SPEED := 2.6
const SPRINT_SPEED := 4.8
const GRAVITY := 20.0
const MOUSE_SENS := 0.0025
const TOUCH_SENS := 0.0045
const BATTERY_DRAIN := 1.2  # persen per detik saat senter menyala
const BASE_ENERGY := 3.0

var touch_hud: Control  # diisi oleh main.gd
var battery := 100.0
var flashlight_on := true

var _head: Node3D
var _flashlight: SpotLight3D
var _flicker_time := 0.0


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)

	_head = Node3D.new()
	_head.position.y = 1.55
	add_child(_head)

	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.current = true
	_head.add_child(cam)

	_flashlight = SpotLight3D.new()
	_flashlight.spot_range = 14.0
	_flashlight.spot_angle = 32.0
	_flashlight.spot_attenuation = 0.8
	_flashlight.light_energy = BASE_ENERGY
	_flashlight.shadow_enabled = true
	_head.add_child(_flashlight)


func toggle_flashlight() -> void:
	if battery <= 0.0:
		return
	flashlight_on = not flashlight_on
	if touch_hud:
		touch_hud.set_flashlight_state(flashlight_on)


func add_battery(amount: float) -> void:
	battery = minf(100.0, battery + amount)
	battery_changed.emit(battery)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative * MOUSE_SENS)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F:
			toggle_flashlight()
		elif event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _look(delta_angle: Vector2) -> void:
	rotate_y(-delta_angle.x)
	_head.rotation.x = clampf(_head.rotation.x - delta_angle.y, -1.45, 1.45)


func _process(delta: float) -> void:
	# Baterai & senter
	if flashlight_on:
		battery = maxf(0.0, battery - BATTERY_DRAIN * delta)
		battery_changed.emit(battery)
		if battery <= 0.0:
			flashlight_on = false
			if touch_hud:
				touch_hud.set_flashlight_state(false)
	var energy := BASE_ENERGY if flashlight_on else 0.0
	if flashlight_on and battery < 20.0:
		_flicker_time += delta
		# Berkedip makin sering saat baterai makin tipis
		var chance := remap(battery, 20.0, 0.0, 0.02, 0.35)
		if randf() < chance:
			energy *= randf_range(0.0, 0.5)
	_flashlight.light_energy = energy


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if touch_hud:
		input = touch_hud.move_vector
	input += Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	input = input.limit_length(1.0)

	var speed := SPRINT_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED
	var dir := transform.basis * Vector3(input.x, 0.0, input.y)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if touch_hud:
		_look(touch_hud.consume_look() * TOUCH_SENS)
