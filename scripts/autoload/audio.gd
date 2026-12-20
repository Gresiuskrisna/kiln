extends Node
## Sound bank, bus layout, one-shots (2D/3D), looping layers and music.

const LOOPS := ["amb_house", "amb_basement", "rain_outside", "rain_inside", "chase_loop", "tension_loop",
	"menu_music", "fire_loop", "radio_static", "clock_tick", "breath_heavy", "ghost_whisper_loop", "dread_drone"]

var _cache := {}
var _layers := {}
var _tweens := {}
var _targets := {}
var _music_name := ""
var _music_player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()


func _setup_buses() -> void:
	if AudioServer.get_bus_index("Room") >= 0:
		return
	var names := ["Room", "SFX", "Voice", "Ambience", "Music", "UI", "Far"]
	for n in names:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, n)
	_send("Room", "Master")
	_send("SFX", "Room")
	_send("Voice", "Room")
	_send("Far", "Room")
	_send("Ambience", "Master")
	_send("Music", "Master")
	_send("UI", "Master")
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.55
	rev.damping = 0.6
	rev.wet = 0.16
	rev.dry = 1.0
	rev.spread = 0.8
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Room"), rev)
	var muffle := AudioEffectLowPassFilter.new()
	muffle.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Room"), muffle)
	var far := AudioEffectLowPassFilter.new()
	far.cutoff_hz = 900.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Far"), far)
	var amb_lp := AudioEffectLowPassFilter.new()
	amb_lp.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Ambience"), amb_lp)


func _send(bus: String, to: String) -> void:
	AudioServer.set_bus_send(AudioServer.get_bus_index(bus), to)


## Basement = bigger, darker room reverb.
func set_room(kind: String) -> void:
	var rev := AudioServer.get_bus_effect(AudioServer.get_bus_index("Room"), 0) as AudioEffectReverb
	if rev == null:
		return
	match kind:
		"basement":
			rev.room_size = 0.8
			rev.wet = 0.28
			rev.damping = 0.4
		"outside":
			rev.room_size = 0.9
			rev.wet = 0.08
			rev.damping = 0.8
		_:
			rev.room_size = 0.55
			rev.wet = 0.16
			rev.damping = 0.6


## Muffle world sound (hiding, pause). 0 = clear, 1 = heavily muffled.
func set_muffle(amount: float) -> void:
	var f := lerpf(20000.0, 700.0, clampf(amount, 0.0, 1.0))
	for bus in ["Room", "Ambience"]:
		var fx := AudioServer.get_bus_effect(AudioServer.get_bus_index(bus), 1 if bus == "Room" else 0) as AudioEffectLowPassFilter
		if fx:
			fx.cutoff_hz = f


func stream(sound: String) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]
	var path := "res://audio/%s.ogg" % sound
	if not ResourceLoader.exists(path):
		push_warning("missing sound " + sound)
		return null
	var s: AudioStream = load(path)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = sound in LOOPS
	_cache[sound] = s
	return s


## Load every sound up front (a few MB), so none is read from storage the
## first time it plays in the middle of a scare.
func preload_all() -> void:
	for f in DirAccess.get_files_at("res://audio"):
		var fn := f.trim_suffix(".import").trim_suffix(".remap")
		if fn.ends_with(".ogg"):
			stream(fn.get_basename())


func play(sound: String, vol_db := 0.0, bus := "SFX", pitch := 1.0) -> AudioStreamPlayer:
	var s := stream(sound)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = vol_db
	p.bus = bus
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p


func play_3d(sound: String, pos: Vector3, vol_db := 0.0, parent: Node = null, unit := 3.0, max_dist := 30.0, bus := "SFX", pitch := 1.0) -> AudioStreamPlayer3D:
	var s := stream(sound)
	if s == null:
		return null
	var host: Node = parent
	if host == null:
		host = get_tree().current_scene
	if host == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = vol_db
	p.unit_size = unit
	p.max_distance = max_dist
	p.bus = bus
	p.pitch_scale = pitch
	p.attenuation_filter_cutoff_hz = 6000.0
	p.attenuation_filter_db = -18.0
	host.add_child(p)
	if parent == null:
		p.global_position = pos
	else:
		p.position = pos
	p.play()
	if not (sound in LOOPS):
		p.finished.connect(p.queue_free)
	return p


## Looping background layer with smooth volume control. target_db <= -60 stops it.
func layer(id: String, sound: String, target_db: float, fade := 1.5, bus := "Ambience") -> void:
	var p: AudioStreamPlayer = _layers.get(id)
	if p == null or not is_instance_valid(p):
		if target_db <= -59.0:
			return
		p = AudioStreamPlayer.new()
		p.bus = bus
		p.volume_db = -60.0
		add_child(p)
		_layers[id] = p
	var started := false
	if sound != "" and p.stream != stream(sound):
		p.stream = stream(sound)
		p.play()
		started = true
	elif not p.playing and target_db > -59.0 and p.stream != null:
		p.play()
		started = true
	var old: Tween = _tweens.get(id)
	var fading := old != null and old.is_valid()
	# Callers set their layers every frame: the same target again leaves the
	# fade under way alone (unless a quicker one is asked for) instead of
	# making a new tween each frame, which also never let a fade-out finish.
	var last: Vector2 = _targets.get(id, Vector2(999.0, 0.0))
	if not started and absf(last.x - target_db) < 0.25:
		if fading and fade >= last.y - 0.01:
			return
		if not fading and (not p.playing or absf(p.volume_db - target_db) < 0.25):
			return
	if fading:
		old.kill()
	var tw := create_tween()
	tw.tween_property(p, "volume_db", target_db, maxf(fade, 0.01))
	if target_db <= -59.0:
		tw.tween_callback(p.stop)
	_tweens[id] = tw
	_targets[id] = Vector2(target_db, fade)


func layer_volume(id: String) -> float:
	var p: AudioStreamPlayer = _layers.get(id)
	if p and is_instance_valid(p) and p.playing:
		return p.volume_db
	return -80.0


func stop_layers(fade := 1.0) -> void:
	for id in _layers.keys():
		var p: AudioStreamPlayer = _layers[id]
		if p and is_instance_valid(p) and p.playing:
			layer(id, "", -60.0, fade)


func music(sound: String, vol_db := -4.0, fade := 2.0) -> void:
	if sound == _music_name and _music_player and is_instance_valid(_music_player) and _music_player.playing:
		return
	if _music_player and is_instance_valid(_music_player):
		var old := _music_player
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -60.0, fade)
		tw.tween_callback(old.queue_free)
	_music_name = sound
	_music_player = null
	if sound == "":
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream(sound)
	p.bus = "Music"
	p.volume_db = -50.0
	add_child(p)
	p.play()
	create_tween().tween_property(p, "volume_db", vol_db, fade)
	_music_player = p


func ui(sound := "ui_click") -> void:
	play(sound, 0.0, "UI")
