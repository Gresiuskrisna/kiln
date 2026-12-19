class_name UITheme
extends RefCounted
## Fonts, colours and small widget builders shared by every menu.

const INK := Color(0.88, 0.85, 0.78)
const DIM := Color(0.62, 0.6, 0.55)
const ACCENT := Color(0.78, 0.18, 0.14)
const GOLD := Color(0.85, 0.7, 0.42)
const BG := Color(0.03, 0.03, 0.035, 0.92)

static var _fonts := {}
static var _theme: Theme


static func font(kind := "serif") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var path := "res://fonts/IMFellEnglish-Regular.ttf"
	match kind:
		"italic":
			path = "res://fonts/IMFellEnglish-Italic.ttf"
		"sc":
			path = "res://fonts/IMFellEnglishSC-Regular.ttf"
		"type":
			path = "res://fonts/SpecialElite-Regular.ttf"
	var f: Font = load(path)
	_fonts[kind] = f
	return f


static func box(bg: Color, border := Color(0, 0, 0, 0), bw := 0, radius := 6, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.anti_aliasing = true
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font("serif")
	t.default_font_size = 28
	t.set_color("font_color", "Label", INK)
	# buttons
	var normal := box(Color(0.07, 0.065, 0.06, 0.82), Color(0.85, 0.78, 0.65, 0.22), 1, 4, 18)
	var hover := box(Color(0.16, 0.12, 0.1, 0.9), Color(0.9, 0.75, 0.55, 0.55), 1, 4, 18)
	var pressed := box(Color(0.3, 0.08, 0.06, 0.95), Color(0.95, 0.5, 0.4, 0.7), 1, 4, 18)
	var disabled := box(Color(0.05, 0.05, 0.05, 0.6), Color(0.5, 0.5, 0.5, 0.15), 1, 4, 18)
	var focus := box(Color(0, 0, 0, 0), Color(0.95, 0.8, 0.55, 0.7), 2, 4, 18)
	for cls in ["Button"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, pressed)
		t.set_stylebox("disabled", cls, disabled)
		t.set_stylebox("focus", cls, focus)
		t.set_color("font_color", cls, INK)
		t.set_color("font_hover_color", cls, Color(1, 0.95, 0.85))
		t.set_color("font_pressed_color", cls, Color(1, 0.9, 0.85))
		t.set_color("font_focus_color", cls, Color(1, 0.95, 0.85))
		t.set_color("font_disabled_color", cls, Color(0.5, 0.48, 0.45))
		t.set_font_size("font_size", cls, 30)
	# panels
	t.set_stylebox("panel", "Panel", box(BG, Color(0.85, 0.78, 0.65, 0.18), 1, 8))
	t.set_stylebox("panel", "PanelContainer", box(BG, Color(0.85, 0.78, 0.65, 0.18), 1, 8, 24))
	# sliders
	var line := box(Color(0.3, 0.28, 0.25, 0.9), Color(0, 0, 0, 0), 0, 3, 0)
	line.content_margin_top = 4
	line.content_margin_bottom = 4
	var fill := box(Color(0.72, 0.2, 0.15, 0.95), Color(0, 0, 0, 0), 0, 3, 0)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", line)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _dot_tex(30, Color(0.92, 0.88, 0.8)))
	t.set_icon("grabber_highlight", "HSlider", _dot_tex(34, Color(1, 0.95, 0.88)))
	# scroll
	var sb := box(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 0, 4, 0)
	var grab := box(Color(0.85, 0.78, 0.65, 0.35), Color(0, 0, 0, 0), 0, 4, 0)
	t.set_stylebox("scroll", "VScrollBar", sb)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	t.set_constant("separation", "VBoxContainer", 12)
	t.set_constant("separation", "HBoxContainer", 12)
	_theme = t
	return t


static func _dot_tex(size: int, c: Color) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r := size * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			var a := clampf(r - 1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	return ImageTexture.create_from_image(img)


static func label(text: String, size := 28, color := INK, kind := "serif", align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func shadow(l: Label, size := 2) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", size)
	l.add_theme_constant_override("shadow_offset_y", size)
	l.add_theme_constant_override("shadow_outline_size", size * 2)
	return l


static func button(text: String, cb: Callable, size := 30, min_w := 360.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 64)
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func():
		Audio.ui("ui_click")
		cb.call())
	b.mouse_entered.connect(func(): Audio.ui("ui_hover"))
	return b


static func full_rect(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0
	return c


## Centres `c` in its parent at whatever size it ends up (its minimum size),
## moved by `shift`: a zero-size rect at the centre that grows both ways.
## (Setting `position` before a node is in the tree leaves its size at zero,
## and growing both ways from there shifts it by half its width.)
static func center(c: Control, shift := Vector2.ZERO) -> Control:
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.offset_left = shift.x
	c.offset_right = shift.x
	c.offset_top = shift.y
	c.offset_bottom = shift.y
	return c


static func dim_bg(alpha := 0.75) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, alpha)
	full_rect(r)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r
