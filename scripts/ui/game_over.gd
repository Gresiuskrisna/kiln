class_name GameOverPanel
extends Control
## "She found you." Retry from the last save, or go back to the menu.


func _ready() -> void:
	UITheme.full_rect(self)
	theme = UITheme.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := UITheme.dim_bg(1.0)
	bg.color = Color(0.02, 0.0, 0.0, 1.0)
	add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.custom_minimum_size = Vector2(900, 0)
	v.position = Vector2(-450, -230)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 22)
	add_child(v)
	var title := UITheme.shadow(UITheme.label("DIA MENEMUKANMU", 76, Color(0.75, 0.08, 0.06), "sc", HORIZONTAL_ALIGNMENT_CENTER), 3)
	v.add_child(title)
	var sub := UITheme.label("\"...Mana anakku?\"", 32, UITheme.DIM, "italic", HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(sub)
	var tip := UITheme.label("Tips: " + Game.random_tip(), 26, UITheme.INK, "serif", HORIZONTAL_ALIGNMENT_CENTER)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 900
	v.add_child(tip)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 24)
	v.add_child(h)
	var retry := UITheme.button("COBA LAGI", _retry, 32, 320)
	h.add_child(retry)
	h.add_child(UITheme.button("MENU UTAMA", func():
		get_tree().paused = false
		Game.goto(Game.MENU_SCENE), 32, 320))
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 1.2)
	retry.grab_focus.call_deferred()


func _retry() -> void:
	get_tree().paused = false
	var deaths := int(Game.state.get("deaths", 0))
	if Game.load_game():
		Game.state["deaths"] = maxi(deaths, int(Game.state.get("deaths", 0)))
		Game.goto(Game.GAME_SCENE)
	else:
		Game.start_new_game()
