extends Node

func _scan(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if d.current_is_dir():
			if not f.begins_with("."):
				_scan(dir + "/" + f, out)
		elif f.ends_with(".gd"):
			out.append(dir + "/" + f)
		f = d.get_next()

func _ready() -> void:
	var files := []
	_scan("res://scripts", files)
	var bad := 0
	for f in files:
		var s: Script = load(f)
		if s == null or not s.can_instantiate():
			print("FAIL ", f)
			bad += 1
	print("CHECKED ", files.size(), " BAD ", bad)
	get_tree().quit(1 if bad > 0 else 0)
