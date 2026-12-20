class_name MeshKit
extends RefCounted
## Accumulates triangles per material (with world-scaled UVs and vertex colours)
## plus collision shapes, then commits them as ONE MeshInstance3D (one surface
## per material) and ONE StaticBody3D. Keeps draw calls low on phones.
##
## Winding: callers pass quad corners counter-clockwise as seen from the front;
## we emit them clockwise, which is what Godot treats as front-facing.

var surfaces := {}
var shapes := []  # Array of [Transform3D, Shape3D]
var color := Color.WHITE
## Edge chamfer (metres) for boxes added while it is set; 0 keeps sharp boxes.
## The chamfer's normals blend into the faces beside it, so edges read as
## softly rounded and catch the light instead of ending in a hard line.
var bevel := 0.0


func _surf(mat: String) -> Dictionary:
	# Materials that share a texture share a surface (one draw call); the UVs
	# keep each one's own tile size.
	mat = Mats.ALIAS.get(mat, mat)
	if not surfaces.has(mat):
		# Plain Arrays (reference semantics) so appends are amortised O(1);
		# converted to packed arrays once in commit().
		surfaces[mat] = {"v": [], "n": [], "uv": [], "c": []}
	return surfaces[mat]


func is_empty() -> bool:
	for k in surfaces:
		if not (surfaces[k]["v"] as Array).is_empty():
			return false
	return shapes.is_empty()


## One triangle, corners CCW from the front.
func tri(mat: String, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, n := Vector3.ZERO) -> void:
	var s := _surf(mat)
	if n == Vector3.ZERO:
		n = (b - a).cross(c - a).normalized()
	var vv: Array = s["v"]
	var nn: Array = s["n"]
	var uu: Array = s["uv"]
	var cc: Array = s["c"]
	vv.append(a); vv.append(c); vv.append(b)
	nn.append(n); nn.append(n); nn.append(n)
	uu.append(ua); uu.append(uc); uu.append(ub)
	cc.append(color); cc.append(color); cc.append(color)


## Quad with corners CCW from the front (normal side).
func quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua := Vector2(0, 1), ub := Vector2(1, 1), uc := Vector2(1, 0), ud := Vector2(0, 0)) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		n = (c - a).cross(d - a)
	n = n.normalized()
	tri(mat, a, b, c, ua, ub, uc, n)
	tri(mat, a, c, d, ua, uc, ud, n)


## Axis-aligned rectangle in a plane, world-scaled UVs.
## plane: "x" (normal ±X), "y" (normal ±Y), "z" (normal ±Z). sign: +1 / -1 normal.
## For x-planes: r = [z0, y0, z1, y1]; y-planes: r = [x0, z0, x1, z1]; z-planes: r = [x0, y0, x1, y1].
## uv_off shifts the texture (e.g. so wallpaper v starts at the floor).
func rect(mat: String, plane: String, at: float, sign: float, r: Array, xf := Transform3D.IDENTITY, uv_off := Vector2.ZERO) -> void:
	var sz := Mats.size(mat)
	var p := []
	var uv := []
	match plane:
		"y":
			var x0: float = r[0]; var z0: float = r[1]; var x1: float = r[2]; var z1: float = r[3]
			if sign > 0:
				p = [Vector3(x0, at, z1), Vector3(x1, at, z1), Vector3(x1, at, z0), Vector3(x0, at, z0)]
			else:
				p = [Vector3(x0, at, z0), Vector3(x1, at, z0), Vector3(x1, at, z1), Vector3(x0, at, z1)]
			for q in p:
				uv.append(Vector2(q.x / sz.x, q.z / sz.y) + uv_off)
		"x":
			var z0b: float = r[0]; var y0: float = r[1]; var z1b: float = r[2]; var y1: float = r[3]
			if sign > 0:
				p = [Vector3(at, y0, z1b), Vector3(at, y0, z0b), Vector3(at, y1, z0b), Vector3(at, y1, z1b)]
				for q in p:
					uv.append(Vector2(-q.z / sz.x, -q.y / sz.y) + uv_off)
			else:
				p = [Vector3(at, y0, z0b), Vector3(at, y0, z1b), Vector3(at, y1, z1b), Vector3(at, y1, z0b)]
				for q in p:
					uv.append(Vector2(q.z / sz.x, -q.y / sz.y) + uv_off)
		_:
			var x0c: float = r[0]; var y0c: float = r[1]; var x1c: float = r[2]; var y1c: float = r[3]
			if sign > 0:
				p = [Vector3(x0c, y0c, at), Vector3(x1c, y0c, at), Vector3(x1c, y1c, at), Vector3(x0c, y1c, at)]
				for q in p:
					uv.append(Vector2(q.x / sz.x, -q.y / sz.y) + uv_off)
			else:
				p = [Vector3(x1c, y0c, at), Vector3(x0c, y0c, at), Vector3(x0c, y1c, at), Vector3(x1c, y1c, at)]
				for q in p:
					uv.append(Vector2(-q.x / sz.x, -q.y / sz.y) + uv_off)
	if xf != Transform3D.IDENTITY:
		for i in 4:
			p[i] = xf * p[i]
	quad(mat, p[0], p[1], p[2], p[3], uv[0], uv[1], uv[2], uv[3])


## Box in local space (center/size), transformed by xf. faces bitmask:
## 1 +X, 2 -X, 4 +Y, 8 -Y, 16 +Z, 32 -Z.
func box(mat: String, center: Vector3, size: Vector3, xf := Transform3D.IDENTITY, collide := false, faces := 63) -> void:
	if bevel > 0.0:
		var mn := minf(size.x, minf(size.y, size.z))
		if mn >= 0.018 and size.x * size.y * size.z >= 0.00015:
			_bevel_box(mat, center, size, xf, faces, minf(bevel, mn * 0.25))
			if collide:
				add_box_shape(center, size, xf)
			return
	var h := size * 0.5
	var lo := center - h
	var hi := center + h
	if faces & 1:
		rect(mat, "x", hi.x, 1, [lo.z, lo.y, hi.z, hi.y], xf)
	if faces & 2:
		rect(mat, "x", lo.x, -1, [lo.z, lo.y, hi.z, hi.y], xf)
	if faces & 4:
		rect(mat, "y", hi.y, 1, [lo.x, lo.z, hi.x, hi.z], xf)
	if faces & 8:
		rect(mat, "y", lo.y, -1, [lo.x, lo.z, hi.x, hi.z], xf)
	if faces & 16:
		rect(mat, "z", hi.z, 1, [lo.x, lo.y, hi.x, hi.y], xf)
	if faces & 32:
		rect(mat, "z", lo.z, -1, [lo.x, lo.y, hi.x, hi.y], xf)
	if collide:
		add_box_shape(center, size, xf)


## Chamfered box: face rectangles inset by b, a strip along every edge whose
## two faces are both present, and a triangle on every corner with all three.
## An omitted face (e.g. the bottom on the floor) gets no chamfers, and the
## faces beside it run to the full edge so there is no gap.
func _bevel_box(mat: String, center: Vector3, size: Vector3, xf: Transform3D, faces: int, b: float) -> void:
	var h := size * 0.5
	var lo := center - h
	var hi := center + h
	var has := [faces & 1 != 0, faces & 2 != 0, faces & 4 != 0, faces & 8 != 0, faces & 16 != 0, faces & 32 != 0]
	var ilo := lo + Vector3(b if has[1] else 0.0, b if has[3] else 0.0, b if has[5] else 0.0)
	var ihi := hi - Vector3(b if has[0] else 0.0, b if has[2] else 0.0, b if has[4] else 0.0)
	if has[0]:
		rect(mat, "x", hi.x, 1, [ilo.z, ilo.y, ihi.z, ihi.y], xf)
	if has[1]:
		rect(mat, "x", lo.x, -1, [ilo.z, ilo.y, ihi.z, ihi.y], xf)
	if has[2]:
		rect(mat, "y", hi.y, 1, [ilo.x, ilo.z, ihi.x, ihi.z], xf)
	if has[3]:
		rect(mat, "y", lo.y, -1, [ilo.x, ilo.z, ihi.x, ihi.z], xf)
	if has[4]:
		rect(mat, "z", hi.z, 1, [ilo.x, ilo.y, ihi.x, ihi.y], xf)
	if has[5]:
		rect(mat, "z", lo.z, -1, [ilo.x, ilo.y, ihi.x, ihi.y], xf)
	var nb := xf.basis.inverse().transposed()
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	# edges
	for a3 in 3:
		var a1: int = (a3 + 1) % 3
		var a2: int = (a3 + 2) % 3
		for s1 in [1.0, -1.0]:
			if not has[a1 * 2 + (0 if s1 > 0 else 1)]:
				continue
			for s2 in [1.0, -1.0]:
				if not has[a2 * 2 + (0 if s2 > 0 else 1)]:
					continue
				var pa := Vector3()
				pa[a1] = hi[a1] if s1 > 0 else lo[a1]
				pa[a2] = ihi[a2] if s2 > 0 else ilo[a2]
				var pb := Vector3()
				pb[a1] = ihi[a1] if s1 > 0 else ilo[a1]
				pb[a2] = hi[a2] if s2 > 0 else lo[a2]
				var A0 := pa; A0[a3] = ilo[a3]
				var A1 := pa; A1[a3] = ihi[a3]
				var B0 := pb; B0[a3] = ilo[a3]
				var B1 := pb; B1[a3] = ihi[a3]
				var na: Vector3 = axes[a1] * s1
				var nbv: Vector3 = axes[a2] * s2
				var plane: String = ["x", "y", "z"][a1]
				var out := na + nbv
				var q := [A0, A1, B1, B0]
				var qn := [na, na, nbv, nbv]
				if (A1 - A0).cross(B1 - A0).dot(out) < 0.0:
					q = [A0, B0, B1, A1]
					qn = [na, nbv, nbv, na]
				var uv := []
				for p in q:
					uv.append(_plane_uv(mat, plane, s1, p))
				var w := []
				var wn := []
				for i in 4:
					w.append(xf * (q[i] as Vector3))
					wn.append((nb * (qn[i] as Vector3)).normalized())
				tri_n(mat, w[0], w[1], w[2], uv[0], uv[1], uv[2], wn[0], wn[1], wn[2])
				tri_n(mat, w[0], w[2], w[3], uv[0], uv[2], uv[3], wn[0], wn[2], wn[3])
	# corners
	for sx in [1.0, -1.0]:
		if not has[0 if sx > 0 else 1]:
			continue
		for sy in [1.0, -1.0]:
			if not has[2 if sy > 0 else 3]:
				continue
			for sz in [1.0, -1.0]:
				if not has[4 if sz > 0 else 5]:
					continue
				var ix := ihi.x if sx > 0 else ilo.x
				var iy := ihi.y if sy > 0 else ilo.y
				var iz := ihi.z if sz > 0 else ilo.z
				var px := Vector3(hi.x if sx > 0 else lo.x, iy, iz)
				var py := Vector3(ix, hi.y if sy > 0 else lo.y, iz)
				var pz := Vector3(ix, iy, hi.z if sz > 0 else lo.z)
				var nx := Vector3(sx, 0, 0)
				var ny := Vector3(0, sy, 0)
				var nz := Vector3(0, 0, sz)
				var c := [px, py, pz]
				var cn := [nx, ny, nz]
				if (py - px).cross(pz - px).dot(Vector3(sx, sy, sz)) < 0.0:
					c = [px, pz, py]
					cn = [nx, nz, ny]
				var cuv := []
				for p in c:
					cuv.append(_plane_uv(mat, "y", sy, p))
				tri_n(mat, xf * (c[0] as Vector3), xf * (c[1] as Vector3), xf * (c[2] as Vector3), cuv[0], cuv[1], cuv[2],
					(nb * (cn[0] as Vector3)).normalized(), (nb * (cn[1] as Vector3)).normalized(), (nb * (cn[2] as Vector3)).normalized())


## The UV that rect() would give point p on a plane (world-scaled tiling).
func _plane_uv(mat: String, plane: String, sign: float, p: Vector3) -> Vector2:
	var sz := Mats.size(mat)
	match plane:
		"y":
			return Vector2(p.x / sz.x, p.z / sz.y)
		"x":
			return Vector2((-p.z if sign > 0 else p.z) / sz.x, -p.y / sz.y)
		_:
			return Vector2((p.x if sign > 0 else -p.x) / sz.x, -p.y / sz.y)


func add_box_shape(center: Vector3, size: Vector3, xf := Transform3D.IDENTITY) -> void:
	var sh := BoxShape3D.new()
	sh.size = Vector3(maxf(size.x, 0.02), maxf(size.y, 0.02), maxf(size.z, 0.02))
	shapes.append([xf * Transform3D(Basis(), center), sh])


func add_convex_shape(points: PackedVector3Array, xf := Transform3D.IDENTITY) -> void:
	var sh := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for p in points:
		pts.append(xf * p)
	sh.points = pts
	shapes.append([Transform3D.IDENTITY, sh])


## Surface of revolution around local Y. profile: Array of Vector2(radius, y),
## bottom to top. Normals are smooth around the axis (and along the profile
## when smooth is true). cap_bottom / cap_top close the ends.
func lathe(mat: String, profile: Array, segments: int, xf := Transform3D.IDENTITY, cap_bottom := false, cap_top := false, uv_scale := 1.0, smooth := true) -> void:
	var sz := Mats.size(mat)
	var np := profile.size()
	var lens := [0.0]
	var seg_n := []  # per-segment outward normal in (r, y)
	for i in range(1, np):
		var a: Vector2 = profile[i - 1]
		var b: Vector2 = profile[i]
		lens.append(float(lens[i - 1]) + a.distance_to(b))
		var t := (b - a).normalized()
		seg_n.append(Vector2(t.y, -t.x))
	var basis := xf.basis
	var nb := basis.inverse().transposed()
	for s in segments:
		var a0 := TAU * s / segments
		var a1 := TAU * (s + 1) / segments
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		for i in range(np - 1):
			var p: Vector2 = profile[i]
			var q: Vector2 = profile[i + 1]
			if p.x < 0.0001 and q.x < 0.0001:
				continue
			var n_lo: Vector2 = seg_n[i]
			var n_hi: Vector2 = seg_n[i]
			if smooth:
				if i > 0:
					n_lo = (n_lo + (seg_n[i - 1] as Vector2)).normalized()
				if i < np - 2:
					n_hi = (n_hi + (seg_n[i + 1] as Vector2)).normalized()
			var rr := maxf(maxf(p.x, q.x), 0.05)
			var u0 := a0 * rr / sz.x * uv_scale
			var u1 := a1 * rr / sz.x * uv_scale
			var w0: float = -float(lens[i]) / sz.y * uv_scale
			var w1: float = -float(lens[i + 1]) / sz.y * uv_scale
			var A := xf * (d0 * p.x + Vector3(0, p.y, 0))
			var B := xf * (d1 * p.x + Vector3(0, p.y, 0))
			var C := xf * (d1 * q.x + Vector3(0, q.y, 0))
			var D := xf * (d0 * q.x + Vector3(0, q.y, 0))
			var nA := (nb * (d0 * n_lo.x + Vector3(0, n_lo.y, 0))).normalized()
			var nB := (nb * (d1 * n_lo.x + Vector3(0, n_lo.y, 0))).normalized()
			var nC := (nb * (d1 * n_hi.x + Vector3(0, n_hi.y, 0))).normalized()
			var nD := (nb * (d0 * n_hi.x + Vector3(0, n_hi.y, 0))).normalized()
			var uA := Vector2(u0, w0)
			var uB := Vector2(u1, w0)
			var uC := Vector2(u1, w1)
			var uD := Vector2(u0, w1)
			if p.x < 0.0001:
				tri_n(mat, A, C, D, uA, uC, uD, nA, nC, nD)
			elif q.x < 0.0001:
				tri_n(mat, A, B, D, uA, uB, uD, nA, nB, nD)
			else:
				tri_n(mat, A, B, C, uA, uB, uC, nA, nB, nC)
				tri_n(mat, A, C, D, uA, uC, uD, nA, nC, nD)
		if cap_bottom:
			var pb: Vector2 = profile[0]
			if pb.x > 0.0001:
				var c := xf * Vector3(0, pb.y, 0)
				tri(mat, c, xf * (d1 * pb.x + Vector3(0, pb.y, 0)), xf * (d0 * pb.x + Vector3(0, pb.y, 0)),
					Vector2(0.5, 0.5), Vector2(0.5 + d1.x * 0.5, 0.5 + d1.z * 0.5), Vector2(0.5 + d0.x * 0.5, 0.5 + d0.z * 0.5))
		if cap_top:
			var pt: Vector2 = profile[np - 1]
			if pt.x > 0.0001:
				var c2 := xf * Vector3(0, pt.y, 0)
				tri(mat, c2, xf * (d0 * pt.x + Vector3(0, pt.y, 0)), xf * (d1 * pt.x + Vector3(0, pt.y, 0)),
					Vector2(0.5, 0.5), Vector2(0.5 + d0.x * 0.5, 0.5 + d0.z * 0.5), Vector2(0.5 + d1.x * 0.5, 0.5 + d1.z * 0.5))


## Triangle with explicit per-vertex normals, corners CCW from the front.
func tri_n(mat: String, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, na: Vector3, nb_: Vector3, nc: Vector3) -> void:
	var s := _surf(mat)
	var vv: Array = s["v"]
	var nn: Array = s["n"]
	var uu: Array = s["uv"]
	var cc: Array = s["c"]
	vv.append(a); vv.append(c); vv.append(b)
	nn.append(na); nn.append(nc); nn.append(nb_)
	uu.append(ua); uu.append(uc); uu.append(ub)
	cc.append(color); cc.append(color); cc.append(color)


func cylinder(mat: String, base: Vector3, radius: float, height: float, segments := 10, xf := Transform3D.IDENTITY, caps := true, collide := false) -> void:
	var t := xf * Transform3D(Basis(), base)
	lathe(mat, [Vector2(radius, 0), Vector2(radius, height)], segments, t, caps, caps)
	if collide:
		var sh := CylinderShape3D.new()
		sh.radius = radius
		sh.height = height
		shapes.append([t * Transform3D(Basis(), Vector3(0, height * 0.5, 0)), sh])


func sphere(mat: String, center: Vector3, radius: float, rings := 6, segments := 10, xf := Transform3D.IDENTITY, squash := Vector3.ONE) -> void:
	var prof := []
	for i in rings + 1:
		var a := PI * float(i) / rings - PI * 0.5
		prof.append(Vector2(cos(a) * radius, sin(a) * radius))
	var t := xf * Transform3D(Basis().scaled(squash), center)
	lathe(mat, prof, segments, t)


## Thin cylinder between two points (rods, rails, pipes, ropes).
func rod(mat: String, a: Vector3, b: Vector3, radius: float, segments := 6, xf := Transform3D.IDENTITY) -> void:
	var dir := b - a
	var l := dir.length()
	if l < 0.001:
		return
	var y := dir / l
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	var t := xf * Transform3D(Basis(x, y, z), a)
	lathe(mat, [Vector2(radius, 0), Vector2(radius, l)], segments, t, false, false)


## Build an ArrayMesh with one surface per material (null if empty).
func to_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var any := false
	for mat in surfaces.keys():
		var s: Dictionary = surfaces[mat]
		if (s["v"] as Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(s["v"])
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(s["n"])
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(s["uv"])
		arrays[Mesh.ARRAY_COLOR] = PackedColorArray(s["c"])
		var m := Mats.get_mat(mat)
		if Mats.needs_tangents(mat):
			var st := SurfaceTool.new()
			st.create_from_arrays(arrays, Mesh.PRIMITIVE_TRIANGLES)
			st.generate_tangents()
			st.set_material(m)
			st.commit(mesh)
		else:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, m)
		any = true
	return mesh if any else null


## Commit everything under parent. Returns the MeshInstance3D (or null).
func commit(parent: Node, node_name := "Mesh", layer := 1, cast_shadows := true) -> MeshInstance3D:
	var mi: MeshInstance3D = null
	var mesh := to_mesh()
	if mesh:
		mi = MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = mesh
		if not cast_shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
	if not shapes.is_empty() and layer > 0:
		var body := StaticBody3D.new()
		body.name = node_name + "Body"
		body.collision_layer = layer
		body.collision_mask = 0
		parent.add_child(body)
		for pair in shapes:
			var cs := CollisionShape3D.new()
			cs.shape = pair[1]
			cs.transform = pair[0]
			body.add_child(cs)
	return mi


## Flat disc of radius r at pos, facing dir.
func disc(mat: String, pos: Vector3, r: float, dir: Vector3, segments := 12, xf := Transform3D.IDENTITY) -> void:
	lathe(mat, [Vector2(r, 0), Vector2(0, 0)], segments, xf * Transform3D(basis_to(dir), pos))


static func basis_to(dir: Vector3) -> Basis:
	var d := dir.normalized()
	if d.dot(Vector3.UP) > 0.9999:
		return Basis()
	if d.dot(Vector3.UP) < -0.9999:
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, d))


func clear() -> void:
	surfaces.clear()
	shapes.clear()
	color = Color.WHITE
