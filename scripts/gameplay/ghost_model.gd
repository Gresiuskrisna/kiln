class_name GhostModel
extends Node3D
## Sumirah, built procedurally: a tall thin woman in a stained white dress,
## arms too long, black hair hanging over the face. Faces -Z.
## Animated in code: glide bob, arm reach, head twitches, hair parting.

var mats: Array[ShaderMaterial] = []
var body: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var hair_front: Node3D
var face: MeshInstance3D
var eyes: MeshInstance3D
var pose := "idle"
var speed := 0.0
var _t := 0.0
var _twitch := 0.0
var _twitch_next := 2.0
var _twitch_rot := Vector3.ZERO
var _reveal := 0.0
var _reveal_target := 0.0
var _reach := 0.0


static func _mat(albedo: Color, rough: float, rim: float, sway: float, sway_top: float, sway_len: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ghost.gdshader")
	m.set_shader_parameter("albedo", albedo)
	m.set_shader_parameter("roughness_v", rough)
	m.set_shader_parameter("rim_strength", rim)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("sway_top", sway_top)
	m.set_shader_parameter("sway_len", sway_len)
	return m


func _ready() -> void:
	var dress_m := _mat(Color(0.74, 0.72, 0.66), 0.9, 0.45, 0.035, 1.1, 1.1)
	var skin_m := _mat(Color(0.5, 0.51, 0.49), 0.7, 0.3, 0.0, 0.0, 1.0)
	var hair_m := _mat(Color(0.012, 0.012, 0.014), 0.55, 0.12, 0.025, 0.05, 0.8)
	var stain_m := _mat(Color(0.32, 0.27, 0.22), 0.95, 0.2, 0.035, 1.1, 1.1)
	mats = [dress_m, skin_m, hair_m, stain_m]
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	# ---- dress
	var k := MeshKit.new()
	var prof := [Vector2(0.0, 1.5), Vector2(0.075, 1.49), Vector2(0.17, 1.43), Vector2(0.185, 1.32), Vector2(0.16, 1.18),
		Vector2(0.135, 1.05), Vector2(0.17, 0.9), Vector2(0.2, 0.7), Vector2(0.24, 0.45), Vector2(0.29, 0.2), Vector2(0.34, 0.02)]
	k.lathe("plain", prof, 16, Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.72)), Vector3.ZERO), false, false, 1.0, true)
	# ragged hem strips
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 14:
		var a := i * TAU / 14.0 + rng.randf() * 0.2
		var r0 := 0.31
		var p0 := Vector3(cos(a) * r0, 0.18, sin(a) * r0 * 0.72)
		var len := rng.randf_range(0.12, 0.26)
		var w := rng.randf_range(0.05, 0.09)
		var tang := Vector3(-sin(a), 0, cos(a) * 0.72).normalized() * w
		var outw := Vector3(cos(a), 0, sin(a) * 0.72) * 0.05
		k.quad("plain", p0 - tang, p0 + tang, p0 + tang * 0.6 + outw + Vector3(0, -len, 0), p0 - tang * 0.4 + outw + Vector3(0, -len, 0))
	var dress_mi := MeshInstance3D.new()
	dress_mi.mesh = k.to_mesh()
	dress_mi.set_surface_override_material(0, dress_m)
	dress_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(dress_mi)
	# stains (dark blotches on the front, hem dirt)
	var ks := MeshKit.new()
	for i in 7:
		var y := rng.randf_range(0.15, 1.2)
		var a2 := rng.randf_range(-2.2, -0.9)
		var rr := 0.0
		for pi in prof.size() - 1:
			var pa: Vector2 = prof[pi]
			var pb: Vector2 = prof[pi + 1]
			if y <= pa.y and y >= pb.y:
				rr = lerpf(pa.x, pb.x, (pa.y - y) / maxf(pa.y - pb.y, 0.001))
		var c := Vector3(cos(a2) * (rr + 0.004), y, sin(a2) * (rr + 0.004) * 0.72)
		var n := Vector3(cos(a2), 0, sin(a2) * 0.72).normalized()
		ks.disc("plain", c, rng.randf_range(0.03, 0.08), n, 7)
	var stain_mi := MeshInstance3D.new()
	stain_mi.mesh = ks.to_mesh()
	stain_mi.set_surface_override_material(0, stain_m)
	stain_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(stain_mi)
	# neck
	var kn := MeshKit.new()
	kn.rod("plain", Vector3(0, 1.46, 0.01), Vector3(0, 1.6, -0.01), 0.035, 7)
	var neck_mi := MeshInstance3D.new()
	neck_mi.mesh = kn.to_mesh()
	neck_mi.set_surface_override_material(0, skin_m)
	body.add_child(neck_mi)
	# ---- arms (pivot at the shoulders)
	arm_l = _make_arm(-1.0, dress_m, skin_m)
	arm_r = _make_arm(1.0, dress_m, skin_m)
	# ---- head
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.62, -0.01)
	body.add_child(head)
	var kh := MeshKit.new()
	kh.sphere("plain", Vector3(0, 0.0, 0), 0.1, 6, 10, Transform3D.IDENTITY, Vector3(0.86, 1.12, 0.98))
	var head_mi := MeshInstance3D.new()
	head_mi.mesh = kh.to_mesh()
	head_mi.set_surface_override_material(0, skin_m)
	head.add_child(head_mi)
	# face details: sunken black eyes, gaping mouth
	var kf := MeshKit.new()
	kf.color = Color(0.0, 0.0, 0.0)
	for sx in [-1.0, 1.0]:
		kf.sphere("black", Vector3(sx * 0.034, 0.025, -0.078), 0.024, 4, 8, Transform3D.IDENTITY, Vector3(1.2, 0.8, 0.6))
	kf.sphere("black", Vector3(0, -0.055, -0.083), 0.026, 4, 8, Transform3D.IDENTITY, Vector3(0.85, 1.7, 0.5))
	face = MeshInstance3D.new()
	face.mesh = kf.to_mesh()
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(face)
	var ke := MeshKit.new()
	for sx in [-1.0, 1.0]:
		ke.sphere("plain", Vector3(sx * 0.034, 0.025, -0.092), 0.0055, 3, 6)
	eyes = MeshInstance3D.new()
	eyes.mesh = ke.to_mesh()
	var eye_m := StandardMaterial3D.new()
	eye_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_m.albedo_color = Color(0.85, 0.85, 0.78)
	eyes.set_surface_override_material(0, eye_m)
	eyes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(eyes)
	# ---- hair: scalp, back sheet, front curtain
	var kb := MeshKit.new()
	kb.sphere("plain", Vector3(0, 0.012, 0.004), 0.108, 6, 12, Transform3D.IDENTITY, Vector3(0.9, 1.1, 1.0))
	for i in 18:
		var a3 := PI * 0.08 + i * PI * 0.84 / 17.0
		var top := Vector3(cos(a3) * 0.095, 0.05, sin(a3) * 0.1)
		var bot := Vector3(cos(a3) * 0.2, -0.82 - rng.randf() * 0.12, sin(a3) * 0.13 + 0.03)
		var side := Vector3(-sin(a3), 0, cos(a3)) * 0.03
		kb.quad("plain", top - side, top + side, bot + side * 1.6, bot - side * 1.6)
	var back_mi := MeshInstance3D.new()
	back_mi.mesh = kb.to_mesh()
	back_mi.set_surface_override_material(0, hair_m)
	head.add_child(back_mi)
	hair_front = Node3D.new()
	hair_front.name = "HairFront"
	head.add_child(hair_front)
	for side_i in [-1.0, 1.0]:
		var kfh := MeshKit.new()
		for i in 7:
			var u := (i + 0.5) / 7.0
			var x0: float = side_i * u * 0.085
			var top2 := Vector3(x0, 0.085 - u * u * 0.03, -0.085 + u * 0.02)
			var bot2 := Vector3(float(side_i) * (0.015 + u * 0.15) + rng.randf_range(-0.02, 0.02), -0.6 - rng.randf() * 0.2, -0.13 - rng.randf() * 0.03)
			var mid := (top2 + bot2) * 0.5 + Vector3(0, 0, -0.07)
			var w2 := 0.012 + rng.randf() * 0.01
			var gap := 0.0 if i != 1 else 0.004
			kfh.quad("plain", top2 + Vector3(-w2 + gap, 0, 0), top2 + Vector3(w2, 0, 0), mid + Vector3(w2 * 1.6, 0, 0), mid + Vector3(-w2 * 1.6, 0, 0))
			kfh.quad("plain", mid + Vector3(-w2 * 1.6, 0, 0), mid + Vector3(w2 * 1.6, 0, 0), bot2 + Vector3(w2 * 1.1, 0, 0), bot2 + Vector3(-w2 * 1.1, 0, 0))
		var hmi := MeshInstance3D.new()
		hmi.name = "Side%d" % int(side_i)
		hmi.mesh = kfh.to_mesh()
		hmi.set_surface_override_material(0, hair_m)
		hair_front.add_child(hmi)
	_set_shadows(self)


func _make_arm(side: float, dress_m: ShaderMaterial, skin_m: ShaderMaterial) -> Node3D:
	var arm := Node3D.new()
	arm.name = "ArmL" if side < 0 else "ArmR"
	arm.position = Vector3(side * 0.175, 1.42, 0.0)
	body.add_child(arm)
	var ks := MeshKit.new()
	ks.rod("plain", Vector3.ZERO, Vector3(side * 0.03, -0.32, -0.02), 0.05, 7)
	var smi := MeshInstance3D.new()
	smi.mesh = ks.to_mesh()
	smi.set_surface_override_material(0, dress_m)
	arm.add_child(smi)
	var ka := MeshKit.new()
	var elbow := Vector3(side * 0.035, -0.34, -0.02)
	var wrist := Vector3(side * 0.05, -0.78, -0.06)
	ka.rod("plain", Vector3(side * 0.02, -0.25, -0.02), elbow, 0.026, 6)
	ka.rod("plain", elbow, wrist, 0.021, 6)
	ka.sphere("plain", wrist + Vector3(0, -0.04, 0), 0.03, 3, 6, Transform3D.IDENTITY, Vector3(0.6, 1.4, 1.0))
	for f in 4:
		var fx := (f - 1.5) * 0.012
		var base := wrist + Vector3(fx, -0.08, 0.0)
		var tip := base + Vector3(fx * 0.6, -0.15 - absf(f - 1.5) * -0.012, -0.03)
		ka.rod("plain", base, tip, 0.0055, 4)
	var ami := MeshInstance3D.new()
	ami.mesh = ka.to_mesh()
	ami.set_surface_override_material(0, skin_m)
	arm.add_child(ami)
	return arm


func _set_shadows(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D and c != eyes and c != face:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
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
	body.rotation.x = lerpf(body.rotation.x, -0.22 if chase else (-0.06 if pose == "reach" else 0.04), 1.0 - exp(-3.0 * delta))
	body.rotation.z = sin(_t * 0.7) * 0.03
	# arms: hang + swing, or reach forward
	var swing := sin(_t * bob_f * PI) * (0.25 if chase else 0.08) * clampf(speed, 0.0, 1.5)
	arm_l.rotation = Vector3(lerpf(swing, -1.35, _reach), 0.0, lerpf(-0.05, -0.12, _reach))
	arm_r.rotation = Vector3(lerpf(-swing, -1.25 + sin(_t * 9.0) * 0.06 * _reach, _reach), 0.0, lerpf(0.05, 0.12, _reach))
	# head: slow tilt with sudden twitches
	_twitch_next -= delta
	if _twitch_next <= 0.0:
		_twitch_next = randf_range(0.6, 3.5) * (0.4 if chase else 1.0)
		_twitch_rot = Vector3(randf_range(-0.25, 0.35), randf_range(-0.5, 0.5), randf_range(-0.6, 0.6))
		_twitch = 1.0
	_twitch = maxf(0.0, _twitch - delta * 2.0)
	var base_rot := Vector3(0.28 + sin(_t * 0.5) * 0.05, sin(_t * 0.31) * 0.12, 0.32 + sin(_t * 0.4) * 0.08)
	if pose == "reach":
		base_rot = Vector3(0.05, 0.0, 0.1 + sin(_t * 23.0) * 0.04)
	var want := base_rot.lerp(_twitch_rot, _twitch * _twitch) if _twitch > 0.0 else base_rot
	var k := 1.0 - exp(-(28.0 if _twitch > 0.5 else 4.0) * delta)
	head.rotation = head.rotation.lerp(want, k)
	# hair parting (reveal the face)
	_reveal = lerpf(_reveal, _reveal_target, 1.0 - exp(-6.0 * delta))
	for c in hair_front.get_children():
		var s := 1.0 if c.name == "Side1" else -1.0
		(c as Node3D).position = Vector3(s * _reveal * 0.07, 0.0, _reveal * 0.02)
		(c as Node3D).rotation = Vector3(0.0, 0.0, s * _reveal * 0.45)


func set_pose(p: String) -> void:
	pose = p


func reveal_face(on: bool) -> void:
	_reveal_target = 1.0 if on else 0.0


func set_dissolve(v: float) -> void:
	for m in mats:
		m.set_shader_parameter("dissolve", v)
	eyes.visible = v < 0.5
	face.visible = v < 0.5


func set_glow(v: float) -> void:
	for m in mats:
		m.set_shader_parameter("glow", v)


func set_rim(v: float) -> void:
	for i in mats.size():
		mats[i].set_shader_parameter("rim_strength", v * (0.45 if i == 0 else 0.3))
