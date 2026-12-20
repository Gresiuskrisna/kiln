class_name NoteReader
extends Control
## A found document on old paper. Typewriter font for Laras's notes.

signal closed

var note_id := ""


func _ready() -> void:
	UITheme.full_rect(self)
	theme = UITheme.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UITheme.dim_bg(0.86))
	var n: Dictionary = Game.NOTES[note_id]
	var typed: bool = n.get("font", "serif") == "type"
	var paper := Panel.new()
	var sb := StyleBoxTexture.new()
	sb.texture = load("res://textures/paper.png")
	sb.texture_margin_left = 40
	sb.texture_margin_right = 40
	sb.texture_margin_top = 40
	sb.texture_margin_bottom = 40
	sb.modulate_color = Color(1.0, 0.97, 0.9) if not typed else Color(0.96, 0.96, 0.98)
	paper.add_theme_stylebox_override("panel", sb)
	paper.custom_minimum_size = Vector2(780, 566)
	UITheme.center(paper, Vector2(0, -38))
	paper.rotation = randf_range(-0.012, 0.012)
	paper.pivot_offset = Vector2(390, 283)
	add_child(paper)
	var margin := MarginContainer.new()
	UITheme.full_rect(margin)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 70)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 40)
	paper.add_child(margin)
	var v := VBoxContainer.new()
	margin.add_child(v)
	var ink := Color(0.13, 0.1, 0.08)
	var title := UITheme.label(tr(n["title"]), 34, Color(0.32, 0.06, 0.04), "type" if typed else "sc", HORIZONTAL_ALIGNMENT_CENTER)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 10)
	v.add_child(sep)
	# A ScrollContainer, not RichTextLabel's own scrolling, so a finger can
	# drag the text on a phone.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# ink-dark scroll bar: the menu's pale one disappears on the paper
	var bar := scroll.get_v_scroll_bar()
	var grab := UITheme.box(Color(0.24, 0.16, 0.1, 0.6), Color(0, 0, 0, 0), 0, 4, 0)
	bar.add_theme_stylebox_override("scroll", UITheme.box(Color(0.2, 0.12, 0.06, 0.12), Color(0, 0, 0, 0), 0, 4, 0))
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(st, grab)
	bar.custom_minimum_size.x = 10
	v.add_child(scroll)
	var body := Label.new()
	body.text = tr(n["text"])
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_font_override("font", UITheme.font("type" if typed else "serif"))
	body.add_theme_font_size_override("font_size", 25 if typed else 29)
	body.add_theme_color_override("font_color", ink)
	body.add_theme_constant_override("line_spacing", 4)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(body)
	var close_b := UITheme.button(tr("CLOSE"), close, 28, 240)
	close_b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	close_b.grow_horizontal = Control.GROW_DIRECTION_BOTH
	close_b.offset_left = 0
	close_b.offset_right = 0
	close_b.offset_top = -86
	close_b.offset_bottom = -22
	add_child(close_b)
	close_b.grab_focus.call_deferred()
	var found := UITheme.label(tr("Note %d / %d") % [Game.notes_found(), Game.NOTES.size()], 22, UITheme.DIM, "italic")
	found.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	found.position = Vector2(-260, 24)
	found.size = Vector2(230, 30)
	found.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(found)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func close() -> void:
	Audio.play("paper", -10.0, "UI", 1.2)
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()

