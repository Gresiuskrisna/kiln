extends Node
## Every English line the game shows must have its Indonesian twin, with the
## same %-placeholders; and no Indonesian may be left in the English source.
## Prints LANG keys .. missing .. mismatched .. leftover .. and quits 0/1.

const ID_TEXT := preload("res://scripts/data/text_id.gd")
## Words that only Indonesian text has (for the leftover scan).
const ID_WORDS := ["yang", "dan", "tidak", "dengan", "untuk", "kamu", "sudah", "belum", "ini", "itu",
	"dia", "aku", "di atas", "ke ", "terkunci", "pintu", "kunci", "catatan", "baterai", "lari",
	"sembunyi", "periksa", "ambil", "tutup", "buka", "kembali", "lanjut", "rumah", "anakku"]

var _keys := {}  # key -> where it was found
var _fail := 0


func _ready() -> void:
	_run.call_deferred()


func _unescape(s: String) -> String:
	return s.replace("\\\"", "\"").replace("\\n", "\n").replace("\\t", "\t").replace("\\\\", "\\")


func _add(k: String, where: String) -> void:
	if k.strip_edges() == "":
		return
	if not _keys.has(k):
		_keys[k] = where


func _scan(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		_scan(dir.path_join(sub), out)


func _run() -> void:
	var files := []
	_scan("res://scripts", files)
	var re_tr := RegEx.create_from_string("\\btr\\(\"((?:[^\"\\\\]|\\\\.)*)\"\\)")
	var re_tr3 := RegEx.create_from_string("\\btr\\(\"\"\"([\\s\\S]*?)\"\"\"\\)")
	# literals that are stored in English and translated when shown
	var re_kept := RegEx.create_from_string("(?:\\.action|prompt_text) = (.*)$")
	var re_lit := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var re_ids := RegEx.create_from_string("\\[\"[^\"]*\"\\]|[=!]= \"[^\"]*\"")
	var re_obj_ret := RegEx.create_from_string("^\\s*return \"((?:[^\"\\\\]|\\\\.)*)\"")
	for path in files:
		if path.ends_with("text_id.gd"):
			continue
		var src := FileAccess.get_file_as_string(path)
		for m in re_tr.search_all(src):
			_add(_unescape(m.get_string(1)), path)
		for m in re_tr3.search_all(src):
			_add(_unescape(m.get_string(1)), path)
		var in_obj := false
		for line in src.split("\n"):
			var km := re_kept.search(line)
			if km:
				# ids used as keys or in comparisons are not shown
				var rhs := re_ids.sub(km.get_string(1), "", true)
				for lm in re_lit.search_all(rhs):
					_add(_unescape(lm.get_string(1)), path)
			if path.ends_with("game.gd"):
				if line.begins_with("func objective"):
					in_obj = true
				elif line.begins_with("func "):
					in_obj = false
				if in_obj:
					var om := re_obj_ret.search(line)
					if om:
						_add(_unescape(om.get_string(1)), path + " objective")
	# data shown through tr()
	for id in Game.ITEMS:
		_add(Game.ITEMS[id]["name"], "ITEMS")
		_add(Game.ITEMS[id]["desc"], "ITEMS")
	for id in Game.NOTES:
		_add(Game.NOTES[id]["title"], "NOTES")
		_add(Game.NOTES[id]["text"], "NOTES")
	for k in Game.INSPECT:
		_add(Game.INSPECT[k], "INSPECT")
	for t in Game.TIPS:
		_add(t, "TIPS")
	for k in HouseData.LOCK_TEXT:
		_add(HouseData.LOCK_TEXT[k], "LOCK_TEXT")
	for q in Settings.QUALITY_NAMES:
		_add(q, "QUALITY_NAMES")
	var dir_consts: Dictionary = load("res://scripts/gameplay/director.gd").get_script_constant_map()
	for k in dir_consts["WRITING_LINES"]:
		_add(dir_consts["WRITING_LINES"][k], "WRITING_LINES")
	var end_consts: Dictionary = load("res://scripts/ui/ending.gd").get_script_constant_map()
	for s in end_consts["TRUE_SLIDES"] + end_consts["NORMAL_SLIDES"] + ["THE END", "THE END?"]:
		_add(s, "ending")
	# check
	var table: Dictionary = ID_TEXT.T
	var missing := 0
	var bad_fmt := 0
	var re_fmt := RegEx.create_from_string("%[-0-9.]*[dsf%]")
	for k in _keys:
		if not table.has(k) or String(table[k]).strip_edges() == "":
			missing += 1
			print("MISSING [%s] %s" % [_keys[k], String(k).left(90).replace("\n", "\\n")])
			continue
		var fa := []
		for m in re_fmt.search_all(k):
			fa.append(m.get_string())
		var fb := []
		for m in re_fmt.search_all(table[k]):
			fb.append(m.get_string())
		if fa != fb:
			bad_fmt += 1
			print("FORMAT %s | %s -> %s" % [String(k).left(60), fa, fb])
	var unused := 0
	for k in table:
		if not _keys.has(k):
			unused += 1
			print("UNUSED %s" % String(k).left(80).replace("\n", "\\n"))
	# leftovers: Indonesian words in English literals that are shown
	var leftover := 0
	for k in _keys:
		var low := " " + String(k).to_lower() + " "
		var hits := 0
		for w in ID_WORDS:
			if low.contains(" " + w + " ") or low.contains(" " + w + ".") or low.contains(" " + w + ","):
				hits += 1
		if hits >= 2:
			leftover += 1
			print("LEFTOVER %s" % String(k).left(90).replace("\n", "\\n"))
	# the table itself loads into the translation server
	TranslationServer.set_locale("id")
	var probe := tr("Locked")
	TranslationServer.set_locale("en")
	if probe != "Terkunci":
		print("TRANSLATION NOT LOADED: %s" % probe)
		_fail += 1
	_fail += missing + bad_fmt + leftover
	print("LANG keys %d missing %d format %d leftover %d unused %d" % [_keys.size(), missing, bad_fmt, leftover, unused])
	get_tree().quit(1 if _fail > 0 else 0)
