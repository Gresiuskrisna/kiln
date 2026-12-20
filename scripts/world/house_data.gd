class_name HouseData
extends RefCounted
## The Holloway House, described as data. Coordinates in metres.
## x = east, z = south (front of the house faces +z), y = up.
## Prop rotation "r" is in degrees around Y; 0 means the prop's front faces +z.

const FLOOR_Y := {"B": -3.5, "L1": 0.0, "L2": 3.6, "AT": 7.2}
const FLOOR_H := {"B": 3.15, "L1": 3.2, "L2": 3.2, "AT": 2.2}
const HOUSE_RECT := [-15.0, -11.0, 15.0, 11.0]
## The gandhok: the servants' wing west of the house, single storey.
const ANNEX_RECT := [-34.0, -6.0, -22.0, 9.0]
## Covered walkway (selasar) from the lower hall's west door to the gandhok.
const WALKWAY := [-22.0, 0.5, -15.0, 2.5]
## Buildings with outer walls and a roof: rect, eave height, floors with walls.
const BUILDINGS := [
	{"id": "house", "rect": [-15.0, -11.0, 15.0, 11.0], "eave": 7.2, "floors": ["L1", "L2"]},
	{"id": "gandhok", "rect": [-34.0, -6.0, -22.0, 9.0], "eave": 3.8, "floors": ["L1"]},
]
const GROUND_Y := -0.3
const PLAYER_START := [0.0, 31.5, 0.0]  # x, z, yaw (deg; 0 = facing -z, toward the house)

# id, name, floor, rect [x1, z1, x2, z2], wall, floor, ceiling, flags
const ROOMS := [
	{"id": "foyer", "name": "Entrance Hall", "f": "L1", "rect": [-5, 3, 5, 11], "wall": "wallpaper_cream", "floor": "tile_check", "ceil": "plaster", "wainscot": true},
	{"id": "living", "name": "Drawing Room", "f": "L1", "rect": [-15, 3, -5, 11], "wall": "wallpaper_green", "floor": "wood_floor", "ceil": "plaster", "wainscot": true},
	{"id": "dining", "name": "Dining Room", "f": "L1", "rect": [5, 3, 15, 11], "wall": "wallpaper_red", "floor": "wood_floor", "ceil": "plaster", "wainscot": true},
	{"id": "hall1", "name": "Ground Floor Hall", "f": "L1", "rect": [-15, 0, 15, 3], "wall": "wallpaper_cream", "floor": "wood_floor", "ceil": "plaster", "wainscot": true},
	{"id": "library", "name": "Library", "f": "L1", "rect": [-15, -6, -6, 0], "wall": "wallpaper_green", "floor": "wood_floor", "ceil": "plaster", "wainscot": true},
	{"id": "bath1", "name": "Bathroom", "f": "L1", "rect": [-15, -11, -10, -6], "wall": "tile_white", "floor": "tile_check", "ceil": "plaster"},
	{"id": "servant", "name": "Maid's Room", "f": "L1", "rect": [-10, -11, 0, -6], "wall": "plaster", "floor": "wood_rough", "ceil": "plaster"},
	{"id": "music", "name": "Music Room", "f": "L1", "rect": [-6, -6, 0, 0], "wall": "wallpaper_cream", "floor": "wood_floor", "ceil": "plaster", "safe": true},
	{"id": "gudang", "name": "Storeroom", "f": "L1", "rect": [0, -11, 5, 0], "wall": "plaster", "floor": "wood_rough", "ceil": "plaster"},
	{"id": "kitchen", "name": "Kitchen", "f": "L1", "rect": [5, -11, 15, 0], "wall": "tile_white", "floor": "tile_check", "ceil": "plaster"},

	{"id": "galeri", "name": "Gallery", "f": "L2", "rect": [-5, 3, 5, 11], "wall": "wallpaper_cream", "floor": "wood_floor", "ceil": "plaster", "wainscot": true},
	{"id": "putri", "name": "Mrs. Holloway's Bedroom", "f": "L2", "rect": [-15, 3, -5, 11], "wall": "wallpaper_red", "floor": "wood_floor", "ceil": "plaster", "wainscot": true},
	{"id": "nursery", "name": "Nursery", "f": "L2", "rect": [5, 3, 10, 11], "wall": "wallpaper_cream", "floor": "wood_floor", "ceil": "plaster"},
	{"id": "guest", "name": "Guest Room", "f": "L2", "rect": [10, 3, 15, 11], "wall": "wallpaper_green", "floor": "wood_floor", "ceil": "plaster", "safe": true},
	{"id": "hall2", "name": "Upper Hall", "f": "L2", "rect": [-15, 0, 15, 3], "wall": "wallpaper_cream", "floor": "wood_floor", "ceil": "plaster", "wainscot": true},
	{"id": "darsono", "name": "Edward's Room", "f": "L2", "rect": [-15, -11, -8, 0], "wall": "wallpaper_green", "floor": "wood_floor", "ceil": "plaster"},
	{"id": "sewing", "name": "Sewing Room", "f": "L2", "rect": [-8, -6, -4, 0], "wall": "wallpaper_cream", "floor": "wood_floor", "ceil": "plaster"},
	{"id": "bath2", "name": "Upstairs Bathroom", "f": "L2", "rect": [-8, -11, -4, -6], "wall": "tile_white", "floor": "tile_check", "ceil": "plaster"},
	{"id": "storage2", "name": "Box Room", "f": "L2", "rect": [-4, -11, 3, 0], "wall": "plaster", "floor": "wood_rough", "ceil": "plaster"},
	{"id": "pusaka", "name": "Trophy Room", "f": "L2", "rect": [3, -11, 15, 0], "wall": "wallpaper_red", "floor": "wood_floor", "ceil": "plaster", "wainscot": true},

	{"id": "cellar", "name": "Cellar", "f": "B", "rect": [-1, -11, 8, -3], "wall": "stone", "floor": "concrete", "ceil": "plaster_dark"},
	{"id": "generator", "name": "Generator Room", "f": "B", "rect": [8, -11, 15, -3], "wall": "stone", "floor": "concrete", "ceil": "plaster_dark"},
	{"id": "bhall", "name": "Cellar Passage", "f": "B", "rect": [-1, -3, 15, 0], "wall": "stone", "floor": "concrete", "ceil": "plaster_dark"},
	{"id": "bstore", "name": "Cellar Store", "f": "B", "rect": [-1, 0, 10, 3], "wall": "stone", "floor": "concrete", "ceil": "plaster_dark"},
	{"id": "cell", "name": "Cell", "f": "B", "rect": [10, 0, 15, 3], "wall": "brick", "floor": "concrete", "ceil": "plaster_dark"},
	{"id": "kiln", "name": "Kiln Room", "f": "B", "rect": [-10, -11, -1, 3], "wall": "brick_soot", "floor": "concrete", "ceil": "plaster_dark"},

	{"id": "attic", "name": "Attic", "f": "AT", "rect": [-5, -7, 4, -1], "wall": "wood_rough", "floor": "wood_rough", "ceil": "wood_rough"},

	# The servants' wing, across the covered walkway from the lower hall.
	{"id": "lorong_g", "name": "Servants' Passage", "f": "L1", "rect": [-34, 0, -22, 3], "wall": "plaster", "floor": "wood_rough", "ceil": "plaster"},
	{"id": "darmi", "name": "Mrs. Hale's Room", "f": "L1", "rect": [-34, 3, -28, 9], "wall": "plaster", "floor": "wood_rough", "ceil": "plaster", "safe": true},
	{"id": "pawon_g", "name": "Servants' Kitchen", "f": "L1", "rect": [-28, 3, -22, 9], "wall": "brick_soot", "floor": "concrete", "ceil": "plaster_dark"},
	{"id": "mirah", "name": "Rose's Room", "f": "L1", "rect": [-34, -6, -28, 0], "wall": "plaster", "floor": "wood_rough", "ceil": "plaster"},
	{"id": "lumbung", "name": "Grain Store", "f": "L1", "rect": [-28, -6, -22, 0], "wall": "wood_rough", "floor": "wood_rough", "ceil": "wood_rough"},
]

# Doors: floor, centre along the wall (x or z), the wall line, axis "x" = wall runs along x.
# kind: door | double | arch | iron. lock: "" or key flower / special.
const DOORS := [
	{"id": "front", "f": "L1", "x": 0.0, "z": 11.0, "axis": "x", "w": 1.8, "kind": "double", "lock": "", "ext": true},
	{"id": "arch_foyer", "f": "L1", "x": -0.5, "z": 3.0, "axis": "x", "w": 3.0, "kind": "arch"},
	{"id": "living_foyer", "f": "L1", "x": -5.0, "z": 7.0, "axis": "z", "w": 1.6, "kind": "double"},
	{"id": "living_hall", "f": "L1", "x": -12.0, "z": 3.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "dining_hall", "f": "L1", "x": 10.0, "z": 3.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "library", "f": "L1", "x": -10.5, "z": 0.0, "axis": "x", "w": 1.2, "kind": "door", "lock": "melati"},
	{"id": "library_music", "f": "L1", "x": -6.0, "z": -3.0, "axis": "z", "w": 1.2, "kind": "door"},
	{"id": "music", "f": "L1", "x": -3.0, "z": 0.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "music_servant", "f": "L1", "x": -3.0, "z": -6.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "servant_bath", "f": "L1", "x": -10.0, "z": -8.5, "axis": "z", "w": 1.0, "kind": "door"},
	{"id": "servant_gudang", "f": "L1", "x": 0.0, "z": -10.2, "axis": "z", "w": 1.1, "kind": "door", "lock": "kamboja"},
	{"id": "gudang", "f": "L1", "x": 2.5, "z": 0.0, "axis": "x", "w": 1.2, "kind": "door", "lock": "kamboja"},
	{"id": "kitchen", "f": "L1", "x": 10.0, "z": 0.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "back", "f": "L1", "x": 10.0, "z": -11.0, "axis": "x", "w": 1.2, "kind": "door", "lock": "back", "ext": true},
	{"id": "gandhok", "f": "L1", "x": -15.0, "z": 1.5, "axis": "z", "w": 1.2, "kind": "door", "lock": "melati", "ext": true},
	{"id": "gandhok_in", "f": "L1", "x": -22.0, "z": 1.5, "axis": "z", "w": 1.2, "kind": "door", "ext": true},
	{"id": "darmi", "f": "L1", "x": -31.0, "z": 3.0, "axis": "x", "w": 1.0, "kind": "door"},
	{"id": "pawon_g", "f": "L1", "x": -25.0, "z": 3.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "mirah", "f": "L1", "x": -31.0, "z": 0.0, "axis": "x", "w": 1.0, "kind": "door"},
	{"id": "lumbung", "f": "L1", "x": -25.0, "z": 0.0, "axis": "x", "w": 1.2, "kind": "door"},

	{"id": "arch_galeri", "f": "L2", "x": 3.2, "z": 3.0, "axis": "x", "w": 3.0, "kind": "arch"},
	{"id": "putri_hall", "f": "L2", "x": -10.0, "z": 3.0, "axis": "x", "w": 1.2, "kind": "door", "lock": "melati"},
	{"id": "putri_galeri", "f": "L2", "x": -5.0, "z": 7.0, "axis": "z", "w": 1.2, "kind": "door", "lock": "melati"},
	{"id": "nursery", "f": "L2", "x": 7.5, "z": 3.0, "axis": "x", "w": 1.2, "kind": "door", "lock": "kenanga"},
	{"id": "guest", "f": "L2", "x": 12.5, "z": 3.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "darsono", "f": "L2", "x": -11.5, "z": 0.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "sewing", "f": "L2", "x": -6.0, "z": 0.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "sewing_bath", "f": "L2", "x": -6.0, "z": -6.0, "axis": "x", "w": 1.0, "kind": "door"},
	{"id": "storage2", "f": "L2", "x": -0.5, "z": 0.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "pusaka", "f": "L2", "x": 9.0, "z": 0.0, "axis": "x", "w": 1.2, "kind": "door", "lock": "kamboja"},

	{"id": "cellar_hall", "f": "B", "x": 3.5, "z": -3.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "generator", "f": "B", "x": 11.5, "z": -3.0, "axis": "x", "w": 1.2, "kind": "door"},
	{"id": "arch_bstore", "f": "B", "x": 4.0, "z": 0.0, "axis": "x", "w": 2.0, "kind": "arch"},
	{"id": "cell", "f": "B", "x": 12.5, "z": 0.0, "axis": "x", "w": 1.2, "kind": "iron", "lock": "kenanga"},
	{"id": "kiln", "f": "B", "x": -1.0, "z": -1.5, "axis": "z", "w": 1.3, "kind": "iron", "lock": "tungku"},
]

## What a carved door says when it will not open (English; shown through tr()).
const LOCK_TEXT := {
	"melati": "Locked. A lily is carved into the door.",
	"kamboja": "Locked. A poppy is carved into the door.",
	"kenanga": "Locked. Ivy leaves are carved into the door.",
}
const LOCK_KEYS := {"melati": "key_melati", "kamboja": "key_kamboja", "kenanga": "key_kenanga", "tungku": "key_tungku"}
## Lily white, poppy red, ivy green.
const LOCK_COLORS := {"melati": Color(0.95, 0.95, 0.88), "kamboja": Color(0.78, 0.13, 0.1), "kenanga": Color(0.3, 0.55, 0.26), "tungku": Color(0.3, 0.3, 0.3)}

# Windows on the outer walls: floor, position on the wall line, axis.
const WINDOWS := [
	{"f": "L1", "x": -12.0, "z": 11.0, "axis": "x"}, {"f": "L1", "x": -8.0, "z": 11.0, "axis": "x"},
	{"f": "L1", "x": -3.0, "z": 11.0, "axis": "x"}, {"f": "L1", "x": 3.0, "z": 11.0, "axis": "x"},
	{"f": "L1", "x": 8.0, "z": 11.0, "axis": "x"}, {"f": "L1", "x": 12.0, "z": 11.0, "axis": "x"},
	{"f": "L1", "x": -12.5, "z": -11.0, "axis": "x"}, {"f": "L1", "x": -6.0, "z": -11.0, "axis": "x"},
	{"f": "L1", "x": 7.0, "z": -11.0, "axis": "x"}, {"f": "L1", "x": 13.0, "z": -11.0, "axis": "x"},
	{"f": "L1", "x": -15.0, "z": 9.0, "axis": "z"}, {"f": "L1", "x": -15.0, "z": -3.0, "axis": "z"},
	{"f": "L1", "x": -15.0, "z": -8.5, "axis": "z"},
	{"f": "L1", "x": 15.0, "z": 7.0, "axis": "z"}, {"f": "L1", "x": 15.0, "z": -3.0, "axis": "z"},
	{"f": "L1", "x": 15.0, "z": -8.0, "axis": "z"},
	{"f": "L2", "x": -12.0, "z": 11.0, "axis": "x"}, {"f": "L2", "x": -8.0, "z": 11.0, "axis": "x", "lit": true},
	{"f": "L2", "x": -2.0, "z": 11.0, "axis": "x"}, {"f": "L2", "x": 2.0, "z": 11.0, "axis": "x"},
	{"f": "L2", "x": 7.5, "z": 11.0, "axis": "x"}, {"f": "L2", "x": 12.5, "z": 11.0, "axis": "x"},
	{"f": "L2", "x": -13.0, "z": -11.0, "axis": "x"}, {"f": "L2", "x": -10.0, "z": -11.0, "axis": "x"},
	{"f": "L2", "x": -6.0, "z": -11.0, "axis": "x"}, {"f": "L2", "x": 6.0, "z": -11.0, "axis": "x"},
	{"f": "L2", "x": 12.0, "z": -11.0, "axis": "x"},
	{"f": "L2", "x": -15.0, "z": 7.0, "axis": "z"}, {"f": "L2", "x": -15.0, "z": -3.0, "axis": "z"},
	{"f": "L2", "x": -15.0, "z": -8.0, "axis": "z"},
	{"f": "L2", "x": 15.0, "z": 7.0, "axis": "z"}, {"f": "L2", "x": 15.0, "z": -3.0, "axis": "z"},
	{"f": "L2", "x": 15.0, "z": -8.0, "axis": "z"},
	# gandhok
	{"f": "L1", "x": -31.0, "z": 9.0, "axis": "x"}, {"f": "L1", "x": -25.0, "z": 9.0, "axis": "x"},
	{"f": "L1", "x": -31.0, "z": -6.0, "axis": "x"},
	{"f": "L1", "x": -34.0, "z": 6.0, "axis": "z"}, {"f": "L1", "x": -34.0, "z": 1.5, "axis": "z"},
	{"f": "L1", "x": -34.0, "z": -3.0, "axis": "z"},
	{"f": "L1", "x": -22.0, "z": 6.0, "axis": "z"}, {"f": "L1", "x": -22.0, "z": -3.0, "axis": "z"},
]

# Straight stairs: x range, z of bottom and top, floor y at bottom and top.
const STAIRS := [
	{"id": "grand", "x1": 3.05, "x2": 4.9, "z_bot": 9.8, "z_top": 4.2, "y_bot": 0.0, "y_top": 3.6, "rail_side": "x1", "mat": "wood_dark"},
	{"id": "cellar", "x1": 0.2, "x2": 1.8, "z_bot": -9.0, "z_top": -3.2, "y_bot": -3.5, "y_top": 0.0, "rail_side": "x2", "mat": "wood_rough"},
]

# Holes cut from floors/ceilings: floor id -> list of rects. "floor" = this level's floor slab,
# "ceil" = this level's ceiling slab.
const HOLES := {
	# Double-height foyer: the galeri above is a U-shaped balcony around a void.
	"L1_ceil": [[-3.6, 4.6, 5.0, 9.8], [3.0, 4.2, 5.0, 4.6]],
	"L2_floor": [[-3.6, 4.6, 5.0, 9.8], [3.0, 4.2, 5.0, 4.6]],
	"L1_floor": [[0.1, -9.0, 1.9, -3.2]],
	"B_ceil": [[0.1, -9.0, 1.9, -3.2]],
}

# Guard rails (collision + visual), floor-relative boxes: [x1, z1, x2, z2] on a floor.
const RAILS := [
	{"f": "L2", "a": [-3.6, 4.6], "b": [3.0, 4.6]},
	{"f": "L2", "a": [-3.6, 4.6], "b": [-3.6, 9.8]},
	{"f": "L2", "a": [-3.6, 9.8], "b": [4.95, 9.8]},
	{"f": "L1", "a": [1.95, -3.25], "b": [1.95, -9.0]},
	{"f": "L1", "a": [0.1, -9.0], "b": [1.95, -9.0]},
]

const SAFE_ROOMS := ["music", "guest", "darmi"]

# Furniture & set dressing per room. "p" = [x, z] absolute, "r" = degrees.
const PROPS := {
	"foyer": [
		{"t": "rug", "p": [-1.0, 7.0], "s": [4.0, 5.0], "mat": "fabric_red"},
		{"t": "clock", "p": [-4.6, 9.6], "r": 90},
		{"t": "console", "p": [-4.65, 4.6], "r": 90},
		{"t": "coat_rack", "p": [-3.6, 10.4]},
		{"t": "tripod", "p": [0.6, 6.0], "r": 160},
		{"t": "candle_ring", "p": [0.6, 6.0], "light": "foyer_candles"},
		{"t": "backpack", "p": [1.5, 5.3], "r": 30, "inspect": "laras_bag"},
		{"t": "sesajen", "p": [-4.2, 10.3], "inspect": "sesajen"},
		{"t": "plant", "p": [-4.4, 3.6]},
	],
	"living": [
		{"t": "rug", "p": [-10.0, 7.5], "s": [4.5, 3.4], "mat": "fabric_red"},
		{"t": "fireplace", "p": [-14.55, 6.0], "r": 90},
		{"t": "painting", "p": [-14.88, 6.0], "y": 2.15, "r": 90, "tex": "painting_family", "s": [1.0, 1.25], "inspect": "painting_family"},
		{"t": "sofa", "p": [-10.0, 10.4], "r": 180, "w": 2.2},
		{"t": "coffee_table", "p": [-10.0, 8.4]},
		{"t": "armchair", "p": [-12.4, 7.6], "r": 90},
		{"t": "armchair", "p": [-7.7, 7.6], "r": -90},
		{"t": "wardrobe", "p": [-7.5, 3.45], "r": 0, "hide": "lemari_living"},
		{"t": "cabinet", "p": [-5.5, 4.3], "r": -90},
		{"t": "plant", "p": [-5.6, 10.4]},
	],
	"dining": [
		{"t": "rug", "p": [10.0, 7.2], "s": [6.0, 2.8], "mat": "fabric_red"},
		{"t": "dining_table", "p": [10.0, 7.2]},
		{"t": "chair", "p": [8.4, 6.25], "r": 0}, {"t": "chair", "p": [9.5, 6.25], "r": 0},
		{"t": "chair", "p": [10.6, 6.25], "r": 0}, {"t": "chair", "p": [11.7, 6.25], "r": 0},
		{"t": "chair", "p": [9.5, 8.15], "r": 180}, {"t": "chair", "p": [10.6, 8.15], "r": 180},
		{"t": "chair", "p": [11.7, 8.15], "r": 180},
		{"t": "chair", "p": [7.4, 7.2], "r": 90}, {"t": "chair", "p": [12.6, 7.2], "r": -90},
		{"t": "sideboard", "p": [5.45, 9.4], "r": 90},
		{"t": "wardrobe", "p": [14.55, 4.4], "r": -90, "hide": "lemari_dining"},
		{"t": "plant", "p": [14.4, 10.4]},
	],
	"hall1": [
		{"t": "rug", "p": [0.0, 1.5], "s": [26.0, 1.1], "mat": "fabric_red"},
		{"t": "hang_lamp", "p": [-8.0, 1.5], "light": "hall1_lamp_a", "broken": true},
		{"t": "hang_lamp", "p": [7.0, 1.5], "light": "hall1_lamp_b", "broken": true},
		{"t": "side_table", "p": [-13.6, 2.6]},
		{"t": "side_table", "p": [14.5, 1.5]},
		{"t": "bench", "p": [5.5, 2.6], "r": 180},
	],
	"library": [
		{"t": "rug", "p": [-10.5, -3.0], "s": [5.0, 3.5], "mat": "fabric_green"},
		{"t": "bookshelf", "p": [-13.5, -5.65], "r": 0},
		{"t": "bookshelf", "p": [-11.0, -5.65], "r": 0},
		{"t": "bookshelf", "p": [-8.5, -5.65], "r": 0},
		{"t": "bookshelf", "p": [-14.65, -1.2], "r": 90},
		{"t": "bookshelf", "p": [-14.65, -4.6], "r": 90, "w": 1.6},
		{"t": "desk", "p": [-9.0, -2.6], "r": 0},
		{"t": "chair", "p": [-9.0, -1.8], "r": 180},
		{"t": "armchair", "p": [-12.8, -3.2], "r": 90},
		{"t": "globe", "p": [-7.0, -5.0]},
		{"t": "falling_books", "p": [-11.0, -5.6], "y": 2.45},
	],
	"bath1": [
		{"t": "bathtub", "p": [-12.8, -10.3], "r": 0, "inspect": "bathtub"},
		{"t": "sink", "p": [-11.2, -6.35], "r": 180},
		{"t": "toilet", "p": [-14.5, -6.8], "r": 90},
	],
	"servant": [
		{"t": "tikar", "p": [-5.0, -8.5], "s": [2.0, 1.4]},
		{"t": "iron_bed", "p": [-7.8, -9.95], "r": 0, "hide": "kolong_servant"},
		{"t": "wardrobe", "p": [-0.45, -7.1], "r": -90, "hide": "lemari_servant", "w": 1.0},
		{"t": "table", "p": [-4.5, -10.45], "s": [1.1, 0.6]},
		{"t": "chair", "p": [-4.5, -9.75], "r": 180},
		{"t": "sesajen", "p": [-9.4, -6.6], "inspect": "sesajen", "light": "servant_candle"},
	],
	"music": [
		{"t": "rug", "p": [-3.0, -3.0], "s": [3.4, 2.6], "mat": "fabric_red"},
		{"t": "piano", "p": [-0.4, -3.2], "r": -90, "inspect": "piano"},
		{"t": "sofa", "p": [-1.3, -5.45], "r": 0, "w": 1.8},
		{"t": "side_table", "p": [-5.4, -5.4]},
		{"t": "gramophone", "p": [-5.4, -5.4], "y": 0.62, "inspect": "gramophone"},
		{"t": "side_table", "p": [-5.4, -0.6]},
		{"t": "radio", "p": [-5.4, -0.6], "y": 0.62, "r": 90, "save": true},
		{"t": "candle", "p": [-0.4, -2.6], "y": 1.32, "light": "music_candle"},
	],
	"gudang": [
		{"t": "shelf", "p": [4.6, -2.5], "r": -90},
		{"t": "shelf", "p": [4.6, -6.0], "r": -90},
		{"t": "shelf", "p": [4.6, -9.6], "r": -90},
		{"t": "crate", "p": [3.3, -10.3], "s": 0.8},
		{"t": "crate", "p": [3.3, -10.3], "y": 0.8, "s": 0.6},
		{"t": "crate", "p": [2.4, -10.4], "s": 0.7},
		{"t": "sack", "p": [3.6, -7.6]}, {"t": "sack", "p": [3.4, -8.3]},
	],
	"kitchen": [
		{"t": "pawon", "p": [5.55, -8.4], "r": 90, "inspect": "pawon"},
		{"t": "counter", "p": [14.6, -5.5], "r": -90, "w": 3.0},
		{"t": "table", "p": [10.0, -5.5], "s": [2.4, 1.2]},
		{"t": "chair", "p": [10.0, -6.5], "r": 0},
		{"t": "gentong", "p": [13.8, -10.3]}, {"t": "gentong", "p": [12.8, -10.4]},
		{"t": "shelf", "p": [5.4, -3.0], "r": 90},
		{"t": "wardrobe", "p": [14.55, -1.1], "r": -90, "hide": "lemari_dapur", "w": 1.0},
		{"t": "inspect", "p": [10.0, -10.85], "y": 1.2, "inspect": "back_door", "id": "back_door_inspect"},
	],
	"galeri": [
		{"t": "rug", "p": [-1.0, 3.8], "s": [7.0, 0.9], "mat": "fabric_red"},
		{"t": "plant", "p": [4.55, 10.55]},
		{"t": "painting", "p": [-4.88, 7.2], "y": 1.9, "r": 90, "tex": "painting_family", "s": [0.8, 1.0]},
		{"t": "chandelier", "p": [0.3, 7.2], "drop": 2.4, "light": "chandelier", "broken": true},
	],
	"putri": [
		{"t": "rug", "p": [-10.0, 7.0], "s": [4.0, 3.0], "mat": "fabric_red"},
		{"t": "canopy_bed", "p": [-10.0, 9.85], "r": 180, "hide": "kolong_putri"},
		{"t": "nightstand", "p": [-11.45, 10.55]},
		{"t": "nightstand", "p": [-8.55, 10.55]},
		{"t": "trunk", "p": [-10.0, 8.15], "r": 0},
		{"t": "vanity", "p": [-14.55, 4.6], "r": 90, "inspect": "vanity"},
		{"t": "wardrobe", "p": [-6.6, 3.45], "r": 0, "hide": "lemari_putri"},
		{"t": "cabinet", "p": [-14.6, 9.6], "r": 90},
	],
	"nursery": [
		{"t": "rug", "p": [7.5, 7.0], "s": [2.6, 2.6], "mat": "fabric_green"},
		{"t": "crib", "p": [7.5, 9.85], "r": 180},
		{"t": "rocking_chair", "p": [5.9, 6.0], "r": 90, "inspect": "rocking_chair"},
		{"t": "dresser", "p": [9.55, 6.4], "r": -90},
		{"t": "music_box", "p": [9.55, 6.4], "y": 0.92},
		{"t": "toys", "p": [6.2, 9.6]},
	],
	"guest": [
		{"t": "bed", "p": [13.6, 9.9], "r": 180},
		{"t": "nightstand", "p": [11.0, 10.5]},
		{"t": "radio", "p": [11.0, 10.5], "y": 0.62, "r": 180, "save": true},
		{"t": "candle", "p": [11.25, 10.4], "y": 0.62, "light": "guest_candle"},
		{"t": "wardrobe", "p": [14.55, 4.5], "r": -90, "hide": "lemari_guest"},
		{"t": "table", "p": [10.9, 5.6], "s": [0.9, 0.7]},
		{"t": "chair", "p": [11.6, 5.6], "r": -90},
	],
	"hall2": [
		{"t": "rug", "p": [0.0, 1.5], "s": [26.0, 1.1], "mat": "fabric_red"},
		{"t": "painting", "p": [-14.88, 1.5], "y": 1.75, "r": 90, "tex": "painting_woman", "s": [0.9, 1.25], "inspect": "painting_woman"},
		{"t": "hang_lamp", "p": [1.0, 1.5], "light": "hall2_lamp", "broken": true},
		{"t": "bench", "p": [-3.0, 2.6], "r": 180},
		{"t": "side_table", "p": [14.5, 1.5]},
	],
	"darsono": [
		{"t": "rug", "p": [-11.5, -5.5], "s": [3.0, 3.0], "mat": "fabric_green"},
		{"t": "bed", "p": [-13.85, -5.5], "r": 90, "hide": "kolong_darsono"},
		{"t": "desk", "p": [-11.5, -10.55], "r": 0},
		{"t": "chair", "p": [-11.5, -9.8], "r": 180},
		{"t": "wardrobe", "p": [-8.45, -3.0], "r": -90, "hide": "lemari_darsono"},
		{"t": "bookshelf", "p": [-8.4, -8.6], "r": -90, "w": 1.6},
		{"t": "guitar", "p": [-14.6, -0.9], "r": 60},
	],
	"sewing": [
		{"t": "sewing_table", "p": [-4.55, -3.0], "r": -90},
		{"t": "mannequin", "p": [-7.2, -4.9], "r": 40, "inspect": "mannequin"},
		{"t": "shelf", "p": [-7.6, -1.5], "r": 90},
	],
	"bath2": [
		{"t": "bak_mandi", "p": [-7.1, -10.2]},
		{"t": "toilet", "p": [-4.55, -10.3], "r": -90},
		{"t": "sink", "p": [-4.35, -7.2], "r": -90},
	],
	"storage2": [
		{"t": "sheet", "p": [-3.0, -9.6], "inspect": "bed_sheet"},
		{"t": "sheet", "p": [1.6, -9.8]},
		{"t": "sheet", "p": [2.2, -6.0]},
		{"t": "crate", "p": [-3.3, -6.6], "s": 0.8}, {"t": "crate", "p": [-3.3, -6.6], "y": 0.8, "s": 0.55},
		{"t": "trunk", "p": [2.3, -1.0], "r": 180},
		{"t": "hatch", "p": [-0.5, -5.2]},
	],
	"pusaka": [
		{"t": "rug", "p": [9.0, -5.5], "s": [5.0, 3.5], "mat": "fabric_red"},
		{"t": "keris_cabinet", "p": [3.45, -5.0], "r": 90, "inspect": "keris"},
		{"t": "gong", "p": [12.0, -9.6], "r": 0, "inspect": "gong"},
		{"t": "trunk", "p": [7.0, -10.45], "r": 0},
		{"t": "side_table", "p": [5.0, -1.0]},
		{"t": "wardrobe", "p": [14.55, -1.6], "r": -90, "hide": "lemari_pusaka"},
		{"t": "candle", "p": [5.0, -1.0], "y": 0.62, "light": "pusaka_candle"},
	],
	"cellar": [
		{"t": "wine_rack", "p": [7.6, -6.2], "r": -90},
		{"t": "wine_rack", "p": [7.6, -9.2], "r": -90},
		{"t": "barrel", "p": [5.0, -10.35]}, {"t": "barrel", "p": [6.1, -10.35]}, {"t": "barrel", "p": [4.0, -10.4]},
		{"t": "crate", "p": [3.2, -6.0], "s": 0.9}, {"t": "crate", "p": [3.9, -7.0], "s": 0.7},
		{"t": "swing_bulb", "p": [1.0, -10.0], "light": "cellar_bulb"},
	],
	"generator": [
		{"t": "generator", "p": [12.0, -8.4], "inspect": "generator"},
		{"t": "workbench", "p": [14.5, -5.6], "r": -90},
		{"t": "barrel", "p": [9.0, -10.35]}, {"t": "barrel", "p": [9.9, -10.4]},
		{"t": "pipes", "p": [11.5, -3.4], "len": 7.0},
	],
	"bhall": [
		{"t": "pipes", "p": [7.0, -0.4], "len": 16.0},
		{"t": "bulb", "p": [8.0, -1.5], "light": "bhall_bulb", "broken": true},
	],
	"bstore": [
		{"t": "sheet", "p": [1.0, 2.3]},
		{"t": "crate", "p": [6.5, 2.4], "s": 0.9}, {"t": "crate", "p": [7.4, 2.4], "s": 0.7},
		{"t": "crate", "p": [-0.3, 0.8], "s": 0.8},
		{"t": "wardrobe", "p": [9.45, 1.5], "r": -90, "hide": "lemari_bawah"},
	],
	"cell": [
		{"t": "tikar", "p": [13.5, 1.6], "s": [1.6, 1.0]},
		{"t": "bucket", "p": [11.0, 2.5]},
		{"t": "sesajen", "p": [14.4, 2.5], "light": "cell_candle"},
	],
	"kiln": [
		{"t": "kiln", "p": [-6.0, -6.0]},
		{"t": "tile_stack", "p": [-8.8, 1.8]}, {"t": "tile_stack", "p": [-8.8, 0.6]},
		{"t": "tile_stack", "p": [-9.0, -10.0]},
		{"t": "brick_stack", "p": [-2.4, -10.2]}, {"t": "brick_stack", "p": [-3.6, -10.2]},
		{"t": "sesajen", "p": [-3.4, -4.4]},
		{"t": "ash", "p": [-3.2, -6.0]},
	],
	"attic": [
		{"t": "beams"},
		{"t": "trunk", "p": [2.8, -6.3], "r": 0, "open": true},
		{"t": "trunk", "p": [-4.2, -1.8], "r": 90},
		{"t": "cradle", "p": [-3.6, -5.8], "r": 20},
		{"t": "sheet", "p": [1.6, -1.8]},
		{"t": "crate", "p": [-2.0, -6.4], "s": 0.7},
		{"t": "moonbeam", "p": [0.5, -5.5], "light": "attic_moon"},
	],
	"lorong_g": [
		{"t": "hang_lamp", "p": [-28.0, 1.5], "light": "gandhok_lamp", "broken": true},
		{"t": "bench", "p": [-28.0, 0.32], "r": 0},
		{"t": "gentong", "p": [-33.4, 2.45]},
		{"t": "bucket", "p": [-32.7, 2.65]},
		# the lantern under the walkway roof, swinging in the wind
		{"t": "lantern", "p": [-18.5, 1.5], "y": -0.14, "light": "selasar_lantern"},
	],
	"darmi": [
		{"t": "tikar", "p": [-31.0, 6.0], "s": [1.6, 1.2]},
		{"t": "amben", "p": [-33.35, 6.6]},
		{"t": "side_table", "p": [-29.0, 3.6]},
		{"t": "radio", "p": [-29.0, 3.6], "y": 0.62, "r": 0, "save": true},
		{"t": "table", "p": [-29.7, 8.45], "s": [1.0, 0.6]},
		{"t": "chair", "p": [-29.7, 7.75], "r": 180},
		{"t": "candle", "p": [-29.25, 8.55], "y": 0.77, "light": "darmi_candle"},
		{"t": "shelf", "p": [-28.35, 5.6], "r": -90, "w": 1.4},
		{"t": "sesajen", "p": [-33.45, 3.5], "inspect": "sesajen"},
	],
	"pawon_g": [
		{"t": "pawon", "p": [-26.5, 8.4], "r": 180, "inspect": "pawon_g", "light": "pawon_embers", "embers": true},
		{"t": "gentong", "p": [-22.7, 8.35]}, {"t": "gentong", "p": [-23.6, 8.45]},
		{"t": "shelf", "p": [-22.35, 4.4], "r": -90, "w": 1.5},
		{"t": "table", "p": [-25.0, 5.9], "s": [1.4, 0.8]},
		{"t": "bench", "p": [-25.0, 6.65], "r": 180},
		{"t": "wardrobe", "p": [-27.55, 4.4], "r": 90, "hide": "lemari_pawon", "w": 1.0},
		{"t": "sack", "p": [-27.55, 7.5]},
	],
	"mirah": [
		{"t": "tikar", "p": [-30.8, -2.4], "s": [1.8, 1.2]},
		{"t": "iron_bed", "p": [-32.9, -4.9], "r": 0, "hide": "kolong_mirah"},
		{"t": "table", "p": [-29.6, -5.45], "s": [1.1, 0.6]},
		{"t": "chair", "p": [-29.6, -4.75], "r": 180},
		{"t": "cradle", "p": [-33.4, -1.2], "r": 90, "id": "cradle_mirah", "inspect": "ayunan_mirah"},
		{"t": "clothes_rail", "p": [-28.12, -2.6], "r": -90, "inspect": "kebaya_mirah"},
		{"t": "sesajen", "p": [-33.5, -2.75], "inspect": "sesajen_mirah", "light": "mirah_candle"},
	],
	"lumbung": [
		{"t": "sack", "p": [-27.5, -5.4]}, {"t": "sack", "p": [-27.45, -4.75], "inspect": "gabah"},
		{"t": "sack", "p": [-27.55, -4.05]}, {"t": "sack", "p": [-26.85, -5.45]},
		{"t": "sack", "p": [-27.45, -5.1], "y": 0.42},
		{"t": "crate", "p": [-23.4, -5.35], "s": 0.8},
		{"t": "crate", "p": [-22.65, -5.4], "s": 0.65},
		{"t": "barrel", "p": [-27.35, -0.75]},
		{"t": "wardrobe", "p": [-22.45, -1.3], "r": -90, "hide": "lemari_lumbung", "w": 1.0},
		{"t": "barred_door", "p": [-25.0, -5.89], "inspect": "barred_door"},
		{"t": "moonbeam", "p": [-23.2, -3.0], "light": "lumbung_moon"},
	],
}

# Pickups: id, item, room, position [x, y-above-floor, z].
const PICKUPS := [
	{"id": "p_camera", "item": "camera", "room": "foyer", "p": [0.6, 1.34, 6.0]},
	{"id": "p_melati", "item": "key_melati", "room": "dining", "p": [11.3, 0.8, 7.0]},
	{"id": "p_kamboja", "item": "key_kamboja", "room": "mirah", "p": [-29.85, 0.79, -5.45]},
	{"id": "p_crank", "item": "crank", "room": "putri", "p": [-10.0, 0.56, 8.15]},
	{"id": "p_kenanga", "item": "key_kenanga", "room": "cellar", "p": [6.1, 0.93, -10.35]},
	{"id": "p_bedong", "item": "bedong", "room": "nursery", "p": [7.5, 0.55, 9.85]},
	{"id": "p_tungku", "item": "key_tungku", "room": "attic", "p": [2.8, 0.42, -6.3]},
	{"id": "bat_1", "item": "battery", "room": "living", "p": [-10.2, 0.47, 8.4]},
	{"id": "bat_2", "item": "battery", "room": "dining", "p": [5.5, 0.92, 9.0]},
	{"id": "bat_3", "item": "battery", "room": "kitchen", "p": [14.5, 0.93, -6.2]},
	{"id": "bat_4", "item": "battery", "room": "gudang", "p": [4.55, 1.13, -6.0]},
	{"id": "bat_5", "item": "battery", "room": "library", "p": [-7.0, 0.0, -0.8]},
	{"id": "bat_6", "item": "battery", "room": "putri", "p": [-8.55, 0.62, 10.5]},
	{"id": "bat_7", "item": "battery", "room": "darsono", "p": [-11.0, 0.8, -10.5]},
	{"id": "bat_8", "item": "battery", "room": "pusaka", "p": [7.0, 0.62, -10.45]},
	{"id": "bat_9", "item": "battery", "room": "pusaka", "p": [5.1, 0.62, -1.2]},
	{"id": "bat_10", "item": "battery", "room": "generator", "p": [14.4, 0.92, -5.0]},
	{"id": "bat_11", "item": "battery", "room": "cell", "p": [11.4, 0.02, 1.2]},
	{"id": "bat_12", "item": "battery", "room": "cellar", "p": [3.2, 0.9, -6.0]},
	{"id": "bat_13", "item": "battery", "room": "sewing", "p": [-4.6, 0.79, -2.7]},
	{"id": "bat_14", "item": "battery", "room": "lumbung", "p": [-23.4, 0.82, -5.35]},
]

# Readable notes: id, note key, room, position.
const NOTE_SPAWNS := [
	{"id": "n_family", "note": "family_photo", "room": "living", "p": [-14.4, 1.24, 6.0]},
	{"id": "n_diary1", "note": "nyonya_diary_1", "room": "library", "p": [-9.4, 0.8, -2.55]},
	{"id": "n_darmi", "note": "darmi_note", "room": "kitchen", "p": [9.6, 0.79, -5.4]},
	{"id": "n_darsono", "note": "darsono_letter", "room": "servant", "p": [-4.3, 0.77, -10.45]},
	{"id": "n_diary2", "note": "nyonya_diary_2", "room": "putri", "p": [-11.45, 0.62, 10.55]},
	{"id": "n_cell", "note": "cell_scratch", "room": "cell", "p": [14.82, 1.3, 1.5], "wall": true},
	{"id": "n_dukun", "note": "dukun_note", "room": "darsono", "p": [-11.8, 0.8, -10.55]},
	{"id": "n_news", "note": "newspaper", "room": "attic", "p": [-2.0, 0.71, -6.4]},
	{"id": "n_laras", "note": "laras_last", "room": "pusaka", "p": [13.9, 0.02, -1.6]},
	{"id": "n_mirah", "note": "mirah_letter", "room": "mirah", "p": [-29.3, 0.78, -5.4]},
	{"id": "n_darmi2", "note": "darmi_note_2", "room": "darmi", "p": [-29.95, 0.78, 8.4]},
]

# Scripted trigger volumes: floor, rect [x1, z1, x2, z2].
const TRIGGERS := [
	{"id": "enter_foyer", "f": "L1", "rect": [-4.5, 3.5, 4.5, 9.0]},
	{"id": "hall1", "f": "L1", "rect": [-15.0, 0.0, 6.0, 3.0]},
	{"id": "library", "f": "L1", "rect": [-14.0, -5.0, -7.0, -0.5]},
	{"id": "stairs_top", "f": "L2", "rect": [1.5, 0.3, 5.0, 4.0]},
	{"id": "nursery", "f": "L2", "rect": [5.2, 3.3, 9.8, 10.8]},
	{"id": "basement", "f": "B", "rect": [0.0, -11.0, 3.0, -8.4]},
	{"id": "kiln_room", "f": "B", "rect": [-9.8, -10.8, -1.2, 2.8]},
	{"id": "attic", "f": "AT", "rect": [-5.0, -7.0, 4.0, -1.0]},
	{"id": "back_yard", "f": "L1", "rect": [7.0, -16.0, 13.0, -11.6]},
	{"id": "well", "f": "L1", "rect": [5.5, -25.5, 12.5, -18.5]},
	{"id": "selasar", "f": "L1", "rect": [-21.0, 0.6, -16.2, 2.4]},
	{"id": "mirah_room", "f": "L1", "rect": [-33.6, -5.6, -28.4, -0.8]},
]

# Blood writing that appears as the story darkens: floor, centre (x, height
# above the floor, z) on a wall line, the way it faces, size in metres (the
# same aspect as its texture, textures/writing_<id>.png).
const WRITINGS := {
	"anakku": {"f": "L1", "p": [6.2, 1.75, 0.0], "n": "+z", "s": [2.2, 1.1]},
	"atas": {"f": "L1", "p": [0.95, 1.65, 0.0], "n": "-z", "s": [1.5, 0.75]},
	"kembalikan": {"f": "L2", "p": [5.6, 1.75, 0.0], "n": "+z", "s": [2.6, 0.8125]},
	"dingin": {"f": "B", "p": [-1.0, 2.52, -1.65], "n": "+x", "s": [2.0, 0.4375]},
}

# Where the ghost likes to wander (room ids). Safe rooms & attic excluded.
const GHOST_ROOMS := ["foyer", "living", "dining", "hall1", "library", "servant", "gudang", "kitchen", "bath1",
	"galeri", "putri", "nursery", "hall2", "darsono", "sewing", "storage2", "pusaka", "bath2",
	"cellar", "generator", "bhall", "bstore", "cell", "kiln", "lorong_g", "pawon_g", "mirah", "lumbung"]


static func room(id: String) -> Dictionary:
	for r in ROOMS:
		if r["id"] == id:
			return r
	return {}


static func floor_of_y(y: float) -> String:
	if y < -1.0:
		return "B"
	if y < 3.4:
		return "L1"
	if y < 7.0:
		return "L2"
	return "AT"


static func room_at(p: Vector3) -> Dictionary:
	var f := floor_of_y(p.y + 0.2)
	for r in ROOMS:
		if r["f"] != f:
			continue
		var rc: Array = r["rect"]
		if p.x >= rc[0] and p.x <= rc[2] and p.z >= rc[1] and p.z <= rc[3]:
			return r
	return {}


static func inside_house(p: Vector3) -> bool:
	if p.x > -15.0 and p.x < 15.0 and p.z > -11.0 and p.z < 11.0 and p.y > -4.0:
		return true
	return in_annex(p)


## Inside the gandhok (the servants' wing).
static func in_annex(p: Vector3) -> bool:
	return p.x > ANNEX_RECT[0] and p.x < ANNEX_RECT[2] and p.z > ANNEX_RECT[1] and p.z < ANNEX_RECT[3] and p.y > -1.0 and p.y < 4.5


## On the covered walkway between the house and the gandhok.
static func on_walkway(p: Vector3) -> bool:
	return p.x > WALKWAY[0] and p.x < WALKWAY[2] and p.z > WALKWAY[1] and p.z < WALKWAY[3] and p.y > -0.6 and p.y < 3.0


static func room_center(r: Dictionary) -> Vector3:
	var rc: Array = r["rect"]
	return Vector3((rc[0] + rc[2]) * 0.5, FLOOR_Y[r["f"]], (rc[1] + rc[3]) * 0.5)
