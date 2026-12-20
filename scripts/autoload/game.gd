extends Node
## Global game state: inventory, flags, notes, objectives, save/load, scene fades.
## Text here is English; whatever shows it passes it through tr().

signal item_changed(id: String)
signal objective_changed(text: String)
signal toast(text: String, icon: String)
signal subtitle(text: String, seconds: float)
signal note_opened(id: String)
signal noise(pos: Vector3, radius: float)

const VERSION := "1.2"
const SAVE_PATH := "user://save.json"
const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"

const ITEMS := {
	"camera": {"name": "Laura's Camera", "icon": "camera",
		"desc": "Laura's camcorder. Its night mode lets you see in the dark without any light, as long as the battery lasts."},
	"battery": {"name": "Battery", "icon": "battery",
		"desc": "A spare battery for the flashlight and the camera. Tap USE to swap it in now."},
	"key_melati": {"name": "Lily Key", "icon": "key_melati",
		"desc": "A brass key carved with a lily. It opens the doors carved the same way."},
	"key_kamboja": {"name": "Poppy Key", "icon": "key_kamboja",
		"desc": "A bronze key carved with a poppy: the flower laid down for the dead."},
	"key_kenanga": {"name": "Ivy Key", "icon": "key_kenanga",
		"desc": "A greenish key carved with ivy. Mossy, cold and wet."},
	"crank": {"name": "Iron Crank", "icon": "crank",
		"desc": "A rusty crank handle. It looks like it fits the hole in the ceiling of the upstairs box room."},
	"bedong": {"name": "Baby Blanket", "icon": "bedong",
		"desc": "A faded christening blanket embroidered with lilies. It feels far heavier than it should."},
	"key_tungku": {"name": "Kiln Key", "icon": "key_tungku",
		"desc": "A heavy iron key that smells of ash. For the kiln room beneath the house."},
}

const NOTES := {
	"laras_log": {"title": "Laura's Camera Footage", "font": "type", "text": """[RECORDING — FRIDAY NIGHT, 01:47]

"Hi everyone, welcome back to Night Dare with Laura! Tonight I'm at the old Holloway House. The locals say it's stood empty since 1932, and that every night something laughs up in the attic."

[02:31]
"...something just went past on the stairs. Black all over, like it had been burned. Hair right down to its waist. Its eyes were white... glowing."

[02:40]
"She smiled at me. Little teeth. Sharp ones. So many of them."

[02:58]
"Ryan, if you're watching this, I'm not joking. The door won't open. She keeps asking me, Ryan. So quietly, right in my ear...

'Where is my baby?'"

[RECORDING ENDS]"""},
	"family_photo": {"title": "Family Photograph, 1931", "font": "serif", "text": """A black-and-white photograph in a tarnished silver frame. On the back, in neat handwriting:

"The Holloway family — Holloway Brick & Tile Works, Wexcombe, 1931.
Seated: Mrs. Margaret Holloway and her son, Mr. Edward Holloway.
Behind: the household staff."

In the back row, the face of a girl in a white apron has been scratched out, over and over, until the paper tore."""},
	"nyonya_diary_1": {"title": "Margaret Holloway's Diary (I)", "font": "serif", "text": """12th March, 1932

Edward has disgraced this family.

That housemaid, Rose, is showing now, and the whole kitchen is whispering.

No Holloway grandchild will be born to a scullery girl.

I have spoken to Carver. From tonight the girl is to be locked in the storeroom below stairs until the matter is settled.

I have given the storeroom key to Mrs. Hale in the servants' wing. She alone is to take the girl her meals, once a day. Hale knows what will become of her if she talks."""},
	"darmi_note": {"title": "Mrs. Hale's Warning", "font": "serif", "text": """To anyone who still works in this house:

— Do not go down to the storeroom after dark.

— If you smell lilies where there are no flowers, do not turn around.

— If her laughter sounds FAR away, run. It means she is close. If it sounds close, she is still far off.

— She does not like light. Light is what lets her see you.

— If she comes, hide in a wardrobe. Do not come out until the humming stops.

God forgive us all.
— D. Hale"""},
	"darsono_letter": {"title": "A Letter for Rose", "font": "serif", "text": """Rose,

Wait for me. I will speak to Mother, whatever comes of it.

Once the baby is born we shall go to Canada. I have saved enough for the three of us.

Keep the lily locket on. Never take it off. When you are frightened, sing the song you hum in the kitchen. I will hear it.

— E."""},
	"nyonya_diary_2": {"title": "Margaret Holloway's Diary (II)", "font": "serif", "text": """3rd April, 1932

The child was born at midnight in the storeroom below. The girl bled to death before dawn. The child did not cry. Not once.

I ordered Carver to take everything down to the kiln beneath the house. Everything.

I sent Edward to London this morning. He must never know.

Only the blanket I could not bring myself to burn. I left it in the cot and locked the nursery. The ivy key I threw down into the cellar, to rot with the rest.

Every night I hear someone humming in the nursery."""},
	"cell_scratch": {"title": "Scratches on the Wall", "font": "serif", "text": """Letters gouged deep into the brickwork, as if with fingernails:

MY BABY
WHERE IS MY BABY
I HEAR MY BABY CRYING UPSTAIRS
GIVE MY BABY BACK

Beneath them, a dried lily is tucked into a crack between the bricks."""},
	"dukun_note": {"title": "Agatha Wren's Note", "font": "serif", "text": """For Mr. Edward, who sent for me too late.

The spirit of a woman who died with her child will not leave until she has found her child again. She will go on searching. Whoever is in this house, she believes, is hiding her baby from her.

Bring what is left of the child to its mother's ashes in the kiln. That is the only way.

Your mother took the kiln key up to the attic, where no one ever goes. The ladder can only be lowered with the crank she keeps in her room.

Carry no bright light. Do not run unless you must. She listens.

— Agatha Wren, medium"""},
	"newspaper": {"title": "Newspaper Cutting, 1932", "font": "serif", "text": """THE WEXCOMBE GAZETTE — 20th April, 1932

BRICKMAKING FAMILY LEAVES WITHOUT A WORD

The Holloway family, owners of the Holloway Brick & Tile Works, are reported to have left for London last week without notice. Their great house on the edge of the village now stands empty.

A housemaid, Rose Marlow (19), has been missing since the start of the month. The family has declined to comment.

Neighbours say they have heard a woman humming and laughing inside the house, chiefly after midnight."""},
	"mirah_letter": {"title": "Rose's Letter to Her Mother", "font": "serif", "text": """Dearest Mum,

I'm sorry I couldn't come home for the harvest. The Mistress wouldn't give me leave.

Mum, I'm expecting. Please don't be cross yet. The father is a good man. Mr. Edward has promised that once the baby comes, the three of us will go to Canada.

But the kitchen is whispering already. The Mistress won't look at me any more. Last night someone locked my door from the outside.

If this letter reaches you, please send Tom to fetch me.

I'm frightened, Mum.
Your Rose

(The letter was never posted. The stamp is clean; it was never franked.)"""},
	"darmi_note_2": {"title": "Mrs. Hale's Confession", "font": "serif", "text": """Lord, forgive me.

It was I who carried supper down to the storeroom every night. I heard her crying, calling for Mr. Edward. I never dared open the door.

That night I heard the baby born. Then nothing.

I could not keep that key any longer. I have left it in Rose's room, on the table where she used to write letters to her mother.

Every Sunday I put lilies there. When the servants' wing smells of lilies, she has come home to her room.

I keep the old wireless playing. She never comes in while it is on.
— D. Hale"""},
	"laras_last": {"title": "Laura's Last Message", "font": "type", "text": """(written on the back of a petrol station receipt)

Ryan,

My phone's dead. I'm writing with my eyeliner, sorry it's messy.

She isn't evil, Ryan. She's only looking for her baby.

I hid in a wardrobe when she came past. She stood outside the door for ages, then sang really softly... like a lullaby.

There's a baby's blanket in the locked room upstairs. The key's down in the cellar and I'm too scared to go down there.

If you find this: take the blanket to the kiln. I'm sure that's what she wants.

I'm scared. I want to go home.
— Laura"""},
}

const INSPECT := {
	"bathtub": "The bathtub is full of black water. Long strands of hair float on the surface.",
	"painting_family": "A portrait of the Holloway family. One of the faces has been scratched away.",
	"painting_woman": "A woman in white. Her hair hides her face. She is in none of the family photographs.",
	"kiln": "A huge brick kiln. Its mouth gapes black and full of ash. The air is warm, though this kiln has been cold for decades.",
	"well": "An old well. From somewhere deep inside comes the smell of lilies.",
	"piano": "An old piano. The dust lies thick, except on the low keys. As if someone has just played them.",
	"gramophone": "A gramophone. The label on the record has faded to a single word: \"Lullaby\".",
	"front_door": "Locked. Someone... locked it from the outside?",
	"vanity": "A dressing-table mirror. Your reflection moves a moment too late.",
	"sesajen": "Candles, a rosary and lilies laid out on a white cloth. The candles are still burning. Who left them here?",
	"pawon": "The kitchen range. The ashes are cold, but there are small footprints in them.",
	"laras_bag": "Laura's backpack. A mini tripod, a dead power bank and a bunch of fresh lilies.",
	"mannequin": "A dressmaker's dummy in a white maid's dress. For a moment you are sure it turned its head.",
	"gong": "An old dinner gong. When you touch it, it shivers on its own.",
	"crib_empty": "An empty cot. The mattress is still warm.",
	"rocking_chair": "A rocking chair. Still rocking gently, though there is no draught.",
	"back_door": "The kitchen's back door. Bolted fast, and there is no keyhole on this side.",
	"gate": "The front gate. You are certain you closed it behind you...",
	"generator": "An old diesel generator. Its tank ran dry long ago.",
	"bed_sheet": "Furniture under white dust sheets. Underneath, the shape looks like someone sitting.",
	"keris": "Old cavalry sabres in a glass case. One of the hooks is empty.",
	"pawon_g": "The range in the servants' kitchen is still alight. On it sits a little pan of baby's porridge, still warm.",
	"barred_door": "The back door of the servants' wing. Boarded up and nailed shut from outside. There are fingernail scratches in the wood.",
	"ayunan_mirah": "A wooden cradle, made by hand. The little mattress is new and has never been used.",
	"sesajen_mirah": "A little shrine beside Rose's bed. The lilies are fresh and the candle was lit only moments ago.",
	"kebaya_mirah": "A white maid's dress, sewn by hand and let out at the waist. In the pocket is a dried lily bud.",
	"gabah": "Sacks of grain gone to rot. Something inside one of them moves... then lies still.",
}

const TIPS := [
	"Your flashlight makes you easy to spot. Switch it off when she comes near.",
	"The camera's night mode gives off no light, but it drains the battery faster.",
	"Running is loud. Crouching makes your footsteps almost silent.",
	"Hide in a wardrobe or under a bed, but don't let her see you go in.",
	"When her laughter sounds far away... she is close.",
	"Old radios save your game. She never enters a room while its radio is playing.",
	"Your heartbeat quickens when she is near. Listen closely.",
	"A carved door opens only with the key carved to match.",
	"Doors block her view. Shut them behind you when she gives chase.",
	"She hears what you do. Lie still in a hiding place and hold your breath when she stops.",
]

var state := {}
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	new_state()
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color.BLACK
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.modulate.a = 0.0
	_fade_layer.add_child(_fade_rect)


func new_state() -> void:
	state = {
		"items": {}, "picked": {}, "unlocked": {}, "notes": [], "flags": {},
		"player": {}, "battery": 100.0, "time": 0.0, "deaths": 0, "version": 1,
	}


# ------------------------------------------------------------------ inventory
func has_item(id: String) -> bool:
	return int(state["items"].get(id, 0)) > 0


func item_count(id: String) -> int:
	return int(state["items"].get(id, 0))


func add_item(id: String, n := 1) -> void:
	state["items"][id] = item_count(id) + n
	item_changed.emit(id)
	objective_changed.emit(objective())


func remove_item(id: String, n := 1) -> void:
	state["items"][id] = maxi(0, item_count(id) - n)
	if state["items"][id] == 0:
		state["items"].erase(id)
	item_changed.emit(id)
	objective_changed.emit(objective())


func item_list() -> Array:
	var out := []
	for id in ["camera", "key_melati", "key_kamboja", "key_kenanga", "crank", "bedong", "key_tungku", "battery"]:
		if has_item(id):
			out.append(id)
	return out


func mark_picked(pid: String) -> void:
	state["picked"][pid] = true


func is_picked(pid: String) -> bool:
	return state["picked"].has(pid)


func unlock(door_id: String) -> void:
	state["unlocked"][door_id] = true


func is_unlocked(door_id: String) -> bool:
	return state["unlocked"].has(door_id)


func flag(name: String) -> bool:
	return bool(state["flags"].get(name, false))


func set_flag(name: String, v := true) -> void:
	state["flags"][name] = v
	objective_changed.emit(objective())


func read_note(id: String) -> void:
	if not (id in state["notes"]):
		state["notes"].append(id)
	note_opened.emit(id)


func has_note(id: String) -> bool:
	return id in state["notes"]


func notes_found() -> int:
	return state["notes"].size()


# ------------------------------------------------------------------ objective
func objective() -> String:
	if flag("ending"):
		return ""
	if flag("finale_done"):
		return "Leave by the kitchen's back door. Look for Laura in the back garden."
	if not flag("entered"):
		return "Go into the house. Find Laura."
	if not has_item("camera"):
		return "Look for any sign of Laura in the entrance hall."
	if not has_item("key_melati"):
		return "The front door is locked from outside. Look for a key in the dining room, to the right of the entrance hall."
	if not has_item("key_kamboja"):
		if has_note("darmi_note_2"):
			return "The storeroom key is in Rose's room, in the servants' wing."
		if has_note("nyonya_diary_1"):
			return "The storeroom key was left with Mrs. Hale. Search the servants' wing, through the door at the west end of the ground floor hall."
		return "The Lily Key opens doors carved with lilies. Try the library off the ground floor hall."
	if not has_item("key_kenanga"):
		return "The Poppy Key opens the storeroom on the ground floor. Stairs there lead down to the cellar."
	if not has_item("bedong"):
		return "The nursery upstairs is locked. Its door is carved with ivy."
	if not has_item("crank"):
		return "The kiln key is in the attic. Find the crank in Mrs. Holloway's bedroom upstairs."
	if not has_item("key_tungku"):
		return "Lower the attic ladder in the upstairs box room, then find the kiln key."
	return "Take the blanket to the kiln in the cellar."


## Something audible happened at pos; the ghost may come to check.
func make_noise(pos: Vector3, radius: float) -> void:
	noise.emit(pos, radius)


# ------------------------------------------------------------------ battery
func use_battery() -> bool:
	if not has_item("battery"):
		return false
	remove_item("battery")
	state["battery"] = 100.0
	Audio.play("battery_insert", -4.0)
	toast.emit(tr("Battery replaced"), "battery")
	return true


# ------------------------------------------------------------------ save
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game(player_data: Dictionary) -> void:
	state["player"] = player_data
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))
		f.close()


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return false
	new_state()
	for k in data.keys():
		state[k] = data[k]
	# JSON turns ints into floats; normalise counts.
	for k in state["items"].keys():
		state["items"][k] = int(state["items"][k])
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


# ------------------------------------------------------------------ flow
func start_new_game() -> void:
	new_state()
	delete_save()
	goto(GAME_SCENE)


func continue_game() -> void:
	if load_game():
		goto(GAME_SCENE)
	else:
		start_new_game()


func goto(scene: String, fade := 0.7) -> void:
	if busy:
		return
	busy = true
	get_tree().paused = false
	var tw := create_tween()
	tw.tween_property(_fade_rect, "modulate:a", 1.0, fade)
	await tw.finished
	Audio.stop_layers(0.3)
	get_tree().change_scene_to_file(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	busy = false
	fade_in(fade)


func fade_in(t := 0.7) -> void:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "modulate:a", 0.0, t)


func fade_out(t := 0.7) -> Tween:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "modulate:a", 1.0, t)
	return tw


func set_fade(a: float) -> void:
	_fade_rect.modulate.a = a


func random_tip() -> String:
	return tr(TIPS[randi() % TIPS.size()])
