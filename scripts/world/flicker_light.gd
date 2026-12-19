class_name FlickerLight
extends OmniLight3D
## Candle / bulb light with a personality. mode: candle | steady | broken | dead.
## The world culls by distance through `culled`; the director can kill lights.

var mode := "candle"
var base := 1.0
var culled := false
var glow: Node3D
var _t := 0.0
var _burst := 0.0
var _next := 3.0
var _dim := 1.0


func _ready() -> void:
	_t = randf() * 20.0
	_next = randf_range(2.0, 12.0)


func _process(delta: float) -> void:
	_t += delta
	var e := base
	match mode:
		"candle":
			e = base * (0.84 + 0.08 * sin(_t * 9.1) + 0.05 * sin(_t * 23.0 + 1.3) + 0.05 * sin(_t * 3.7))
		"steady":
			e = base * (0.97 + 0.03 * sin(_t * 40.0))
		"broken":
			_next -= delta
			if _burst > 0.0:
				_burst -= delta
				e = base * (1.0 if fmod(_t * 13.0, 1.0) > 0.4 else 0.05)
			else:
				e = 0.0
				if _next <= 0.0:
					_burst = randf_range(0.2, 1.4)
					_next = randf_range(5.0, 22.0)
					if not culled:
						Audio.play_3d("creak%d" % (randi() % 3 + 1), global_position, -30.0)
		"dead":
			e = 0.0
	e *= _dim
	var on := e > 0.002 and not culled
	if visible != on:
		visible = on
	if on:
		light_energy = e
	if glow:
		glow.visible = on
		if on:
			glow.scale = Vector3.ONE * clampf(e / maxf(base, 0.01), 0.3, 1.2)


func kill() -> void:
	mode = "dead"


func set_dim(v: float) -> void:
	_dim = v


func flicker_burst(t := 1.0) -> void:
	if mode == "broken":
		_burst = t
