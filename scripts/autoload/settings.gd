extends Node
## Persistent user settings (audio, controls, graphics, accessibility).

signal changed

const PATH := "user://settings.cfg"

var master_volume := 1.0
var music_volume := 0.8
var sfx_volume := 1.0
var sensitivity := 1.0
var brightness := 1.0
var quality := 1  # 0 = Rendah, 1 = Sedang, 2 = Tinggi
var vibration := true
var invert_y := false
var show_fps := false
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
	cfg.set_value("video", "subtitles", subtitles)
	cfg.set_value("meta", "first_run", first_run)
	cfg.save(PATH)


func apply() -> void:
	_set_bus("Master", master_volume)
	_set_bus("Music", music_volume)
	for b in ["SFX", "Voice", "Ambience"]:
		_set_bus(b, sfx_volume)
	var vp := get_viewport()
	if vp:
		match quality:
			0:
				vp.scaling_3d_scale = 0.6
				vp.msaa_3d = Viewport.MSAA_DISABLED
			1:
				vp.scaling_3d_scale = 0.8
				vp.msaa_3d = Viewport.MSAA_DISABLED
			_:
				vp.scaling_3d_scale = 1.0
				vp.msaa_3d = Viewport.MSAA_2X
	changed.emit()


func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(idx, linear <= 0.001)


## Light shadows are only worth their cost on higher settings.
func shadows_for(kind: String) -> bool:
	if kind == "flashlight":
		return quality >= 1
	return quality >= 2


func vibrate(ms: int) -> void:
	if vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
