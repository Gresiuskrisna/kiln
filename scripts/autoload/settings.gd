extends Node
## Persistent user settings (audio, controls, graphics, accessibility).

signal changed

const PATH := "user://settings.cfg"

var master_volume := 1.0
var music_volume := 0.8
var sfx_volume := 1.0
var sensitivity := 1.0
var brightness := 1.0
var quality := 1  # 0 = Low, 1 = Medium, 2 = High, 3 = Ultra
var vibration := true
var invert_y := false
var show_fps := false
var fps_cap := 0  # 0 = 60, 1 = 30 (steadier, cooler phone)
var language := -1  # index into Lang.CODES; -1 = not chosen yet (the phone's)
var subtitles := true
var first_run := true


func _ready() -> void:
	load_settings()
	apply()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	master_volume = cfg.get_value("audio", "master", master_volume)
	music_volume = cfg.get_value("audio", "music", music_volume)
	sfx_volume = cfg.get_value("audio", "sfx", sfx_volume)
	sensitivity = cfg.get_value("controls", "sensitivity", sensitivity)
	invert_y = cfg.get_value("controls", "invert_y", invert_y)
	vibration = cfg.get_value("controls", "vibration", vibration)
	brightness = cfg.get_value("video", "brightness", brightness)
	quality = cfg.get_value("video", "quality", quality)
	show_fps = cfg.get_value("video", "show_fps", show_fps)
	fps_cap = cfg.get_value("video", "fps_cap", fps_cap)
	language = cfg.get_value("meta", "language", language)
	subtitles = cfg.get_value("video", "subtitles", subtitles)
	first_run = cfg.get_value("meta", "first_run", first_run)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("controls", "sensitivity", sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "vibration", vibration)
	cfg.set_value("video", "brightness", brightness)
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "show_fps", show_fps)
	cfg.set_value("video", "fps_cap", fps_cap)
	cfg.set_value("meta", "language", language)
	cfg.set_value("video", "subtitles", subtitles)
	cfg.set_value("meta", "first_run", first_run)
	cfg.save(PATH)


func apply() -> void:
	_set_bus("Master", master_volume)
	_set_bus("Music", music_volume)
	for b in ["SFX", "Voice", "Ambience"]:
		_set_bus(b, sfx_volume)
	quality = clampi(quality, 0, QUALITY_NAMES.size() - 1)
	var t: Dictionary = TIERS[quality]
	Engine.max_fps = fps_limit()
	var lc: String = Lang.CODES[lang_index()]
	if TranslationServer.get_locale() != lc:
		TranslationServer.set_locale(lc)
		Lang.changed.emit()
	var vp := get_viewport()
	if vp:
		vp.msaa_3d = t["msaa"]
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	# Restart dynamic resolution from this tier's starting scale.
	_scale = t["scale"]
	_ceiling = t["max"]
	_slow_t = 0.0
	_fast_t = 0.0
	_settle = 1.5
	_apply_scale()
	var sq: int = t["soft"]
	RenderingServer.positional_soft_shadow_filter_set_quality(sq)
	RenderingServer.directional_soft_shadow_filter_set_quality(sq)
	changed.emit()


## Per-tier rendering budget. scale/min/max: 3D resolution (dynamic between
## min and max), msaa, sharpen (post, only while the 3D view is scaled
## down), motes: dust in the flashlight beam, soft: shadow filter quality,
## lights: how many lamps and candles may shine at once, ca: the film's
## colour fringe at the screen edges (two extra full-screen samples).
## (The engine's glow is left off: the phone renderer works in low dynamic
## range, so it costs time and shows little; flames and bulbs carry their
## own glow sprites instead.)
const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra"]  # shown through tr()
const TIERS := [
	{"scale": 0.6, "min": 0.5, "max": 0.7, "msaa": Viewport.MSAA_DISABLED, "sharpen": 0.0, "motes": 0, "soft": RenderingServer.SHADOW_QUALITY_HARD, "lights": 3, "ca": 0.0},
	{"scale": 0.75, "min": 0.6, "max": 0.9, "msaa": Viewport.MSAA_DISABLED, "sharpen": 0.22, "motes": 40, "soft": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "lights": 4, "ca": 0.0},
	{"scale": 0.9, "min": 0.7, "max": 1.0, "msaa": Viewport.MSAA_2X, "sharpen": 0.28, "motes": 70, "soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "lights": 5, "ca": 0.0},
	{"scale": 1.0, "min": 0.8, "max": 1.0, "msaa": Viewport.MSAA_2X, "sharpen": 0.3, "motes": 110, "soft": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "lights": 6, "ca": 0.0012},
]


func lang_index() -> int:
	return language if language >= 0 and language < Lang.CODES.size() else Lang.system_default()


## A phone that runs hot slows itself down after a while; a steady 30 keeps
## it cool and smooth.
func fps_limit() -> int:
	return 30 if fps_cap == 1 else 60


func tier() -> Dictionary:
	return TIERS[clampi(quality, 0, TIERS.size() - 1)]


# ------------------------------------------------------- dynamic resolution
## The 3D view renders between the tier's min and max scale: it creeps up
## while frames come at the display's full rate and steps down when they
## lag, so strong phones get a sharper picture and weak ones stay smooth.
## The UI always renders at full resolution.
var dynamic_active := false  # set by the game while the 3D world runs
var _scale := 0.8
var _ceiling := 0.95
var _slow_t := 0.0
var _fast_t := 0.0
var _settle := 1.5
var _avg_dt := 1.0 / 60.0


func _process(delta: float) -> void:
	if not dynamic_active or get_tree().paused:
		return
	_avg_dt = lerpf(_avg_dt, delta, 0.05)
	if _settle > 0.0:
		_settle -= delta
		return
	var t: Dictionary = tier()
	var refresh := maxf(DisplayServer.screen_get_refresh_rate(), 30.0)
	var target := minf(refresh, float(fps_limit()))
	var fps := 1.0 / maxf(_avg_dt, 0.001)
	if fps < target * 0.78:
		_slow_t += delta
		_fast_t = 0.0
	elif fps > target * 0.95:
		_fast_t += delta
		_slow_t = 0.0
	else:
		_slow_t = maxf(_slow_t - delta, 0.0)
		_fast_t = maxf(_fast_t - delta, 0.0)
	if _slow_t > 1.5 and _scale > float(t["min"]) + 0.001:
		# Remember that the step above was too much for this device.
		_ceiling = maxf(float(t["min"]), minf(_ceiling, _scale - 0.05))
		_scale = maxf(float(t["min"]), _scale - 0.05)
		_after_change()
	elif _fast_t > 4.0 and _scale < _ceiling - 0.001:
		_scale = minf(_ceiling, _scale + 0.05)
		_after_change()


func _after_change() -> void:
	_slow_t = 0.0
	_fast_t = 0.0
	_settle = 1.0
	_apply_scale()


func _apply_scale() -> void:
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = _scale


func render_scale() -> float:
	return _scale


func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(idx, linear <= 0.001)


## Light shadows are only worth their cost on higher settings.
func shadows_for(kind: String) -> bool:
	if kind == "flashlight":
		return quality >= 1
	return quality >= 3


func vibrate(ms: int) -> void:
	if vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
