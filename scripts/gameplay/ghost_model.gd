class_name GhostModel
extends Node3D
## Sumirah, built procedurally: what the kiln left of her. A tall figure
## charred black and dusted with pale ash, wrapped in a mass of long black
## hair that falls like a hood and a cloak. Inside the hood: a dark face, two
## glowing white eyes, and a wide grin of thin needle teeth over a pale chin.
## Faces -Z. Animated in code: glide bob, arm reach, head twitches, the grin
## stretching, the jaw dropping when she screams, the eyes' dead blinks.

## The skull's radii; the face's features are laid on this surface.
const HEAD_R := Vector3(0.086, 0.112, 0.098)
## Half the width of the grin, and the height of its upper lip at the middle.
const GRIN_W := 0.056
const LIP_Y := -0.037
const EYE_X := 0.033
const EYE_Y := 0.024

var mats: Array[ShaderMaterial] = []
var _rim_base: Array[float] = []
var body: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var hair_front: Node3D
## Eye sockets and nose: flat black holes.
var face: MeshInstance3D
## The glowing white pupils.
var eyes: MeshInstance3D
## The black inside the mouth; stretches down when the jaw drops.
var mouth: MeshInstance3D
## Mouth and upper teeth: widens when she shows her face.
var grin: Node3D
## Pale chin and lower teeth: drops when she screams.
var jaw: Node3D
var _jaw_pos := Vector3.ZERO
var _halos: Array[MeshInstance3D] = []
var _halo_m: ShaderMaterial
var _mouth_m: ShaderMaterial
var _no_shadow: Array[Node] = []
var pose := "idle"
var speed := 0.0
var _t := 0.0
var _twitch := 0.0
var _twitch_next := 2.0
var _twitch_rot := Vector3.ZERO
var _reveal := 0.0
var _reveal_target := 0.0
var _reach := 0.0
var _scream := 0.0
var _scream_target := 0.0
var _head_y := 1.62
## Sideways lean (radians), for peering round a door frame.
var _lean := 0.0
var _lean_target := 0.0
var _dissolve := 0.0
var _blink := 0.0
var _blink_next := 4.0
var _eye_glow := -1.0
var _eyes_only := false


static func _mat(albedo: Color, rough: float, rim: float, sway: float, sway_top: float, sway_len: float, grime := 0.0, spec := 0.5, ash := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ghost.gdshader")
	m.set_shader_parameter("albedo", albedo)
	m.set_shader_parameter("grime", grime)
	m.set_shader_parameter("specular_v", spec)
	m.set_shader_parameter("roughness_v", rough)
	m.set_shader_parameter("rim_strength", rim)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("sway_top", sway_top)
	m.set_shader_parameter("sway_len", sway_len)
	m.set_shader_parameter("ash", ash)
	return m


func _ready() -> void:
	var robe_m := _mat(Color(0.05, 0.048, 0.046), 0.95, 0.3, 0.035, 1.1, 1.1, 0.6, 0.15, 1.0)
	var skin_m := _mat(Color(0.06, 0.057, 0.054), 0.85, 0.12, 0.0, 0.0, 1.0, 0.0, 0.25, 0.6)
	var cloak_m := _mat(Color(0.008, 0.008, 0.01), 0.85, 0.2, 0.03, 1.5, 1.15, 0.0, 0.1, 0.3)
	var hood_m := _mat(Color(0.008, 0.008, 0.01), 0.85, 0.18, 0.006, -0.05, 0.25, 0.0, 0.1, 0.28)
	var wisp_m := _mat(Color(0.008, 0.008, 0.01), 0.85, 0.12, 0.02, 0.0, 0.45, 0.0, 0.1, 0.2)
	for m in [cloak_m, hood_m, wisp_m]:
		m.set_shader_parameter("strands", 1.0)
	var chin_m := _mat(Color(0.2, 0.195, 0.185), 0.85, 0.12, 0.0, 0.0, 1.0, 0.0, 0.25, 0.8)
	chin_m.set_shader_parameter("self_lit", 0.03)
	var teeth_m := _mat(Color(0.74, 0.71, 0.62), 0.45, 0.1, 0.0, 0.0, 1.0, 0.0, 0.5, 0.0)
	teeth_m.set_shader_parameter("self_lit", 0.2)
	var collar_m := _mat(Color(0.105, 0.1, 0.095), 0.95, 0.2, 0.035, 1.1, 1.1, 0.0, 0.15, 1.0)
	for m in [robe_m, skin_m, cloak_m, hood_m, wisp_m, chin_m, collar_m]:
		m.set_shader_parameter("static_v", 1.0)
	mats = [robe_m, skin_m, cloak_m, hood_m, wisp_m, chin_m, teeth_m, collar_m]
	for m in mats:
		_rim_base.append(float(m.get_shader_parameter("rim_strength")))
	var hole_m := StandardMaterial3D.new()
	hole_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole_m.albedo_color = Color(0.0, 0.0, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	# ---- robe: ash-grey, mostly hidden under the hair
	var k := MeshKit.new()
	var prof := [Vector2(0.0, 1.5), Vector2(0.075, 1.49), Vector2(0.17, 1.43), Vector2(0.185, 1.32), Vector2(0.16, 1.18),
		Vector2(0.135, 1.05), Vector2(0.17, 0.9), Vector2(0.2, 0.7), Vector2(0.24, 0.45), Vector2(0.29, 0.2), Vector2(0.34, 0.02)]
	k.lathe("plain", prof, 24, Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.72)), Vector3.ZERO), false, false, 1.0, true)
	for i in 14:
		var a := i * TAU / 14.0 + rng.randf() * 0.2
		var r0 := 0.31
		var p0 := Vector3(cos(a) * r0, 0.18, sin(a) * r0 * 0.72)
		var len := rng.randf_range(0.12, 0.26)
		var w := rng.randf_range(0.05, 0.09)
		var tang := Vector3(-sin(a), 0, cos(a) * 0.72).normalized() * w
		var outw := Vector3(cos(a), 0, sin(a) * 0.72) * 0.05
		k.quad("plain", p0 - tang, p0 + tang, p0 + tang * 0.6 + outw + Vector3(0, -len, 0), p0 - tang * 0.4 + outw + Vector3(0, -len, 0))
	_add(body, k, robe_m, "Robe")
	# the paler V of the collar, between the two falls of hair
	var kc := MeshKit.new()
	for s in [-1.0, 1.0]:
		var o0 := Vector2(s * 0.088, 1.456)
		var i0 := Vector2(s * 0.064, 1.468)
		var i1 := Vector2(0.0, 1.27)
		var o1 := Vector2(s * 0.016, 1.245)
		for j in 4:
			var u0 := j / 4.0
			var u1 := (j + 1) / 4.0
			kc.quad("plain", _robe_pt(prof, o0.lerp(o1, u0)), _robe_pt(prof, i0.lerp(i1, u0)), _robe_pt(prof, i0.lerp(i1, u1)), _robe_pt(prof, o0.lerp(o1, u1)))
	_add(body, kc, collar_m, "Collar")
	# neck
	var kn := MeshKit.new()
	kn.rod("plain", Vector3(0, 1.44, 0.01), Vector3(0, 1.6, -0.01), 0.036, 8)
	_add(body, kn, skin_m, "Neck")
	# ---- arms (pivot at the shoulders), hidden in the hair until she reaches
	arm_l = _make_arm(-1.0, robe_m, skin_m)
	arm_r = _make_arm(1.0, robe_m, skin_m)
	# ---- hair cloak: from round the neck over the shoulders and down past
	# the hips, open down the front where the robe shows
	var kcl := MeshKit.new()
	var cloak_rings := [Vector2(0.11, 1.57), Vector2(0.15, 1.5), Vector2(0.21, 1.45), Vector2(0.255, 1.39), Vector2(0.27, 1.3),
		Vector2(0.276, 1.15), Vector2(0.282, 1.0), Vector2(0.292, 0.85), Vector2(0.302, 0.7), Vector2(0.312, 0.56), Vector2(0.322, 0.44)]
	var cloak_gaps := [0.75, 0.6, 0.5, 0.45, 0.42, 0.42, 0.42, 0.44, 0.46, 0.48, 0.5]
	_shell(kcl, cloak_rings, cloak_gaps, 40, 0.8, Vector3.ZERO, rng, 6, 0.02)
	_add(body, kcl, cloak_m, "Cloak")
	# ---- head
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, _head_y, -0.01)
	body.add_child(head)
	var kh := MeshKit.new()
	kh.sphere("plain", Vector3.ZERO, 0.1, 10, 16, Transform3D.IDENTITY, HEAD_R / 0.1)
	_add(head, kh, skin_m, "Skull")
	# sunken sockets and the holes of the nose
	var kf := MeshKit.new()
	for sx in [-1.0, 1.0]:
		_face_patch(kf, Vector2(sx * EYE_X, EYE_Y), Vector2(0.021, 0.015), 0.0012, 12, -sx * 0.22)
		_face_patch(kf, Vector2(sx * 0.0075, -0.013), Vector2(0.0045, 0.009), 0.0012, 6, sx * 0.35)
	face = _add(head, kf, hole_m, "Holes")
	# the eyes: small white points that glow
	var ke := MeshKit.new()
	for sx in [-1.0, 1.0]:
		ke.sphere("plain", Vector3(sx * EYE_X, 0.0, 0.0), 0.0072, 4, 8)
	var eye_z := _face_pt(EYE_X, EYE_Y, 0.0).z
	var eye_m := StandardMaterial3D.new()
	eye_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_m.albedo_color = Color(0.97, 0.98, 1.0)
	eyes = _add(head, ke, eye_m, "Eyes")
	# Origin on the eye line, so widening them (scale y) keeps them in place.
	eyes.position = Vector3(0, EYE_Y, eye_z + 0.0015)
	_halo_m = ShaderMaterial.new()
	_halo_m.shader = load("res://shaders/ghost_eye.gdshader")
	var quad := QuadMesh.new()
	for sx in [-1.0, 1.0]:
		var h := MeshInstance3D.new()
		h.name = "Glow"
		h.mesh = quad
		h.material_override = _halo_m
		h.position = Vector3(sx * EYE_X, EYE_Y, eye_z - 0.004)
		head.add_child(h)
		_halos.append(h)
		_no_shadow.append(h)
	# ---- the grin: black mouth, a row of needle teeth hanging from the lip
	grin = Node3D.new()
	grin.name = "Grin"
	var lip := _face_pt(0.0, LIP_Y, 0.0)
	grin.position = lip
	head.add_child(grin)
	var km := MeshKit.new()
	var n := 18
	for i in n:
		var x0 := lerpf(-GRIN_W, GRIN_W, float(i) / n)
		var x1 := lerpf(-GRIN_W, GRIN_W, float(i + 1) / n)
		# lower edge first: its UV.y of 1 lets the shader drop it with the jaw
		km.quad("plain", _face_pt(x0, _lip_lo(x0), 0.0015) - lip, _face_pt(x1, _lip_lo(x1), 0.0015) - lip,
			_face_pt(x1, _lip_up(x1), 0.0015) - lip, _face_pt(x0, _lip_up(x0), 0.0015) - lip)
	_mouth_m = ShaderMaterial.new()
	_mouth_m.shader = load("res://shaders/ghost_mouth.gdshader")
	mouth = _add(grin, km, _mouth_m, "Mouth")
	var ktu := MeshKit.new()
	_teeth(ktu, rng, 16, true, -lip)
	_no_shadow.append(_add(grin, ktu, teeth_m, "TeethUp"))
	# ---- the jaw: pale chin and the lower teeth, hinged under the ears
	jaw = Node3D.new()
	jaw.name = "Jaw"
	_jaw_pos = Vector3(0, -0.03, -0.02)
	jaw.position = _jaw_pos
	head.add_child(jaw)
	var kj := MeshKit.new()
	kj.sphere("plain", Vector3(0, -0.08, -0.038) - _jaw_pos, 0.05, 6, 12, Transform3D.IDENTITY, Vector3(0.98, 0.68, 0.94))
	_add(jaw, kj, chin_m, "Chin")
	var ktl := MeshKit.new()
	_teeth(ktl, rng, 15, false, -_jaw_pos)
	_no_shadow.append(_add(jaw, ktl, teeth_m, "TeethLow"))
	# ---- hood of hair: over the crown, down to the brow, round the face
	var kho := MeshKit.new()
	var hood_rings := [Vector2(0.0, 0.168), Vector2(0.062, 0.16), Vector2(0.1, 0.136), Vector2(0.119, 0.098), Vector2(0.124, 0.05),
		Vector2(0.121, 0.0), Vector2(0.122, -0.05), Vector2(0.13, -0.1), Vector2(0.15, -0.15), Vector2(0.18, -0.2), Vector2(0.215, -0.245)]
	var hood_gaps := [0.0, 0.0, 0.0, 0.0, 0.56, 0.56, 0.58, 0.6, 0.6, 0.56, 0.52]
	_shell(kho, hood_rings, hood_gaps, 36, 0.96, Vector3(0, 0, 0.008), rng)
	# a ragged fringe hanging from the brow, just clear of the eyes
	for i in 9:
		var ph := lerpf(-0.5, 0.5, (i + 0.5) / 9.0) + rng.randf_range(-0.03, 0.03)
		var r4 := 0.124
		var top := Vector3(sin(ph) * r4, 0.052, 0.008 - cos(ph) * r4 * 0.96)
		var hw := 0.011 + rng.randf() * 0.006
		var side := Vector3(cos(ph), 0, sin(ph) * 0.96) * hw
		var drop := rng.randf_range(0.008, 0.016) if absf(sin(ph) * r4) > 0.02 else rng.randf_range(0.014, 0.026)
		var tip := top + Vector3(rng.randf_range(-0.004, 0.004), -drop, 0.006)
		kho.tri("plain", top - side, top + side, tip, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
	_add(head, kho, hood_m, "Hood")
	# a few loose strands down each side of the face; they part when she
	# shows it
	hair_front = Node3D.new()
	hair_front.name = "HairFront"
	head.add_child(hair_front)
	for side_i in [-1.0, 1.0]:
		var kfh := MeshKit.new()
		for i in 6:
			var u := (i + 0.5) / 6.0
			var x0: float = side_i * (0.058 + u * 0.03)
			var top2 := Vector3(x0, 0.046 - u * 0.01, -0.1 + u * 0.022)
			var len := rng.randf_range(0.32, 0.56)
			var bx: float = side_i * (0.07 + u * 0.06) + rng.randf_range(-0.01, 0.01)
			var bot2 := Vector3(bx, top2.y - len, -0.13 - rng.randf() * 0.03)
			var w2 := 0.008 + rng.randf() * 0.007
			var pts := [top2, top2.lerp(bot2, 0.3) + Vector3(side_i * 0.004, 0, -0.012), top2.lerp(bot2, 0.66) + Vector3(rng.randf_range(-0.008, 0.008), 0, -0.012), bot2]
			var ws := [w2, w2 * 1.5, w2 * 1.2, w2 * 0.25]
			for j in 3:
				var pa: Vector3 = pts[j]
				var pb: Vector3 = pts[j + 1]
				var wa: float = ws[j]
				var wb: float = ws[j + 1]
				kfh.quad("plain", pa + Vector3(-wa, 0, 0), pa + Vector3(wa, 0, 0), pb + Vector3(wb, 0, 0), pb + Vector3(-wb, 0, 0))
		var hmi := _add(hair_front, kfh, wisp_m, "Side%d" % int(side_i))
		hmi.name = "Side%d" % int(side_i)
	for mi in [face, eyes, mouth]:
		_no_shadow.append(mi)
	_set_shadows(self)


## A point on the skull's surface at face height (x, y), pushed out by `out`.
func _face_pt(x: float, y: float, out := 0.0) -> Vector3:
	var u := 1.0 - pow(x / HEAD_R.x, 2.0) - pow(y / HEAD_R.y, 2.0)
	var z := -HEAD_R.z * sqrt(maxf(u, 0.02))
	var nrm := Vector3(x / (HEAD_R.x * HEAD_R.x), y / (HEAD_R.y * HEAD_R.y), z / (HEAD_R.z * HEAD_R.z)).normalized()
	return Vector3(x, y, z) + nrm * out


## The grin's upper and lower edges: the corners curl up towards the cheeks.
func _lip_up(x: float) -> float:
	var t := x / GRIN_W
	return LIP_Y + 0.012 * t * t


func _lip_lo(x: float) -> float:
	var t := x / GRIN_W
	return LIP_Y - 0.02 + 0.026 * t * t


## A flat ellipse laid on the face (an eye socket, a nostril).
func _face_patch(k: MeshKit, c: Vector2, rr: Vector2, out: float, n: int, tilt := 0.0) -> void:
	var ctr := _face_pt(c.x, c.y, out)
	var cs := cos(tilt)
	var sn := sin(tilt)
	var pts := []
	for i in n:
		var a := TAU * i / n
		var ex := cos(a) * rr.x
		var ey := sin(a) * rr.y
		pts.append(_face_pt(c.x + ex * cs - ey * sn, c.y + ex * sn + ey * cs, out))
	for i in n:
		k.tri("plain", ctr, pts[i], pts[(i + 1) % n], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)


## A row of thin pointed teeth along the upper lip (pointing down) or the
## lower lip (pointing up), longest in the middle, a little crooked.
func _teeth(k: MeshKit, rng: RandomNumberGenerator, count: int, upper: bool, shift: Vector3) -> void:
	var span := GRIN_W * 0.9
	var hw := span / count * 0.82
	for i in count:
		var u := (i + 0.5) / count
		var x := lerpf(-span, span, u)
		var mid := 1.0 - absf(u - 0.5) * 2.0
		if rng.randf() < 0.08 and mid < 0.8:
			continue
		var len := rng.randf_range(0.009, 0.016 if upper else 0.012) * (0.55 + 0.6 * mid)
		var y0 := _lip_up(x) + 0.0008 if upper else _lip_lo(x) - 0.0008
		var tip_y := y0 - len if upper else y0 + len
		var a := _face_pt(x - hw, y0, 0.0026) + shift
		var b := _face_pt(x + hw, y0, 0.0026) + shift
		var tip := _face_pt(x + rng.randf_range(-0.0028, 0.0028), tip_y, 0.0026) + shift
		k.tri("plain", a, b, tip, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)


## A point on the robe's front at (x, y), just proud of the cloth.
func _robe_pt(prof: Array, p: Vector2) -> Vector3:
	var r := 0.1
	for i in range(1, prof.size()):
		var a: Vector2 = prof[i - 1]
		var b: Vector2 = prof[i]
		if p.y <= a.y and p.y >= b.y:
			r = lerpf(a.x, b.x, (a.y - p.y) / maxf(a.y - b.y, 0.0001))
			break
	var u := clampf(p.x / maxf(r, 0.01), -0.95, 0.95)
	return Vector3(p.x, p.y, -r * 0.72 * sqrt(1.0 - u * u) - 0.006)


## A surface of revolution round Y through rings of (radius, height), top
## down, squashed front-to-back by zs and open at the front (-Z) where
## |angle| < the gap of both rings. ragged_from >= 0: each column stops at a
## random ring from there on and ends in a point, hanging like strands, and
## hangs a little in or out (jitter) so the hair looks clumped.
func _shell(k: MeshKit, rings: Array, gaps: Array, segs: int, zs: float, off: Vector3, rng: RandomNumberGenerator, ragged_from := -1, jitter := 0.0) -> void:
	var nr := rings.size()
	var nrm: Array[Vector2] = []
	for i in nr:
		var a: Vector2 = rings[maxi(i - 1, 0)]
		var b: Vector2 = rings[mini(i + 1, nr - 1)]
		var d := b - a
		nrm.append(Vector2(-d.y, d.x).normalized())
	for s in segs:
		var mid := -PI + TAU * (s + 0.5) / segs
		# a little wider than its share, so no light shows between columns
		var half := PI / segs * 1.15
		var p0 := mid - half
		var p1 := mid + half
		var last := nr - 1
		if ragged_from >= 0:
			last = rng.randi_range(ragged_from, nr - 1)
		var dr := rng.randf_range(-jitter, jitter)
		var open_at := -1
		for i in last:
			if absf(mid) < minf(gaps[i], gaps[i + 1]):
				open_at = i
				continue
			var ra := _shell_ring(rings, nrm, i, nr, dr)
			var rb := _shell_ring(rings, nrm, i + 1, nr, dr)
			_shell_quad(k, ra, rb, p0, p1, zs, off)
		if ragged_from >= 0 and open_at < last - 1:
			# the column's pointed end
			var rl := _shell_ring(rings, nrm, last, nr, dr)
			var tip_r: float = rl[0].x + dr * 0.5
			var tip := off + Vector3(sin(mid) * tip_r, rl[0].y - rng.randf_range(0.06, 0.18), -cos(mid) * tip_r * zs)
			var pa := off + Vector3(sin(p0) * rl[0].x, rl[0].y, -cos(p0) * rl[0].x * zs)
			var pb := off + Vector3(sin(p1) * rl[0].x, rl[0].y, -cos(p1) * rl[0].x * zs)
			var n2: Vector2 = rl[1]
			var nm := Vector3(sin(mid) * n2.x, n2.y, -cos(mid) * n2.x / zs).normalized()
			k.tri_n("plain", pa, pb, tip, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, nm, nm, nm)


func _shell_ring(rings: Array, nrm: Array[Vector2], i: int, nr: int, dr: float) -> Array:
	var r: Vector2 = rings[i]
	return [Vector2(r.x + dr * float(i) / float(nr - 1), r.y), nrm[i]]


func _shell_quad(k: MeshKit, ra: Array, rb: Array, p0: float, p1: float, zs: float, off: Vector3) -> void:
	var a: Vector2 = ra[0]
	var b: Vector2 = rb[0]
	var na: Vector2 = ra[1]
	var nb: Vector2 = rb[1]
	var A := off + Vector3(sin(p0) * a.x, a.y, -cos(p0) * a.x * zs)
	var B := off + Vector3(sin(p1) * a.x, a.y, -cos(p1) * a.x * zs)
	var C := off + Vector3(sin(p1) * b.x, b.y, -cos(p1) * b.x * zs)
	var D := off + Vector3(sin(p0) * b.x, b.y, -cos(p0) * b.x * zs)
	var nA := Vector3(sin(p0) * na.x, na.y, -cos(p0) * na.x / zs).normalized()
	var nB := Vector3(sin(p1) * na.x, na.y, -cos(p1) * na.x / zs).normalized()
	var nC := Vector3(sin(p1) * nb.x, nb.y, -cos(p1) * nb.x / zs).normalized()
	var nD := Vector3(sin(p0) * nb.x, nb.y, -cos(p0) * nb.x / zs).normalized()
	k.tri_n("plain", A, B, C, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, nA, nB, nC)
	k.tri_n("plain", A, C, D, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, nA, nC, nD)


func _add(parent: Node3D, k: MeshKit, m: Material, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = k.to_mesh()
	mi.set_surface_override_material(0, m)
	parent.add_child(mi)
	return mi


func _make_arm(side: float, robe_m: ShaderMaterial, skin_m: ShaderMaterial) -> Node3D:
	var arm := Node3D.new()
	arm.name = "ArmL" if side < 0 else "ArmR"
	arm.position = Vector3(side * 0.175, 1.42, 0.0)
	body.add_child(arm)
	var ks := MeshKit.new()
	ks.rod("plain", Vector3.ZERO, Vector3(side * 0.03, -0.32, -0.02), 0.05, 7)
	_add(arm, ks, robe_m, "Sleeve")
	var ka := MeshKit.new()
	var elbow := Vector3(side * 0.035, -0.34, -0.02)
	var wrist := Vector3(side * 0.05, -0.8, -0.06)
	ka.rod("plain", Vector3(side * 0.02, -0.25, -0.02), elbow, 0.025, 6)
	ka.rod("plain", elbow, wrist, 0.02, 6)
	ka.sphere("plain", wrist + Vector3(0, -0.04, 0), 0.03, 3, 6, Transform3D.IDENTITY, Vector3(0.6, 1.4, 1.0))
	# long thin fingers, bent at the last joint like claws
	for f in 4:
		var fx := (f - 1.5) * 0.012
		var base := wrist + Vector3(fx, -0.08, 0.0)
		var knuckle := base + Vector3(fx * 0.5, -0.13 + absf(f - 1.5) * 0.015, -0.02)
		var tip := knuckle + Vector3(fx * 0.2, -0.05, -0.035)
		ka.rod("plain", base, knuckle, 0.0055, 4)
		ka.rod("plain", knuckle, tip, 0.004, 4)
	_add(arm, ka, skin_m, "Arm")
	return arm


func _set_shadows(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if c in _no_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_set_shadows(c)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	var chase := pose == "chase"
	var reach_target := 1.0 if (chase or pose == "reach") else 0.0
	_reach = lerpf(_reach, reach_target, 1.0 - exp(-4.0 * delta))
	# glide bob + lean
	var bob_f := 2.2 if chase else 1.1
	body.position.y = 0.03 + sin(_t * bob_f * PI) * (0.025 if chase else 0.012)
	body.rotation.x = lerpf(body.rotation.x, -0.22 if chase else (-0.06 if pose == "reach" else 0.03), 1.0 - exp(-3.0 * delta))
	_lean = lerpf(_lean, _lean_target, 1.0 - exp(-5.0 * delta))
	body.rotation.z = sin(_t * 0.7) * 0.03 + _lean
	# arms: hang + swing, or reach forward
	var swing := sin(_t * bob_f * PI) * (0.25 if chase else 0.08) * clampf(speed, 0.0, 1.5)
	arm_l.rotation = Vector3(lerpf(swing, -1.35, _reach), 0.0, lerpf(-0.05, -0.12, _reach))
	arm_r.rotation = Vector3(lerpf(-swing, -1.25 + sin(_t * 9.0) * 0.06 * _reach, _reach), 0.0, lerpf(0.05, 0.12, _reach))
	# head: a slow cock to one side, staring, with sudden twitches
	_twitch_next -= delta
	if _twitch_next <= 0.0:
		_twitch_next = randf_range(0.6, 3.5) * (0.4 if chase else 1.0)
		_twitch_rot = Vector3(randf_range(-0.2, 0.3), randf_range(-0.45, 0.45), randf_range(-0.55, 0.55))
		_twitch = 1.0
	_twitch = maxf(0.0, _twitch - delta * 2.0)
	var base_rot := Vector3(0.12 + sin(_t * 0.5) * 0.04, sin(_t * 0.31) * 0.1, 0.17 + sin(_t * 0.4) * 0.07)
	if pose == "reach":
		base_rot = Vector3(0.04, 0.0, 0.08 + sin(_t * 23.0) * 0.04)
	var want := base_rot.lerp(_twitch_rot, _twitch * _twitch) if _twitch > 0.0 else base_rot
	# Peering: the head cocks over much further than the body leans.
	want.z += _lean * 1.1
	var k := 1.0 - exp(-(28.0 if _twitch > 0.5 else 4.0) * delta)
	head.rotation = head.rotation.lerp(want, k)
	# Scream: the jaw drops far too low and the head shudders.
	_scream = lerpf(_scream, _scream_target, 1.0 - exp(-(14.0 if _scream_target > _scream else 3.0) * delta))
	var drop := 0.04 * _scream
	_mouth_m.set_shader_parameter("drop", drop)
	jaw.position = _jaw_pos + Vector3(0, -drop, -0.004 * _scream)
	jaw.rotation.x = -0.1 * _scream
	eyes.scale = Vector3(1.0 + 0.25 * _scream, 1.0 + 0.9 * _scream, 1.0)
	if _scream > 0.05:
		head.rotation += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.07 * _scream
		head.position.y = _head_y + randf_range(-0.006, 0.006) * _scream
	# Showing her face: the strands part and the grin stretches wider.
	_reveal = lerpf(_reveal, _reveal_target, 1.0 - exp(-6.0 * delta))
	var wide := 1.0 + 0.14 * _reveal
	grin.scale.x = wide
	jaw.scale.x = wide
	for c in hair_front.get_children():
		var s := 1.0 if c.name == "Side1" else -1.0
		(c as Node3D).position = Vector3(s * _reveal * 0.03, 0.0, _reveal * 0.01)
		(c as Node3D).rotation = Vector3(0.0, -s * _reveal * 0.2, s * _reveal * 0.12)
	# The eyes glow steadily, but now and then go out for a moment.
	_blink_next -= delta
	if _blink_next <= 0.0:
		_blink_next = randf_range(3.0, 9.0)
		_blink = randf_range(0.07, 0.18)
	_blink = maxf(0.0, _blink - delta)
	var lit := _blink <= 0.0 and _dissolve < 0.5
	eyes.visible = lit
	var g := (1.0 + 0.9 * _scream) if lit else 0.0
	if absf(g - _eye_glow) > 0.01:
		_eye_glow = g
		_halo_m.set_shader_parameter("intensity", g)
		for h in _halos:
			h.visible = g > 0.0


func set_pose(p: String) -> void:
	pose = p


## Lean sideways by v radians (positive tips the head to her left, -X).
func set_lean(v: float) -> void:
	_lean_target = v


func reveal_face(on: bool) -> void:
	_reveal_target = 1.0 if on else 0.0


func scream(on: bool) -> void:
	_scream_target = 1.0 if on else 0.0
	if not on:
		head.position.y = _head_y


func set_dissolve(v: float) -> void:
	_dissolve = v
	for m in mats:
		m.set_shader_parameter("dissolve", 1.0 if _eyes_only else v)
	eyes.visible = v < 0.5 and _blink <= 0.0
	face.visible = v < 0.5 and not _eyes_only
	mouth.visible = v < 0.5 and not _eyes_only
	for h in _halos:
		h.visible = v < 0.5 and _blink <= 0.0


## Nothing of her but the two eyes in the dark (the menu, between flashes).
func eyes_only(on: bool) -> void:
	if on == _eyes_only:
		return
	_eyes_only = on
	set_dissolve(_dissolve)


## Embers in her (0 = none).
func set_glow(v: float) -> void:
	for m in mats:
		m.set_shader_parameter("glow", v)


func set_rim(v: float) -> void:
	for i in mats.size():
		mats[i].set_shader_parameter("rim_strength", v * _rim_base[i])
