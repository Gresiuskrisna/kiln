extends Control
## Ending: text slides (true or normal ending), stats, credits.

const TRUE_SLIDES := [
	"Fajar menyingsing di atas rumah Wiryodiningrat.",
	"Di tepi sumur tua, Raka menemukan Laras.\nKedinginan, ketakutan — tapi hidup.",
	"\"Kak... dia sudah ketemu anaknya, ya?\"",
	"Dari jendela lantai atas, seorang perempuan berkebaya putih menimang bayinya.\nIa tersenyum, lalu memudar bersama kabut pagi.",
	"Sejak malam itu, tidak ada lagi yang mendengar tawa dari rumah itu.",
]
const NORMAL_SLIDES := [
	"Hujan berhenti.\nDi tepi sumur tua, hanya ada sandal Laras dan setangkai melati.",
	"Dari dalam sumur terdengar senandung pelan...\n\"Nina bobo, oh nina bobo...\"",
	"Raka tidak pernah tahu seluruh kisah malam itu.",
	"Laras tidak pernah ditemukan.",
]

var _label: Label
var _skip := false
var _ready_for_menu := false


func _ready() -> void:
	get_tree().paused = false
	UITheme.full_rect(self)
	theme = UITheme.theme()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	UITheme.full_rect(bg)
	add_child(bg)
	_label = UITheme.label("", 40, UITheme.INK, "serif", HORIZONTAL_ALIGNMENT_CENTER)
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.size = Vector2(1100, 300)
	_label.position = Vector2(-550, -150)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.modulate.a = 0.0
	add_child(_label)
	Audio.stop_layers(2.0)
	Audio.music("ending_music", -6.0, 3.0)
	_run()


func _run() -> void:
	var true_end: bool = Game.state.get("true_ending", false)
	var slides: Array = TRUE_SLIDES if true_end else NORMAL_SLIDES
	await get_tree().create_timer(1.5).timeout
	for s in slides:
		await _slide(s, 4.5)
	await _slide("TAMAT" if true_end else "TAMAT?", 3.0, 96, "sc", Color(0.72, 0.13, 0.1))
	if not true_end:
		await _slide("Temukan ke-%d catatan untuk mengetahui kebenaran seluruhnya.\n(Kamu menemukan %d.)" % [Game.NOTES.size(), Game.notes_found()], 4.0, 30, "italic", UITheme.DIM)
	_show_stats(true_end)


func _slide(text: String, hold: float, size := 40, font := "serif", col := UITheme.INK) -> void:
	_label.text = text
	_label.add_theme_font_size_override("font_size", size)
	_label.add_theme_font_override("font", UITheme.font(font))
	_label.add_theme_color_override("font_color", col)
	_skip = false
	var tw := create_tween()
	tw.tween_property(_label, "modulate:a", 1.0, 1.2)
	await tw.finished
	var t := 0.0
	while t < hold and not _skip:
		await get_tree().process_frame
		t += get_process_delta_time()
	var tw2 := create_tween()
	tw2.tween_property(_label, "modulate:a", 0.0, 1.0)
	await tw2.finished


func _show_stats(true_end: bool) -> void:
	var t := int(float(Game.state.get("time", 0.0)))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.custom_minimum_size = Vector2(900, 0)
	v.position = Vector2(-450, -260)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 16)
	add_child(v)
	v.add_child(UITheme.label("TUNGKU", 80, Color(0.72, 0.13, 0.1), "sc", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UITheme.label("Akhir Sebenarnya" if true_end else "Akhir Biasa", 32, UITheme.GOLD, "italic", HORIZONTAL_ALIGNMENT_CENTER))
	var stats := "Waktu bermain: %d:%02d:%02d\nTertangkap: %d kali\nCatatan ditemukan: %d / %d" % [t / 3600, (t / 60) % 60, t % 60, int(Game.state.get("deaths", 0)), Game.notes_found(), Game.NOTES.size()]
	v.add_child(UITheme.label(stats, 30, UITheme.INK, "serif", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UITheme.label("Terima kasih sudah bermain.\nDibuat dengan Godot Engine. Font IM Fell English (OFL) dan Special Elite (Apache 2.0).", 22, UITheme.DIM, "italic", HORIZONTAL_ALIGNMENT_CENTER))
	var b := UITheme.button("KEMBALI KE MENU", _to_menu, 30, 400)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)
	v.modulate.a = 0.0
	create_tween().tween_property(v, "modulate:a", 1.0, 1.5)
	b.grab_focus.call_deferred()
	_ready_for_menu = true
	Game.delete_save()


func _to_menu() -> void:
	Audio.music("", 0.0, 2.0)
	Game.goto(Game.MENU_SCENE, 1.5)


func _input(event: InputEvent) -> void:
	if _ready_for_menu:
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
		_skip = true
