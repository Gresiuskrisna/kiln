class_name Interactable
extends Area3D
## Something the player can point at and use (layer 4). Either forwards to a
## target object (doors) or calls a handler set by the world.

var kind := ""
var data := {}
var target: Object = null
## Stored in English and translated when shown, so a change of language
## mid-game reaches them; prompt_arg (if any) fills the %s in prompt_text.
var prompt_text := ""
var prompt_arg := ""
var action := "EXAMINE"
var handler: Callable
var active := true


func _init() -> void:
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	monitorable = true


func add_box(size: Vector3, offset := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = offset
	add_child(cs)


func get_prompt() -> String:
	if target and target.has_method("prompt"):
		return target.prompt()
	if prompt_arg != "":
		return tr(prompt_text) % tr(prompt_arg)
	return tr(prompt_text)


func get_action() -> String:
	if target and target.has_method("action_label"):
		return target.action_label()
	return tr(action)


func interact(player: Node3D) -> void:
	if not active:
		return
	if target and target.has_method("interact"):
		target.interact(player)
		return
	if handler.is_valid():
		handler.call(self, player)


func disable() -> void:
	active = false
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)
