class_name Props
extends RefCounted
## Procedural furniture. Local space: origin on the floor under the prop,
## front faces +Z. Static props merge into the room's MeshKit; dynamic ones
## (that move, sway or fall) become their own nodes.

const DYNAMIC := ["chandelier", "hang_lamp", "swing_bulb", "rocking_chair", "cradle", "falling_books",
	"music_box", "mannequin", "moonbeam", "hatch", "kiln_fire", "lantern"]

## Interaction volume per prop type: [center, size] in local space.
const AREA := {
	"wardrobe": [Vector3(0, 1.0, 0.12), Vector3(1.4, 2.0, 0.8)],
	"iron_bed": [Vector3(0, 0.35, 0), Vector3(1.2, 0.8, 2.2)],
	"bed": [Vector3(0, 0.35, 0), Vector3(1.6, 0.8, 2.2)],
	"canopy_bed": [Vector3(0, 0.4, 0), Vector3(1.9, 0.9, 2.4)],
	"painting": [Vector3(0, 0, 0.1), Vector3(1.2, 1.4, 0.4)],
	"bathtub": [Vector3(0, 0.5, 0), Vector3(1.9, 1.0, 1.0)],
	"piano": [Vector3(0, 0.8, 0.1), Vector3(1.6, 1.4, 0.9)],
	"gramophone": [Vector3(0, 0.25, 0), Vector3(0.6, 0.6, 0.6)],
	"radio": [Vector3(0, 0.18, 0.05), Vector3(0.6, 0.5, 0.5)],
	"vanity": [Vector3(0, 0.9, 0.1), Vector3(1.3, 1.8, 0.8)],
	"sesajen": [Vector3(0, 0.15, 0), Vector3(0.8, 0.5, 0.8)],
	"pawon": [Vector3(0, 0.5, 0.1), Vector3(1.6, 1.1, 1.1)],
	"backpack": [Vector3(0, 0.25, 0), Vector3(0.7, 0.6, 0.6)],
	"mannequin": [Vector3(0, 0.9, 0), Vector3(0.7, 1.9, 0.7)],
	"gong": [Vector3(0, 0.75, 0.1), Vector3(1.1, 1.5, 0.6)],
	"rocking_chair": [Vector3(0, 0.55, 0), Vector3(0.9, 1.2, 1.1)],
	"sheet": [Vector3(0, 0.6, 0), Vector3(1.3, 1.3, 1.3)],
	"keris_cabinet": [Vector3(0, 1.0, 0.1), Vector3(1.5, 2.0, 0.7)],
	"generator": [Vector3(0, 0.7, 0), Vector3(2.2, 1.5, 1.4)],
	"inspect": [Vector3(0, 0, 0), Vector3(1.2, 2.2, 0.4)],
	"crib": [Vector3(0, 0.6, 0), Vector3(1.4, 1.2, 0.9)],
	"kiln": [Vector3(0, 0.9, 2.15), Vector3(1.8, 1.8, 0.8)],
	"barred_door": [Vector3(0, 1.1, 0.15), Vector3(1.3, 2.2, 0.3)],
	"clothes_rail": [Vector3(0, 1.2, 0.15), Vector3(1.2, 1.4, 0.3)],
	"cradle": [Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 0.7)],
	"sack": [Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.6)],
}

## Where the camera sits when hiding (local), and what kind of hiding it is.
const HIDE := {
	"wardrobe": {"pos": Vector3(0, 1.52, 0.02), "kind": "lemari"},
	"iron_bed": {"pos": Vector3(0, 0.14, 0.45), "kind": "kolong"},
	"bed": {"pos": Vector3(0, 0.12, 0.5), "kind": "kolong"},
	"canopy_bed": {"pos": Vector3(0, 0.14, 0.55), "kind": "kolong"},
}

const WOOD := Color(1, 1, 1)
const DARK_WOOD := Color(0.55, 0.47, 0.42)
const BOOK_COLS := [Color(0.42, 0.1, 0.08), Color(0.18, 0.26, 0.17), Color(0.36, 0.25, 0.14), Color(0.14, 0.16, 0.28),
	Color(0.5, 0.38, 0.18), Color(0.25, 0.12, 0.16), Color(0.55, 0.5, 0.4), Color(0.12, 0.1, 0.09)]
const RUG_COLS := {"fabric_red": Color(0.42, 0.11, 0.09), "fabric_green": Color(0.2, 0.28, 0.2)}


static func local_xf(x: float, y: float, z: float, deg := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(deg)), Vector3(x, y, z))


static func _legs(k: MeshKit, mat: String, w: float, d: float, h: float, inset: float, r: float, xf: Transform3D) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * (w * 0.5 - inset), 0.0, sz * (d * 0.5 - inset))
			if h >= 0.3 and r >= 0.035:
				_turned_leg(k, mat, p, h, r, xf)
			else:
				k.box(mat, p + Vector3(0, h * 0.5, 0), Vector3(r, h, r), xf, false, 63 & ~8)


## Lathe-turned furniture leg: square block at the top where the apron
## joins, then a bead, a slim taper, a bulb and a small foot.
static func _turned_leg(k: MeshKit, mat: String, p: Vector3, h: float, r: float, xf: Transform3D) -> void:
	var blk := minf(h * 0.22, 0.16)
	k.box(mat, p + Vector3(0, h - blk * 0.5, 0), Vector3(r, blk, r), xf, false, 63 & ~4 & ~8)
	var hr := r * 0.5
	var t := h - blk
	k.lathe(mat, [Vector2(hr * 0.78, 0.0), Vector2(hr * 0.95, t * 0.03), Vector2(hr * 0.7, t * 0.08),
		Vector2(hr * 0.62, t * 0.3), Vector2(hr * 0.95, t * 0.5), Vector2(hr * 0.66, t * 0.66),
		Vector2(hr * 0.56, t * 0.86), Vector2(hr * 0.9, t * 0.93), Vector2(hr * 0.9, t)], 8,
		xf * Transform3D(Basis(), p), true, false)


static func _table(k: MeshKit, mat: String, w: float, d: float, h: float, xf: Transform3D, collide := true) -> void:
	k.box(mat, Vector3(0, h - 0.025, 0), Vector3(w, 0.05, d), xf)
	k.box(mat, Vector3(0, h - 0.1, 0), Vector3(w - 0.1, 0.1, d - 0.1), xf, false, 63 & ~4)
	_legs(k, mat, w, d, h - 0.05, 0.07, 0.06, xf)
	if collide:
		k.add_box_shape(Vector3(0, h * 0.5, 0), Vector3(w, h, d), xf)


static func _candle(k: MeshKit, p: Vector3, h: float, xf: Transform3D, ctx: Dictionary, holder := true) -> void:
	if holder:
		k.lathe("brass", [Vector2(0.06, 0), Vector2(0.065, 0.012), Vector2(0.02, 0.02), Vector2(0.018, 0.05)], 8, xf * Transform3D(Basis(), p), true, true)
	var base := p + Vector3(0, 0.05 if holder else 0.0, 0)
	k.cylinder("candle", base, 0.022, h, 7, xf)
	if ctx.has("flames"):
		(ctx["flames"] as Array).append(xf * (base + Vector3(0, h + 0.005, 0)))


static func _flowers(k: MeshKit, xf: Transform3D, c: Vector3, r: float, n: int, rng: RandomNumberGenerator) -> void:
	var cols := [Color(0.95, 0.94, 0.88), Color(0.9, 0.88, 0.8), Color(0.3, 0.44, 0.22), Color(0.95, 0.94, 0.88)]
	for i in n:
		k.color = cols[i % cols.size()]
		var a := rng.randf() * TAU
		var rr := rng.randf() * r
		k.box("plain", c + Vector3(cos(a) * rr, 0.012, sin(a) * rr), Vector3(0.035, 0.02, 0.035), xf)
	k.color = Color.WHITE


## White lilies laid down flat: a green stem with a leaf, and the flower's
## trumpet closed off at the mouth.
static func _lilies(k: MeshKit, xf: Transform3D, c: Vector3, n: int, rng: RandomNumberGenerator) -> void:
	for i in n:
		var a := -0.5 + i * 0.45 + rng.randf_range(-0.12, 0.12)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var base := c + Vector3(rng.randf_range(-0.03, 0.03), 0.0, rng.randf_range(-0.03, 0.03) + i * 0.035) - dir * 0.12
		var tip := base + dir * 0.24
		k.color = Color(0.28, 0.42, 0.2)
		k.rod("plain", base, tip, 0.004, 3, xf)
		k.box("plain", Vector3.ZERO, Vector3(0.06, 0.003, 0.016), xf * Transform3D(Basis(Vector3.UP, -a + 0.45), base + dir * 0.1 + Vector3(0, 0.002, 0.012)))
		k.color = Color(0.95, 0.94, 0.9)
		k.lathe("plain", [Vector2(0.004, 0.0), Vector2(0.01, 0.025), Vector2(0.022, 0.05), Vector2(0.032, 0.062)], 6,
			xf * Transform3D(MeshKit.basis_to(dir + Vector3(0, 0.3, 0)), tip + Vector3(0, 0.006, 0)), false, true)
	k.color = Color.WHITE


## A cavalry sabre lying along +x: the hilt at -x, the blade curving up a
## little toward the point.
static func _sabre(k: MeshKit, xf: Transform3D) -> void:
	k.color = Color(0.62, 0.64, 0.67)
	var n := 8
	var prev := Vector3(-0.3, 0.0, 0.0)
	for i in n:
		var t := float(i + 1) / n
		var p := Vector3(-0.3 + t * 0.78, 0.04 * t * t, 0.0)
		var w := 0.03 * (1.0 - t * 0.6)
		var ang := atan2(p.y - prev.y, p.x - prev.x)
		k.box("glossy", Vector3.ZERO, Vector3(prev.distance_to(p) + 0.004, w, 0.005), xf * Transform3D(Basis(Vector3.BACK, ang), (prev + p) * 0.5))
		prev = p
	# guard, grip, pommel and the brass knuckle-bow
	k.color = Color(0.9, 0.8, 0.6)
	k.box("brass", Vector3(-0.31, 0.0, 0.0), Vector3(0.02, 0.07, 0.03), xf)
	k.sphere("brass", Vector3(-0.455, 0.0, 0.0), 0.018, 3, 6, xf)
	k.rod("brass", Vector3(-0.31, -0.035, 0.0), Vector3(-0.36, -0.058, 0.0), 0.005, 4, xf)
	k.rod("brass", Vector3(-0.36, -0.058, 0.0), Vector3(-0.43, -0.045, 0.0), 0.005, 4, xf)
	k.rod("brass", Vector3(-0.43, -0.045, 0.0), Vector3(-0.455, -0.01, 0.0), 0.005, 4, xf)
	k.color = Color(0.1, 0.08, 0.07)
	k.box("fabric", Vector3(-0.38, 0.0, 0.0), Vector3(0.13, 0.026, 0.024), xf)
	k.color = Color.WHITE


## Rounded edges for furniture (see MeshKit.bevel).
const BEVEL := 0.012


## Static prop into the room kit.
static func build(k: MeshKit, t: String, xf: Transform3D, d: Dictionary, ctx: Dictionary) -> void:
	var keep := k.bevel
	k.bevel = BEVEL
	_build(k, t, xf, d, ctx)
	k.bevel = keep


static func _build(k: MeshKit, t: String, xf: Transform3D, d: Dictionary, ctx: Dictionary) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]
	var ch: float = ctx.get("ceil_h", 3.2)
	match t:
		"rug":
			var s: Array = d.get("s", [2.0, 3.0])
			var col: Color = RUG_COLS.get(d.get("mat", "fabric_red"), Color(0.4, 0.1, 0.08))
			k.color = col
			k.box("fabric", Vector3(0, 0.005, 0), Vector3(s[0], 0.01, s[1]), xf, false, 63 & ~8)
			k.color = col.lightened(0.18)
			k.box("fabric", Vector3(0, 0.011, 0), Vector3(s[0] - 0.3, 0.002, s[1] - 0.3), xf, false, 4)
			k.color = col.darkened(0.25)
			k.box("fabric", Vector3(0, 0.0125, 0), Vector3(maxf(s[0] - 0.7, 0.1), 0.002, maxf(s[1] - 0.7, 0.1)), xf, false, 4)
			k.color = Color.WHITE
		"clock":
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.25, 0), Vector3(0.55, 0.5, 0.38), xf)
			k.box("wood_dark", Vector3(0, 1.15, 0), Vector3(0.45, 1.3, 0.3), xf)
			k.box("wood_dark", Vector3(0, 1.98, 0), Vector3(0.56, 0.6, 0.36), xf)
			k.box("wood_dark", Vector3(0, 2.32, 0), Vector3(0.62, 0.08, 0.4), xf)
			k.color = Color.WHITE
			k.disc("porcelain", Vector3(0, 1.98, 0.182), 0.18, Vector3.BACK, 16, xf)
			k.color = Color(0.05, 0.05, 0.05)
			k.box("plain", Vector3(0.0, 2.03, 0.19), Vector3(0.012, 0.11, 0.005), xf)
			k.box("plain", Vector3(0.04, 1.98, 0.19), Vector3(0.08, 0.012, 0.005), xf)
			k.color = Color.WHITE
			k.box("mirror", Vector3(0, 1.15, 0.152), Vector3(0.28, 0.9, 0.01), xf)
			k.lathe("brass", [Vector2(0.0, 0.0), Vector2(0.07, 0.0)], 10, xf * Transform3D(MeshKit.basis_to(Vector3.BACK), Vector3(0, 0.85, 0.16)))
			k.add_box_shape(Vector3(0, 1.18, 0), Vector3(0.56, 2.36, 0.38), xf)
		"console":
			k.color = DARK_WOOD
			_table(k, "wood_dark", 1.1, 0.42, 0.85, xf)
			k.color = Color.WHITE
			k.lathe("porcelain", [Vector2(0.05, 0), Vector2(0.09, 0.08), Vector2(0.05, 0.22), Vector2(0.06, 0.28)], 10, xf * Transform3D(Basis(), Vector3(-0.3, 0.85, 0)), true)
			k.color = Color(0.3, 0.22, 0.12)
			for i in 5:
				var a := i * 1.3
				k.rod("plain", Vector3(-0.3, 1.1, 0), Vector3(-0.3 + cos(a) * 0.12, 1.42 + 0.05 * sin(i * 2.0), sin(a) * 0.08), 0.006, 3, xf)
			k.color = Color.WHITE
			k.box("brass", Vector3(0.25, 0.97, -0.08), Vector3(0.18, 0.24, 0.02), xf)
			k.box("painting_family", Vector3(0.25, 0.97, -0.068), Vector3(0.14, 0.19, 0.005), xf, false, 16)
		"coat_rack":
			k.cylinder("wood_dark", Vector3.ZERO, 0.025, 1.85, 6, xf)
			k.lathe("wood_dark", [Vector2(0.22, 0), Vector2(0.2, 0.04), Vector2(0.03, 0.08)], 8, xf, true)
			for i in 4:
				var a := i * TAU / 4.0
				k.rod("wood_dark", Vector3(0, 1.7, 0), Vector3(cos(a) * 0.15, 1.82, sin(a) * 0.15), 0.012, 4, xf)
			k.color = Color(0.12, 0.12, 0.13)
			k.box("fabric", Vector3(0.12, 1.15, 0.0), Vector3(0.12, 1.1, 0.45), xf)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.9, 0), Vector3(0.35, 1.8, 0.35), xf)
		"tripod":
			for i in 3:
				var a := i * TAU / 3.0 + 0.5
				k.rod("black", Vector3(0, 1.18, 0), Vector3(cos(a) * 0.42, 0.0, sin(a) * 0.42), 0.012, 4, xf)
			k.cylinder("black", Vector3(0, 1.0, 0), 0.02, 0.22, 6, xf)
			k.box("black", Vector3(0, 1.24, 0), Vector3(0.08, 0.04, 0.08), xf)
			k.add_box_shape(Vector3(0, 0.6, 0), Vector3(0.5, 1.2, 0.5), xf)
		"candle_ring":
			for i in 9:
				var a := i * TAU / 9.0
				var hh := rng.randf_range(0.08, 0.24)
				_candle(k, Vector3(cos(a) * 0.75, 0.0, sin(a) * 0.75), hh, xf, ctx, false)
			_flowers(k, xf, Vector3.ZERO, 0.95, 26, rng)
			k.color = Color(0.86, 0.85, 0.8)
			for i in 40:
				var a2 := i * TAU / 40.0
				k.box("plain", Vector3(cos(a2) * 1.0, 0.003, sin(a2) * 1.0), Vector3(0.09, 0.006, 0.03), xf * Transform3D(Basis(Vector3.UP, -a2), Vector3.ZERO))
			k.color = Color.WHITE
		"backpack":
			k.color = Color(0.22, 0.28, 0.2)
			k.box("fabric", Vector3(0, 0.22, 0), Vector3(0.34, 0.44, 0.2), xf)
			k.box("fabric", Vector3(0, 0.43, 0.02), Vector3(0.35, 0.08, 0.24), xf)
			k.box("fabric", Vector3(0, 0.14, 0.13), Vector3(0.26, 0.18, 0.07), xf)
			k.color = Color(0.1, 0.1, 0.1)
			k.box("fabric", Vector3(-0.1, 0.24, -0.11), Vector3(0.05, 0.4, 0.02), xf)
			k.box("fabric", Vector3(0.1, 0.24, -0.11), Vector3(0.05, 0.4, 0.02), xf)
			k.color = Color.WHITE
			_lilies(k, xf, Vector3(0.3, 0.0, 0.18), 3, rng)
			k.add_box_shape(Vector3(0, 0.22, 0), Vector3(0.36, 0.44, 0.24), xf)
		"sesajen":
			# A little shrine on the floor: a white cloth, candles, a rosary
			# and lilies.
			k.color = Color(0.84, 0.83, 0.78)
			k.box("fabric", Vector3(0, 0.004, 0), Vector3(0.58, 0.008, 0.46), xf, false, 63 & ~8)
			k.color = Color(0.92, 0.91, 0.87)
			k.box("fabric", Vector3(0, 0.0085, 0), Vector3(0.5, 0.002, 0.38), xf, false, 4)
			k.color = Color.WHITE
			_candle(k, Vector3(-0.18, 0.009, -0.13), 0.17, xf, ctx, false)
			_candle(k, Vector3(-0.09, 0.009, -0.16), 0.1, xf, ctx, false)
			_candle(k, Vector3(0.19, 0.009, -0.12), 0.21, xf, ctx, false)
			_lilies(k, xf, Vector3(-0.06, 0.012, 0.08), 3, rng)
			# rosary: a loop of beads and a short tail ending in a cross
			k.color = Color(0.1, 0.07, 0.06)
			for i in 22:
				var a := i * TAU / 22.0
				k.box("glossy", Vector3(0.13 + cos(a) * 0.075, 0.015, -0.01 + sin(a) * 0.05), Vector3(0.011, 0.011, 0.011), xf)
			for i in 4:
				k.box("glossy", Vector3(0.13 + 0.01 * i, 0.015, 0.05 + i * 0.016), Vector3(0.011, 0.011, 0.011), xf)
			k.color = Color(0.9, 0.86, 0.75)
			k.box("brass", Vector3(0.17, 0.013, 0.135), Vector3(0.012, 0.006, 0.05), xf)
			k.box("brass", Vector3(0.17, 0.013, 0.125), Vector3(0.034, 0.006, 0.012), xf)
			k.color = Color.WHITE
		"amben":
			# A servant's plain wooden cot: a thin ticking mattress, a pillow
			# and a grey wool blanket folded over the foot.
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.36, 0), Vector3(0.96, 0.08, 1.96), xf)
			_legs(k, "wood_dark", 0.96, 1.96, 0.32, 0.05, 0.06, xf)
			k.box("wood_dark", Vector3(0, 0.62, -0.955), Vector3(0.96, 0.5, 0.05), xf)
			k.color = Color(0.68, 0.66, 0.58)
			k.box("fabric", Vector3(0, 0.45, 0.01), Vector3(0.9, 0.1, 1.86), xf)
			k.color = Color(0.8, 0.78, 0.72)
			k.box("fabric", Vector3(0, 0.54, -0.7), Vector3(0.55, 0.09, 0.3), xf)
			k.color = Color(0.28, 0.28, 0.3)
			k.box("fabric", Vector3.ZERO, Vector3(0.94, 0.05, 0.62), xf * Transform3D(Basis(Vector3.UP, 0.05), Vector3(0.0, 0.525, 0.55)))
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 2.0), xf)
		"clothes_rail":
			# Peg rail on the wall: a white maid's dress with its apron, and a
			# tartan shawl folded over the right-hand peg.
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 1.78, 0.02), Vector3(1.2, 0.08, 0.04), xf)
			for px in [-0.45, 0.0, 0.45]:
				k.rod("wood_dark", Vector3(px, 1.78, 0.04), Vector3(px, 1.81, 0.14), 0.014, 5, xf)
			var kx := xf * Transform3D(Basis(Vector3.BACK, 0.03), Vector3(-0.45, 1.79, 0.11))
			k.color = Color(0.8, 0.79, 0.74)
			k.box("fabric", Vector3(0, -0.25, 0), Vector3(0.34, 0.46, 0.045), kx)
			k.box("fabric", Vector3(0, -0.02, 0), Vector3(0.12, 0.05, 0.05), kx)
			for sd in [-1.0, 1.0]:
				k.box("fabric", Vector3.ZERO, Vector3(0.1, 0.5, 0.04), kx * Transform3D(Basis(Vector3.BACK, sd * 0.2), Vector3(sd * 0.22, -0.28, 0.0)))
			# the skirt falls from the waist almost to the floor
			k.lathe("fabric", [Vector2(0.3, -1.2), Vector2(0.24, -0.82), Vector2(0.17, -0.47)], 10, kx * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.2)), Vector3.ZERO), true)
			# the apron, whiter than the dress
			k.color = Color(0.93, 0.92, 0.88)
			k.box("fabric", Vector3(0, -0.36, 0.027), Vector3(0.2, 0.2, 0.008), kx)
			k.box("fabric", Vector3(0, -0.47, 0.03), Vector3(0.32, 0.035, 0.012), kx)
			k.box("fabric", Vector3.ZERO, Vector3(0.3, 0.66, 0.008), kx * Transform3D(Basis(Vector3.RIGHT, -0.04), Vector3(0, -0.8, 0.054)))
			# tartan shawl over the right peg: the back half hangs lower
			k.color = Color(0.17, 0.035, 0.03)
			k.box("fabric", Vector3(0.45, 1.37, 0.108), Vector3(0.34, 0.84, 0.012), xf)
			k.color = Color(0.27, 0.055, 0.045)
			k.box("fabric", Vector3(0.45, 1.43, 0.13), Vector3(0.34, 0.72, 0.014), xf)
			k.rod("fabric", Vector3(0.28, 1.79, 0.12), Vector3(0.62, 1.79, 0.12), 0.022, 6, xf)
			# the sett: broad dark-green bands both ways, thin yellow lines
			k.color = Color(0.05, 0.1, 0.07)
			for bx in [-0.1, 0.1]:
				k.box("plain", Vector3(0.45 + bx, 1.43, 0.1385), Vector3(0.06, 0.72, 0.003), xf, false, 16)
			for by in [-0.24, 0.0, 0.24]:
				k.box("plain", Vector3(0.45, 1.43 + by, 0.139), Vector3(0.34, 0.06, 0.003), xf, false, 16)
			k.color = Color(0.025, 0.045, 0.035)
			for bx in [-0.1, 0.1]:
				for by in [-0.24, 0.0, 0.24]:
					k.box("plain", Vector3(0.45 + bx, 1.43 + by, 0.1395), Vector3(0.06, 0.06, 0.003), xf, false, 16)
			k.color = Color(0.48, 0.4, 0.2)
			k.box("plain", Vector3(0.45, 1.43, 0.14), Vector3(0.008, 0.72, 0.003), xf, false, 16)
			for by in [-0.12, 0.12]:
				k.box("plain", Vector3(0.45, 1.43 + by, 0.1405), Vector3(0.34, 0.008, 0.003), xf, false, 16)
			# fringe
			k.color = Color(0.22, 0.045, 0.04)
			for i in 9:
				k.box("plain", Vector3(0.3 + i * 0.0375, 1.05, 0.13), Vector3(0.008, 0.05, 0.006), xf)
			k.color = Color.WHITE
		"barred_door":
			# A door in its frame, planked and nailed shut from the other side
			# (the planks show through the gaps), scored by nails.
			k.color = Color(0.4, 0.33, 0.27)
			k.box("wood_dark", Vector3(0, 1.1, 0.03), Vector3(1.0, 2.2, 0.05), xf, false, 63 & ~32)
			for i in 4:
				k.box("wood_dark", Vector3(-0.375 + i * 0.25, 1.1, 0.058), Vector3(0.012, 2.1, 0.006), xf, false, 16)
			k.color = DARK_WOOD
			k.box("wood_trim", Vector3(-0.56, 1.16, 0.035), Vector3(0.12, 2.32, 0.05), xf, false, 63 & ~32)
			k.box("wood_trim", Vector3(0.56, 1.16, 0.035), Vector3(0.12, 2.32, 0.05), xf, false, 63 & ~32)
			k.box("wood_trim", Vector3(0, 2.3, 0.035), Vector3(1.24, 0.14, 0.055), xf, false, 63 & ~32)
			k.color = Color(0.58, 0.5, 0.4)
			for pl in [[0.45, 0.1], [1.05, -0.13], [1.7, 0.07]]:
				var pxf := xf * Transform3D(Basis(Vector3.BACK, pl[1]), Vector3(0, pl[0], 0.085))
				k.box("wood_rough", Vector3.ZERO, Vector3(1.32, 0.15, 0.03), pxf)
				k.color = Color(0.12, 0.11, 0.1)
				for nx in [-0.56, 0.56]:
					k.box("iron", Vector3(nx, 0.0, 0.017), Vector3(0.022, 0.022, 0.01), pxf, false, 16)
				k.color = Color(0.58, 0.5, 0.4)
			# scratches in the wood, at the height of a kneeling woman
			k.color = Color(0.78, 0.7, 0.58)
			for i in 5:
				var sx := -0.3 + i * 0.07 + rng.randf_range(-0.02, 0.02)
				var sy := rng.randf_range(0.6, 0.85)
				k.box("plain", Vector3(sx, sy, 0.0565), Vector3(0.006, rng.randf_range(0.18, 0.34), 0.002), xf * Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)), Vector3.ZERO), false, 16)
			k.color = Color(0.2, 0.18, 0.16)
			k.lathe("iron", [Vector2(0.0, 0.0), Vector2(0.025, 0.0), Vector2(0.03, 0.02), Vector2(0.0, 0.04)], 8, xf * Transform3D(MeshKit.basis_to(Vector3.BACK), Vector3(0.38, 1.0, 0.055)))
			k.color = Color.WHITE
		"plant":
			k.color = Color(0.5, 0.28, 0.17)
			k.lathe("plain", [Vector2(0.13, 0), Vector2(0.2, 0.32), Vector2(0.22, 0.36), Vector2(0.2, 0.36)], 10, xf, true)
			k.color = Color(0.22, 0.17, 0.08)
			k.disc("plain", Vector3(0, 0.33, 0), 0.19, Vector3.UP, 10, xf)
			for i in 9:
				var a := i * TAU / 9.0 + rng.randf() * 0.3
				var tilt := rng.randf_range(0.5, 1.1)
				var lb := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -tilt)
				k.box("leaf", Vector3(0, 0.25, 0), Vector3(0.09, 0.02, 0.6), xf * Transform3D(lb, Vector3(0, 0.34, 0)) * Transform3D(Basis(), Vector3(0, 0, 0.3)))
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.3, 0), Vector3(0.45, 0.6, 0.45), xf)
		"fireplace":
			k.color = Color(0.78, 0.76, 0.7)
			k.box("plaster", Vector3(-0.7, 0.55, 0), Vector3(0.36, 1.1, 0.7), xf)
			k.box("plaster", Vector3(0.7, 0.55, 0), Vector3(0.36, 1.1, 0.7), xf)
			k.box("plaster", Vector3(0, 1.12, 0), Vector3(1.76, 0.24, 0.7), xf)
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 1.27, 0.03), Vector3(1.95, 0.06, 0.8), xf)
			k.color = Color.WHITE
			k.rect("brick_soot", "z", -0.3, 1, [-0.52, 0.0, 0.52, 1.0], xf)
			k.rect("brick_soot", "x", -0.52, 1, [-0.3, 0.0, 0.35, 1.0], xf)
			k.rect("brick_soot", "x", 0.52, -1, [-0.3, 0.0, 0.35, 1.0], xf)
			k.rect("brick_soot", "y", 1.0, -1, [-0.52, -0.3, 0.52, 0.35], xf)
			k.box("plinth", Vector3(0, 0.03, 0.55), Vector3(1.95, 0.06, 0.4), xf, false, 63 & ~8)
			k.color = Color(0.1, 0.09, 0.09)
			k.lathe("plain", [Vector2(0.4, 0), Vector2(0.25, 0.06), Vector2(0.0, 0.08)], 10, xf * Transform3D(Basis(), Vector3(0, 0, 0.0)))
			k.color = Color.WHITE
			for i in 7:
				k.box("ember", Vector3(rng.randf_range(-0.3, 0.3), 0.06, rng.randf_range(-0.2, 0.15)), Vector3(0.05, 0.03, 0.04), xf)
			k.color = Color(0.2, 0.12, 0.08)
			k.rod("wood_rough", Vector3(-0.25, 0.08, -0.05), Vector3(0.28, 0.1, 0.05), 0.05, 6, xf)
			k.rod("wood_rough", Vector3(-0.2, 0.12, 0.08), Vector3(0.22, 0.09, -0.12), 0.045, 6, xf)
			k.color = Color.WHITE
			for sx in [-0.7, 0.7]:
				k.lathe("brass", [Vector2(0.05, 0), Vector2(0.02, 0.03), Vector2(0.015, 0.22), Vector2(0.03, 0.24)], 8, xf * Transform3D(Basis(), Vector3(sx, 1.3, 0.1)), true, true)
			k.add_box_shape(Vector3(0, 0.65, 0), Vector3(1.8, 1.3, 0.75), xf)
		"painting":
			var s2: Array = d.get("s", [1.0, 1.2])
			var w: float = s2[0]
			var h: float = s2[1]
			var fr := Color(0.72, 0.56, 0.3)
			k.color = fr
			k.box("wood_trim", Vector3(0, h * 0.5 + 0.05, 0), Vector3(w + 0.2, 0.1, 0.05), xf)
			k.box("wood_trim", Vector3(0, -h * 0.5 - 0.05, 0), Vector3(w + 0.2, 0.1, 0.05), xf)
			k.box("wood_trim", Vector3(-w * 0.5 - 0.05, 0, 0), Vector3(0.1, h, 0.05), xf)
			k.box("wood_trim", Vector3(w * 0.5 + 0.05, 0, 0), Vector3(0.1, h, 0.05), xf)
			k.color = Color.WHITE
			var tex: String = d.get("tex", "painting_family")
			var A := xf * Vector3(-w * 0.5, -h * 0.5, 0.012)
			var B := xf * Vector3(w * 0.5, -h * 0.5, 0.012)
			var C := xf * Vector3(w * 0.5, h * 0.5, 0.012)
			var D := xf * Vector3(-w * 0.5, h * 0.5, 0.012)
			k.quad(tex, A, B, C, D, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		"sofa", "armchair":
			var w2: float = d.get("w", 2.0 if t == "sofa" else 0.9)
			var col2: Color = d.get("color", Color(0.4, 0.12, 0.1))
			var dp := 0.86
			# turned bun feet
			k.color = DARK_WOOD
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					k.lathe("wood_dark", [Vector2(0.022, 0.0), Vector2(0.034, 0.025), Vector2(0.04, 0.07), Vector2(0.03, 0.12), Vector2(0.034, 0.14)], 8,
						xf * Transform3D(Basis(), Vector3(sx * (w2 * 0.5 - 0.1), 0.0, sz * (dp * 0.5 - 0.1) + 0.02)), true, true)
			# upholstered base with a darker welt along the top
			k.bevel = 0.03
			k.color = col2
			k.box("fabric", Vector3(0, 0.27, 0.02), Vector3(w2, 0.26, dp - 0.06), xf)
			k.bevel = 0.0
			k.color = col2.darkened(0.35)
			k.box("fabric", Vector3(0, 0.395, dp * 0.5 - 0.005), Vector3(w2 - 0.06, 0.016, 0.016), xf)
			# loose seat cushions
			var n_c := 3 if t == "sofa" else 1
			var inner := w2 - 0.38
			var cw := inner / n_c
			k.bevel = 0.05
			for i in n_c:
				k.color = col2.lightened(0.05 + 0.03 * float(i % 2))
				k.box("fabric", Vector3(-inner * 0.5 + cw * (i + 0.5), 0.47, 0.08), Vector3(cw - 0.014, 0.15, dp - 0.26), xf)
			# raked back with its own cushions
			var bxf := xf * Transform3D(Basis(Vector3.RIGHT, -0.14), Vector3(0, 0.36, -dp * 0.5 + 0.13))
			k.bevel = 0.045
			k.color = col2
			k.box("fabric", Vector3(0, 0.3, -0.02), Vector3(w2, 0.62, 0.2), bxf)
			k.bevel = 0.06
			for i in n_c:
				k.color = col2.lightened(0.02 + 0.03 * float((i + 1) % 2))
				k.box("fabric", Vector3(-inner * 0.5 + cw * (i + 0.5), 0.3, 0.12), Vector3(cw - 0.02, 0.44, 0.15), bxf)
			# rolled arms
			k.bevel = 0.03
			for sx in [-1.0, 1.0]:
				var ax: float = sx * (w2 * 0.5 - 0.1)
				k.color = col2
				k.box("fabric", Vector3(ax, 0.5, 0.02), Vector3(0.2, 0.34, dp - 0.08), xf)
				k.cylinder("fabric", Vector3.ZERO, 0.115, dp - 0.06, 14, xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(ax, 0.66, -(dp - 0.06) * 0.5 + 0.02)), true)
				k.color = col2.darkened(0.3)
				k.disc("fabric", Vector3(ax, 0.66, (dp - 0.06) * 0.5 + 0.023), 0.06, Vector3.BACK, 10, xf)
			k.bevel = BEVEL
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.4, -0.02), Vector3(w2, 0.8, 0.86), xf)
		"coffee_table":
			k.color = DARK_WOOD
			_table(k, "wood_dark", 1.0, 0.6, 0.47, xf)
			k.box("wood_dark", Vector3(0, 0.12, 0), Vector3(0.84, 0.03, 0.44), xf)
			k.color = Color.WHITE
			k.lathe("porcelain", [Vector2(0.03, 0), Vector2(0.045, 0.07), Vector2(0.042, 0.075)], 8, xf * Transform3D(Basis(), Vector3(0.25, 0.47, 0.1)), true)
		"wardrobe":
			var w3: float = d.get("w", 1.3)
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.04, 0), Vector3(w3, 0.08, 0.6), xf, false, 63 & ~8)
			k.box("wood_dark", Vector3(0, 1.04, -0.01), Vector3(w3, 1.92, 0.58), xf)
			k.box("wood_dark", Vector3(0, 2.05, 0), Vector3(w3 + 0.08, 0.1, 0.68), xf)
			k.color = Color(0.62, 0.53, 0.47)
			for sx in [-1.0, 1.0]:
				var dx: float = sx * w3 * 0.25
				k.box("wood_dark", Vector3(dx, 1.04, 0.29), Vector3(w3 * 0.5 - 0.04, 1.82, 0.03), xf)
				k.color = Color(0.08, 0.07, 0.06)
				for i in 7:
					k.box("plain", Vector3(dx, 1.32 + i * 0.07, 0.307), Vector3(w3 * 0.5 - 0.16, 0.022, 0.006), xf, false, 16)
				k.color = Color(0.62, 0.53, 0.47)
				k.box("wood_dark", Vector3(dx, 0.62, 0.306), Vector3(w3 * 0.5 - 0.16, 0.6, 0.01), xf)
			k.color = Color.WHITE
			k.box("brass", Vector3(-0.04, 1.1, 0.32), Vector3(0.02, 0.1, 0.02), xf)
			k.box("brass", Vector3(0.04, 1.1, 0.32), Vector3(0.02, 0.1, 0.02), xf)
			k.add_box_shape(Vector3(0, 1.05, 0), Vector3(w3, 2.1, 0.62), xf)
		"cabinet":
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.95, 0), Vector3(0.9, 1.9, 0.45), xf)
			k.box("wood_dark", Vector3(0, 1.93, 0), Vector3(0.96, 0.06, 0.5), xf)
			k.color = Color(0.25, 0.28, 0.3)
			k.box("glossy", Vector3(0, 1.25, 0.226), Vector3(0.74, 1.1, 0.01), xf, false, 16)
			k.color = Color.WHITE
			k.box("wood_trim", Vector3(0, 1.25, 0.232), Vector3(0.03, 1.1, 0.01), xf)
			k.add_box_shape(Vector3(0, 0.95, 0), Vector3(0.9, 1.9, 0.45), xf)
		"dining_table":
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.74, 0), Vector3(3.6, 0.05, 1.2), xf)
			for sx in [-1.6, 0.0, 1.6]:
				for sz in [-0.5, 0.5]:
					k.lathe("wood_dark", [Vector2(0.04, 0), Vector2(0.05, 0.1), Vector2(0.03, 0.3), Vector2(0.045, 0.5), Vector2(0.035, 0.72)], 8, xf * Transform3D(Basis(), Vector3(sx, 0, sz)))
			k.color = Color(0.72, 0.69, 0.62)
			k.box("fabric", Vector3(0, 0.772, 0), Vector3(3.7, 0.01, 1.32), xf, false, 4)
			k.box("fabric", Vector3(0, 0.66, 0.665), Vector3(3.7, 0.22, 0.01), xf, false, 16 | 32)
			k.box("fabric", Vector3(0, 0.66, -0.665), Vector3(3.7, 0.22, 0.01), xf, false, 16 | 32)
			k.color = Color.WHITE
			for px in [-1.1, 0.0, 1.1]:
				for pz in [-0.38, 0.38]:
					k.lathe("porcelain", [Vector2(0.0, 0.0), Vector2(0.1, 0.005), Vector2(0.12, 0.018)], 10, xf * Transform3D(Basis(), Vector3(px, 0.778, pz)))
			k.lathe("brass", [Vector2(0.08, 0), Vector2(0.03, 0.04), Vector2(0.02, 0.32), Vector2(0.04, 0.34)], 8, xf * Transform3D(Basis(), Vector3(-0.5, 0.778, 0)), true, true)
			k.rod("brass", Vector3(-0.68, 1.05, 0), Vector3(-0.32, 1.05, 0), 0.01, 4, xf)
			for cx in [-0.68, -0.5, -0.32]:
				_candle(k, Vector3(cx, 1.06, 0), 0.08 + absf(cx + 0.5) * 0.3, xf, {}, false)
			k.color = Color(0.32, 0.22, 0.12)
			k.lathe("glossy", [Vector2(0.05, 0), Vector2(0.08, 0.1), Vector2(0.04, 0.22), Vector2(0.05, 0.26)], 8, xf * Transform3D(Basis(), Vector3(0.6, 0.778, 0)), true)
			for i in 6:
				var a3 := i * 1.1
				k.rod("plain", Vector3(0.6, 1.0, 0), Vector3(0.6 + cos(a3) * 0.15, 1.3 - 0.1 * sin(i * 1.7), sin(a3) * 0.12), 0.006, 3, xf)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.39, 0), Vector3(3.6, 0.78, 1.2), xf)
		"chair":
			k.color = DARK_WOOD
			_legs(k, "wood_dark", 0.44, 0.44, 0.44, 0.03, 0.04, xf)
			k.box("wood_dark", Vector3(0, 0.46, 0), Vector3(0.46, 0.04, 0.46), xf)
			k.box("wood_dark", Vector3(-0.19, 0.74, -0.2), Vector3(0.04, 0.56, 0.04), xf)
			k.box("wood_dark", Vector3(0.19, 0.74, -0.2), Vector3(0.04, 0.56, 0.04), xf)
			k.box("wood_dark", Vector3(0, 0.92, -0.2), Vector3(0.42, 0.12, 0.03), xf)
			k.box("wood_dark", Vector3(0, 0.66, -0.2), Vector3(0.06, 0.32, 0.02), xf)
			k.color = Color(0.4, 0.13, 0.1)
			k.bevel = 0.02
			k.box("fabric", Vector3(0, 0.5, 0.01), Vector3(0.41, 0.05, 0.41), xf, false, 63 & ~8)
			k.bevel = BEVEL
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.3, 0), Vector3(0.46, 0.6, 0.46), xf)
		"sideboard":
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.46, 0), Vector3(1.8, 0.8, 0.5), xf)
			k.box("wood_dark", Vector3(0, 0.88, 0), Vector3(1.86, 0.04, 0.54), xf)
			_legs(k, "wood_dark", 1.7, 0.42, 0.08, 0.04, 0.05, xf)
			k.color = Color(0.45, 0.38, 0.33)
			for i in 3:
				k.box("wood_dark", Vector3(-0.6 + i * 0.6, 0.72, 0.252), Vector3(0.54, 0.16, 0.01), xf, false, 16)
				k.box("wood_dark", Vector3(-0.6 + i * 0.6, 0.38, 0.252), Vector3(0.54, 0.42, 0.01), xf, false, 16)
			k.color = Color.WHITE
			for i in 3:
				k.box("brass", Vector3(-0.6 + i * 0.6, 0.72, 0.26), Vector3(0.08, 0.015, 0.015), xf)
			k.lathe("porcelain", [Vector2(0.06, 0), Vector2(0.1, 0.12), Vector2(0.05, 0.3), Vector2(0.07, 0.34)], 10, xf * Transform3D(Basis(), Vector3(-0.6, 0.9, 0)), true)
			k.add_box_shape(Vector3(0, 0.45, 0), Vector3(1.86, 0.9, 0.54), xf)
		"side_table":
			k.color = DARK_WOOD
			k.lathe("wood_dark", [Vector2(0.18, 0), Vector2(0.15, 0.03), Vector2(0.03, 0.05), Vector2(0.03, 0.56), Vector2(0.3, 0.57), Vector2(0.3, 0.6), Vector2(0.0, 0.61)], 12, xf, true)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.6), xf)
		"bench":
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.43, 0), Vector3(1.4, 0.05, 0.38), xf)
			_legs(k, "wood_dark", 1.3, 0.3, 0.41, 0.04, 0.05, xf)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.23, 0), Vector3(1.4, 0.46, 0.38), xf)
		"bookshelf":
			var w4: float = d.get("w", 2.2)
			var dp := 0.42
			k.color = DARK_WOOD
			for sx in [-1.0, 1.0]:
				k.box("wood_dark", Vector3(sx * (w4 * 0.5 - 0.025), 1.2, 0), Vector3(0.05, 2.4, dp), xf)
			k.box("wood_dark", Vector3(0, 1.2, -dp * 0.5 + 0.01), Vector3(w4, 2.4, 0.02), xf, false, 16)
			k.box("wood_dark", Vector3(0, 2.42, 0), Vector3(w4 + 0.08, 0.06, dp + 0.05), xf)
			var levels := [0.06, 0.5, 0.94, 1.38, 1.82]
			for ly in levels:
				k.box("wood_dark", Vector3(0, ly, 0), Vector3(w4 - 0.1, 0.03, dp - 0.02), xf)
			k.color = Color.WHITE
			for ly in levels:
				var x := -w4 * 0.5 + 0.06
				while x < w4 * 0.5 - 0.1:
					if rng.randf() < 0.07:
						x += rng.randf_range(0.08, 0.25)
						continue
					var bw := rng.randf_range(0.025, 0.065)
					var bh := rng.randf_range(0.22, 0.36)
					var bd := rng.randf_range(0.19, 0.27)
					k.color = (BOOK_COLS[rng.randi() % BOOK_COLS.size()] as Color) * rng.randf_range(0.75, 1.15)
					var lean := 0.0
					if rng.randf() < 0.06:
						lean = rng.randf_range(0.15, 0.35)
					var bxf := xf * Transform3D(Basis(Vector3.BACK, -lean), Vector3(x + bw * 0.5, ly + 0.015, -dp * 0.5 + 0.03 + bd * 0.5))
					k.box("fabric", Vector3(0, bh * 0.5, 0), Vector3(bw, bh, bd), bxf, false, 1 | 2 | 4 | 16)
					x += bw + 0.002 + lean * 0.25
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 1.2, 0), Vector3(w4, 2.4, dp), xf)
		"desk":
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.755, 0), Vector3(1.4, 0.05, 0.7), xf)
			k.box("wood_dark", Vector3(0.43, 0.37, 0), Vector3(0.46, 0.72, 0.64), xf)
			k.box("wood_dark", Vector3(-0.64, 0.37, 0), Vector3(0.06, 0.72, 0.64), xf)
			k.box("wood_dark", Vector3(0, 0.37, -0.3), Vector3(1.3, 0.72, 0.03), xf)
			k.color = Color(0.4, 0.34, 0.3)
			for i in 3:
				k.box("wood_dark", Vector3(0.43, 0.6 - i * 0.22, 0.322), Vector3(0.4, 0.18, 0.01), xf, false, 16)
			k.color = Color.WHITE
			for i in 3:
				k.box("brass", Vector3(0.43, 0.6 - i * 0.22, 0.33), Vector3(0.06, 0.015, 0.015), xf)
			k.lathe("brass", [Vector2(0.07, 0), Vector2(0.02, 0.02), Vector2(0.012, 0.35), Vector2(0.0, 0.36)], 8, xf * Transform3D(Basis(), Vector3(-0.5, 0.78, -0.2)), true)
			k.color = Color(0.2, 0.35, 0.22)
			k.lathe("glossy", [Vector2(0.13, 0), Vector2(0.06, 0.1), Vector2(0.0, 0.11)], 10, xf * Transform3D(Basis(), Vector3(-0.5, 1.06, -0.2)))
			k.color = Color(0.82, 0.78, 0.68)
			k.box("plain", Vector3(0.1, 0.785, 0.05), Vector3(0.22, 0.005, 0.3), xf * Transform3D(Basis(Vector3.UP, 0.2), Vector3.ZERO), false, 4)
			k.box("plain", Vector3(0.3, 0.786, -0.12), Vector3(0.22, 0.005, 0.3), xf * Transform3D(Basis(Vector3.UP, -0.4), Vector3.ZERO), false, 4)
			k.color = Color(0.05, 0.05, 0.08)
			k.lathe("glossy", [Vector2(0.03, 0), Vector2(0.03, 0.04), Vector2(0.01, 0.05)], 6, xf * Transform3D(Basis(), Vector3(0.55, 0.78, -0.22)), true, true)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.39, 0), Vector3(1.4, 0.78, 0.7), xf)
		"globe":
			k.color = DARK_WOOD
			k.lathe("wood_dark", [Vector2(0.25, 0), Vector2(0.22, 0.05), Vector2(0.04, 0.08), Vector2(0.03, 0.7)], 10, xf, true)
			k.color = Color(0.55, 0.48, 0.32)
			k.sphere("plain", Vector3(0, 0.95, 0), 0.22, 8, 12, xf)
			k.color = Color.WHITE
			k.rod("brass", Vector3(0, 0.7, 0), Vector3(0, 1.2, 0), 0.008, 4, xf)
			k.add_box_shape(Vector3(0, 0.55, 0), Vector3(0.5, 1.1, 0.5), xf)
		"bathtub":
			k.box("porcelain", Vector3(0, 0.45, 0), Vector3(1.7, 0.54, 0.8), xf, false, 63 & ~4 & ~8)
			k.rect("porcelain", "y", 0.72, 1, [-0.85, -0.4, 0.85, -0.32], xf)
			k.rect("porcelain", "y", 0.72, 1, [-0.85, 0.32, 0.85, 0.4], xf)
			k.rect("porcelain", "y", 0.72, 1, [-0.85, -0.32, -0.77, 0.32], xf)
			k.rect("porcelain", "y", 0.72, 1, [0.77, -0.32, 0.85, 0.32], xf)
			k.rect("porcelain", "z", -0.32, 1, [-0.77, 0.6, 0.77, 0.72], xf)
			k.rect("porcelain", "z", 0.32, -1, [-0.77, 0.6, 0.77, 0.72], xf)
			k.rect("porcelain", "x", -0.77, 1, [-0.32, 0.6, 0.32, 0.72], xf)
			k.rect("porcelain", "x", 0.77, -1, [-0.32, 0.6, 0.32, 0.72], xf)
			k.rect("water_dark", "y", 0.6, 1, [-0.77, -0.32, 0.77, 0.32], xf)
			k.color = Color(0.02, 0.02, 0.02)
			for i in 10:
				var a4 := rng.randf() * TAU
				var p0 := Vector3(rng.randf_range(-0.6, 0.6), 0.603, rng.randf_range(-0.25, 0.25))
				k.rod("plain", p0, p0 + Vector3(cos(a4) * 0.4, 0.0, sin(a4) * 0.15), 0.003, 3, xf)
			k.color = Color.WHITE
			for sx in [-0.7, 0.7]:
				for sz in [-0.3, 0.3]:
					k.lathe("brass", [Vector2(0.05, 0), Vector2(0.03, 0.1), Vector2(0.05, 0.18)], 6, xf * Transform3D(Basis(), Vector3(sx, 0.0, sz)), true, true)
			k.add_box_shape(Vector3(0, 0.36, 0), Vector3(1.7, 0.72, 0.8), xf)
		"sink":
			k.lathe("porcelain", [Vector2(0.12, 0), Vector2(0.08, 0.1), Vector2(0.06, 0.7), Vector2(0.1, 0.76)], 10, xf * Transform3D(Basis(), Vector3(0, 0, -0.05)), true)
			k.box("porcelain", Vector3(0, 0.82, 0), Vector3(0.56, 0.14, 0.42), xf)
			k.rect("water_dark", "y", 0.885, 1, [-0.2, -0.13, 0.2, 0.15], xf)
			k.rod("brass", Vector3(0, 0.88, -0.18), Vector3(0, 0.98, -0.18), 0.012, 5, xf)
			k.rod("brass", Vector3(0, 0.98, -0.18), Vector3(0, 0.97, -0.06), 0.01, 5, xf)
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 1.5, -0.19), Vector3(0.56, 0.74, 0.03), xf)
			k.color = Color.WHITE
			k.box("mirror", Vector3(0, 1.5, -0.17), Vector3(0.46, 0.64, 0.01), xf, false, 16)
			k.add_box_shape(Vector3(0, 0.45, 0), Vector3(0.56, 0.9, 0.42), xf)
		"toilet":
			k.lathe("porcelain", [Vector2(0.14, 0), Vector2(0.12, 0.2), Vector2(0.2, 0.4), Vector2(0.18, 0.42), Vector2(0.0, 0.42)], 10, xf * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 1.3)), Vector3(0, 0, 0.08)))
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.425, 0.08), Vector3(0.38, 0.025, 0.46), xf)
			k.color = Color.WHITE
			k.box("porcelain", Vector3(0, 1.85, -0.2), Vector3(0.45, 0.26, 0.2), xf)
			k.rod("metal_rust", Vector3(0.1, 1.72, -0.22), Vector3(0.1, 0.35, -0.22), 0.02, 5, xf)
			k.rod("metal_rust", Vector3(-0.18, 1.72, -0.12), Vector3(-0.18, 1.2, -0.12), 0.004, 3, xf)
			k.add_box_shape(Vector3(0, 0.22, 0.05), Vector3(0.42, 0.44, 0.6), xf)
		"tikar":
			# An oval braided rag rug.
			var s3: Array = d.get("s", [1.6, 1.0])
			var ov := xf * Transform3D(Basis().scaled(Vector3(s3[0] * 0.5, 1.0, s3[1] * 0.5)), Vector3.ZERO)
			var rings := [[1.0, Color(0.33, 0.25, 0.2)], [0.82, Color(0.45, 0.2, 0.15)], [0.64, Color(0.36, 0.34, 0.28)],
				[0.44, Color(0.42, 0.3, 0.2)], [0.24, Color(0.3, 0.22, 0.18)]]
			for i in rings.size():
				k.color = rings[i][1]
				k.disc("fabric", Vector3(0, 0.004 + i * 0.0015, 0), rings[i][0], Vector3.UP, 20, ov)
			k.color = Color.WHITE
		"iron_bed":
			for sz in [-1.0, 1.0]:
				var hz: float = sz * 0.98
				var top := 1.0 if sz < 0 else 0.75
				k.rod("iron", Vector3(-0.48, 0, hz), Vector3(-0.48, top, hz), 0.022, 5, xf)
				k.rod("iron", Vector3(0.48, 0, hz), Vector3(0.48, top, hz), 0.022, 5, xf)
				k.rod("iron", Vector3(-0.48, top, hz), Vector3(0.48, top, hz), 0.018, 5, xf)
				for i in 6:
					var bx := -0.35 + i * 0.14
					k.rod("iron", Vector3(bx, 0.45, hz), Vector3(bx, top, hz), 0.008, 4, xf)
			for sx in [-0.48, 0.48]:
				k.box("iron", Vector3(sx, 0.4, 0), Vector3(0.03, 0.05, 1.96), xf)
			k.color = Color(0.55, 0.52, 0.45)
			k.box("fabric", Vector3(0, 0.5, 0), Vector3(0.9, 0.15, 1.9), xf)
			k.color = Color(0.7, 0.68, 0.62)
			k.box("fabric", Vector3(0, 0.62, -0.75), Vector3(0.6, 0.1, 0.32), xf)
			k.color = Color(0.32, 0.3, 0.38)
			k.box("fabric", Vector3(0.05, 0.6, 0.35), Vector3(0.94, 0.06, 1.1), xf * Transform3D(Basis(Vector3.UP, 0.08), Vector3.ZERO))
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.3, 0), Vector3(1.0, 0.6, 2.0), xf)
		"table":
			var s4: Array = d.get("s", [1.2, 0.7])
			k.color = DARK_WOOD
			_table(k, "wood_dark", s4[0], s4[1], 0.76, xf)
			k.color = Color.WHITE
		"piano":
			k.color = Color(0.22, 0.17, 0.15)
			k.box("wood_dark", Vector3(0, 0.66, -0.13), Vector3(1.5, 1.32, 0.34), xf)
			k.box("wood_dark", Vector3(0, 0.3, 0.1), Vector3(1.5, 0.6, 0.14), xf)
			k.box("wood_dark", Vector3(0, 0.71, 0.12), Vector3(1.5, 0.08, 0.32), xf)
			k.box("wood_dark", Vector3(0, 1.33, -0.12), Vector3(1.56, 0.04, 0.38), xf)
			for sx in [-0.72, 0.72]:
				k.box("wood_dark", Vector3(sx, 0.85, 0.12), Vector3(0.06, 0.3, 0.32), xf)
				k.box("wood_dark", Vector3(sx, 0.05, 0.25), Vector3(0.06, 0.1, 0.12), xf)
			k.color = Color.WHITE
			k.box("porcelain", Vector3(0, 0.765, 0.2), Vector3(1.32, 0.03, 0.15), xf)
			k.color = Color(0.03, 0.03, 0.03)
			for i in 36:
				if i % 7 == 2 or i % 7 == 6:
					continue
				var kx := -0.64 + i * 0.0365
				k.box("plain", Vector3(kx, 0.79, 0.17), Vector3(0.018, 0.02, 0.09), xf)
			k.color = Color(0.82, 0.78, 0.68)
			k.box("plain", Vector3(-0.15, 1.0, 0.04), Vector3(0.24, 0.32, 0.005), xf * Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3.ZERO))
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.66, 0), Vector3(1.5, 1.32, 0.6), xf)
		"gramophone":
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.06, 0), Vector3(0.32, 0.12, 0.32), xf)
			k.color = Color(0.05, 0.05, 0.05)
			k.lathe("glossy", [Vector2(0.13, 0), Vector2(0.13, 0.008), Vector2(0.0, 0.008)], 14, xf * Transform3D(Basis(), Vector3(0, 0.12, 0)))
			k.color = Color.WHITE
			k.rod("brass", Vector3(0.12, 0.14, -0.12), Vector3(0.05, 0.14, 0.04), 0.006, 4, xf)
			var hb := Basis(Vector3.RIGHT, -0.9) * Basis(Vector3.UP, 0.0)
			k.rod("brass", Vector3(0.12, 0.12, -0.12), Vector3(0.12, 0.26, -0.14), 0.012, 5, xf)
			k.lathe("brass", [Vector2(0.015, 0), Vector2(0.03, 0.15), Vector2(0.08, 0.3), Vector2(0.2, 0.42)], 12, xf * Transform3D(hb, Vector3(0.12, 0.26, -0.14)))
			k.add_box_shape(Vector3(0, 0.2, 0), Vector3(0.34, 0.4, 0.34), xf)
		"radio":
			k.color = Color(0.48, 0.3, 0.17)
			k.box("wood_dark", Vector3(0, 0.16, 0), Vector3(0.44, 0.32, 0.24), xf)
			k.lathe("wood_dark", [Vector2(0.22, 0.0), Vector2(0.2, 0.06), Vector2(0.12, 0.1), Vector2(0.0, 0.11)], 10, xf * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.55)), Vector3(0, 0.32, 0)))
			k.color = Color(0.55, 0.46, 0.32)
			k.box("fabric", Vector3(-0.07, 0.17, 0.121), Vector3(0.22, 0.2, 0.005), xf, false, 16)
			k.color = Color.WHITE
			k.box("glow_warm", Vector3(0.12, 0.22, 0.122), Vector3(0.11, 0.04, 0.004), xf, false, 16)
			for i in 2:
				k.lathe("brass", [Vector2(0.025, 0), Vector2(0.025, 0.02), Vector2(0, 0.022)], 8, xf * Transform3D(MeshKit.basis_to(Vector3.BACK), Vector3(0.08 + i * 0.08, 0.1, 0.12)))
		"candle":
			_candle(k, Vector3.ZERO, 0.16, xf, ctx, true)
		"shelf":
			var w5: float = d.get("w", 1.6)
			k.color = Color(0.5, 0.42, 0.34)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					k.box("wood_rough", Vector3(sx * (w5 * 0.5 - 0.03), 0.95, sz * 0.19), Vector3(0.05, 1.9, 0.05), xf)
			for ly in [0.1, 0.6, 1.1, 1.6]:
				k.box("wood_rough", Vector3(0, ly, 0), Vector3(w5, 0.03, 0.42), xf)
			k.color = Color.WHITE
			for ly in [0.1, 0.6, 1.1, 1.6]:
				var x2 := -w5 * 0.5 + 0.15
				while x2 < w5 * 0.5 - 0.15:
					var pick := rng.randi() % 3
					if pick == 0:
						k.color = Color(0.45, 0.3, 0.18) * rng.randf_range(0.7, 1.2)
						var jr := rng.randf_range(0.05, 0.09)
						var jh := rng.randf_range(0.14, 0.3)
						k.lathe("glossy", [Vector2(jr * 0.8, 0), Vector2(jr, jh * 0.3), Vector2(jr, jh * 0.8), Vector2(jr * 0.6, jh), Vector2(0, jh)], 8, xf * Transform3D(Basis(), Vector3(x2, ly + 0.015, rng.randf_range(-0.08, 0.08))), true)
						x2 += jr * 2.0 + 0.05
					elif pick == 1:
						k.color = Color(0.6, 0.5, 0.36) * rng.randf_range(0.7, 1.1)
						var bs := rng.randf_range(0.15, 0.3)
						k.box("wood_rough", Vector3(x2 + bs * 0.5, ly + 0.015 + bs * 0.35, 0), Vector3(bs, bs * 0.7, bs * 0.9), xf)
						x2 += bs + 0.04
					else:
						x2 += rng.randf_range(0.1, 0.25)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.95, 0), Vector3(w5, 1.9, 0.42), xf)
		"crate":
			var cs: float = d.get("s", 0.8)
			k.color = Color(0.62, 0.52, 0.38)
			k.box("wood_rough", Vector3(0, cs * 0.5, 0), Vector3(cs, cs, cs), xf)
			k.color = Color(0.5, 0.4, 0.28)
			for sz in [-1.0, 1.0]:
				k.box("wood_rough", Vector3(0, cs * 0.5, sz * (cs * 0.5 + 0.01)), Vector3(cs * 0.96, 0.08, 0.02), xf, false, 16 | 32)
				k.box("wood_rough", Vector3(0, cs * 0.85, sz * (cs * 0.5 + 0.01)), Vector3(cs * 0.96, 0.08, 0.02), xf, false, 16 | 32)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, cs * 0.5, 0), Vector3(cs, cs, cs), xf)
		"sack":
			# a burlap sack, slumped, its neck tied off with twine
			k.color = Color(0.46, 0.4, 0.29)
			k.lathe("fabric", [Vector2(0.22, 0.0), Vector2(0.28, 0.08), Vector2(0.27, 0.3), Vector2(0.2, 0.45), Vector2(0.08, 0.53), Vector2(0.055, 0.57), Vector2(0.09, 0.64), Vector2(0.05, 0.66)], 9, xf * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.8)), Vector3.ZERO), true, true)
			k.color = Color(0.3, 0.25, 0.18)
			k.lathe("fabric", [Vector2(0.062, 0.55), Vector2(0.062, 0.58)], 6, xf * Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.8)), Vector3.ZERO))
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.25, 0), Vector3(0.5, 0.5, 0.45), xf)
		"pawon":
			# A black cast-iron kitchen range against a brick splashback: two
			# ovens, the firebox between them, hotplates, a brass rail and a
			# flue up through the ceiling.
			var hot: bool = d.get("embers", false)
			k.color = Color(0.55, 0.45, 0.4)
			k.box("brick", Vector3(0, 1.3, -0.44), Vector3(1.7, 2.6, 0.06), xf)
			k.color = Color(0.3, 0.3, 0.31)
			k.box("iron", Vector3(0, 0.41, -0.02), Vector3(1.4, 0.82, 0.8), xf)
			k.box("iron", Vector3(0, 0.845, 0.0), Vector3(1.48, 0.05, 0.86), xf)
			for hx in [-0.47, 0.47]:
				k.color = Color(0.38, 0.38, 0.39)
				k.box("iron", Vector3(hx, 0.47, 0.385), Vector3(0.36, 0.42, 0.03), xf)
				k.color = Color(0.9, 0.8, 0.6)
				k.box("brass", Vector3(hx + sign(hx) * -0.13, 0.52, 0.41), Vector3(0.025, 0.1, 0.025), xf)
			# firebox between the ovens, the ash pit below it
			k.color = Color(0.04, 0.04, 0.04)
			k.box("plain", Vector3(0, 0.5, 0.381), Vector3(0.3, 0.26, 0.01), xf, false, 16)
			k.box("plain", Vector3(0, 0.17, 0.381), Vector3(0.3, 0.12, 0.01), xf, false, 16)
			if hot:
				k.color = Color(1.0, 0.42, 0.14)
				k.box("glow_warm", Vector3(0, 0.44, 0.387), Vector3(0.26, 0.1, 0.004), xf, false, 16)
				k.color = Color(0.85, 0.22, 0.05)
				k.box("glow_warm", Vector3(0, 0.51, 0.388), Vector3(0.22, 0.05, 0.004), xf, false, 16)
			k.color = Color(0.2, 0.2, 0.21)
			for i in 5:
				k.box("iron", Vector3(-0.12 + i * 0.06, 0.5, 0.393), Vector3(0.018, 0.26, 0.012), xf)
			# hotplates
			k.color = Color(0.07, 0.07, 0.07)
			for hx in [-0.38, 0.38]:
				k.disc("plain", Vector3(hx, 0.871, 0.05), 0.16, Vector3.UP, 14, xf)
			# brass rail along the front
			k.color = Color(0.9, 0.8, 0.6)
			k.rod("brass", Vector3(-0.7, 0.76, 0.47), Vector3(0.7, 0.76, 0.47), 0.012, 6, xf)
			for rx in [-0.7, 0.7]:
				k.rod("brass", Vector3(rx, 0.76, 0.4), Vector3(rx, 0.76, 0.47), 0.01, 4, xf)
			# flue
			k.color = Color(0.25, 0.25, 0.26)
			k.cylinder("iron", Vector3(0, 0.87, -0.3), 0.075, ch - 0.87, 8, xf, false)
			# the kettle
			var kc := Vector3(-0.38, 0.872, 0.05)
			k.color = Color(0.14, 0.14, 0.14)
			k.lathe("metal_rust", [Vector2(0.1, 0.0), Vector2(0.13, 0.06), Vector2(0.12, 0.14), Vector2(0.05, 0.19), Vector2(0.03, 0.21)], 10, xf * Transform3D(Basis(), kc), true, true)
			k.rod("metal_rust", kc + Vector3(0.1, 0.07, 0.0), kc + Vector3(0.19, 0.15, 0.0), 0.012, 4, xf)
			k.rod("iron", kc + Vector3(0.0, 0.17, -0.08), kc + Vector3(0.0, 0.26, -0.03), 0.007, 4, xf)
			k.rod("iron", kc + Vector3(0.0, 0.26, -0.03), kc + Vector3(0.0, 0.26, 0.03), 0.007, 4, xf)
			k.rod("iron", kc + Vector3(0.0, 0.26, 0.03), kc + Vector3(0.0, 0.17, 0.08), 0.007, 4, xf)
			if hot:
				# a little pan of porridge, still warm
				var pc := Vector3(0.38, 0.872, 0.05)
				k.color = Color(0.5, 0.48, 0.45)
				k.lathe("metal_rust", [Vector2(0.0, 0.0), Vector2(0.11, 0.0), Vector2(0.11, 0.08), Vector2(0.104, 0.08), Vector2(0.104, 0.006), Vector2(0.0, 0.006)], 12, xf * Transform3D(Basis(), pc), false, false, 1.0, false)
				k.rod("iron", pc + Vector3(0.11, 0.06, 0.0), pc + Vector3(0.3, 0.075, 0.07), 0.011, 4, xf)
				k.color = Color(0.9, 0.86, 0.74)
				k.disc("plain", pc + Vector3(0, 0.06, 0), 0.103, Vector3.UP, 12, xf)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.43, 0), Vector3(1.48, 0.86, 0.9), xf)
		"counter":
			var w6: float = d.get("w", 3.0)
			k.color = Color(0.5, 0.42, 0.33)
			k.box("wood_dark", Vector3(0, 0.44, -0.02), Vector3(w6, 0.84, 0.56), xf)
			k.color = Color(0.36, 0.3, 0.24)
			var nd := int(w6 / 0.6)
			for i in nd:
				k.box("wood_dark", Vector3(-w6 * 0.5 + 0.3 + i * 0.6, 0.42, 0.262), Vector3(0.54, 0.7, 0.01), xf, false, 16)
			k.color = Color.WHITE
			k.box("tile_white", Vector3(0, 0.885, 0), Vector3(w6 + 0.04, 0.05, 0.62), xf)
			k.color = Color(0.4, 0.25, 0.15)
			k.lathe("plain", [Vector2(0.09, 0), Vector2(0.13, 0.12), Vector2(0.07, 0.25), Vector2(0.08, 0.28)], 10, xf * Transform3D(Basis(), Vector3(-w6 * 0.5 + 0.4, 0.91, 0)), true)
			k.color = Color(0.12, 0.12, 0.12)
			k.lathe("metal_rust", [Vector2(0.13, 0), Vector2(0.16, 0.14), Vector2(0.0, 0.14)], 10, xf * Transform3D(Basis(), Vector3(w6 * 0.5 - 0.5, 0.91, 0.05)), true)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.45, 0), Vector3(w6, 0.9, 0.6), xf)
		"gentong":
			# A salt-glazed stoneware crock with a wooden lid.
			k.color = Color(0.72, 0.66, 0.54)
			k.lathe("glossy", [Vector2(0.2, 0.0), Vector2(0.24, 0.04), Vector2(0.25, 0.36)], 12, xf, true)
			k.color = Color(0.36, 0.23, 0.13)
			k.lathe("glossy", [Vector2(0.25, 0.36), Vector2(0.24, 0.5), Vector2(0.21, 0.56), Vector2(0.22, 0.6)], 12, xf)
			k.color = Color(0.5, 0.42, 0.32)
			k.disc("wood_rough", Vector3(0, 0.6, 0), 0.215, Vector3.UP, 12, xf)
			k.lathe("wood_rough", [Vector2(0.03, 0.6), Vector2(0.03, 0.635), Vector2(0.0, 0.64)], 6, xf)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.31, 0), Vector3(0.5, 0.62, 0.5), xf)
		"canopy_bed":
			k.color = DARK_WOOD
			for sx in [-0.82, 0.82]:
				for sz in [-1.05, 1.05]:
					k.lathe("wood_dark", [Vector2(0.06, 0), Vector2(0.05, 0.4), Vector2(0.07, 0.6), Vector2(0.035, 0.9), Vector2(0.035, 2.25), Vector2(0.05, 2.3)], 8, xf * Transform3D(Basis(), Vector3(sx, 0, sz)))
			k.box("wood_dark", Vector3(0, 0.95, -1.05), Vector3(1.64, 1.0, 0.06), xf)
			k.box("wood_dark", Vector3(0, 0.38, 0), Vector3(1.64, 0.2, 2.1), xf)
			for sz in [-1.05, 1.05]:
				k.box("wood_dark", Vector3(0, 2.28, sz), Vector3(1.7, 0.1, 0.06), xf)
			for sx in [-0.82, 0.82]:
				k.box("wood_dark", Vector3(sx, 2.28, 0), Vector3(0.06, 0.1, 2.16), xf)
			k.color = Color(0.82, 0.8, 0.72)
			k.box("fabric", Vector3(0, 0.58, 0.02), Vector3(1.56, 0.22, 2.0), xf)
			k.color = Color(0.9, 0.88, 0.82)
			k.box("fabric", Vector3(-0.38, 0.74, -0.78), Vector3(0.6, 0.14, 0.34), xf)
			k.box("fabric", Vector3(0.38, 0.74, -0.78), Vector3(0.6, 0.14, 0.34), xf)
			k.color = Color(0.45, 0.1, 0.09)
			k.box("fabric", Vector3(0, 0.71, 0.35), Vector3(1.62, 0.06, 1.3), xf)
			k.box("fabric", Vector3(0, 0.5, 1.0), Vector3(1.62, 0.42, 0.04), xf)
			k.color = Color(0.85, 0.83, 0.76)
			for sx in [-0.86, 0.86]:
				for sz in [-1.08, 1.08]:
					k.box("fabric", Vector3(sx, 1.45, sz), Vector3(0.04, 1.65, 0.28), xf)
			k.box("fabric", Vector3(0, 2.2, 0), Vector3(1.7, 0.02, 2.2), xf, false, 4 | 8)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.36, 0), Vector3(1.7, 0.72, 2.2), xf)
		"nightstand":
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.3, 0), Vector3(0.5, 0.56, 0.42), xf)
			k.box("wood_dark", Vector3(0, 0.59, 0), Vector3(0.54, 0.03, 0.46), xf)
			_legs(k, "wood_dark", 0.46, 0.38, 0.04, 0.03, 0.04, xf)
			k.color = Color(0.4, 0.34, 0.3)
			k.box("wood_dark", Vector3(0, 0.45, 0.212), Vector3(0.42, 0.14, 0.01), xf, false, 16)
			k.color = Color.WHITE
			k.box("brass", Vector3(0, 0.45, 0.22), Vector3(0.06, 0.015, 0.015), xf)
			k.add_box_shape(Vector3(0, 0.3, 0), Vector3(0.5, 0.6, 0.42), xf)
		"trunk":
			var open: bool = d.get("open", false)
			k.color = Color(0.5, 0.34, 0.22)
			if open:
				k.box("wood_dark", Vector3(0, 0.05, 0), Vector3(1.0, 0.1, 0.55), xf)
				k.box("wood_dark", Vector3(0, 0.25, 0.26), Vector3(1.0, 0.42, 0.03), xf)
				k.box("wood_dark", Vector3(0, 0.25, -0.26), Vector3(1.0, 0.42, 0.03), xf)
				k.box("wood_dark", Vector3(-0.485, 0.25, 0), Vector3(0.03, 0.42, 0.5), xf)
				k.box("wood_dark", Vector3(0.485, 0.25, 0), Vector3(0.03, 0.42, 0.5), xf)
				k.box("wood_dark", Vector3(0, 0.72, -0.33), Vector3(1.02, 0.55, 0.05), xf * Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3.ZERO))
				k.color = Color(0.65, 0.58, 0.45)
				k.box("fabric", Vector3(0, 0.3, 0), Vector3(0.9, 0.18, 0.46), xf)
			else:
				k.box("wood_dark", Vector3(0, 0.22, 0), Vector3(1.0, 0.44, 0.55), xf)
				k.box("wood_dark", Vector3(0, 0.5, 0), Vector3(1.02, 0.12, 0.57), xf)
			k.color = Color(0.25, 0.24, 0.23)
			for bx in [-0.35, 0.35]:
				k.box("iron", Vector3(bx, 0.28, 0), Vector3(0.05, 0.56, 0.58), xf, false, 1 | 2 | 4 | 16 | 32)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.28, 0), Vector3(1.0, 0.56, 0.56), xf)
		"vanity":
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(-0.38, 0.36, 0), Vector3(0.34, 0.72, 0.48), xf)
			k.box("wood_dark", Vector3(0.38, 0.36, 0), Vector3(0.34, 0.72, 0.48), xf)
			k.box("wood_dark", Vector3(0, 0.74, 0), Vector3(1.12, 0.04, 0.5), xf)
			k.box("wood_dark", Vector3(0, 1.3, -0.2), Vector3(0.74, 1.06, 0.05), xf)
			k.color = Color.WHITE
			k.box("mirror", Vector3(0, 1.3, -0.172), Vector3(0.6, 0.9, 0.01), xf, false, 16)
			k.color = Color(0.7, 0.6, 0.45)
			for i in 4:
				k.lathe("glossy", [Vector2(0.025, 0), Vector2(0.03, 0.06), Vector2(0.01, 0.09), Vector2(0.012, 0.11)], 6, xf * Transform3D(Basis(), Vector3(-0.4 + i * 0.07, 0.76, 0.05)), true, true)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.38, 0), Vector3(1.12, 0.76, 0.5), xf)
		"crib":
			k.color = Color(0.78, 0.72, 0.64)
			for sx in [-0.58, 0.58]:
				for sz in [-0.3, 0.3]:
					k.box("wood_trim", Vector3(sx, 0.47, sz), Vector3(0.05, 0.94, 0.05), xf)
			for sz in [-0.3, 0.3]:
				k.box("wood_trim", Vector3(0, 0.92, sz), Vector3(1.2, 0.04, 0.05), xf)
				k.box("wood_trim", Vector3(0, 0.38, sz), Vector3(1.2, 0.04, 0.05), xf)
				for i in 13:
					k.box("wood_trim", Vector3(-0.52 + i * 0.087, 0.65, sz), Vector3(0.02, 0.52, 0.02), xf)
			for sx in [-0.58, 0.58]:
				k.box("wood_trim", Vector3(sx, 0.65, 0), Vector3(0.04, 0.55, 0.6), xf)
			k.color = Color(0.75, 0.72, 0.65)
			k.box("fabric", Vector3(0, 0.45, 0), Vector3(1.1, 0.1, 0.56), xf)
			k.color = Color.WHITE
			# solid only up to the mattress, so the bundle inside can be reached
			k.add_box_shape(Vector3(0, 0.25, 0), Vector3(1.2, 0.5, 0.65), xf)
		"dresser":
			k.color = Color(0.7, 0.64, 0.58)
			k.box("wood_dark", Vector3(0, 0.46, 0), Vector3(1.0, 0.86, 0.5), xf)
			k.box("wood_dark", Vector3(0, 0.9, 0), Vector3(1.04, 0.03, 0.54), xf)
			k.color = Color(0.55, 0.5, 0.45)
			for i in 3:
				k.box("wood_dark", Vector3(0, 0.22 + i * 0.25, 0.252), Vector3(0.9, 0.2, 0.01), xf, false, 16)
			k.color = Color.WHITE
			for i in 3:
				k.box("brass", Vector3(0, 0.22 + i * 0.25, 0.26), Vector3(0.08, 0.015, 0.015), xf)
			k.add_box_shape(Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 0.5), xf)
		"toys":
			k.color = Color(0.7, 0.55, 0.35)
			k.box("wood_dark", Vector3(0, 0.25, 0), Vector3(0.12, 0.2, 0.45), xf)
			k.box("wood_dark", Vector3(0, 0.42, 0.2), Vector3(0.1, 0.22, 0.12), xf)
			k.box("wood_dark", Vector3(0, 0.05, 0), Vector3(0.18, 0.04, 0.6), xf)
			k.color = Color(0.6, 0.15, 0.12)
			k.sphere("plain", Vector3(0.4, 0.08, 0.2), 0.08, 5, 8, xf)
			for i in 5:
				k.color = [Color(0.6, 0.2, 0.15), Color(0.2, 0.3, 0.5), Color(0.7, 0.6, 0.2)][i % 3]
				k.box("plain", Vector3(-0.35 + i * 0.07, 0.03 + (0.06 if i == 2 else 0.0), -0.2 + (i % 2) * 0.05), Vector3(0.06, 0.06, 0.06), xf)
			k.color = Color(0.85, 0.82, 0.75)
			k.sphere("plain", Vector3(-0.3, 0.22, 0.25), 0.07, 5, 8, xf)
			k.box("fabric", Vector3(-0.3, 0.09, 0.25), Vector3(0.14, 0.16, 0.08), xf)
			k.color = Color.WHITE
		"bed":
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.3, 0), Vector3(1.4, 0.16, 2.0), xf)
			k.box("wood_dark", Vector3(0, 0.6, -0.98), Vector3(1.44, 1.2, 0.06), xf)
			k.box("wood_dark", Vector3(0, 0.5, 0.98), Vector3(1.44, 0.5, 0.05), xf)
			_legs(k, "wood_dark", 1.38, 1.96, 0.24, 0.04, 0.07, xf)
			k.color = Color(0.72, 0.7, 0.62)
			k.box("fabric", Vector3(0, 0.47, 0), Vector3(1.32, 0.18, 1.9), xf)
			k.color = Color(0.85, 0.83, 0.77)
			k.box("fabric", Vector3(0, 0.6, -0.72), Vector3(1.0, 0.1, 0.34), xf)
			k.color = Color(0.25, 0.3, 0.24)
			k.box("fabric", Vector3(0, 0.58, 0.3), Vector3(1.36, 0.05, 1.3), xf)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.35, 0), Vector3(1.44, 0.7, 2.0), xf)
		"guitar":
			var gxf := xf * Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.0, 0))
			k.color = Color(0.6, 0.38, 0.18)
			k.sphere("wood_dark", Vector3(0, 0.3, 0), 0.2, 5, 10, gxf, Vector3(1.0, 1.25, 0.35))
			k.color = Color(0.3, 0.2, 0.12)
			k.box("wood_dark", Vector3(0, 0.82, 0), Vector3(0.05, 0.6, 0.03), gxf)
			k.box("wood_dark", Vector3(0, 1.17, 0), Vector3(0.08, 0.14, 0.03), gxf)
			k.color = Color(0.05, 0.05, 0.05)
			k.disc("plain", Vector3(0, 0.36, 0.072), 0.05, Vector3.BACK, 8, gxf)
			k.color = Color.WHITE
		"sewing_table":
			k.color = DARK_WOOD
			_table(k, "wood_dark", 1.2, 0.55, 0.76, xf)
			k.color = Color(0.06, 0.06, 0.06)
			k.box("glossy", Vector3(0, 0.84, 0), Vector3(0.42, 0.12, 0.18), xf)
			k.box("glossy", Vector3(0.16, 0.98, 0), Vector3(0.1, 0.22, 0.12), xf)
			k.box("glossy", Vector3(-0.05, 1.07, 0), Vector3(0.42, 0.08, 0.1), xf)
			k.box("glossy", Vector3(-0.22, 0.96, 0), Vector3(0.06, 0.16, 0.06), xf)
			k.color = Color.WHITE
			k.lathe("brass", [Vector2(0.09, 0), Vector2(0.09, 0.02), Vector2(0, 0.02)], 10, xf * Transform3D(MeshKit.basis_to(Vector3.RIGHT), Vector3(0.22, 1.02, 0)))
			k.color = Color(0.85, 0.83, 0.76)
			k.box("fabric", Vector3(-0.3, 0.775, 0.12), Vector3(0.4, 0.02, 0.3), xf)
			k.color = Color.WHITE
		"bak_mandi":
			# A marble-topped washstand with a basin of dark water and a jug.
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.42, -0.02), Vector3(1.0, 0.6, 0.46), xf)
			_legs(k, "wood_dark", 1.0, 0.46, 0.12, 0.04, 0.05, xf)
			k.box("wood_dark", Vector3(0, 0.92, -0.215), Vector3(1.0, 0.3, 0.03), xf)
			k.color = Color(0.36, 0.3, 0.26)
			for dx in [-0.25, 0.25]:
				k.box("wood_dark", Vector3(dx, 0.48, 0.21), Vector3(0.44, 0.4, 0.01), xf, false, 16)
			k.color = Color(0.82, 0.81, 0.78)
			k.box("porcelain", Vector3(0, 0.745, 0.0), Vector3(1.04, 0.05, 0.52), xf)
			k.color = Color.WHITE
			var bc := Vector3(-0.15, 0.77, 0.03)
			k.lathe("porcelain", [Vector2(0.1, 0.0), Vector2(0.17, 0.05), Vector2(0.2, 0.1), Vector2(0.21, 0.11), Vector2(0.2, 0.11), Vector2(0.17, 0.07), Vector2(0.12, 0.03)], 14, xf * Transform3D(Basis(), bc), true, false, 1.0, false)
			k.disc("water_dark", bc + Vector3(0, 0.075, 0), 0.182, Vector3.UP, 14, xf)
			# the jug, with a blue band
			var jc := Vector3(0.28, 0.77, 0.0)
			k.color = Color(0.92, 0.92, 0.9)
			k.lathe("porcelain", [Vector2(0.07, 0.0), Vector2(0.09, 0.06), Vector2(0.085, 0.14), Vector2(0.05, 0.2), Vector2(0.045, 0.24), Vector2(0.065, 0.27)], 10, xf * Transform3D(Basis(), jc), true)
			k.color = Color(0.3, 0.4, 0.62)
			k.lathe("porcelain", [Vector2(0.0915, 0.07), Vector2(0.0915, 0.095)], 10, xf * Transform3D(Basis(), jc))
			k.color = Color(0.92, 0.92, 0.9)
			k.rod("porcelain", jc + Vector3(-0.045, 0.23, 0.0), jc + Vector3(-0.12, 0.2, 0.0), 0.01, 4, xf)
			k.rod("porcelain", jc + Vector3(-0.12, 0.2, 0.0), jc + Vector3(-0.085, 0.08, 0.0), 0.01, 4, xf)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.4, 0), Vector3(1.04, 0.8, 0.52), xf)
		"sheet":
			k.color = Color(0.84, 0.83, 0.79)
			var sq: Vector3 = d.get("sq", Vector3(1.0, 1.0, 1.0))
			k.lathe("fabric", [Vector2(0.55, 0), Vector2(0.56, 0.3), Vector2(0.48, 0.75), Vector2(0.33, 1.02), Vector2(0.18, 1.16), Vector2(0.0, 1.2)], 10, xf * Transform3D(Basis().scaled(sq), Vector3.ZERO))
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.55, 0), Vector3(0.9, 1.1, 0.9), xf)
		"keris_cabinet":
			# A display case of cavalry sabres on red baize. One pair of hooks
			# is empty.
			k.color = DARK_WOOD
			k.box("wood_dark", Vector3(0, 0.45, 0), Vector3(1.4, 0.9, 0.45), xf)
			k.box("wood_dark", Vector3(0, 1.4, -0.2), Vector3(1.4, 1.0, 0.05), xf)
			k.box("wood_dark", Vector3(0, 1.92, -0.05), Vector3(1.48, 0.08, 0.35), xf)
			for sx in [-0.68, 0.68]:
				k.box("wood_dark", Vector3(sx, 1.4, -0.05), Vector3(0.05, 1.0, 0.32), xf)
			# the front frame the glass once sat in
			k.box("wood_dark", Vector3(0, 0.93, 0.1), Vector3(1.36, 0.04, 0.03), xf)
			k.box("wood_dark", Vector3(0, 1.865, 0.1), Vector3(1.36, 0.04, 0.03), xf)
			k.color = Color(0.3, 0.05, 0.05)
			k.box("fabric", Vector3(0, 1.4, -0.17), Vector3(1.3, 0.94, 0.01), xf, false, 16)
			for i in 4:
				var sy := 1.08 + i * 0.22
				k.color = Color(0.9, 0.8, 0.6)
				for hx in [-0.4, 0.36]:
					k.box("brass", Vector3(hx, sy - 0.03, -0.14), Vector3(0.02, 0.02, 0.05), xf)
				if i != 2:
					_sabre(k, xf * Transform3D(Basis(), Vector3(0.0, sy, -0.13)))
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.95, 0), Vector3(1.4, 1.9, 0.45), xf)
		"gong":
			# A dinner gong hung in a turned oak stand, its beater on a hook.
			k.color = Color(0.55, 0.4, 0.3)
			for sx in [-0.42, 0.42]:
				k.lathe("wood_dark", [Vector2(0.04, 0.0), Vector2(0.035, 0.55), Vector2(0.045, 0.65), Vector2(0.03, 0.75), Vector2(0.03, 1.3)], 8, xf * Transform3D(Basis(), Vector3(sx, 0.06, 0)))
				k.box("wood_dark", Vector3(sx, 0.03, 0), Vector3(0.12, 0.06, 0.44), xf)
				k.sphere("wood_dark", Vector3(sx, 1.42, 0), 0.05, 3, 8, xf)
			k.box("wood_dark", Vector3(0, 1.32, 0), Vector3(0.96, 0.07, 0.07), xf)
			k.color = Color(0.25, 0.2, 0.15)
			k.rod("plain", Vector3(-0.12, 1.29, 0), Vector3(-0.08, 1.15, 0), 0.005, 3, xf)
			k.rod("plain", Vector3(0.12, 1.29, 0), Vector3(0.08, 1.15, 0), 0.005, 3, xf)
			k.color = Color.WHITE
			var gb := MeshKit.basis_to(Vector3.BACK)
			k.lathe("brass", [Vector2(0.0, -0.02), Vector2(0.3, -0.02), Vector2(0.3, 0.03), Vector2(0.24, 0.04), Vector2(0.07, 0.04), Vector2(0.05, 0.08), Vector2(0.0, 0.085)], 16, xf * Transform3D(gb, Vector3(0, 0.86, 0)))
			# the beater, hanging on the right post
			k.color = Color(0.4, 0.3, 0.2)
			k.rod("wood_dark", Vector3(0.47, 1.05, 0.04), Vector3(0.49, 0.76, 0.05), 0.01, 4, xf)
			k.color = Color(0.5, 0.1, 0.08)
			k.sphere("fabric", Vector3(0.49, 0.72, 0.05), 0.04, 3, 8, xf)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.7, 0), Vector3(1.0, 1.45, 0.45), xf)
		"wine_rack":
			k.color = Color(0.48, 0.38, 0.28)
			k.box("wood_rough", Vector3(0, 1.0, -0.18), Vector3(2.4, 2.0, 0.04), xf, false, 16)
			for i in 6:
				k.box("wood_rough", Vector3(-1.2 + i * 0.48, 1.0, 0), Vector3(0.04, 2.0, 0.4), xf)
			for j in 6:
				k.box("wood_rough", Vector3(0, 0.05 + j * 0.38, 0), Vector3(2.4, 0.03, 0.4), xf)
			k.color = Color(0.06, 0.12, 0.07)
			var bb := MeshKit.basis_to(Vector3.BACK)
			for i in 5:
				for j in 5:
					if rng.randf() < 0.25:
						continue
					for b in 3:
						var bxp := -1.2 + i * 0.48 + 0.1 + b * 0.14
						var byp := 0.13 + j * 0.38
						k.lathe("glossy", [Vector2(0.035, 0), Vector2(0.035, 0.2), Vector2(0.014, 0.26), Vector2(0.012, 0.32)], 6, xf * Transform3D(bb, Vector3(bxp, byp, -0.16)), true, true)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 1.0, 0), Vector3(2.4, 2.0, 0.4), xf)
		"barrel":
			k.color = Color(0.58, 0.45, 0.33)
			k.lathe("wood_dark", [Vector2(0.27, 0), Vector2(0.32, 0.25), Vector2(0.33, 0.45), Vector2(0.32, 0.65), Vector2(0.27, 0.9)], 12, xf, true, true)
			k.color = Color(0.2, 0.2, 0.2)
			for hy in [0.1, 0.8]:
				k.lathe("iron", [Vector2(0.31, hy - 0.03), Vector2(0.315, hy + 0.03)], 12, xf)
			for hy in [0.3, 0.6]:
				k.lathe("iron", [Vector2(0.334, hy - 0.03), Vector2(0.334, hy + 0.03)], 12, xf)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.45, 0), Vector3(0.64, 0.9, 0.64), xf)
		"generator":
			k.color = Color(0.25, 0.3, 0.27)
			k.box("metal_rust", Vector3(0, 0.55, 0), Vector3(1.6, 0.9, 0.8), xf)
			k.box("metal_rust", Vector3(-0.3, 1.1, 0), Vector3(0.6, 0.3, 0.5), xf)
			k.color = Color(0.2, 0.2, 0.2)
			k.box("iron", Vector3(0, 0.05, 0), Vector3(2.0, 0.1, 1.0), xf)
			k.lathe("iron", [Vector2(0.0, -0.04), Vector2(0.45, -0.04), Vector2(0.45, 0.04), Vector2(0.0, 0.04)], 14, xf * Transform3D(MeshKit.basis_to(Vector3.RIGHT), Vector3(0.9, 0.6, 0)))
			k.color = Color(0.3, 0.28, 0.26)
			k.cylinder("metal_rust", Vector3(0.5, 1.0, -0.15), 0.22, 0.25, 10, xf)
			k.rod("metal_rust", Vector3(-0.4, 1.25, -0.2), Vector3(-0.4, 2.9, -0.2), 0.06, 6, xf)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.65, 0), Vector3(2.0, 1.3, 1.0), xf)
		"workbench":
			k.color = Color(0.55, 0.45, 0.33)
			_table(k, "wood_rough", 2.0, 0.7, 0.88, xf)
			k.box("wood_rough", Vector3(0, 0.25, 0), Vector3(1.85, 0.03, 0.6), xf)
			k.color = Color(0.2, 0.2, 0.2)
			k.box("iron", Vector3(0.75, 0.95, 0.25), Vector3(0.2, 0.12, 0.15), xf)
			k.box("iron", Vector3(-0.4, 0.89, 0.1), Vector3(0.3, 0.02, 0.06), xf)
			k.box("iron", Vector3(-0.1, 0.89, -0.1), Vector3(0.45, 0.01, 0.12), xf)
			k.color = Color.WHITE
		"pipes":
			var ln: float = d.get("len", 6.0)
			k.color = Color(0.3, 0.28, 0.26)
			for i in 3:
				var py := ch - 0.18 - i * 0.12
				var pz := -0.1 + i * 0.1
				k.rod("metal_rust", Vector3(-ln * 0.5, py, pz), Vector3(ln * 0.5, py, pz), 0.04 + i * 0.012, 6, xf)
			var nb := int(ln / 1.5)
			for i in nb + 1:
				k.box("iron", Vector3(-ln * 0.5 + i * ln / maxf(nb, 1), ch - 0.15, 0), Vector3(0.04, 0.3, 0.3), xf)
			k.color = Color.WHITE
		"bulb":
			k.rod("black", Vector3(0, ch, 0), Vector3(0, ch - 0.6, 0), 0.006, 3, xf)
			k.color = Color(0.2, 0.2, 0.2)
			k.lathe("iron", [Vector2(0.02, 0), Vector2(0.025, 0.05)], 6, xf * Transform3D(Basis(), Vector3(0, ch - 0.65, 0)), true, true)
			k.color = Color(0.9, 0.88, 0.8)
			k.sphere("glossy", Vector3(0, ch - 0.7, 0), 0.045, 5, 8, xf)
			k.color = Color.WHITE
		"bucket":
			k.color = Color(0.35, 0.33, 0.3)
			k.lathe("metal_rust", [Vector2(0.13, 0), Vector2(0.16, 0.3), Vector2(0.155, 0.3), Vector2(0.125, 0.02)], 10, xf, true)
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.15, 0), Vector3(0.32, 0.3, 0.32), xf)
		"kiln":
			_kiln(k, xf, rng, ctx)
		"tile_stack":
			k.color = Color(0.9, 0.8, 0.75)
			for i in 3:
				var sh := rng.randf_range(0.5, 1.0)
				k.box("roof_tile", Vector3(-0.4 + i * 0.4, sh * 0.5, 0), Vector3(0.34, sh, 0.5), xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)), Vector3.ZERO))
			k.color = Color.WHITE
			k.add_box_shape(Vector3(0, 0.5, 0), Vector3(1.2, 1.0, 0.6), xf)
		"brick_stack":
			k.box("brick", Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.5), xf)
			for i in 4:
				k.box("brick", Vector3(rng.randf_range(-0.6, 0.6), 0.04, rng.randf_range(0.35, 0.6)), Vector3(0.22, 0.08, 0.11), xf * Transform3D(Basis(Vector3.UP, rng.randf() * PI), Vector3.ZERO))
			k.add_box_shape(Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.5), xf)
		"ash":
			k.color = Color(0.14, 0.13, 0.12)
			k.lathe("plain", [Vector2(1.0, 0.0), Vector2(0.7, 0.07), Vector2(0.3, 0.14), Vector2(0.0, 0.16)], 12, xf)
			k.color = Color(0.03, 0.03, 0.03)
			for i in 12:
				k.box("plain", Vector3(rng.randf_range(-0.6, 0.6), 0.1, rng.randf_range(-0.6, 0.6)), Vector3(rng.randf_range(0.05, 0.2), 0.03, 0.04), xf * Transform3D(Basis(Vector3.UP, rng.randf() * PI), Vector3.ZERO))
			k.color = Color(0.75, 0.72, 0.65)
			for i in 6:
				k.box("plain", Vector3(rng.randf_range(-0.4, 0.4), 0.13, rng.randf_range(-0.4, 0.4)), Vector3(rng.randf_range(0.04, 0.09), 0.012, 0.012), xf * Transform3D(Basis(Vector3.UP, rng.randf() * PI), Vector3.ZERO))
			k.color = Color.WHITE
		"beams":
			var w7 := 9.0
			k.color = Color(0.55, 0.48, 0.4)
			for i in 10:
				var bxp2 := -4.5 + i * 1.0
				k.box("wood_rough", Vector3(bxp2, ch - 0.12, 0), Vector3(0.14, 0.2, 6.0), xf)
			k.box("wood_rough", Vector3(0, ch - 0.3, 0), Vector3(w7, 0.22, 0.2), xf)
			for px in [-3.0, 0.0, 3.0]:
				k.box("wood_rough", Vector3(px, (ch - 0.3) * 0.5, 0), Vector3(0.18, ch - 0.3, 0.18), xf, true)
			k.color = Color.WHITE
		"hatch_floor":
			pass
		"inspect":
			pass
		_:
			push_warning("Props: unknown static prop " + t)


static func _kiln(k: MeshKit, xf: Transform3D, rng: RandomNumberGenerator, ctx: Dictionary) -> void:
	var W := 4.4
	var D := 4.0
	var H := 2.0
	var mx := 0.6
	var my0 := 0.3
	var my1 := 1.4
	k.box("brick_soot", Vector3(0, H * 0.5, 0), Vector3(W, H, D), xf, false, 1 | 2 | 32)
	# front face with the mouth
	k.rect("brick_soot", "z", D * 0.5, 1, [-W * 0.5, 0.0, -mx, H], xf)
	k.rect("brick_soot", "z", D * 0.5, 1, [mx, 0.0, W * 0.5, H], xf)
	k.rect("brick_soot", "z", D * 0.5, 1, [-mx, 0.0, mx, my0], xf)
	k.rect("brick_soot", "z", D * 0.5, 1, [-mx, my1, mx, H], xf)
	# mouth recess
	var rz := D * 0.5 - 1.2
	k.color = Color(0.35, 0.33, 0.32)
	k.rect("brick_soot", "x", -mx, 1, [rz, my0, D * 0.5, my1], xf)
	k.rect("brick_soot", "x", mx, -1, [rz, my0, D * 0.5, my1], xf)
	k.rect("brick_soot", "y", my1, -1, [-mx, rz, mx, D * 0.5], xf)
	k.rect("brick_soot", "y", my0, 1, [-mx, rz, mx, D * 0.5], xf)
	k.color = Color(0.04, 0.035, 0.03)
	k.rect("plain", "z", rz, 1, [-mx, my0, mx, my1], xf)
	k.color = Color.WHITE
	# vaulted top
	var steps := 8
	for i in steps:
		var a0 := PI * float(i) / steps
		var a1 := PI * float(i + 1) / steps
		var p0 := Vector3(cos(a0) * W * 0.5, H + sin(a0) * 0.55, 0)
		var p1 := Vector3(cos(a1) * W * 0.5, H + sin(a1) * 0.55, 0)
		var mid := (p0 + p1) * 0.5
		var seg := p1 - p0
		var ang := atan2(seg.y, seg.x)
		k.box("brick_soot", Vector3.ZERO, Vector3(seg.length() + 0.02, 0.1, D), xf * Transform3D(Basis(Vector3.BACK, ang), mid))
	for sz in [-1.0, 1.0]:
		var pts := []
		for i in steps + 1:
			var a := PI * float(i) / steps
			pts.append(Vector3(cos(a) * W * 0.5, H + sin(a) * 0.55, sz * D * 0.5))
		for i in steps:
			var c0 := Vector3(0, H, sz * D * 0.5)
			if sz > 0:
				k.tri("brick_soot", xf * c0, xf * (pts[i] as Vector3), xf * (pts[i + 1] as Vector3), Vector2.ZERO, Vector2(0.5, 0.5), Vector2(1, 0))
			else:
				k.tri("brick_soot", xf * c0, xf * (pts[i + 1] as Vector3), xf * (pts[i] as Vector3), Vector2.ZERO, Vector2(0.5, 0.5), Vector2(1, 0))
	# iron frame around the mouth + chains
	k.color = Color(0.25, 0.23, 0.22)
	k.box("iron", Vector3(-mx - 0.05, (my0 + my1) * 0.5, D * 0.5 + 0.02), Vector3(0.1, my1 - my0 + 0.2, 0.05), xf)
	k.box("iron", Vector3(mx + 0.05, (my0 + my1) * 0.5, D * 0.5 + 0.02), Vector3(0.1, my1 - my0 + 0.2, 0.05), xf)
	k.box("iron", Vector3(0, my1 + 0.05, D * 0.5 + 0.02), Vector3(mx * 2.0 + 0.2, 0.1, 0.05), xf)
	k.box("iron", Vector3(0, my0 - 0.05, D * 0.5 + 0.02), Vector3(mx * 2.0 + 0.2, 0.1, 0.05), xf)
	k.color = Color.WHITE
	# flue to the ceiling
	k.box("brick_soot", Vector3(0, H + 0.55 + 0.5, -D * 0.5 + 0.6), Vector3(0.9, 1.2, 0.9), xf)
	# coal / ash spill in front
	k.color = Color(0.1, 0.09, 0.09)
	k.lathe("plain", [Vector2(0.8, 0), Vector2(0.4, 0.06), Vector2(0.0, 0.08)], 10, xf * Transform3D(Basis(), Vector3(0, 0, D * 0.5 + 0.5)))
	k.color = Color.WHITE
	k.add_box_shape(Vector3(0, (H + 0.55) * 0.5, 0), Vector3(W, H + 0.55, D), xf)


## Dynamic props: returns a Node3D already populated (caller sets transform).
static func make_node(t: String, d: Dictionary, ctx: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = t
	var k := MeshKit.new()
	k.bevel = BEVEL
	var ch: float = ctx.get("ceil_h", 3.2)
	var rng: RandomNumberGenerator = ctx["rng"]
	match t:
		"chandelier":
			var drop: float = d.get("drop", 1.0)
			var pivot := Node3D.new()
			pivot.name = "Pivot"
			pivot.position = Vector3(0, ch, 0)
			n.add_child(pivot)
			k.rod("iron", Vector3(0, 0, 0), Vector3(0, -drop, 0), 0.01, 4)
			k.lathe("brass", [Vector2(0.0, -drop - 0.3), Vector2(0.06, -drop - 0.25), Vector2(0.04, -drop - 0.05), Vector2(0.08, -drop)], 8)
			for i in 8:
				var a := i * TAU / 8.0
				var tip := Vector3(cos(a) * 0.55, -drop - 0.15, sin(a) * 0.55)
				k.rod("brass", Vector3(0, -drop - 0.2, 0), tip, 0.012, 4)
				k.lathe("brass", [Vector2(0.045, 0), Vector2(0.03, 0.02), Vector2(0.02, 0.04)], 6, Transform3D(Basis(), tip), true)
				k.cylinder("candle", tip + Vector3(0, 0.04, 0), 0.018, 0.08 + 0.04 * sin(i * 1.7), 6)
			k.lathe("brass", [Vector2(0.55, -drop - 0.17), Vector2(0.57, -drop - 0.15), Vector2(0.55, -drop - 0.13)], 16)
			# cobweb strands
			k.color = Color(0.7, 0.7, 0.7)
			for i in 6:
				var a2 := i * TAU / 6.0 + 0.3
				k.rod("plain", Vector3(cos(a2) * 0.55, -drop - 0.14, sin(a2) * 0.55), Vector3(cos(a2 + 0.5) * 0.3, -drop * 0.5, sin(a2 + 0.5) * 0.3), 0.002, 3)
			k.color = Color.WHITE
			var mi := MeshInstance3D.new()
			mi.mesh = k.to_mesh()
			pivot.add_child(mi)
			n.set_meta("light_pos", Vector3(0, ch - drop - 0.1, 0))
		"hang_lamp":
			var pivot2 := Node3D.new()
			pivot2.name = "Pivot"
			pivot2.position = Vector3(0, ch, 0)
			n.add_child(pivot2)
			k.rod("iron", Vector3.ZERO, Vector3(0, -0.7, 0), 0.008, 4)
			k.color = Color(0.22, 0.32, 0.24)
			k.lathe("glossy", [Vector2(0.03, -0.72), Vector2(0.12, -0.8), Vector2(0.22, -0.92), Vector2(0.21, -0.93)], 12)
			k.color = Color(0.9, 0.88, 0.8)
			k.sphere("glossy", Vector3(0, -0.86, 0), 0.04, 4, 8)
			k.color = Color.WHITE
			var mi2 := MeshInstance3D.new()
			mi2.mesh = k.to_mesh()
			pivot2.add_child(mi2)
			n.set_meta("light_pos", Vector3(0, ch - 0.92, 0))
		"swing_bulb":
			var pivot3 := Node3D.new()
			pivot3.name = "Pivot"
			pivot3.position = Vector3(0, ch, 0)
			n.add_child(pivot3)
			k.rod("black", Vector3.ZERO, Vector3(0, -0.9, 0), 0.006, 3)
			k.color = Color(0.2, 0.2, 0.2)
			k.lathe("iron", [Vector2(0.02, -0.9), Vector2(0.025, -0.95)], 6, Transform3D.IDENTITY, true, true)
			k.color = Color.WHITE
			k.sphere("glow_warm", Vector3(0, -1.0, 0), 0.045, 5, 8)
			var mi3 := MeshInstance3D.new()
			mi3.mesh = k.to_mesh()
			mi3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot3.add_child(mi3)
			n.set_meta("light_parent", "Pivot")
			n.set_meta("light_pos", Vector3(0, -1.05, 0))
		"lantern":
			# Hurricane lantern on a wire under the walkway roof; it swings.
			var pivot4 := Node3D.new()
			pivot4.name = "Pivot"
			pivot4.position = Vector3(0, ch, 0)
			n.add_child(pivot4)
			k.color = Color(0.22, 0.2, 0.18)
			k.rod("iron", Vector3.ZERO, Vector3(0, -0.22, 0), 0.006, 4)
			for i in 6:
				var b0 := PI * i / 6.0
				var b1 := PI * (i + 1) / 6.0
				k.rod("iron", Vector3(cos(b0) * 0.085, -0.3 + sin(b0) * 0.08, 0), Vector3(cos(b1) * 0.085, -0.3 + sin(b1) * 0.08, 0), 0.005, 3)
			k.lathe("iron", [Vector2(0.06, -0.385), Vector2(0.088, -0.38), Vector2(0.078, -0.36), Vector2(0.03, -0.312), Vector2(0.0, -0.3)], 10)
			k.lathe("iron", [Vector2(0.0, -0.7), Vector2(0.07, -0.69), Vector2(0.096, -0.66), Vector2(0.09, -0.61), Vector2(0.058, -0.59)], 10)
			for i in 4:
				var b2 := TAU * i / 4.0 + 0.4
				k.rod("iron", Vector3(cos(b2) * 0.088, -0.385, sin(b2) * 0.088), Vector3(cos(b2) * 0.093, -0.6, sin(b2) * 0.093), 0.004, 3)
			k.color = Color(0.95, 0.78, 0.55)
			k.lathe("glow_warm", [Vector2(0.056, -0.59), Vector2(0.071, -0.56), Vector2(0.081, -0.5), Vector2(0.076, -0.43), Vector2(0.052, -0.386)], 10)
			k.color = Color.WHITE
			var mi10 := MeshInstance3D.new()
			mi10.mesh = k.to_mesh()
			mi10.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot4.add_child(mi10)
			n.set_meta("light_parent", "Pivot")
			n.set_meta("light_pos", Vector3(0, -0.47, 0))
		"rocking_chair":
			var body := Node3D.new()
			body.name = "Rock"
			n.add_child(body)
			k.color = Color(0.5, 0.38, 0.28)
			for sx in [-0.26, 0.26]:
				for i in 6:
					var a0 := -0.55 + i * 0.18
					var a1 := a0 + 0.18
					var p0 := Vector3(sx, 0.9 - cos(a0) * 0.9 + 0.03, sin(a0) * 0.9)
					var p1 := Vector3(sx, 0.9 - cos(a1) * 0.9 + 0.03, sin(a1) * 0.9)
					k.rod("wood_dark", p0, p1, 0.022, 4)
				k.box("wood_dark", Vector3(sx, 0.25, 0.18), Vector3(0.04, 0.42, 0.04), Transform3D.IDENTITY)
				k.box("wood_dark", Vector3(sx, 0.25, -0.18), Vector3(0.04, 0.42, 0.04), Transform3D.IDENTITY)
				k.rod("wood_dark", Vector3(sx, 0.45, -0.22), Vector3(sx, 1.15, -0.38), 0.022, 5)
				k.box("wood_dark", Vector3(sx, 0.66, 0.02), Vector3(0.05, 0.04, 0.46), Transform3D.IDENTITY)
			k.box("wood_dark", Vector3(0, 0.46, 0), Vector3(0.56, 0.04, 0.46), Transform3D.IDENTITY)
			for i in 7:
				var sxp := -0.21 + i * 0.07
				k.rod("wood_dark", Vector3(sxp, 0.47, -0.22), Vector3(sxp, 1.1, -0.36), 0.01, 3)
			k.box("wood_dark", Vector3(0, 1.12, -0.37), Vector3(0.58, 0.08, 0.05), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3.ZERO))
			k.color = Color(0.85, 0.83, 0.77)
			k.box("fabric", Vector3(0.05, 0.5, 0.0), Vector3(0.4, 0.03, 0.4), Transform3D(Basis(Vector3.UP, 0.3), Vector3.ZERO))
			k.color = Color.WHITE
			var mi4 := MeshInstance3D.new()
			mi4.mesh = k.to_mesh()
			body.add_child(mi4)
			var kc := MeshKit.new()
			kc.add_box_shape(Vector3(0, 0.5, -0.05), Vector3(0.6, 1.0, 0.8))
			kc.commit(n, "Col")
		"cradle":
			# A crib on two long rockers (it rolls on them: see the
			# director's prop update), with corner posts and barred sides.
			var body2 := Node3D.new()
			body2.name = "Rock"
			n.add_child(body2)
			k.color = Color(0.55, 0.42, 0.3)
			for sz in [-0.29, 0.29]:
				# rocker: an arc of radius 0.7 round (0, 0.72), tips curling up
				for i in 8:
					var a0b := -0.8 + i * 0.2
					var a1b := a0b + 0.2
					k.rod("wood_dark", Vector3(sin(a0b) * 0.7, 0.72 - cos(a0b) * 0.7, sz), Vector3(sin(a1b) * 0.7, 0.72 - cos(a1b) * 0.7, sz), 0.025, 4)
				for sx in [-0.47, 0.47]:
					var y0 := 0.72 - cos(asin(sx / 0.7)) * 0.7
					k.rod("wood_dark", Vector3(sx, y0 - 0.01, sz), Vector3(sx, 0.72, sz), 0.022, 6)
					k.sphere("wood_dark", Vector3(sx, 0.74, sz), 0.03, 4, 6)
				k.rod("wood_dark", Vector3(0, 0.03, sz), Vector3(0, 0.34, sz), 0.02, 4)
				# barred side: two rails and the bars between them
				var zs: float = sz * 0.93
				k.box("wood_dark", Vector3(0, 0.395, zs), Vector3(0.92, 0.045, 0.03))
				k.box("wood_dark", Vector3(0, 0.66, zs), Vector3(0.94, 0.04, 0.035))
				for j in 9:
					var xj := -0.36 + j * 0.09
					k.rod("wood_dark", Vector3(xj, 0.41, zs), Vector3(xj, 0.645, zs), 0.009, 4)
			k.box("wood_dark", Vector3(0, 0.35, 0), Vector3(0.9, 0.05, 0.55))
			k.box("wood_dark", Vector3(0.44, 0.55, 0), Vector3(0.03, 0.4, 0.55))
			k.box("wood_dark", Vector3(-0.44, 0.5, 0), Vector3(0.03, 0.3, 0.55))
			k.color = Color(0.8, 0.78, 0.7)
			k.box("fabric", Vector3(0, 0.42, 0), Vector3(0.8, 0.08, 0.48))
			k.color = Color.WHITE
			var mi5 := MeshInstance3D.new()
			mi5.mesh = k.to_mesh()
			body2.add_child(mi5)
			var kc2 := MeshKit.new()
			kc2.add_box_shape(Vector3(0, 0.38, 0), Vector3(0.96, 0.76, 0.62))
			kc2.commit(n, "Col")
		"falling_books":
			for i in 6:
				var rb := RigidBody3D.new()
				rb.name = "Book%d" % i
				rb.collision_layer = 0
				rb.collision_mask = 1
				rb.mass = 0.6
				rb.freeze = true
				var bw := 0.045 + rng.randf() * 0.02
				var bk := MeshKit.new()
				bk.color = BOOK_COLS[i % BOOK_COLS.size()]
				bk.box("fabric", Vector3.ZERO, Vector3(bw, 0.3, 0.22))
				var bmi := MeshInstance3D.new()
				bmi.mesh = bk.to_mesh()
				rb.add_child(bmi)
				var cs := CollisionShape3D.new()
				var sh := BoxShape3D.new()
				sh.size = Vector3(bw, 0.3, 0.22)
				cs.shape = sh
				rb.add_child(cs)
				rb.position = Vector3(-0.45 + i * 0.12, 0.15, 0.08)
				rb.rotation.z = rng.randf_range(-0.15, 0.15)
				n.add_child(rb)
		"music_box":
			k.color = Color(0.45, 0.28, 0.18)
			k.box("wood_dark", Vector3(0, 0.045, 0), Vector3(0.18, 0.09, 0.13))
			k.box("wood_dark", Vector3(0, 0.12, -0.065), Vector3(0.18, 0.13, 0.01), Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3.ZERO))
			k.color = Color(0.9, 0.88, 0.85)
			k.lathe("plain", [Vector2(0.02, 0.09), Vector2(0.005, 0.13), Vector2(0.008, 0.15), Vector2(0.0, 0.16)], 6)
			k.color = Color.WHITE
			var mi6 := MeshInstance3D.new()
			mi6.mesh = k.to_mesh()
			n.add_child(mi6)
		"mannequin":
			var rot := Node3D.new()
			rot.name = "Turn"
			n.add_child(rot)
			k.color = Color(0.2, 0.18, 0.16)
			for i in 3:
				var a3 := i * TAU / 3.0
				k.rod("wood_dark", Vector3(0, 0.3, 0), Vector3(cos(a3) * 0.3, 0, sin(a3) * 0.3), 0.015, 4)
			k.cylinder("wood_dark", Vector3(0, 0.25, 0), 0.015, 0.7, 5)
			k.color = Color(0.82, 0.8, 0.74)
			k.lathe("fabric", [Vector2(0.0, 0.9), Vector2(0.17, 0.92), Vector2(0.15, 1.05), Vector2(0.18, 1.28), Vector2(0.16, 1.42), Vector2(0.07, 1.5), Vector2(0.045, 1.56), Vector2(0.045, 1.62), Vector2(0.0, 1.64)], 12, Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.75)), Vector3.ZERO))
			k.lathe("fabric", [Vector2(0.24, 0.2), Vector2(0.2, 0.6), Vector2(0.17, 0.92)], 12, Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.8)), Vector3.ZERO))
			k.color = Color(0.93, 0.92, 0.88)
			k.box("fabric", Vector3.ZERO, Vector3(0.22, 0.66, 0.008), Transform3D(Basis(Vector3.RIGHT, -0.085), Vector3(0, 0.56, 0.172)))
			k.box("fabric", Vector3(0, 1.2, 0.138), Vector3(0.16, 0.2, 0.008))
			k.color = Color.WHITE
			var mi7 := MeshInstance3D.new()
			mi7.mesh = k.to_mesh()
			rot.add_child(mi7)
			var kc2 := MeshKit.new()
			kc2.add_box_shape(Vector3(0, 0.8, 0), Vector3(0.5, 1.6, 0.5))
			kc2.commit(n, "Col")
		"moonbeam":
			var sh2 := MeshKit.new()
			sh2.color = Color(0.25, 0.3, 0.42, 0.18)
			for i in 3:
				var bas := Basis(Vector3.UP, i * PI / 3.0)
				sh2.quad("rain", bas * Vector3(-0.35, 0.0, 0), bas * Vector3(0.35, 0.0, 0), bas * Vector3(0.2, ch, 0), bas * Vector3(-0.2, ch, 0),
					Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
			var mi8 := MeshInstance3D.new()
			mi8.mesh = sh2.to_mesh()
			mi8.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi8)
			n.set_meta("light_pos", Vector3(0, ch - 0.05, 0))
		"kiln_fire":
			var fk := MeshKit.new()
			fk.quad("fire", Vector3(-0.55, 0.3, 0), Vector3(0.55, 0.3, 0), Vector3(0.55, 1.35, 0), Vector3(-0.55, 1.35, 0),
				Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
			fk.quad("fire", Vector3(-0.5, 0.3, -0.4), Vector3(0.5, 0.3, -0.4), Vector3(0.5, 1.3, -0.4), Vector3(-0.5, 1.3, -0.4),
				Vector2(0.2, 1), Vector2(1.2, 1), Vector2(1.2, 0), Vector2(0.2, 0))
			var mi9 := MeshInstance3D.new()
			mi9.name = "Fire"
			mi9.mesh = fk.to_mesh()
			mi9.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi9)
		_:
			push_warning("Props: unknown dynamic prop " + t)
	return n


## Small meshes for pickups (scaled up a touch so they read on a phone).
static func item_mesh(item: String) -> ArrayMesh:
	var k := MeshKit.new()
	match item:
		"camera":
			k.color = Color(0.08, 0.08, 0.09)
			k.box("glossy", Vector3(0, 0.05, 0), Vector3(0.1, 0.09, 0.2))
			k.cylinder("glossy", Vector3.ZERO, 0.035, 0.04, 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.05, 0.1)))
			k.color = Color(0.15, 0.25, 0.35)
			k.disc("glossy", Vector3(0, 0.05, 0.142), 0.028, Vector3.BACK, 10)
			k.color = Color(0.2, 0.2, 0.22)
			k.box("glossy", Vector3(0.065, 0.06, -0.02), Vector3(0.01, 0.06, 0.09))
			k.color = Color.WHITE
			k.box("glow_red", Vector3(-0.03, 0.098, 0.08), Vector3(0.01, 0.005, 0.01))
		"battery":
			k.color = Color(0.15, 0.15, 0.17)
			k.cylinder("glossy", Vector3.ZERO, 0.02, 0.075, 8)
			k.color = Color(0.75, 0.55, 0.15)
			k.cylinder("glossy", Vector3(0, 0.055, 0), 0.0205, 0.02, 8)
			k.color = Color.WHITE
			k.cylinder("brass", Vector3(0, 0.075, 0), 0.007, 0.006, 6)
		"key_melati", "key_kamboja", "key_kenanga", "key_tungku":
			var big := item == "key_tungku"
			var s := 1.6 if big else 1.0
			k.color = Color(0.55, 0.53, 0.5) if big else Color.WHITE
			var mat := "iron" if big else "brass"
			k.lathe(mat, [Vector2(0.035 * s, -0.006), Vector2(0.035 * s, 0.006), Vector2(0.022 * s, 0.006), Vector2(0.022 * s, -0.006), Vector2(0.035 * s, -0.006)], 12, Transform3D(Basis(), Vector3(0, 0.01, -0.06 * s)), false, false, 1.0, false)
			k.box(mat, Vector3(0, 0.01, 0.03 * s), Vector3(0.012 * s, 0.012, 0.13 * s))
			k.box(mat, Vector3(0.015 * s, 0.01, 0.08 * s), Vector3(0.02 * s, 0.01, 0.015 * s))
			k.box(mat, Vector3(0.012 * s, 0.01, 0.055 * s), Vector3(0.015 * s, 0.01, 0.012 * s))
			if not big:
				var fc: Color = HouseData.LOCK_COLORS[item.substr(4)]
				k.color = fc
				k.disc("plain", Vector3(0, 0.018, -0.06), 0.018, Vector3.UP, 8)
			k.color = Color.WHITE
		"crank":
			k.color = Color(0.4, 0.35, 0.3)
			k.rod("iron", Vector3(0, 0.02, -0.2), Vector3(0, 0.02, 0.15), 0.015, 6)
			k.rod("iron", Vector3(0, 0.02, 0.15), Vector3(0.15, 0.02, 0.15), 0.015, 6)
			k.rod("iron", Vector3(0.15, 0.02, 0.15), Vector3(0.15, 0.1, 0.15), 0.018, 6)
			k.box("iron", Vector3(0, 0.02, -0.22), Vector3(0.04, 0.04, 0.05))
			k.color = Color.WHITE
		"bedong":
			# the christening blanket, rolled up and tied with ribbons
			k.color = Color(0.86, 0.83, 0.74)
			k.sphere("fabric", Vector3(0, 0.08, 0), 0.22, 6, 10, Transform3D.IDENTITY, Vector3(0.45, 0.35, 1.0))
			k.color = Color(0.62, 0.66, 0.74)
			k.lathe("fabric", [Vector2(0.1, -0.01), Vector2(0.105, 0.01)], 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.08, 0.05)))
			k.lathe("fabric", [Vector2(0.09, -0.01), Vector2(0.095, 0.01)], 10, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.08, -0.08)))
			k.color = Color.WHITE
		"note":
			k.quad("paper", Vector3(-0.105, 0.003, 0.15), Vector3(0.105, 0.003, 0.15), Vector3(0.105, 0.003, -0.15), Vector3(-0.105, 0.003, -0.15),
				Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		"note_wall":
			k.color = Color(0.85, 0.82, 0.75)
			for i in 9:
				var y := -0.25 + i * 0.06
				k.box("plain", Vector3(0, y, 0.005), Vector3(0.3 + 0.1 * sin(i * 2.3), 0.012, 0.004))
			k.color = Color.WHITE
		_:
			k.box("plain", Vector3(0, 0.05, 0), Vector3(0.1, 0.1, 0.1))
	return k.to_mesh()
