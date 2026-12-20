extends Node
## Two languages. The game is written in English; the Indonesian text comes
## from a table keyed by the English (scripts/data/text_id.gd), so tr() on
## any English line gives the player's language.

## The language changed: menus rebuild their text.
signal changed

const CODES := ["en", "id"]
const NAMES := ["English", "Bahasa Indonesia"]
const ID_TEXT := preload("res://scripts/data/text_id.gd")


func _init() -> void:
	var t := Translation.new()
	t.locale = "id"
	var table: Dictionary = ID_TEXT.T
	for k in table:
		t.add_message(k, table[k])
	TranslationServer.add_translation(t)


## Before the player chooses: the phone's language, else English.
static func system_default() -> int:
	return 1 if OS.get_locale_language() == "id" else 0


func code() -> String:
	return TranslationServer.get_locale().left(2)
