class_name InventoryPanel
extends Control
## Bag: items (with descriptions, batteries can be used) and found notes.

signal closed
signal open_note(id: String)

var _tab := "items"
var _content: Control
var _detail_title: Label
var _detail_text: Label
var _detail_icon: TextureRect
var _use_btn: Button
var _selected := ""
var _tab_btns := {}


func _ready() -> void:
	UITheme.full_rect(self)
	theme = UITheme.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UITheme.dim_bg(0.84))
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(1080, 620)
	panel.position = Vector2(-540, -310)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	for t in [["items", "BARANG"], ["notes", "CATATAN"]]:
		var b := Button.new()
		b.text = t[1]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(220, 58)
		var id: String = t[0]
		b.pressed.connect(func():
			Audio.ui("ui_click")
			_show(id))
		top.add_child(b)
		_tab_btns[id] = b
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var stats := UITheme.label("Catatan ditemukan: %d / %d" % [Game.notes_found(), Game.NOTES.size()], 24, UITheme.DIM, "italic")
	stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(stats)
	var x := UITheme.button("TUTUP", close, 26, 170)
	top.add_child(x)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	v.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(detail)
	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(150, 150)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail.add_child(_detail_icon)
	_detail_title = UITheme.label("", 34, UITheme.GOLD, "sc")
	detail.add_child(_detail_title)
	_detail_text = UITheme.label("", 26, UITheme.INK)
	_detail_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_text.custom_minimum_size.x = 400
	detail.add_child(_detail_text)
	_use_btn = UITheme.button("GUNAKAN", _use, 26, 220)
	_use_btn.visible = false
	detail.add_child(_use_btn)
	_show("items")


func _show(tab: String) -> void:
	_tab = tab
	for k in _tab_btns.keys():
		(_tab_btns[k] as Button).button_pressed = k == tab
	for c in _content.get_children():
		c.queue_free()
	_selected = ""
	_detail_icon.texture = null
	_detail_title.text = ""
	_detail_text.text = ""
	_use_btn.visible = false
	if tab == "items":
		var list := Game.item_list()
		if list.is_empty():
			_content.add_child(UITheme.label("Tas masih kosong.", 26, UITheme.DIM, "italic"))
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		_content.add_child(grid)
		var first := ""
		for id in list:
			if first == "":
				first = id
			grid.add_child(_item_card(id))
		if first != "":
			_select_item(first)
	else:
		var any := false
		for nid in Game.NOTES.keys():
			if not Game.has_note(nid):
				continue
			any = true
			var b := Button.new()
			b.text = Game.NOTES[nid]["title"]
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(520, 58)
			b.add_theme_font_size_override("font_size", 26)
			var id2: String = nid
			b.pressed.connect(func():
				Audio.ui("ui_click")
				open_note.emit(id2))
			_content.add_child(b)
		if not any:
			_content.add_child(UITheme.label("Belum ada catatan.", 26, UITheme.DIM, "italic"))
		_detail_title.text = "Catatan"
		_detail_text.text = "Ketuk judul untuk membaca lagi.\n\nTemukan semua %d catatan untuk mengetahui seluruh kisahnya." % Game.NOTES.size()
		_detail_icon.texture = load("res://textures/icons/note.png")


func _item_card(id: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(126, 126)
	b.icon = load("res://textures/icons/%s.png" % Game.ITEMS[id]["icon"])
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	var n := Game.item_count(id)
	if n > 1:
		b.text = "x%d" % n
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(func():
		Audio.ui("ui_click")
		_select_item(id))
	return b


func _select_item(id: String) -> void:
	_selected = id
	var it: Dictionary = Game.ITEMS[id]
	_detail_icon.texture = load("res://textures/icons/%s.png" % it["icon"])
	_detail_title.text = it["name"]
	var extra := ""
	if id == "battery":
		extra = "\n\nDaya sekarang: %d%%" % roundi(float(Game.state["battery"]))
	_detail_text.text = it["desc"] + extra
	_use_btn.visible = id == "battery"


func _use() -> void:
	if _selected == "battery":
		if float(Game.state["battery"]) >= 99.0:
			_detail_text.text = Game.ITEMS["battery"]["desc"] + "\n\nBaterai masih penuh."
			return
		Game.use_battery()
		_show("items")


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		close()
