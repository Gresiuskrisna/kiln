class_name HouseBuilder
extends RefCounted
## Turns HouseData into merged meshes + collision. One MeshKit per chunk
## (room, stairs, exterior, roof, yard) so the world can hide whole floors.

const T := 0.1  # half wall thickness
const DOOR_H := {"door": 2.2, "double": 2.45, "arch": 2.6, "iron": 2.1}
const SILL := 0.9
const WIN_H := 1.45
const WIN_W := 1.1
const SLAB := {"B": 0.2, "L1": 0.35, "L2": 0.4, "AT": 0.4}
const WALL_EXTRA := {"B": 0.35, "L1": 0.4, "L2": 0.0, "AT": 0.0}
const CURTAIN_ROOMS := ["living", "dining", "foyer", "putri", "galeri", "guest", "darsono", "library"]
const EAVE_Y := 7.2
const PITCH := 35.0
const OVERHANG := 0.6
const YARD := [-40.0, -30.0, 24.0, 34.0]

var kits := {}
var chunk_floor := {}
var rng := RandomNumberGenerator.new()


func kit(name: String, f := "") -> MeshKit:
	if not kits.has(name):
		kits[name] = MeshKit.new()
		chunk_floor[name] = f
	return kits[name]


func build_all() -> void:
	rng.seed = 1932
	for r in HouseData.ROOMS:
		build_room(r)
	for d in HouseData.DOORS:
		build_door_frame(d)
	for w in HouseData.WINDOWS:
		build_window(w)
	for s in HouseData.STAIRS:
		build_stairs(s)
	build_hole_edges()
	for rl in HouseData.RAILS:
		build_rail(rl)
	build_walkway()
	build_exterior()
	build_roof()
	build_yard()


## Creates per-floor parents and commits every chunk. Returns {name: Node3D}.
func commit_all(root: Node3D) -> Dictionary:
	var parents := {}
	for f in ["B", "L1", "L2", "AT", "stairs", "exterior", "yard"]:
		var n := Node3D.new()
		n.name = "chunk_" + f
		root.add_child(n)
		parents[f] = n
	for name in kits.keys():
		var f: String = chunk_floor[name]
		var parent: Node3D = parents.get(f, parents["exterior"])
		(kits[name] as MeshKit).commit(parent, name)
	return parents


# ---------------------------------------------------------------- helpers
static func rect_subtract(r: Array, holes: Array) -> Array:
	var pieces := [r]
	for h in holes:
		var out := []
		for p in pieces:
			var ix0 := maxf(p[0], h[0])
			var iz0 := maxf(p[1], h[1])
			var ix1 := minf(p[2], h[2])
			var iz1 := minf(p[3], h[3])
			if ix1 <= ix0 or iz1 <= iz0:
				out.append(p)
				continue
			if p[1] < iz0:
				out.append([p[0], p[1], p[2], iz0])
			if iz1 < p[3]:
				out.append([p[0], iz1, p[2], p[3]])
			if p[0] < ix0:
				out.append([p[0], iz0, ix0, iz1])
			if ix1 < p[2]:
				out.append([ix1, iz0, p[2], iz1])
		pieces = out
	return pieces


static func wall_xf(axis: String, c: float, line: float, y0: float) -> Transform3D:
	if axis == "x":
		return Transform3D(Basis(), Vector3(c, y0, line))
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(line, y0, c))


static func is_wallpaper(mat: String) -> bool:
	return mat.begins_with("wallpaper")


func _wall_rect(k: MeshKit, mat: String, axis: String, at: float, sign: float, u0: float, u1: float, ya: float, yb: float, y_floor: float) -> void:
	if u1 - u0 < 0.001 or yb - ya < 0.001:
		return
	var off := Vector2.ZERO
	if is_wallpaper(mat):
		off = Vector2(0, (y_floor + 3.2) / 3.2 - 0.002)
	if axis == "x":
		k.rect(mat, "z", at, sign, [u0, ya, u1, yb], Transform3D.IDENTITY, off)
	else:
		k.rect(mat, "x", at, sign, [u0, ya, u1, yb], Transform3D.IDENTITY, off)


func _wall_box(k: MeshKit, mat: String, axis: String, line_off: float, u0: float, u1: float, ya: float, yb: float, depth: float, collide := false, faces := 63) -> void:
	if u1 - u0 < 0.001 or yb - ya < 0.001:
		return
	if axis == "x":
		k.box(mat, Vector3((u0 + u1) * 0.5, (ya + yb) * 0.5, line_off), Vector3(u1 - u0, yb - ya, depth), Transform3D.IDENTITY, collide, faces)
	else:
		k.box(mat, Vector3(line_off, (ya + yb) * 0.5, (u0 + u1) * 0.5), Vector3(depth, yb - ya, u1 - u0), Transform3D.IDENTITY, collide, faces)


func _collide_box(k: MeshKit, axis: String, line_off: float, u0: float, u1: float, ya: float, yb: float, depth: float) -> void:
	if u1 - u0 < 0.001 or yb - ya < 0.001:
		return
	if axis == "x":
		k.add_box_shape(Vector3((u0 + u1) * 0.5, (ya + yb) * 0.5, line_off), Vector3(u1 - u0, yb - ya, depth))
	else:
		k.add_box_shape(Vector3(line_off, (ya + yb) * 0.5, (u0 + u1) * 0.5), Vector3(depth, yb - ya, u1 - u0))


## Openings on a wall line: [{u0, u1, y0, y1, door}], y relative to floor.
func openings(f: String, axis: String, line: float, include_windows := true) -> Array:
	var out := []
	for d in HouseData.DOORS:
		if d["f"] != f or d["axis"] != axis:
			continue
		var lc: float = d["z"] if axis == "x" else d["x"]
		if absf(lc - line) > 0.01:
			continue
		var c: float = d["x"] if axis == "x" else d["z"]
		var w: float = d["w"]
		out.append({"u0": c - w * 0.5, "u1": c + w * 0.5, "y0": 0.0, "y1": DOOR_H[d["kind"]], "door": true})
	if include_windows:
		for wd in HouseData.WINDOWS:
			if wd["f"] != f or wd["axis"] != axis:
				continue
			var lw: float = wd["z"] if axis == "x" else wd["x"]
			if absf(lw - line) > 0.01:
				continue
			var cw: float = wd["x"] if axis == "x" else wd["z"]
			out.append({"u0": cw - WIN_W * 0.5, "u1": cw + WIN_W * 0.5, "y0": SILL, "y1": SILL + WIN_H, "door": false})
	out.sort_custom(func(a, b): return a["u0"] < b["u0"])
	return out


static func split_wall(u0: float, u1: float, h: float, ops: Array) -> Array:
	var pieces := []
	var cur := u0
	for o in ops:
		var oa := maxf(o["u0"], u0)
		var ob := minf(o["u1"], u1)
		if ob <= oa:
			continue
		if oa > cur:
			pieces.append([cur, oa, 0.0, h])
		if o["y0"] > 0.0:
			pieces.append([oa, ob, 0.0, o["y0"]])
		if o["y1"] < h:
			pieces.append([oa, ob, o["y1"], h])
		cur = maxf(cur, ob)
	if cur < u1:
		pieces.append([cur, u1, 0.0, h])
	return pieces


## Segments of [u0,u1] not covered by the given openings (for trims).
static func free_segments(u0: float, u1: float, ops: Array, doors_only: bool) -> Array:
	var segs := []
	var cur := u0
	for o in ops:
		if doors_only and not o["door"]:
			continue
		var oa := maxf(o["u0"], u0)
		var ob := minf(o["u1"], u1)
		if ob <= oa:
			continue
		if oa > cur:
			segs.append([cur, oa])
		cur = maxf(cur, ob + 0.0)
	if cur < u1:
		segs.append([cur, u1])
	return segs


# ---------------------------------------------------------------- rooms
func build_room(r: Dictionary) -> void:
	var f: String = r["f"]
	var y0: float = HouseData.FLOOR_Y[f]
	var h: float = HouseData.FLOOR_H[f]
	var rc: Array = r["rect"]
	var k := kit(r["id"], f)
	# floor + slab collision
	var holes: Array = HouseData.HOLES.get(f + "_floor", [])
	for p in rect_subtract([float(rc[0]), float(rc[1]), float(rc[2]), float(rc[3])], holes):
		k.rect(r["floor"], "y", y0, 1, p)
		var sl: float = SLAB[f]
		k.add_box_shape(Vector3((p[0] + p[2]) * 0.5, y0 - sl * 0.5, (p[1] + p[3]) * 0.5), Vector3(p[2] - p[0], sl, p[3] - p[1]))
	# ceiling
	var choles: Array = HouseData.HOLES.get(f + "_ceil", [])
	for p in rect_subtract([float(rc[0]), float(rc[1]), float(rc[2]), float(rc[3])], choles):
		k.rect(r["ceil"], "y", y0 + h, -1, p)
	# ceiling cornice for nicer rooms
	for edge in 4:
		build_wall(k, r, edge)


func build_wall(k: MeshKit, r: Dictionary, edge: int) -> void:
	var f: String = r["f"]
	var y0: float = HouseData.FLOOR_Y[f]
	var h: float = HouseData.FLOOR_H[f] + WALL_EXTRA[f]
	var rc: Array = r["rect"]
	var x1: float = rc[0]
	var z1: float = rc[1]
	var x2: float = rc[2]
	var z2: float = rc[3]
	var line: float
	var axis: String
	var sign: float
	var a0: float
	var a1: float
	match edge:
		0:
			line = z1; axis = "x"; sign = 1.0; a0 = x1; a1 = x2
		1:
			line = z2; axis = "x"; sign = -1.0; a0 = x1; a1 = x2
		2:
			line = x1; axis = "z"; sign = 1.0; a0 = z1; a1 = z2
		_:
			line = x2; axis = "z"; sign = -1.0; a0 = z1; a1 = z2
	var face_at := line + sign * T
	var ops := openings(f, axis, line)
	var mat: String = r["wall"]
	var wains: bool = r.get("wainscot", false)
	# visual faces (inset at the corners)
	for p in split_wall(a0 + T, a1 - T, h, ops):
		var ya: float = y0 + p[2]
		var yb: float = y0 + p[3]
		if wains:
			var wy := y0 + 1.0
			if ya < wy:
				k.color = Color(0.78, 0.66, 0.55)
				_wall_rect(k, "wood_dark", axis, face_at + sign * 0.015, sign, p[0], p[1], ya, minf(yb, wy), y0)
				k.color = Color.WHITE
			if yb > wy:
				_wall_rect(k, mat, axis, face_at, sign, p[0], p[1], maxf(ya, wy), yb, y0)
		else:
			_wall_rect(k, mat, axis, face_at, sign, p[0], p[1], ya, yb, y0)
	# collision: this room's half of the wall thickness, full length, windows solid
	var cops := openings(f, axis, line, false)
	for p in split_wall(a0, a1, h, cops):
		_collide_box(k, axis, line + sign * T * 0.5, p[0], p[1], y0 + p[2], y0 + p[3], T)
	# trims
	var trim_ok := (is_wallpaper(mat) or mat == "plaster") and f != "AT"
	if trim_ok:
		for sg in free_segments(a0 + T, a1 - T, ops, true):
			_wall_box(k, "wood_trim", axis, face_at + sign * 0.0125, sg[0], sg[1], y0, y0 + 0.14, 0.025, false, 63 & ~8)
		# crown moulding
		var ch: float = HouseData.FLOOR_H[f]
		_wall_box(k, "wood_trim", axis, face_at + sign * 0.03, a0 + T, a1 - T, y0 + ch - 0.12, y0 + ch, 0.06, false, 63 & ~4)
	if wains:
		for sg in free_segments(a0 + T, a1 - T, ops, false):
			_wall_box(k, "wood_trim", axis, face_at + sign * 0.03, sg[0], sg[1], y0 + 0.97, y0 + 1.03, 0.045)


# ---------------------------------------------------------------- doors
func _room_for(f: String, x: float, z: float) -> String:
	for r in HouseData.ROOMS:
		if r["f"] != f:
			continue
		var rc: Array = r["rect"]
		if x >= rc[0] and x <= rc[2] and z >= rc[1] and z <= rc[3]:
			return r["id"]
	return ""


func build_door_frame(d: Dictionary) -> void:
	var f: String = d["f"]
	var y0: float = HouseData.FLOOR_Y[f]
	var axis: String = d["axis"]
	var line: float = d["z"] if axis == "x" else d["x"]
	var c: float = d["x"] if axis == "x" else d["z"]
	var w: float = d["w"]
	var kind: String = d["kind"]
	var H: float = DOOR_H[kind]
	var px: float = d["x"] + (0.0 if axis == "x" else 0.3)
	var pz: float = d["z"] + (0.3 if axis == "x" else 0.0)
	var rid := _room_for(f, px, pz)
	if rid == "":
		rid = _room_for(f, d["x"] - (0.0 if axis == "x" else 0.3), d["z"] - (0.3 if axis == "x" else 0.0))
	var jamb_mat := "wood_trim"
	if kind == "arch":
		jamb_mat = "plaster"
	elif kind == "iron":
		jamb_mat = "stone"
	var xf := wall_xf(axis, c, line, y0)
	var ext: bool = d.get("ext", false)
	# Each face of the frame, and its half of the wall thickness, belongs to
	# the room on that side (outdoors: the facade), so a closed door keeps
	# its frame when the room-culling hides whatever is behind it.
	var side_kit := {}
	for s in [-1.0, 1.0]:
		var sp: Vector3 = xf * Vector3(0, 0.5, s * 0.4)
		var sid := _room_for(f, sp.x, sp.z)
		if sid != "":
			side_kit[s] = kit(sid, f)
		elif ext:
			side_kit[s] = kit("exterior", "exterior")
		else:
			side_kit[s] = kit(rid, f)
	for s in [-1.0, 1.0]:
		var kh: MeshKit = side_kit[s]
		var za: float = minf(0.0, s * T)
		var zb: float = maxf(0.0, s * T)
		# reveals (in wall-local space: u along X, thickness along Z)
		kh.rect(jamb_mat, "x", -w * 0.5, 1, [za, 0.0, zb, H], xf)
		kh.rect(jamb_mat, "x", w * 0.5, -1, [za, 0.0, zb, H], xf)
		kh.rect(jamb_mat, "y", H, -1, [-w * 0.5, za, w * 0.5, zb], xf)
	if kind == "iron":
		return
	for s in [-1.0, 1.0]:
		var kk: MeshKit = side_kit[s]
		if ext:
			# threshold across the wall: the floor inside stops at the wall line
			kk.color = Color(0.7, 0.64, 0.58)
			kk.box("wood_dark", Vector3(0, 0.0, s * (T + 0.03) * 0.5), Vector3(w, 0.014, T + 0.03), xf, false, 63 & ~8)
			kk.color = Color.WHITE
		# casing on this face
		var zc: float = s * (T + 0.015)
		kk.box("wood_trim", Vector3(-w * 0.5 - 0.06, (H + 0.12) * 0.5, zc), Vector3(0.12, H + 0.12, 0.03), xf)
		kk.box("wood_trim", Vector3(w * 0.5 + 0.06, (H + 0.12) * 0.5, zc), Vector3(0.12, H + 0.12, 0.03), xf)
		kk.box("wood_trim", Vector3(0, H + 0.08, zc), Vector3(w + 0.26, 0.16, 0.035), xf)
		if kind == "arch":
			# keystone + corbels
			kk.box("wood_trim", Vector3(0, H + 0.2, zc), Vector3(0.24, 0.3, 0.05), xf)


# ---------------------------------------------------------------- windows
func build_window(wd: Dictionary) -> void:
	var f: String = wd["f"]
	var y0: float = HouseData.FLOOR_Y[f]
	var axis: String = wd["axis"]
	var line: float = wd["z"] if axis == "x" else wd["x"]
	var c: float = wd["x"] if axis == "x" else wd["z"]
	var xf := wall_xf(axis, c, line, y0)
	# which local Z side is the inside?
	var in_sign := 1.0
	var probe := xf * Vector3(0, 1, 0.5)
	if not HouseData.inside_house(probe):
		in_sign = -1.0
	var rid := _room_for(f, (xf * Vector3(0, 0, in_sign * 0.4)).x, (xf * Vector3(0, 0, in_sign * 0.4)).z)
	if rid == "":
		return
	var k := kit(rid, f)
	var ke := kit("exterior", "exterior")
	var w := WIN_W
	var y1 := SILL
	var y2 := SILL + WIN_H
	# Reveals, split at the glass: the inner half belongs to the room, the
	# outer half to the facade, so each side still shows its half when the
	# room-culling hides the other.
	var z_in := [0.0, T] if in_sign > 0 else [-T, 0.0]
	var z_out := [-T, 0.0] if in_sign > 0 else [0.0, T]
	for half in [[k, "plaster", z_in], [ke, "ext_wall", z_out]]:
		var kh: MeshKit = half[0]
		var za: float = half[2][0]
		var zb: float = half[2][1]
		kh.rect(half[1], "x", -w * 0.5, 1, [za, y1, zb, y2], xf)
		kh.rect(half[1], "x", w * 0.5, -1, [za, y1, zb, y2], xf)
		kh.rect(half[1], "y", y2, -1, [-w * 0.5, za, w * 0.5, zb], xf)
		kh.rect("wood_trim", "y", y1, 1, [-w * 0.5, za, w * 0.5, zb], xf)
	# glass (UV 0..1), both faces; outside of the lit window glows
	var gi := "glass"
	var go := "glass_lit" if wd.get("lit", false) else "glass"
	var A := xf * Vector3(-w * 0.5, y1, 0)
	var B := xf * Vector3(w * 0.5, y1, 0)
	var C := xf * Vector3(w * 0.5, y2, 0)
	var D := xf * Vector3(-w * 0.5, y2, 0)
	if in_sign > 0:
		k.quad(gi, A, B, C, D, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		ke.quad(go, B, A, D, C, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
	else:
		k.quad(gi, B, A, D, C, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		ke.quad(go, A, B, C, D, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
	# frame + mullions (thin, sits in the middle of the wall), halved the
	# same way as the reveals
	for half2 in [[k, in_sign], [ke, -in_sign]]:
		var km: MeshKit = half2[0]
		var zm: float = half2[1] * 0.0175
		km.box("wood_trim", Vector3(0, (y1 + y2) * 0.5, zm), Vector3(0.05, WIN_H, 0.035), xf)
		km.box("wood_trim", Vector3(0, y1 + WIN_H * 0.62, zm), Vector3(w, 0.05, 0.035), xf)
	# inner casing + sill board
	var zi := in_sign * (T + 0.015)
	k.box("wood_trim", Vector3(-w * 0.5 - 0.05, (y1 + y2) * 0.5, zi), Vector3(0.1, WIN_H + 0.1, 0.03), xf)
	k.box("wood_trim", Vector3(w * 0.5 + 0.05, (y1 + y2) * 0.5, zi), Vector3(0.1, WIN_H + 0.1, 0.03), xf)
	k.box("wood_trim", Vector3(0, y2 + 0.05, zi), Vector3(w + 0.2, 0.1, 0.03), xf)
	k.box("wood_trim", Vector3(0, y1 - 0.02, in_sign * (T + 0.05)), Vector3(w + 0.3, 0.05, 0.12), xf)
	# outer frame + sill + shutters on the facade
	var zo := -in_sign * (T + 0.02)
	ke.box("wood_trim", Vector3(-w * 0.5 - 0.06, (y1 + y2) * 0.5, zo), Vector3(0.12, WIN_H + 0.12, 0.04), xf)
	ke.box("wood_trim", Vector3(w * 0.5 + 0.06, (y1 + y2) * 0.5, zo), Vector3(0.12, WIN_H + 0.12, 0.04), xf)
	ke.box("ext_wall", Vector3(0, y2 + 0.12, zo), Vector3(w + 0.4, 0.16, 0.08), xf)
	ke.box("plinth", Vector3(0, y1 - 0.05, -in_sign * (T + 0.06)), Vector3(w + 0.3, 0.08, 0.14), xf)
	ke.color = Color(0.32, 0.38, 0.3)
	for sd in [-1.0, 1.0]:
		var sx: float = sd * (w * 0.5 + 0.12 + w * 0.25)
		ke.box("wood_dark", Vector3(sx, (y1 + y2) * 0.5, -in_sign * (T + 0.03)), Vector3(w * 0.48, WIN_H, 0.03), xf)
	ke.color = Color.WHITE
	# curtains in the nicer rooms
	if rid in CURTAIN_ROOMS:
		var cc := Color(0.42, 0.1, 0.08) if rid in ["dining", "putri", "foyer", "galeri"] else Color(0.22, 0.28, 0.2)
		k.color = cc
		for sd2 in [-1.0, 1.0]:
			var cx: float = sd2 * (w * 0.5 + 0.08)
			k.box("fabric", Vector3(cx, (y1 - 0.25 + y2 + 0.3) * 0.5, in_sign * (T + 0.08)), Vector3(0.34, WIN_H + 0.55, 0.05), xf)
		k.color = Color.WHITE
		k.rod("brass", xf * Vector3(-w * 0.5 - 0.35, y2 + 0.3, in_sign * (T + 0.08)), xf * Vector3(w * 0.5 + 0.35, y2 + 0.3, in_sign * (T + 0.08)), 0.015, 5)


# ---------------------------------------------------------------- stairs
func build_stairs(s: Dictionary) -> void:
	var k := kit("stairs_" + s["id"], "stairs")
	var x1: float = s["x1"]
	var x2: float = s["x2"]
	var zb: float = s["z_bot"]
	var zt: float = s["z_top"]
	var yb: float = s["y_bot"]
	var yt: float = s["y_top"]
	var mat: String = s["mat"]
	var n := roundi((yt - yb) / 0.18)
	var rise := (yt - yb) / n
	var dz := (zt - zb) / n
	var face := signf(-dz)
	var grand: bool = s["id"] == "grand"
	var side_mat := "wood_dark" if grand else "plaster"
	for i in n:
		var za := zb + dz * i
		var zz := zb + dz * (i + 1)
		var ytop := yb + rise * (i + 1)
		var lo := minf(za, zz)
		var hi := maxf(za, zz)
		# tread with a small nose overhang
		k.box(mat, Vector3((x1 + x2) * 0.5, ytop - 0.02, (lo + hi) * 0.5 - face * 0.02), Vector3(x2 - x1, 0.04, hi - lo + 0.04), Transform3D.IDENTITY, false, 63 & ~8)
		k.rect(mat, "z", za, face, [x1, ytop - rise, x2, ytop - 0.04])
		# visible side
		if grand:
			k.rect(side_mat, "x", x1, -1, [lo, yb, hi, ytop])
		else:
			k.rect(side_mat, "x", x2, 1, [lo, yb, hi, ytop])
		if grand and i % 1 == 0:
			# carpet runner
			k.color = Color(0.4, 0.09, 0.07)
			k.box("fabric", Vector3((x1 + x2) * 0.5, ytop + 0.002, (lo + hi) * 0.5), Vector3((x2 - x1) * 0.6, 0.006, hi - lo), Transform3D.IDENTITY, false, 4)
			k.color = Color.WHITE
	k.rect(side_mat, "z", zt, signf(dz), [x1, yb, x2, yt])
	# ramp collision (wedge)
	var pts := PackedVector3Array([
		Vector3(x1, yb, zb), Vector3(x2, yb, zb), Vector3(x1, yb, zt), Vector3(x2, yb, zt),
		Vector3(x1, yt, zt), Vector3(x2, yt, zt)])
	k.add_convex_shape(pts)
	# rail on the open side
	var rx: float = x1 + 0.05 if s["rail_side"] == "x1" else x2 - 0.05
	for i in n:
		var zm := zb + dz * (i + 0.5)
		var ym := yb + rise * (i + 1)
		k.box("wood_trim", Vector3(rx, ym + 0.45, zm), Vector3(0.04, 0.9, 0.04))
	var ra := Vector3(rx, yb + rise + 0.92, zb)
	var rb := Vector3(rx, yt + 0.92, zt)
	k.rod("wood_trim", ra, rb, 0.035, 6)
	k.box("wood_trim", Vector3(rx, yb + 0.55, zb + face * -0.05), Vector3(0.12, 1.1, 0.12))
	var rp := PackedVector3Array()
	for zz2 in [zb, zt]:
		var yy: float = yb if zz2 == zb else yt
		for dy in [0.0, 1.05]:
			for dx in [-0.04, 0.06]:
				rp.append(Vector3(rx + (dx if s["rail_side"] == "x1" else -dx), yy + dy, zz2))
	k.add_convex_shape(rp)


## Faces lining the slab thickness around stair holes (skipping the parts
## where two holes touch, so an L-shaped void has no stray strips).
func build_hole_edges() -> void:
	var k := kit("stairs_holes", "stairs")
	for key in HouseData.HOLES.keys():
		if not String(key).ends_with("_ceil"):
			continue
		var f := String(key).split("_")[0]
		var y_lo: float = HouseData.FLOOR_Y[f] + HouseData.FLOOR_H[f]
		var nf := {"B": "L1", "L1": "L2", "L2": "AT"}[f] as String
		var y_hi: float = HouseData.FLOOR_Y[nf]
		var hs: Array = HouseData.HOLES[key]
		k.color = Color(0.8, 0.76, 0.7)
		for h in hs:
			# [plane, at, sign, along-axis lo, hi, probe offset]
			var faces := [
				["x", float(h[0]), 1.0, float(h[1]), float(h[3]), Vector2(-0.05, 0)],
				["x", float(h[2]), -1.0, float(h[1]), float(h[3]), Vector2(0.05, 0)],
				["z", float(h[1]), 1.0, float(h[0]), float(h[2]), Vector2(0, -0.05)],
				["z", float(h[3]), -1.0, float(h[0]), float(h[2]), Vector2(0, 0.05)],
			]
			for fc in faces:
				var segs := [[fc[3], fc[4]]]
				for o in hs:
					if o == h:
						continue
					var out := []
					for sg in segs:
						var lo: float = sg[0]
						var hi: float = sg[1]
						var olo: float
						var ohi: float
						var inside: bool
						var pr: Vector2 = fc[5]
						if fc[0] == "x":
							var px: float = float(fc[1]) + pr.x
							inside = px > o[0] and px < o[2]
							olo = o[1]
							ohi = o[3]
						else:
							var pz: float = float(fc[1]) + pr.y
							inside = pz > o[1] and pz < o[3]
							olo = o[0]
							ohi = o[2]
						if not inside or ohi <= lo or olo >= hi:
							out.append(sg)
							continue
						if olo > lo:
							out.append([lo, olo])
						if ohi < hi:
							out.append([ohi, hi])
					segs = out
				for sg in segs:
					if fc[0] == "x":
						k.rect("plaster", "x", fc[1], fc[2], [sg[0], y_lo, sg[1], y_hi])
					else:
						k.rect("plaster", "z", fc[1], fc[2], [sg[0], y_lo, sg[1], y_hi])
		k.color = Color.WHITE


func build_rail(rl: Dictionary) -> void:
	var k := kit("rail_%s_%d" % [rl["f"], kits.size()], "stairs")
	var y0: float = HouseData.FLOOR_Y[rl["f"]]
	var a := Vector3(rl["a"][0], y0, rl["a"][1])
	var b := Vector3(rl["b"][0], y0, rl["b"][1])
	var l := a.distance_to(b)
	var dir := (b - a) / l
	var cnt := int(l / 0.22)
	for i in cnt + 1:
		var p := a + dir * (l * float(i) / maxf(cnt, 1))
		var lath := Transform3D(Basis(), p)
		k.box("wood_trim", Vector3(0, 0.45, 0), Vector3(0.045, 0.9, 0.045), lath)
	var cen := (a + b) * 0.5
	var along_x := absf(dir.x) > 0.5
	var sz := Vector3(l + 0.06, 0.07, 0.09) if along_x else Vector3(0.09, 0.07, l + 0.06)
	k.box("wood_dark", cen + Vector3(0, 0.95, 0), sz)
	var sz2 := Vector3(l, 0.05, 0.06) if along_x else Vector3(0.06, 0.05, l)
	k.box("wood_dark", cen + Vector3(0, 0.06, 0), sz2)
	var csz := Vector3(l, 1.05, 0.1) if along_x else Vector3(0.1, 1.05, l)
	k.add_box_shape(cen + Vector3(0, 0.52, 0), csz)
	# newel posts at the ends
	for p2 in [a, b]:
		k.box("wood_dark", p2 + Vector3(0, 0.55, 0), Vector3(0.12, 1.1, 0.12))


# ---------------------------------------------------------------- exterior
func build_exterior() -> void:
	for b in HouseData.BUILDINGS:
		_outer_walls(b)
	_porches()


## Outer walls of one building, from the ground to its eave.
func _outer_walls(b: Dictionary) -> void:
	var k := kit("exterior", "exterior")
	var hr: Array = b["rect"]
	var eave: float = b["eave"]
	var levels: Array = b["floors"]
	var gx: float = HouseData.GROUND_Y
	var sides := [
		{"axis": "x", "line": float(hr[3]), "sign": 1.0, "a0": float(hr[0]) - T, "a1": float(hr[2]) + T},
		{"axis": "x", "line": float(hr[1]), "sign": -1.0, "a0": float(hr[0]) - T, "a1": float(hr[2]) + T},
		{"axis": "z", "line": float(hr[0]), "sign": -1.0, "a0": float(hr[1]) - T, "a1": float(hr[3]) + T},
		{"axis": "z", "line": float(hr[2]), "sign": 1.0, "a0": float(hr[1]) - T, "a1": float(hr[3]) + T},
	]
	for sd in sides:
		var axis: String = sd["axis"]
		var line: float = sd["line"]
		var sign: float = sd["sign"]
		var face_at := line + sign * T
		var ops := []
		for f in levels:
			var y0: float = HouseData.FLOOR_Y[f]
			for o in openings(f, axis, line):
				var o2: Dictionary = o.duplicate()
				o2["y0"] = float(o["y0"]) + y0 - gx
				o2["y1"] = float(o["y1"]) + y0 - gx
				ops.append(o2)
		ops.sort_custom(func(a, b): return a["u0"] < b["u0"])
		var H := eave - gx
		for p in split_wall(sd["a0"], sd["a1"], H, ops):
			_wall_rect(k, "ext_wall", axis, face_at, sign, p[0], p[1], gx + p[2], gx + p[3], 0.0)
		var cops := []
		for o in ops:
			if o["door"]:
				cops.append(o)
		for p in split_wall(sd["a0"], sd["a1"], H, cops):
			_collide_box(k, axis, line + sign * T * 0.5, p[0], p[1], gx + p[2], gx + p[3], T)
		# plinth, floor band, eave cornice
		for sg in free_segments(sd["a0"] - 0.05, sd["a1"] + 0.05, ops, true):
			_wall_box(k, "plinth", axis, face_at + sign * 0.03, sg[0], sg[1], gx, 0.45, 0.06, false, 63 & ~8)
		if levels.size() > 1:
			_wall_box(k, "ext_wall", axis, face_at + sign * 0.05, sd["a0"] - 0.1, sd["a1"] + 0.1, 3.25, 3.55, 0.1)
		_wall_box(k, "ext_wall", axis, face_at + sign * 0.1, sd["a0"] - 0.2, sd["a1"] + 0.2, eave - 0.3, eave, 0.2)


func _porches() -> void:
	var gx: float = HouseData.GROUND_Y
	# porch
	var kp := kit("porch", "exterior")
	kp.box("tile_check", Vector3(0, gx * 0.5, 12.55), Vector3(12.0, -gx, 2.9), Transform3D.IDENTITY, true, 63 & ~8 & ~32)
	kp.box("plinth", Vector3(0, gx + 0.075, 14.3), Vector3(3.2, 0.15, 0.6), Transform3D.IDENTITY, false, 63 & ~8)
	kp.add_convex_shape(PackedVector3Array([
		Vector3(-1.6, gx, 14.75), Vector3(1.6, gx, 14.75), Vector3(-1.6, 0.0, 13.95), Vector3(1.6, 0.0, 13.95),
		Vector3(-1.6, gx, 13.95), Vector3(1.6, gx, 13.95)]))
	kp.color = Color(0.85, 0.83, 0.78)
	for cx in [-5.6, -2.0, 2.0, 5.6]:
		kp.cylinder("plaster", Vector3(cx, 0, 13.7), 0.14, 3.35, 10, Transform3D.IDENTITY, false, true)
		kp.box("plaster", Vector3(cx, 0.1, 13.7), Vector3(0.4, 0.2, 0.4))
		kp.box("plaster", Vector3(cx, 3.32, 13.7), Vector3(0.38, 0.12, 0.38))
	kp.color = Color.WHITE
	kp.box("wood_dark", Vector3(0, 3.42, 13.7), Vector3(12.6, 0.18, 0.22))
	# porch roof (slope from the wall down to the front)
	var r0 := Vector3(-6.4, 3.9, 11.1)
	var r1 := Vector3(6.4, 3.9, 11.1)
	var r2 := Vector3(6.4, 3.35, 14.4)
	var r3 := Vector3(-6.4, 3.35, 14.4)
	kp.quad("roof_tile", r3, r2, r1, r0, Vector2(-2.6, 1.4), Vector2(2.6, 1.4), Vector2(2.6, 0), Vector2(-2.6, 0))
	kp.color = Color(0.7, 0.68, 0.62)
	kp.quad("plaster", r0, r1, r2, r3, Vector2(0, 0), Vector2(6, 0), Vector2(6, 1.6), Vector2(0, 1.6))
	kp.color = Color.WHITE
	kp.box("wood_dark", Vector3(0, 3.3, 14.42), Vector3(12.9, 0.2, 0.06))
	# back door steps + small canopy
	var kb := kit("backsteps", "exterior")
	kb.box("plinth", Vector3(10, gx * 0.5, -11.45), Vector3(2.0, -gx, 0.7), Transform3D.IDENTITY, false, 63 & ~8)
	kb.add_convex_shape(PackedVector3Array([
		Vector3(9.0, 0.0, -11.1), Vector3(11.0, 0.0, -11.1), Vector3(9.0, gx, -12.0), Vector3(11.0, gx, -12.0),
		Vector3(9.0, gx, -11.1), Vector3(11.0, gx, -11.1)]))
	kb.quad("roof_tile", Vector3(8.8, 2.7, -12.2), Vector3(11.2, 2.7, -12.2), Vector3(11.2, 3.0, -11.1), Vector3(8.8, 3.0, -11.1),
		Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))


func build_roof() -> void:
	var k := kit("roof", "exterior")
	var hr: Array = HouseData.HOUSE_RECT
	var ex0: float = float(hr[0]) - OVERHANG
	var ez0: float = float(hr[1]) - OVERHANG
	var ex1: float = float(hr[2]) + OVERHANG
	var ez1: float = float(hr[3]) + OVERHANG
	var half_d := (ez1 - ez0) * 0.5
	var zc := (ez0 + ez1) * 0.5
	var rise := half_d * tan(deg_to_rad(PITCH))
	var ry := EAVE_Y + rise
	var rx0 := ex0 + half_d
	var rx1 := ex1 - half_d
	var sl := 1.0 / sin(deg_to_rad(PITCH)) / 2.4
	var vy := func(y: float) -> float: return (ry - y) * sl
	# front (+Z)
	var A := Vector3(ex0, EAVE_Y, ez1)
	var B := Vector3(ex1, EAVE_Y, ez1)
	var C := Vector3(rx1, ry, zc)
	var D := Vector3(rx0, ry, zc)
	k.quad("roof_tile", A, B, C, D, Vector2(A.x / 2.4, vy.call(A.y)), Vector2(B.x / 2.4, vy.call(B.y)), Vector2(C.x / 2.4, 0), Vector2(D.x / 2.4, 0))
	# back (-Z)
	A = Vector3(ex1, EAVE_Y, ez0)
	B = Vector3(ex0, EAVE_Y, ez0)
	C = Vector3(rx0, ry, zc)
	D = Vector3(rx1, ry, zc)
	k.quad("roof_tile", A, B, C, D, Vector2(-A.x / 2.4, vy.call(A.y)), Vector2(-B.x / 2.4, vy.call(B.y)), Vector2(-C.x / 2.4, 0), Vector2(-D.x / 2.4, 0))
	# east (+X)
	A = Vector3(ex1, EAVE_Y, ez1)
	B = Vector3(ex1, EAVE_Y, ez0)
	C = Vector3(rx1, ry, zc)
	k.tri("roof_tile", A, B, C, Vector2(-A.z / 2.4, vy.call(A.y)), Vector2(-B.z / 2.4, vy.call(B.y)), Vector2(-C.z / 2.4, 0))
	# west (-X)
	A = Vector3(ex0, EAVE_Y, ez0)
	B = Vector3(ex0, EAVE_Y, ez1)
	C = Vector3(rx0, ry, zc)
	k.tri("roof_tile", A, B, C, Vector2(A.z / 2.4, vy.call(A.y)), Vector2(B.z / 2.4, vy.call(B.y)), Vector2(C.z / 2.4, 0))
	# ridge cap
	k.color = Color(0.55, 0.3, 0.2)
	k.rod("plain", Vector3(rx0, ry + 0.05, zc), Vector3(rx1, ry + 0.05, zc), 0.12, 6)
	k.color = Color.WHITE
	# soffit (underside of the overhang) and fascia
	k.color = Color(0.45, 0.4, 0.34)
	k.rect("wood_rough", "y", EAVE_Y, -1, [ex0, ez0, ex1, float(hr[1]) - T])
	k.rect("wood_rough", "y", EAVE_Y, -1, [ex0, float(hr[3]) + T, ex1, ez1])
	k.rect("wood_rough", "y", EAVE_Y, -1, [ex0, float(hr[1]) - T, float(hr[0]) - T, float(hr[3]) + T])
	k.rect("wood_rough", "y", EAVE_Y, -1, [float(hr[2]) + T, float(hr[1]) - T, ex1, float(hr[3]) + T])
	k.color = Color.WHITE
	k.box("wood_dark", Vector3(0, EAVE_Y - 0.05, ez1), Vector3(ex1 - ex0, 0.22, 0.05))
	k.box("wood_dark", Vector3(0, EAVE_Y - 0.05, ez0), Vector3(ex1 - ex0, 0.22, 0.05))
	k.box("wood_dark", Vector3(ex0, EAVE_Y - 0.05, zc), Vector3(0.05, 0.22, ez1 - ez0))
	k.box("wood_dark", Vector3(ex1, EAVE_Y - 0.05, zc), Vector3(0.05, 0.22, ez1 - ez0))
	# chimney above the kiln
	var cz := -6.5
	var base_y := EAVE_Y + (cz - ez0) * tan(deg_to_rad(PITCH)) - 0.4
	k.box("brick_soot", Vector3(-6.0, (base_y + 14.0) * 0.5, cz), Vector3(1.2, 14.0 - base_y, 1.2))
	k.box("plinth", Vector3(-6.0, 14.05, cz), Vector3(1.45, 0.15, 1.45))
	_annex_roof()


## Hip roof of the gandhok: its ridge runs north-south (the long way).
func _annex_roof() -> void:
	var k := kit("roof_gandhok", "exterior")
	var b: Dictionary = HouseData.BUILDINGS[1]
	var hr: Array = b["rect"]
	var eave: float = b["eave"]
	var pitch := 30.0
	var ex0: float = float(hr[0]) - OVERHANG
	var ez0: float = float(hr[1]) - OVERHANG
	var ex1: float = float(hr[2]) + OVERHANG
	var ez1: float = float(hr[3]) + OVERHANG
	var half_w := (ex1 - ex0) * 0.5
	var xc := (ex0 + ex1) * 0.5
	var ry := eave + half_w * tan(deg_to_rad(pitch))
	var rz0 := ez0 + half_w
	var rz1 := ez1 - half_w
	var sl := 1.0 / sin(deg_to_rad(pitch)) / 2.4
	var vy := func(y: float) -> float: return (ry - y) * sl
	# west (-X)
	var A := Vector3(ex0, eave, ez0)
	var B := Vector3(ex0, eave, ez1)
	var C := Vector3(xc, ry, rz1)
	var D := Vector3(xc, ry, rz0)
	k.quad("roof_tile", A, B, C, D, Vector2(A.z / 2.4, vy.call(A.y)), Vector2(B.z / 2.4, vy.call(B.y)), Vector2(C.z / 2.4, 0), Vector2(D.z / 2.4, 0))
	# east (+X)
	A = Vector3(ex1, eave, ez1)
	B = Vector3(ex1, eave, ez0)
	C = Vector3(xc, ry, rz0)
	D = Vector3(xc, ry, rz1)
	k.quad("roof_tile", A, B, C, D, Vector2(-A.z / 2.4, vy.call(A.y)), Vector2(-B.z / 2.4, vy.call(B.y)), Vector2(-C.z / 2.4, 0), Vector2(-D.z / 2.4, 0))
	# south (+Z)
	A = Vector3(ex0, eave, ez1)
	B = Vector3(ex1, eave, ez1)
	C = Vector3(xc, ry, rz1)
	k.tri("roof_tile", A, B, C, Vector2(A.x / 2.4, vy.call(A.y)), Vector2(B.x / 2.4, vy.call(B.y)), Vector2(C.x / 2.4, 0))
	# north (-Z)
	A = Vector3(ex1, eave, ez0)
	B = Vector3(ex0, eave, ez0)
	C = Vector3(xc, ry, rz0)
	k.tri("roof_tile", A, B, C, Vector2(-A.x / 2.4, vy.call(A.y)), Vector2(-B.x / 2.4, vy.call(B.y)), Vector2(-C.x / 2.4, 0))
	k.color = Color(0.55, 0.3, 0.2)
	k.rod("plain", Vector3(xc, ry + 0.05, rz0), Vector3(xc, ry + 0.05, rz1), 0.11, 6)
	k.color = Color(0.45, 0.4, 0.34)
	k.rect("wood_rough", "y", eave, -1, [ex0, ez0, ex1, float(hr[1]) - T])
	k.rect("wood_rough", "y", eave, -1, [ex0, float(hr[3]) + T, ex1, ez1])
	k.rect("wood_rough", "y", eave, -1, [ex0, float(hr[1]) - T, float(hr[0]) - T, float(hr[3]) + T])
	k.rect("wood_rough", "y", eave, -1, [float(hr[2]) + T, float(hr[1]) - T, ex1, float(hr[3]) + T])
	k.color = Color.WHITE
	k.box("wood_dark", Vector3(xc, eave - 0.05, ez1), Vector3(ex1 - ex0, 0.2, 0.05))
	k.box("wood_dark", Vector3(xc, eave - 0.05, ez0), Vector3(ex1 - ex0, 0.2, 0.05))
	k.box("wood_dark", Vector3(ex0, eave - 0.05, (ez0 + ez1) * 0.5), Vector3(0.05, 0.2, ez1 - ez0))
	k.box("wood_dark", Vector3(ex1, eave - 0.05, (ez0 + ez1) * 0.5), Vector3(0.05, 0.2, ez1 - ez0))
	# the servants' range chimney, on the south slope
	var sx := -26.4
	var sz := 8.2
	var base_y := eave + (ez1 - sz) * tan(deg_to_rad(pitch)) - 0.3
	k.box("brick_soot", Vector3(sx, (base_y + 6.0) * 0.5, sz), Vector3(0.6, 6.0 - base_y, 0.6))
	k.box("plinth", Vector3(sx, 6.05, sz), Vector3(0.78, 0.1, 0.78))


## Covered walkway (selasar) from the lower hall's west door to the gandhok:
## a plank deck on a stone base, posts on stone umpak, railings both sides
## and a tiled gable roof that tucks under the gandhok's eave.
func build_walkway() -> void:
	var k := kit("selasar", "exterior")
	var wr: Array = HouseData.WALKWAY
	var gx: float = HouseData.GROUND_Y
	var xa: float = float(wr[0]) + T
	var xb: float = float(wr[2]) - T
	var za: float = wr[1]
	var zb: float = wr[3]
	var cx := (xa + xb) * 0.5
	var cz := (za + zb) * 0.5
	var ln := xb - xa
	k.box("plinth", Vector3(cx, (gx - 0.04) * 0.5, cz), Vector3(ln, -gx - 0.04, zb - za), Transform3D.IDENTITY, false, 4 | 16 | 32)
	k.color = Color(0.6, 0.5, 0.4)
	k.box("wood_rough", Vector3(cx, -0.02, cz), Vector3(ln, 0.04, zb - za + 0.06), Transform3D.IDENTITY, false, 4 | 16 | 32)
	k.color = Color.WHITE
	# the deck runs into both doorways (the wall thickness has no floor)
	k.add_box_shape(Vector3((float(wr[0]) + float(wr[2])) * 0.5, gx * 0.5, cz), Vector3(float(wr[2]) - float(wr[0]), -gx, zb - za))
	var posts := 5
	var post_h := 2.6
	var pxs := []
	for i in posts:
		pxs.append(lerpf(xa + 0.25, xb - 0.25, float(i) / (posts - 1)))
	for px in pxs:
		for pz in [za + 0.1, zb - 0.1]:
			k.box("plinth", Vector3(px, 0.06, pz), Vector3(0.24, 0.12, 0.24), Transform3D.IDENTITY, false, 63 & ~8)
			k.color = Color(0.62, 0.54, 0.46)
			k.box("wood_dark", Vector3(px, 0.12 + (post_h - 0.12) * 0.5, pz), Vector3(0.12, post_h - 0.12, 0.12), Transform3D.IDENTITY, false, 63 & ~8 & ~4)
			k.color = Color.WHITE
		# tie beam and king post
		k.color = Color(0.62, 0.54, 0.46)
		k.box("wood_dark", Vector3(px, post_h + 0.05, cz), Vector3(0.1, 0.1, zb - za + 0.1))
		k.box("wood_dark", Vector3(px, post_h + 0.3, cz), Vector3(0.08, 0.42, 0.08), Transform3D.IDENTITY, false, 63 & ~8)
		k.color = Color.WHITE
	k.color = Color(0.62, 0.54, 0.46)
	for pz in [za + 0.1, zb - 0.1]:
		k.box("wood_dark", Vector3(cx, post_h + 0.05, pz), Vector3(ln, 0.14, 0.14))
	k.box("wood_dark", Vector3(cx, post_h + 0.56, cz), Vector3(ln, 0.12, 0.1))
	k.color = Color.WHITE
	# railings: top and bottom rails, balusters, one collision box each side
	for pz in [za + 0.1, zb - 0.1]:
		k.color = Color(0.62, 0.54, 0.46)
		k.box("wood_dark", Vector3(cx, 0.9, pz), Vector3(ln, 0.07, 0.09))
		k.box("wood_dark", Vector3(cx, 0.14, pz), Vector3(ln, 0.05, 0.06))
		k.color = Color(0.56, 0.48, 0.4)
		var nb := int(ln / 0.16)
		for i in nb + 1:
			var bx := xa + ln * float(i) / nb
			k.box("wood_rough", Vector3(bx, 0.52, pz), Vector3(0.035, 0.72, 0.035), Transform3D.IDENTITY, false, 63 & ~4 & ~8)
		k.color = Color.WHITE
		k.add_box_shape(Vector3(cx, 0.52, pz), Vector3(ln, 1.05, 0.12))
	# gable roof along the walkway
	var ey := post_h + 0.02
	var ry := post_h + 0.68
	var e0 := za - 0.45
	var e1 := zb + 0.45
	var slope := Vector2(cz - e0, ry - ey).length() / 2.4
	k.quad("roof_tile", Vector3(xa, ey, e1), Vector3(xb, ey, e1), Vector3(xb, ry, cz), Vector3(xa, ry, cz),
		Vector2(xa / 2.4, slope), Vector2(xb / 2.4, slope), Vector2(xb / 2.4, 0), Vector2(xa / 2.4, 0))
	k.quad("roof_tile", Vector3(xb, ey, e0), Vector3(xa, ey, e0), Vector3(xa, ry, cz), Vector3(xb, ry, cz),
		Vector2(-xb / 2.4, slope), Vector2(-xa / 2.4, slope), Vector2(-xa / 2.4, 0), Vector2(-xb / 2.4, 0))
	# underside boards
	var dn := Vector3(0, -0.05, 0)
	k.color = Color(0.4, 0.34, 0.28)
	k.quad("wood_rough", Vector3(xa, ey, e1) + dn, Vector3(xa, ry, cz) + dn, Vector3(xb, ry, cz) + dn, Vector3(xb, ey, e1) + dn,
		Vector2(0, 0), Vector2(0, 0.7), Vector2(2.8, 0.7), Vector2(2.8, 0))
	k.quad("wood_rough", Vector3(xb, ey, e0) + dn, Vector3(xb, ry, cz) + dn, Vector3(xa, ry, cz) + dn, Vector3(xa, ey, e0) + dn,
		Vector2(0, 0), Vector2(0, 0.7), Vector2(2.8, 0.7), Vector2(2.8, 0))
	k.color = Color(0.55, 0.3, 0.2)
	k.rod("plain", Vector3(xa, ry + 0.04, cz), Vector3(xb, ry + 0.04, cz), 0.07, 5)
	k.color = Color.WHITE
	for ez in [e0, e1]:
		k.box("wood_dark", Vector3(cx, ey - 0.04, ez), Vector3(ln, 0.14, 0.04))


# ---------------------------------------------------------------- yard
func build_yard() -> void:
	var k := kit("yard", "yard")
	var gx: float = HouseData.GROUND_Y
	var x0: float = YARD[0]
	var z0: float = YARD[1]
	var x1: float = YARD[2]
	var z1: float = YARD[3]
	# Ground everywhere except under the house: a slab there would cover the
	# cellar stair hole (and the basement would be unreachable).
	var cut := []
	for b in HouseData.BUILDINGS:
		var hr: Array = b["rect"]
		cut.append([float(hr[0]) - T, float(hr[1]) - T, float(hr[2]) + T, float(hr[3]) + T])
	for p in rect_subtract([x0, z0, x1, z1], cut):
		k.rect("ground", "y", gx, 1, p)
		k.add_box_shape(Vector3((p[0] + p[2]) * 0.5, gx - 0.5, (p[1] + p[3]) * 0.5), Vector3(p[2] - p[0], 1.0, p[3] - p[1]))
	# paths
	k.box("path_stone", Vector3(0, gx + 0.015, (14.7 + 33.6) * 0.5), Vector3(2.2, 0.03, 33.6 - 14.7), Transform3D.IDENTITY, false, 63 & ~8)
	k.box("path_stone", Vector3(10, gx + 0.015, -15.4), Vector3(1.6, 0.03, 7.2), Transform3D.IDENTITY, false, 63 & ~8)
	# perimeter wall with a gate gap at the front
	var wh := 2.4
	var wt := 0.3
	var wm := "ext_wall"
	k.color = Color(0.78, 0.76, 0.7)
	_yard_wall(k, wm, Vector3(x0, gx, z1), Vector3(-1.9, gx, z1), wh, wt)
	_yard_wall(k, wm, Vector3(1.9, gx, z1), Vector3(x1, gx, z1), wh, wt)
	_yard_wall(k, wm, Vector3(x0, gx, z0), Vector3(x1, gx, z0), wh, wt)
	_yard_wall(k, wm, Vector3(x0, gx, z0), Vector3(x0, gx, z1), wh, wt)
	_yard_wall(k, wm, Vector3(x1, gx, z0), Vector3(x1, gx, z1), wh, wt)
	k.color = Color.WHITE
	# gate pillars + iron gate
	for gx2 in [-2.1, 2.1]:
		k.box("brick", Vector3(gx2, gx + 1.45, z1), Vector3(0.6, 2.9, 0.6), Transform3D.IDENTITY, true)
		k.box("plinth", Vector3(gx2, gx + 2.95, z1), Vector3(0.75, 0.12, 0.75))
		k.sphere("plinth", Vector3(gx2, gx + 3.18, z1), 0.2, 5, 8)
	for i in 19:
		var bx := -1.8 + i * 0.2
		k.rod("iron", Vector3(bx, gx, z1), Vector3(bx, gx + 2.1 + 0.15 * sin(i * 0.33), z1), 0.018, 5)
	k.box("iron", Vector3(0, gx + 1.0, z1), Vector3(3.6, 0.06, 0.05))
	k.box("iron", Vector3(0, gx + 1.9, z1), Vector3(3.6, 0.06, 0.05))
	k.add_box_shape(Vector3(0, gx + 1.1, z1), Vector3(3.8, 2.2, 0.2))
	# close-boarded side fences of weathered oak: keep the back yard closed off
	k.color = Color(0.46, 0.41, 0.35)
	var ar: Array = HouseData.ANNEX_RECT
	for seg in [[15.1, x1], [-15.1, float(ar[2]) - T], [float(ar[0]) - T, x0]]:
		var fa: float = seg[0]
		var fb: float = seg[1]
		var cxf: float = (fa + fb) * 0.5
		k.box("wood_rough", Vector3(cxf, gx + 1.05, 0.0), Vector3(absf(fb - fa), 2.1, 0.12), Transform3D.IDENTITY, true)
		var cnt := int(absf(fb - fa) / 1.5)
		for i in cnt + 1:
			var px: float = fa + (fb - fa) * float(i) / cnt
			k.box("wood_rough", Vector3(px, gx + 1.15, 0.0), Vector3(0.11, 2.3, 0.18))
	k.color = Color.WHITE
	# trees
	_oak(k, Vector3(-14.0, gx, 22.0), 1.0)
	_yew(k, Vector3(12.5, gx, 21.0), 1.0)
	_yew(k, Vector3(17.5, gx, 28.5), 0.85)
	_yew(k, Vector3(-7.0, gx, 29.5), 0.75)
	_yew(k, Vector3(-20.0, gx, 6.0), 0.9)
	_yew(k, Vector3(16.0, gx, -26.0), 1.1)
	_yew(k, Vector3(-12.0, gx, -22.0), 0.9)
	_yew(k, Vector3(-37.0, gx, 15.5), 0.85)
	_oak(k, Vector3(-30.0, gx, -21.0), 0.9)
	# old graves under the back yew
	for gp in [Vector3(13.5, gx, -24.0), Vector3(15.3, gx, -23.2), Vector3(17.6, gx, -22.8)]:
		k.box("plinth", gp + Vector3(0, 0.12, 0), Vector3(0.9, 0.24, 1.8), Transform3D.IDENTITY, true)
		k.box("plinth", gp + Vector3(0, 0.45, -0.75), Vector3(0.4, 0.66, 0.12))
		k.box("plinth", gp + Vector3(0, 0.32, 0.75), Vector3(0.32, 0.4, 0.1))
	# the well
	var wp := Vector3(10.0, gx, -20.0)
	k.lathe("stone", [Vector2(0.95, 0), Vector2(0.95, 0.85), Vector2(0.75, 0.85), Vector2(0.75, 0.05)], 14, Transform3D(Basis(), wp), false, false)
	k.add_box_shape(wp + Vector3(0, 0.45, 0), Vector3(1.9, 0.9, 1.9))
	k.color = Color(0.0, 0.0, 0.0)
	k.lathe("plain", [Vector2(0.76, 0.3), Vector2(0.0, 0.3)], 14, Transform3D(Basis(), wp))
	k.color = Color.WHITE
	for sx in [-0.9, 0.9]:
		k.box("wood_dark", wp + Vector3(sx, 1.2, 0), Vector3(0.12, 2.4, 0.12))
	k.box("wood_dark", wp + Vector3(0, 2.3, 0), Vector3(2.0, 0.12, 0.12))
	k.rod("plain", wp + Vector3(0.0, 2.3, 0), wp + Vector3(0.0, 1.2, 0), 0.01, 4)
	k.color = Color(0.4, 0.33, 0.25)
	k.lathe("wood_dark", [Vector2(0.12, 0), Vector2(0.15, 0.25)], 8, Transform3D(Basis(), wp + Vector3(0, 0.95, 0)), true, false)
	k.color = Color.WHITE
	var rf := wp + Vector3(0, 2.4, 0)
	k.quad("roof_tile", rf + Vector3(-1.3, -0.1, 1.0), rf + Vector3(1.3, -0.1, 1.0), rf + Vector3(1.3, 0.5, 0), rf + Vector3(-1.3, 0.5, 0),
		Vector2(0, 0.6), Vector2(1.1, 0.6), Vector2(1.1, 0), Vector2(0, 0))
	k.quad("roof_tile", rf + Vector3(1.3, -0.1, -1.0), rf + Vector3(-1.3, -0.1, -1.0), rf + Vector3(-1.3, 0.5, 0), rf + Vector3(1.3, 0.5, 0),
		Vector2(0, 0.6), Vector2(1.1, 0.6), Vector2(1.1, 0), Vector2(0, 0))


func _yard_wall(k: MeshKit, mat: String, a: Vector3, b: Vector3, h: float, t: float) -> void:
	var c := (a + b) * 0.5 + Vector3(0, h * 0.5, 0)
	var along_x := absf(b.x - a.x) > absf(b.z - a.z)
	var sz := Vector3(absf(b.x - a.x) + t, h, t) if along_x else Vector3(t, h, absf(b.z - a.z) + t)
	k.box(mat, c, sz, Transform3D.IDENTITY, true, 63 & ~8)
	var cap := Vector3(sz.x + (0.1 if along_x else 0.12), 0.1, sz.z + (0.12 if along_x else 0.1))
	k.box("plinth", c + Vector3(0, h * 0.5 + 0.05, 0), cap, Transform3D.IDENTITY, false, 63 & ~8)


## An old oak, nearly bare: a short thick trunk, heavy crooked limbs that
## fork into thinner branches, and a few dark clumps of leaves left.
func _oak(k: MeshKit, p: Vector3, s: float) -> void:
	k.color = Color(0.4, 0.37, 0.33)
	k.lathe("wood_rough", [Vector2(0.8 * s, 0), Vector2(0.58 * s, 0.5 * s), Vector2(0.5 * s, 2.0 * s), Vector2(0.44 * s, 3.1 * s), Vector2(0.3 * s, 3.6 * s)], 10, Transform3D(Basis(), p))
	k.add_box_shape(p + Vector3(0, 2.0, 0), Vector3(1.1 * s, 4.0, 1.1 * s))
	var ends := []
	for i in 6:
		var a := i * TAU / 6.0 + rng.randf() * 0.5
		var root := p + Vector3(cos(a) * 0.2, rng.randf_range(2.9, 3.5), sin(a) * 0.2) * s
		var elbow := p + Vector3(cos(a) * rng.randf_range(1.6, 2.4), rng.randf_range(4.4, 5.2), sin(a) * rng.randf_range(1.6, 2.4)) * s
		k.rod("wood_rough", root, elbow, 0.2 * s, 6)
		for j in 3:
			var a2 := a + rng.randf_range(-0.7, 0.7)
			var tip := elbow + Vector3(cos(a2) * rng.randf_range(1.2, 2.6), rng.randf_range(0.4, 2.0), sin(a2) * rng.randf_range(1.2, 2.6)) * s
			k.rod("wood_rough", elbow, tip, 0.07 * s, 5)
			for m in 2:
				var tw := tip + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.1, 0.9), rng.randf_range(-0.9, 0.9)) * s
				k.rod("wood_rough", tip, tw, 0.022 * s, 3)
			ends.append(tip)
	k.color = Color(0.3, 0.34, 0.27)
	for i in 8:
		var cp: Vector3 = ends[rng.randi() % ends.size()]
		k.sphere("leaf", cp + Vector3(0, 0.2, 0), rng.randf_range(0.6, 1.0) * s, 3, 6, Transform3D.IDENTITY, Vector3(1.3, 0.6, 1.3))
	k.color = Color.WHITE


## A churchyard yew: a short fluted red-brown trunk under a dense, dark,
## ragged cone of needles.
func _yew(k: MeshKit, p: Vector3, s: float) -> void:
	k.color = Color(0.45, 0.32, 0.26)
	k.lathe("wood_rough", [Vector2(0.38 * s, 0), Vector2(0.28 * s, 0.6 * s), Vector2(0.24 * s, 1.6 * s)], 8, Transform3D(Basis(), p))
	# the skirt of needles hangs low: keep the player out of it
	k.add_box_shape(p + Vector3(0, 1.2, 0), Vector3(2.4 * s, 2.4, 2.4 * s))
	k.color = Color(0.34, 0.42, 0.34)
	var tiers := [[1.5, 1.7], [2.6, 1.45], [3.6, 1.1], [4.5, 0.7], [5.2, 0.35]]
	for t in tiers:
		var h: float = t[0]
		var r: float = t[1]
		for n in 3:
			var a := rng.randf() * TAU
			var off := Vector3(cos(a), 0.0, sin(a)) * r * 0.25
			k.sphere("leaf", p + (Vector3(0, h, 0) + off) * s, r * rng.randf_range(0.8, 1.0) * s, 4, 7, Transform3D.IDENTITY, Vector3(1.0, 0.75, 1.0))
	k.color = Color.WHITE
