extends Node3D
## Game scene root. Builds the Wiryodiningrat house from data, spawns doors,
## items, lights, player, ghost and director, bakes navigation and culls
## floors/lights around the player every few frames.

signal ready_to_play

const HIDE_EXIT := {"wardrobe": 0.9, "iron_bed": 1.6, "bed": 1.6, "canopy_bed": 1.7}
const SAFE_BLOCKERS := ["music", "library_music", "music_servant", "guest", "darmi"]

var env: Environment
var floors := {}
var doors := {}
var lights: Array[FlickerLight] = []
var light_floor := {}
## Candle flame meshes and their floors (snuffed in a blackout).
var flames: Array[MeshInstance3D] = []
## FlickerLight -> the prop type that made it ("candle", "hang_lamp", ...).
var light_type := {}
var flame_floor := {}
## Blood writing shown so far (id -> MeshInstance3D).
var writings := {}
var light_by_name := {}
var dyn := {}
var pickups := {}
var notes := {}
var hide_spots: Array[Interactable] = []
var inspectables := {}
var triggers := {}
var glints: Array[Node3D] = []
var nav_region: NavigationRegion3D
var nav_ready := false
var player: Player
var ghost: Ghost
var director: Director
var hud: HUD
var rain: CPUParticles3D
var flash_light: DirectionalLight3D
## Faint moonlight through the clouds, only while outdoors (it has no shadows,
## so indoors it would shine through the walls).
var moon: DirectionalLight3D
var _flash_v := 0.0
const SKY_IN := Color(0.01, 0.012, 0.02)
const SKY_OUT := Color(0.028, 0.034, 0.052)
var player_floor := "L1"
var outside := true
var built := false
var _cull_t := 0.0
var _rng := RandomNumberGenerator.new()
var _flame_mesh: Mesh
var _glow_mesh: QuadMesh
var _house: Node3D
var _base_ambient := 0.1
var _flash_boost := 0.0
var _nv_boost := 0.0
var _room_kind := ""
var _rain_mode := ""
var hatch_pos := Vector2(-0.5, -5.2)


func _ready() -> void:
	add_to_group("world")
	_rng.seed = 7
	Lang.changed.connect(_on_lang_changed)
	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.show_loading(true, 0.05)
	await get_tree().process_frame
	await get_tree().process_frame
	_setup_env()
	nav_region = NavigationRegion3D.new()
	nav_region.name = "Nav"
	add_child(nav_region)
	_house = Node3D.new()
	_house.name = "House"
	nav_region.add_child(_house)
	var hb := HouseBuilder.new()
	hb.build_all()
	hud.show_loading(true, 0.25)
	await get_tree().process_frame
	var dyn_list := _build_props(hb)
	hud.show_loading(true, 0.45)
	await get_tree().process_frame
	floors = hb.commit_all(_house)
	hud.show_loading(true, 0.6)
	await get_tree().process_frame
	_spawn_dynamic(dyn_list)
	_spawn_doors()
	_spawn_items()
	_spawn_triggers()
	_spawn_special()
	_spawn_nav_blockers()
	hud.show_loading(true, 0.75)
	await get_tree().process_frame
	_setup_rain()
	_spawn_player()
	_spawn_ghost()
	director = Director.new()
	director.name = "Director"
	add_child(director)
	director.setup(self)
	hud.bind(self)
	hud.show_loading(true, 0.85)
	_bake_nav()
	await get_tree().process_frame
	_apply_state()
	_build_room_graph()
	_map_room_nodes()
	_cull(true)
	hud.show_loading(true, 0.93)
	Audio.preload_all()
	await _warm_shaders()
	built = true
	Settings.dynamic_active = true
	hud.show_loading(false, 1.0)
	director.start()
	ready_to_play.emit()


# ---------------------------------------------------------------- environment
func _setup_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = SKY_OUT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.42, 0.56)
	env.ambient_light_energy = 0.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.015, 0.018, 0.026)
	env.fog_density = 0.04
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.name = "Env"
	we.environment = env
	add_child(we)
	flash_light = DirectionalLight3D.new()
	flash_light.name = "Lightning"
	flash_light.rotation_degrees = Vector3(-55, 30, 0)
	flash_light.light_color = Color(0.7, 0.78, 1.0)
	flash_light.light_energy = 0.0
	flash_light.visible = false
	flash_light.shadow_enabled = false
	add_child(flash_light)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-34, 22, 0)
	moon.light_color = Color(0.56, 0.65, 0.92)
	moon.light_energy = 0.3
	moon.light_specular = 0.15
	moon.shadow_enabled = false
	add_child(moon)
	Settings.changed.connect(_on_settings)
	_on_settings()


func _exit_tree() -> void:
	Settings.dynamic_active = false


func _on_settings() -> void:
	_base_ambient = lerpf(0.06, 0.16, clampf((Settings.brightness - 0.6) / 0.9, 0.0, 1.0))
	_update_ambient()
	if player:
		player.apply_settings()


func _update_ambient() -> void:
	if env:
		env.ambient_light_energy = _base_ambient + _flash_boost + _nv_boost + (0.05 if outside else 0.0)


func set_nv(on: bool) -> void:
	_nv_boost = 0.7 if on else 0.0
	env.fog_density = 0.018 if on else (0.03 if outside else 0.04)
	hud.set_nv(on)
	_update_ambient()


func flash(v: float) -> void:
	_flash_v = v
	RenderingServer.global_shader_parameter_set("lightning", v)
	_flash_boost = v * (0.9 if outside else 0.28)
	flash_light.visible = outside and v > 0.01
	flash_light.light_energy = v * 1.6
	if outside:
		env.background_color = SKY_OUT.lerp(Color(0.35, 0.4, 0.55), v * 0.6)
	else:
		env.background_color = SKY_IN
	_update_ambient()


## Moon, sky, haze: what changes when stepping in or out of the house.
func _apply_outdoor() -> void:
	moon.visible = outside
	env.fog_light_color = Color(0.032, 0.038, 0.056) if outside else Color(0.015, 0.018, 0.026)
	if not (player and player.nv_on):
		env.fog_density = 0.03 if outside else 0.04
	flash(_flash_v)


# ---------------------------------------------------------------- props
func _ctx(room: Dictionary) -> Dictionary:
	return {"rng": _rng, "ceil_h": HouseData.FLOOR_H[room["f"]], "flames": []}


func _prop_xf(room: Dictionary, d: Dictionary) -> Transform3D:
	var p: Array = d.get("p", [0.0, 0.0])
	var y0: float = HouseData.FLOOR_Y[room["f"]]
	if d["t"] == "beams":
		var c := HouseData.room_center(room)
		return Transform3D(Basis(), Vector3(c.x, y0, c.z))
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(d.get("r", 0.0)))), Vector3(p[0], y0 + float(d.get("y", 0.0)), p[1]))


func _build_props(hb: HouseBuilder) -> Array:
	var dyn_list := []
	for room_id in HouseData.PROPS.keys():
		var room := HouseData.room(room_id)
		var k := hb.kit(room_id, room["f"])
		for d in HouseData.PROPS[room_id]:
			var t: String = d["t"]
			if t == "hatch" or (t == "inspect" and d.get("inspect", "") == "back_door"):
				continue
			var xf := _prop_xf(room, d)
			var ctx := _ctx(room)
			if t in Props.DYNAMIC:
				dyn_list.append({"room": room, "d": d, "xf": xf})
			elif t == "hatch":
				pass
			else:
				Props.build(k, t, xf, d, ctx)
			var entry := {"room": room, "d": d, "xf": xf, "flames": ctx["flames"]}
			if d.has("light") and not (t in Props.DYNAMIC):
				_queue_light(entry)
			_queue_interactions(entry)
			for fp in ctx["flames"]:
				_pending_flames.append({"f": room["f"], "p": fp})
	return dyn_list


var _pending_lights := []
var _pending_flames := []
var _pending_areas := []


func _queue_light(entry: Dictionary) -> void:
	_pending_lights.append(entry)


func _queue_interactions(entry: Dictionary) -> void:
	var d: Dictionary = entry["d"]
	if d.has("inspect") or d.has("hide") or d.get("save", false):
		_pending_areas.append(entry)


func _spawn_dynamic(dyn_list: Array) -> void:
	for e in dyn_list:
		var room: Dictionary = e["room"]
		var d: Dictionary = e["d"]
		var t: String = d["t"]
		var ctx := _ctx(room)
		var n := Props.make_node(t, d, ctx)
		n.transform = e["xf"]
		(floors[room["f"]] as Node3D).add_child(n)
		var key: String = d.get("id", t)
		if t == "chandelier" and room["id"] == "galeri":
			key = "chandelier"
		dyn[key if not dyn.has(key) else key + "_" + room["id"]] = n
		if d.has("light"):
			var lp: Vector3 = n.get_meta("light_pos", Vector3(0, 0.5, 0))
			var parent: Node3D = n
			if n.has_meta("light_parent"):
				parent = n.get_node(String(n.get_meta("light_parent")))
			_make_light(d["light"], t, d, parent, lp, room["f"])
	for e in _pending_lights:
		var room2: Dictionary = e["room"]
		var d2: Dictionary = e["d"]
		var t2: String = d2["t"]
		var lp2 := Vector3(0, 0.4, 0)
		var fl: Array = e["flames"]
		if not fl.is_empty():
			var acc := Vector3.ZERO
			for fp in fl:
				acc += fp
			lp2 = (e["xf"] as Transform3D).affine_inverse() * (acc / fl.size()) + Vector3(0, 0.12, 0)
		if t2 == "candle_ring":
			lp2 = Vector3(0, 0.45, 0)
		elif t2 == "bulb":
			lp2 = Vector3(0, HouseData.FLOOR_H[room2["f"]] - 0.75, 0)
		elif t2 == "pawon":
			lp2 = Vector3(0, 0.3, 0.62)
		var holder := Node3D.new()
		holder.transform = e["xf"]
		(floors[room2["f"]] as Node3D).add_child(holder)
		_make_light(d2["light"], t2, d2, holder, lp2, room2["f"])
		if d2.get("embers", false):
			Audio.play_3d("fire_loop", (e["xf"] as Transform3D) * Vector3(0, 0.3, 0.5), -17.0, floors[room2["f"]], 1.2, 10.0)
	_flame_mesh = _make_flame_mesh()
	var halo := QuadMesh.new()
	halo.size = Vector2(0.17, 0.17)
	halo.material = Mats.get_mat("flame_glow")
	for f in _pending_flames:
		var mi := MeshInstance3D.new()
		mi.mesh = _flame_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = f["p"]
		(floors[f["f"]] as Node3D).add_child(mi)
		flames.append(mi)
		flame_floor[mi] = f["f"]
		# A soft halo around each flame: the bloom a camera would see.
		var g := MeshInstance3D.new()
		g.mesh = halo
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.position = Vector3(0, 0.022, 0)
		mi.add_child(g)
	for e in _pending_areas:
		_make_prop_area(e)


func _make_flame_mesh() -> Mesh:
	var k := MeshKit.new()
	k.lathe("flame", [Vector2(0.0, -0.005), Vector2(0.011, 0.008), Vector2(0.012, 0.018), Vector2(0.007, 0.034), Vector2(0.0, 0.05)], 7)
	return k.to_mesh()


func _make_light(lname: String, t: String, d: Dictionary, parent: Node3D, lp: Vector3, f: String) -> void:
	var l := FlickerLight.new()
	l.name = "L_" + lname
	l.position = lp
	l.shadow_enabled = false
	l.light_specular = 0.3
	match t:
		"candle_ring":
			l.light_color = Color(1.0, 0.6, 0.28)
			l.omni_range = 7.0
			l.base = 1.5
			l.omni_attenuation = 1.6
		"candle", "sesajen":
			l.light_color = Color(1.0, 0.58, 0.26)
			l.omni_range = 4.5
			l.base = 0.9
			l.omni_attenuation = 1.6
		"chandelier":
			l.light_color = Color(1.0, 0.72, 0.42)
			l.omni_range = 9.0
			l.base = 1.4
			l.mode = "broken"
		"hang_lamp", "bulb":
			l.light_color = Color(1.0, 0.75, 0.48)
			l.omni_range = 6.0
			l.base = 1.1
			l.mode = "broken"
		"swing_bulb":
			l.light_color = Color(1.0, 0.7, 0.42)
			l.omni_range = 6.5
			l.base = 0.9
			l.mode = "steady"
		"lantern":
			l.light_color = Color(1.0, 0.62, 0.3)
			l.omni_range = 7.0
			l.base = 1.15
			l.omni_attenuation = 1.4
		"pawon":
			l.light_color = Color(1.0, 0.42, 0.16)
			l.omni_range = 4.2
			l.base = 0.8
			l.omni_attenuation = 1.5
		"moonbeam":
			l.light_color = Color(0.55, 0.65, 0.9)
			l.omni_range = 3.5
			l.base = 0.45
			l.mode = "steady"
		_:
			l.light_color = Color(1.0, 0.6, 0.3)
			l.omni_range = 4.0
			l.base = 0.8
	if d.get("broken", false):
		l.mode = "broken"
	parent.add_child(l)
	if t in ["candle", "sesajen", "candle_ring", "swing_bulb", "lantern"]:
		var g := MeshInstance3D.new()
		if _glow_mesh == null:
			_glow_mesh = QuadMesh.new()
			_glow_mesh.size = Vector2(0.6, 0.6)
			_glow_mesh.material = Mats.get_mat("soft_glow")
		g.mesh = _glow_mesh
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.position = lp - Vector3(0, 0.08 if t != "candle_ring" else 0.3, 0)
		if t == "candle_ring":
			g.scale = Vector3.ONE * 2.0
		parent.add_child(g)
		l.glow = g
	lights.append(l)
	light_floor[l] = f
	light_by_name[lname] = l
	light_type[l] = t


func _make_prop_area(e: Dictionary) -> void:
	var room: Dictionary = e["room"]
	var d: Dictionary = e["d"]
	var t: String = d["t"]
	var xf: Transform3D = e["xf"]
	var a := Interactable.new()
	var box: Array = Props.AREA.get(t, [Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.8)])
	a.add_box(box[1], box[0])
	a.transform = xf
	if d.has("hide"):
		var hv: Dictionary = Props.HIDE[t]
		a.kind = "hide"
		a.action = "HIDE"
		a.prompt_text = "Hide in the wardrobe" if hv["kind"] == "lemari" else "Hide under the bed"
		a.data = {
			"id": d["hide"], "kind": hv["kind"], "room": room["id"],
			"view": xf * Transform3D(Basis(Vector3.UP, PI), hv["pos"]),
			"exit": xf * Vector3(0, 0, HIDE_EXIT.get(t, 1.0)),
			"front": xf * Vector3(0, 0, HIDE_EXIT.get(t, 1.0) + 0.3),
		}
		a.handler = _on_hide
		hide_spots.append(a)
	elif d.get("save", false):
		a.kind = "radio"
		a.action = "SAVE"
		a.prompt_text = "Old radio — save your game"
		a.data = {"room": room["id"]}
		a.handler = _on_radio
		var st := Audio.play_3d("radio_static", xf.origin + Vector3(0, 0.2, 0), -26.0, floors[room["f"]], 1.0, 6.0)
		if st:
			st.position = xf.origin + Vector3(0, 0.2, 0)
	else:
		a.kind = "inspect"
		a.action = "EXAMINE"
		a.prompt_text = "Examine"
		a.data = {"inspect": d["inspect"], "room": room["id"], "t": t}
		a.handler = _on_inspect
		inspectables[d["inspect"] + "_" + room["id"]] = a
	(floors[room["f"]] as Node3D).add_child(a)


# ---------------------------------------------------------------- doors
func _spawn_doors() -> void:
	for d in HouseData.DOORS:
		if d["kind"] == "arch":
			continue
		var door := Door.new()
		door.setup(d)
		(floors[d["f"]] as Node3D).add_child(door)
		doors[d["id"]] = door


# ---------------------------------------------------------------- items
func _spawn_items() -> void:
	for p in HouseData.PICKUPS:
		if Game.is_picked(p["id"]):
			continue
		var room := HouseData.room(p["room"])
		var y0: float = HouseData.FLOOR_Y[room["f"]]
		var pos := Vector3(p["p"][0], y0 + float(p["p"][1]), p["p"][2])
		var holder := Node3D.new()
		holder.name = "Pickup_" + p["id"]
		holder.position = pos
		holder.rotation.y = _rng.randf() * TAU
		(floors[room["f"]] as Node3D).add_child(holder)
		var mi := MeshInstance3D.new()
		mi.mesh = Props.item_mesh(p["item"])
		holder.add_child(mi)
		_add_glint(holder, Vector3(0, 0.12, 0))
		var a := Interactable.new()
		a.kind = "pickup"
		a.action = "TAKE"
		a.prompt_text = "Take %s"
		a.prompt_arg = Game.ITEMS[p["item"]]["name"]
		a.data = {"id": p["id"], "item": p["item"], "node": holder}
		a.add_box(Vector3(0.55, 0.45, 0.55), Vector3(0, 0.12, 0))
		a.handler = _on_pickup
		holder.add_child(a)
		pickups[p["id"]] = a
	for n in HouseData.NOTE_SPAWNS:
		var room2 := HouseData.room(n["room"])
		var y1: float = HouseData.FLOOR_Y[room2["f"]]
		var pos2 := Vector3(n["p"][0], y1 + float(n["p"][1]), n["p"][2])
		var holder2 := Node3D.new()
		holder2.name = "Note_" + n["id"]
		holder2.position = pos2
		(floors[room2["f"]] as Node3D).add_child(holder2)
		var mi2 := MeshInstance3D.new()
		if n.get("wall", false):
			mi2.mesh = Props.item_mesh("note_wall")
			holder2.rotation.y = -PI * 0.5
		else:
			mi2.mesh = Props.item_mesh("note")
			holder2.rotation.y = _rng.randf_range(-0.6, 0.6)
		holder2.add_child(mi2)
		if not Game.has_note(n["note"]):
			_add_glint(holder2, Vector3(0, 0.08, 0))
		var a2 := Interactable.new()
		a2.kind = "note"
		a2.action = "READ"
		a2.prompt_text = "Read: %s"
		a2.prompt_arg = Game.NOTES[n["note"]]["title"]
		a2.data = {"id": n["id"], "note": n["note"], "node": holder2}
		a2.add_box(Vector3(0.6, 0.5 if not n.get("wall", false) else 0.8, 0.6), Vector3.ZERO)
		a2.handler = _on_note
		holder2.add_child(a2)
		notes[n["id"]] = a2


func _add_glint(parent: Node3D, at: Vector3) -> void:
	var g := MeshInstance3D.new()
	g.name = "Glint"
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	q.material = Mats.get_mat("glint")
	g.mesh = q
	g.position = at
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(g)
	glints.append(g)


func _spawn_triggers() -> void:
	for t in HouseData.TRIGGERS:
		var f: String = t["f"]
		var rc: Array = t["rect"]
		var y0: float = HouseData.FLOOR_Y[f]
		if t["id"] in ["back_yard", "well"]:
			y0 = HouseData.GROUND_Y
		var a := Area3D.new()
		a.name = "Trig_" + t["id"]
		a.collision_layer = 16
		a.collision_mask = 4
		a.monitorable = false
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(rc[2] - rc[0], 2.4, rc[3] - rc[1])
		cs.shape = sh
		a.add_child(cs)
		a.position = Vector3((rc[0] + rc[2]) * 0.5, y0 + 1.2, (rc[1] + rc[3]) * 0.5)
		add_child(a)
		var tid: String = t["id"]
		a.body_entered.connect(func(b): if b is Player: director.on_trigger(tid))
		triggers[tid] = a


## Attic hatch, kiln altar, gate, well.
func _spawn_special() -> void:
	# --- attic hatch in the storage2 ceiling (L2) ---
	var hx := -0.5
	var hz := -5.2
	for d0 in HouseData.PROPS["storage2"]:
		if d0["t"] == "hatch":
			hx = d0["p"][0]
			hz = d0["p"][1]
	hatch_pos = Vector2(hx, hz)
	var l2: float = HouseData.FLOOR_Y["L2"]
	var ceil: float = l2 + HouseData.FLOOR_H["L2"]
	var hatch := Node3D.new()
	hatch.name = "Hatch"
	(floors["L2"] as Node3D).add_child(hatch)
	hatch.position = Vector3(hx, ceil, hz)
	var hk := MeshKit.new()
	hk.color = Color(0.5, 0.42, 0.34)
	hk.box("wood_rough", Vector3(0, -0.03, 0), Vector3(1.1, 0.05, 1.1))
	hk.color = Color(0.25, 0.22, 0.2)
	hk.box("iron", Vector3(0, -0.07, 0.4), Vector3(0.12, 0.04, 0.06))
	hk.color = Color.WHITE
	var panel := Node3D.new()
	panel.name = "Panel"
	panel.position = Vector3(0, 0, -0.55)
	hatch.add_child(panel)
	var pmi := MeshInstance3D.new()
	pmi.mesh = hk.to_mesh()
	pmi.position = Vector3(0, 0, 0.55)
	panel.add_child(pmi)
	var lk := MeshKit.new()
	lk.color = Color(0.55, 0.46, 0.36)
	var top := Vector3(0, 0, -0.3)
	var bot := Vector3(0, -HouseData.FLOOR_H["L2"], 0.9)
	for sx in [-0.22, 0.22]:
		lk.rod("wood_rough", top + Vector3(sx, 0, 0), bot + Vector3(sx, 0, 0), 0.03, 5)
	for i in 10:
		var tt := (i + 0.5) / 10.0
		var p := top.lerp(bot, tt)
		lk.box("wood_rough", p, Vector3(0.46, 0.04, 0.08))
	lk.color = Color(0.02, 0.02, 0.02)
	lk.rect("plain", "y", -0.005, -1, [-0.5, -0.5, 0.5, 0.5])
	lk.color = Color.WHITE
	var ladder := MeshInstance3D.new()
	ladder.name = "Ladder"
	ladder.mesh = lk.to_mesh()
	ladder.visible = false
	hatch.add_child(ladder)
	dyn["hatch"] = hatch
	var ha := Interactable.new()
	ha.kind = "hatch"
	ha.action = "EXAMINE"
	ha.prompt_text = "Attic hatch"
	# up at the ceiling: the player has to look up to find it
	ha.add_box(Vector3(1.4, 0.9, 1.6), Vector3(hx, l2 + 2.75, hz + 0.2))
	ha.handler = _on_hatch
	(floors["L2"] as Node3D).add_child(ha)
	inspectables["hatch"] = ha
	# attic side: dark opening + ladder top, and a way down
	var at: float = HouseData.FLOOR_Y["AT"]
	var ak := MeshKit.new()
	ak.color = Color(0.02, 0.02, 0.02)
	ak.rect("plain", "y", at + 0.005, 1, [hx - 0.5, hz - 0.5, hx + 0.5, hz + 0.5])
	ak.color = Color(0.55, 0.46, 0.36)
	ak.box("wood_rough", Vector3(hx, at + 0.04, hz - 0.55), Vector3(1.2, 0.08, 0.1))
	ak.box("wood_rough", Vector3(hx, at + 0.04, hz + 0.55), Vector3(1.2, 0.08, 0.1))
	ak.box("wood_rough", Vector3(hx - 0.55, at + 0.04, hz), Vector3(0.1, 0.08, 1.2))
	ak.box("wood_rough", Vector3(hx + 0.55, at + 0.04, hz), Vector3(0.1, 0.08, 1.2))
	for sx2 in [-0.22, 0.22]:
		ak.rod("wood_rough", Vector3(hx + sx2, at + 0.5, hz - 0.3), Vector3(hx + sx2, at - 0.3, hz + 0.1), 0.03, 5)
	ak.color = Color.WHITE
	ak.add_box_shape(Vector3(hx, at + 0.3, hz), Vector3(1.2, 0.6, 1.2))
	ak.commit(floors["AT"], "AtticHatch")
	var hd := Interactable.new()
	hd.kind = "hatch_down"
	hd.action = "CLIMB DOWN"
	hd.prompt_text = "Climb down from the attic"
	hd.add_box(Vector3(1.6, 1.4, 1.6), Vector3(hx, at + 0.7, hz))
	hd.handler = _on_hatch_down
	(floors["AT"] as Node3D).add_child(hd)
	# --- kiln altar + fire ---
	var kroom := HouseData.room("kiln")
	var kd := {}
	for d in HouseData.PROPS["kiln"]:
		if d["t"] == "kiln":
			kd = d
	var kxf := _prop_xf(kroom, kd)
	var fire := Props.make_node("kiln_fire", {}, {"rng": _rng})
	fire.transform = kxf * Transform3D(Basis(), Vector3(0, 0, 1.0))
	fire.visible = false
	(floors["B"] as Node3D).add_child(fire)
	dyn["kiln_fire"] = fire
	var fl := FlickerLight.new()
	fl.name = "KilnFire"
	fl.light_color = Color(1.0, 0.45, 0.15)
	fl.omni_range = 10.0
	fl.base = 2.6
	fl.mode = "dead"
	fl.position = Vector3(0, 0.9, 1.6)
	fire.add_child(fl)
	lights.append(fl)
	light_floor[fl] = "B"
	light_by_name["kiln_fire"] = fl
	var ka := Interactable.new()
	ka.kind = "kiln"
	ka.action = "EXAMINE"
	ka.prompt_text = "Examine the kiln"
	var kbox: Array = Props.AREA["kiln"]
	ka.add_box(kbox[1], kbox[0])
	ka.transform = kxf
	ka.handler = _on_kiln
	(floors["B"] as Node3D).add_child(ka)
	inspectables["kiln"] = ka
	# --- gate + well (outside) ---
	var ga := Interactable.new()
	ga.kind = "inspect"
	ga.prompt_text = "Examine the gate"
	ga.data = {"inspect": "gate"}
	ga.add_box(Vector3(3.6, 2.4, 0.8), Vector3(0, HouseData.GROUND_Y + 1.2, HouseBuilder.YARD[3]))
	ga.handler = _on_inspect
	(floors["yard"] as Node3D).add_child(ga)
	var wa := Interactable.new()
	wa.kind = "inspect"
	wa.prompt_text = "Examine the well"
	wa.data = {"inspect": "well"}
	wa.add_box(Vector3(2.4, 1.6, 2.4), Vector3(10.0, HouseData.GROUND_Y + 0.8, -20.0))
	wa.handler = _on_inspect
	(floors["yard"] as Node3D).add_child(wa)


## Invisible boxes (layer 6) filling the safe rooms and their doorways: the
## navmesh bake sees them as solid, so the ghost has no floor to stand on in
## there. The player (mask 1|2) walks straight through them.
func _spawn_nav_blockers() -> void:
	var body := StaticBody3D.new()
	body.name = "NavBlockers"
	body.collision_layer = 32
	body.collision_mask = 0
	_house.add_child(body)
	for d in HouseData.DOORS:
		if not (d["id"] in SAFE_BLOCKERS):
			continue
		var w: float = d["w"] + 0.4
		_add_blocker(body, Vector3(d["x"], HouseData.FLOOR_Y[d["f"]] + 1.0, d["z"]), Vector3(w, 2.0, 0.9) if d["axis"] == "x" else Vector3(0.9, 2.0, w))
	for rid in HouseData.SAFE_ROOMS:
		var r := HouseData.room(rid)
		var rc: Array = r["rect"]
		var y0: float = HouseData.FLOOR_Y[r["f"]]
		# Recast only rasterises surfaces, so a box standing on the floor would
		# leave the floor walkable inside it. A slab hovering 1 m up leaves too
		# little headroom under it, and its top is either too close to the
		# floor above (L1) or outside the bake box (L2).
		var top: float = 2.4 if r["f"] != "L2" else 6.0
		if HouseData.in_annex(HouseData.room_center(r) + Vector3(0, 1.0, 0)):
			top = 7.0  # nothing above the gandhok: reach past the bake box
		_add_blocker(body, Vector3((rc[0] + rc[2]) * 0.5, y0 + (1.0 + top) * 0.5, (rc[1] + rc[3]) * 0.5), Vector3(rc[2] - rc[0], top - 1.0, rc[3] - rc[1]))
	# The bake box reaches out to the gandhok, so it holds yard ground too:
	# cover that with slabs (too little headroom under, top above the box) so
	# the ghost never gets a spot out there, cut off from the house.
	var ar: Array = HouseData.ANNEX_RECT
	var wk: Array = HouseData.WALKWAY
	var outdoor := HouseBuilder.rect_subtract([-34.6, -11.6, -15.1, 11.6], [
		[float(ar[0]) - 0.05, float(ar[1]) - 0.05, float(ar[2]) + 0.05, float(ar[3]) + 0.05],
		[float(wk[0]) - 0.1, float(wk[1]), float(wk[2]) + 0.2, float(wk[3])]])
	for o in outdoor:
		_add_blocker(body, Vector3((o[0] + o[2]) * 0.5, 3.85, (o[1] + o[3]) * 0.5), Vector3(o[2] - o[0], 6.3, o[3] - o[1]))


func _add_blocker(body: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)


func _bake_nav() -> void:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.3
	nm.agent_height = 1.7
	nm.agent_max_climb = 0.3
	nm.agent_max_slope = 40.0
	nm.cell_size = 0.15
	nm.cell_height = 0.1
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1 | 32
	nm.filter_baking_aabb = AABB(Vector3(-34.5, -4.0, -11.5), Vector3(50.0, 10.6, 23.0))
	# Drop islands under ~9 m2 (table and bed tops, shelves).
	nm.region_min_size = 20.0
	nav_region.navigation_mesh = nm
	nav_region.bake_finished.connect(_on_nav_baked, CONNECT_ONE_SHOT)
	nav_region.bake_navigation_mesh(true)


func _on_nav_baked() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	nav_ready = true
	if ghost:
		ghost.on_nav_ready()


func nav_map() -> RID:
	return get_world_3d().navigation_map


# ---------------------------------------------------------------- rain
func _setup_rain() -> void:
	rain = CPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 600
	rain.lifetime = 0.6
	rain.preprocess = 1.0
	rain.local_coords = false
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(11, 0.5, 11)
	rain.direction = Vector3(0.08, -1, 0.03)
	rain.spread = 2.0
	rain.initial_velocity_min = 13.0
	rain.initial_velocity_max = 16.0
	rain.gravity = Vector3(0, -6, 0)
	rain.emitting = false
	rain.visible = false
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.55)
	q.material = Mats.get_mat("rain_drop")
	rain.mesh = q
	add_child(rain)


## Outside: a box of rain around the player. Inside near a door: a box just
## outside that door, so the rain shows through the doorway. The rain shader
## hides drops under the roofs either way.
func _update_rain(p: Vector3, near_front: bool, near_back: bool, near_west := false) -> void:
	var mode := "off"
	if outside or near_west:
		mode = "around"
	elif near_front:
		mode = "front"
	elif near_back:
		mode = "back"
	if mode != _rain_mode:
		_rain_mode = mode
		rain.emitting = mode != "off"
		rain.visible = mode != "off"
		match mode:
			"around":
				rain.emission_box_extents = Vector3(11, 0.5, 11)
			"front":
				rain.emission_box_extents = Vector3(9, 0.5, 5)
			"back":
				rain.emission_box_extents = Vector3(6, 0.5, 4)
	match mode:
		"around":
			rain.global_position = p + Vector3(0, 7.0, 0) + player.velocity * 0.4
		"front":
			rain.global_position = Vector3(clampf(p.x, -8, 8), 7.5, 17.0)
		"back":
			rain.global_position = Vector3(10, 7.5, -16.0)


# ---------------------------------------------------------------- actors
func _spawn_player() -> void:
	player = Player.new()
	player.name = "Player"
	add_child(player)
	var pd: Dictionary = Game.state.get("player", {})
	if pd.has("pos"):
		var pp: Array = pd["pos"]
		player.global_position = Vector3(pp[0], pp[1], pp[2])
		player.set_look(float(pd.get("yaw", 0.0)), float(pd.get("pitch", 0.0)))
		player.flashlight_on = bool(pd.get("light", true))
	else:
		var s: Array = HouseData.PLAYER_START
		player.global_position = Vector3(s[0], HouseData.GROUND_Y + 0.05, s[1])
		player.set_look(deg_to_rad(s[2]), 0.0)
	player.world = self


func _spawn_ghost() -> void:
	ghost = Ghost.new()
	ghost.name = "Ghost"
	add_child(ghost)
	ghost.setup(self, player)


func _apply_state() -> void:
	var front: Door = doors["front"]
	if Game.flag("entered"):
		front.set_open_instant(false)
		front.lock_with("front")
	else:
		front.set_open_instant(true, true)
	var back: Door = doors["back"]
	if Game.flag("finale_done"):
		back.lock_with("")
		_set_kiln_burning(true)
	if Game.flag("ladder_down"):
		_deploy_ladder(true)
	for wid in HouseData.WRITINGS:
		if Game.flag("writing_" + wid):
			add_writing(wid)
	for p in HouseData.NOTE_SPAWNS:
		pass


func _set_kiln_burning(on: bool) -> void:
	var fire: Node3D = dyn["kiln_fire"]
	fire.visible = on
	var fl: FlickerLight = light_by_name["kiln_fire"]
	fl.mode = "candle" if on else "dead"


# ---------------------------------------------------------------- handlers
func _on_pickup(a: Interactable, _p: Node3D) -> void:
	var item: String = a.data["item"]
	var pid: String = a.data["id"]
	if Game.is_picked(pid):
		return
	Game.mark_picked(pid)
	var node: Node3D = a.data["node"]
	a.disable()
	if item.begins_with("key_") or item in ["crank", "bedong", "camera"]:
		Audio.play("pickup_key", -2.0)
	else:
		Audio.play("pickup", -4.0)
	Game.add_item(item)
	var nm: String = tr(Game.ITEMS[item]["name"])
	if item == "battery":
		Game.toast.emit(tr("Battery +1  (total %d)") % Game.item_count("battery"), "battery")
	else:
		Game.toast.emit(tr("Found: %s") % nm, Game.ITEMS[item]["icon"])
	Settings.vibrate(25)
	glints.erase(node.get_node_or_null("Glint"))
	node.queue_free()
	pickups.erase(pid)
	Game.make_noise(player.global_position, 2.5)
	director.on_pickup(item, pid)


func _on_note(a: Interactable, _p: Node3D) -> void:
	var nid: String = a.data["note"]
	Audio.play("paper", -3.0)
	var node: Node3D = a.data["node"]
	var g := node.get_node_or_null("Glint")
	if g:
		glints.erase(g)
		g.queue_free()
	var first := not Game.has_note(nid)
	Game.read_note(nid)
	director.on_note(nid, first)


func _on_inspect(a: Interactable, _p: Node3D) -> void:
	var key: String = a.data.get("inspect", "")
	var txt: String = Game.INSPECT.get(key, "")
	if txt != "":
		Game.subtitle.emit(tr(txt), 4.5)
	director.on_inspect(key, a)


func _on_hide(a: Interactable, _p: Node3D) -> void:
	player.enter_hide(a)


func _on_radio(a: Interactable, _p: Node3D) -> void:
	if ghost and ghost.is_hunting_player():
		Game.subtitle.emit(tr("Not now... she's too close."), 2.5)
		return
	Audio.play("save", -4.0)
	Audio.play("radio_static", -10.0)
	Game.save_game(player.save_data())
	Game.toast.emit(tr("Game saved"), "note")


func _on_kiln(a: Interactable, _p: Node3D) -> void:
	if Game.flag("finale_done"):
		Game.subtitle.emit(tr("The fire is warm. For the first time, the house feels at peace."), 4.0)
		return
	if Game.has_item("bedong"):
		director.finale()
	else:
		Game.subtitle.emit(tr(Game.INSPECT["kiln"]), 4.5)


func _on_hatch(a: Interactable, _p: Node3D) -> void:
	if Game.flag("ladder_down"):
		player.climb_to(Vector3(hatch_pos.x + 1.0, HouseData.FLOOR_Y["AT"] + 0.05, hatch_pos.y + 0.7), -0.9, tr("Climbing into the attic..."))
		return
	if Game.has_item("crank"):
		Game.set_flag("ladder_down")
		_deploy_ladder(false)
		Game.subtitle.emit(tr("The crank turns. The attic ladder comes down with a long creak."), 3.5)
		Game.make_noise(player.global_position, 12.0)
	else:
		Game.subtitle.emit(tr("There's a hatch in the ceiling. It has a hole for a crank, but no crank."), 4.0)


func _on_hatch_down(a: Interactable, _p: Node3D) -> void:
	# She cannot climb, but she can wait at the bottom of the ladder.
	var bottom := Vector3(hatch_pos.x, HouseData.FLOOR_Y["L2"], hatch_pos.y + 1.0)
	if ghost and ghost.visible and ghost.active and ghost.global_position.distance_to(bottom) < 5.5:
		Audio.play("whisper_close", -8.0, "Voice")
		Game.subtitle.emit(tr("(Someone is standing right below the ladder... Wait.)"), 3.5)
		return
	player.climb_to(Vector3(hatch_pos.x, HouseData.FLOOR_Y["L2"] + 0.05, hatch_pos.y + 1.4), PI, tr("Climbing down from the attic..."))


func _deploy_ladder(instant: bool) -> void:
	var hatch: Node3D = dyn["hatch"]
	var panel: Node3D = hatch.get_node("Panel")
	var ladder: Node3D = hatch.get_node("Ladder")
	ladder.visible = true
	var ia: Interactable = inspectables["hatch"]
	ia.prompt_text = "Climb up to the attic"
	ia.action = "CLIMB UP"
	# now the ladder itself can be used too
	for c in ia.get_children():
		if c is CollisionShape3D:
			var cs := c as CollisionShape3D
			(cs.shape as BoxShape3D).size = Vector3(1.2, 2.9, 1.8)
			cs.position = Vector3(hatch_pos.x, HouseData.FLOOR_Y["L2"] + 1.6, hatch_pos.y + 0.4)
	if instant:
		panel.rotation.x = -1.4
		return
	Audio.play_3d("creak2", hatch.global_position, 2.0)
	Audio.play_3d("door_open", hatch.global_position, -2.0, null, 3.0, 25.0, "SFX", 0.6)
	var tw := create_tween()
	tw.tween_property(panel, "rotation:x", -1.4, 1.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	ladder.scale = Vector3(1, 0.05, 1)
	tw.parallel().tween_property(ladder, "scale", Vector3.ONE, 1.6).set_delay(0.4)


# ---------------------------------------------------------------- per frame
func _process(delta: float) -> void:
	if not built:
		return
	_cull_t -= delta
	if _cull_t <= 0.0:
		_cull_t = 0.12
		_cull(false)
	var t := Time.get_ticks_msec() / 1000.0
	for g in glints:
		if is_instance_valid(g):
			var s := 0.75 + 0.25 * sin(t * 3.0 + float(g.get_instance_id() % 7))
			g.scale = Vector3.ONE * s
	if _rain_mode == "around":
		rain.global_position = player.global_position + Vector3(0, 7.0, 0) + player.velocity * 0.4


func _cull(force: bool) -> void:
	if player == null:
		return
	var p := player.global_position
	var was_outside := outside
	outside = not HouseData.inside_house(p)
	player_floor = HouseData.floor_of_y(p.y + 0.3)
	var show := {"B": false, "L1": false, "L2": false, "AT": false}
	var near_front := p.distance_to(Vector3(0, 0.0, 11.0)) < 8.0
	var near_back := p.distance_to(Vector3(10, 0, -11.0)) < 6.0
	if outside:
		show["L1"] = p.distance_to(Vector3(0, 0, 11)) < 30.0 or p.distance_to(Vector3(10, 0, -11)) < 16.0
		show["L2"] = show["L1"]
	else:
		show[player_floor] = true
		# The foyer is double height: from around it both levels can be seen.
		var central := p.x > -9.5 and p.x < 9.5 and p.z > -1.0 and p.z < 11.2
		if central and (player_floor == "L1" or player_floor == "L2"):
			show["L1"] = true
			show["L2"] = true
		var in_cellar := p.x > -1.2 and p.x < 5.2 and p.z > -11.2 and p.z < 0.3 and p.y > -4.0 and p.y < 3.0
		if in_cellar:
			show["B"] = true
			show["L1"] = true
		if player_floor == "AT":
			show["L2"] = true
		if player_floor == "L2" and p.x > -4.2 and p.x < 3.2 and p.z < 0.2:
			show["AT"] = Game.flag("ladder_down")
	_update_room_vis(p)
	for id in visible_rooms.keys():
		var vr := HouseData.room(id)
		if not vr.is_empty():
			show[vr["f"]] = true
	for f in show.keys():
		(floors[f] as Node3D).visible = show[f]
	# In the gandhok, or by the lower hall's west door: the walkway and the
	# yard can be seen through the doors and windows.
	var near_west := HouseData.in_annex(p) or (player_floor == "L1" and p.distance_to(Vector3(-15.0, 0.0, 1.5)) < 7.0)
	# The windows' glass is opaque: from indoors the outside only shows
	# through an open outer door that the room culling reached.
	var see_out := outside or visible_rooms.has("out")
	(floors["exterior"] as Node3D).visible = see_out
	(floors["yard"] as Node3D).visible = see_out
	if see_out:
		_update_rain(p, near_front, near_back, near_west)
	else:
		_update_rain(p, false, false, false)
	# lights: the nearest few on visible floors
	var cand := []
	for l in lights:
		if not is_instance_valid(l):
			continue
		var lf: String = light_floor.get(l, "L1")
		var ok: bool = show.get(lf, true)
		# A light in a room that is not drawn would only shine through walls.
		var lp := l.get_parent() as Node3D
		if lp and not lp.is_visible_in_tree():
			ok = false
		var dist := l.global_position.distance_to(p)
		if ok and dist < 18.0:
			cand.append([dist, l])
		else:
			l.culled = true
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var max_lights: int = Settings.tier().get("lights", 6)
	for i in cand.size():
		(cand[i][1] as FlickerLight).culled = i >= max_lights
	if force or was_outside != outside:
		_apply_outdoor()
		director.on_outside_changed(outside)
	var kind := "outside" if outside else ("basement" if player_floor == "B" else "house")
	if kind != _room_kind:
		_room_kind = kind
		Audio.set_room(kind)


# ---------------------------------------------------------------- shader warm-up
## The phone compiles each shader the first time it is drawn, which shows as
## a hitch the first time a room, a light or the ghost comes into view. Draw
## every material once behind the loading screen instead, lit each way the
## game lights things: a lamp and the flashlight (with its shadow) together,
## each alone, and neither.
func _warm_shaders() -> void:
	var mats := {}
	for n in find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi.material_override:
			mats[gi.material_override] = true
		var mesh: Mesh = null
		if gi is MeshInstance3D:
			var mi0 := gi as MeshInstance3D
			mesh = mi0.mesh
			for i in mi0.get_surface_override_material_count():
				var om := mi0.get_surface_override_material(i)
				if om:
					mats[om] = true
		elif gi is CPUParticles3D:
			mesh = (gi as CPUParticles3D).mesh
		if mesh:
			for i in mesh.get_surface_count():
				var m := mesh.surface_get_material(i)
				if m:
					mats[m] = true
	if mats.is_empty():
		return
	var rig := Node3D.new()
	rig.name = "ShaderWarmup"
	player.cam.add_child(rig)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.05)
	var col := 0
	var row := 0
	for m in mats.keys():
		var q := MeshInstance3D.new()
		q.mesh = quad
		q.material_override = m
		q.position = Vector3((col - 6) * 0.06, (row - 4) * 0.06, -1.2)
		rig.add_child(q)
		col += 1
		if col >= 12:
			col = 0
			row += 1
	var spot := SpotLight3D.new()
	spot.spot_range = 4.0
	spot.spot_angle = 45.0
	spot.shadow_enabled = Settings.shadows_for("flashlight")
	rig.add_child(spot)
	var omni := OmniLight3D.new()
	omni.omni_range = 3.0
	omni.position = Vector3(0, 0, -0.8)
	rig.add_child(omni)
	for cfg in [[true, true], [true, false], [false, true], [false, false]]:
		spot.visible = cfg[0]
		omni.visible = cfg[1]
		await get_tree().process_frame
		await get_tree().process_frame
	rig.queue_free()


# ---------------------------------------------------------------- room culling
## Only the rooms the player could see are drawn: their own, and those one or
## two openings away through arches, open doors, the foyer's void and the
## attic ladder (from the yard: through open outer doors that face the
## player). Rooms behind walls cost nothing, which is most of the house at
## any moment.
var _openings: Array = []
var _door_rooms := {}
var _room_nodes := {}  # room id -> nodes drawn only with that room
var _multi_nodes: Array = []  # [node, [room ids]]: on a boundary, or a door between rooms
var visible_rooms := {}
var _room_openings := {}  # room id -> openings that touch it
var _vis_budget := 0
var _vis_seen := {}


func _side_room(f: String, p: Vector3) -> String:
	return String(HouseData.room_at(Vector3(p.x, float(HouseData.FLOOR_Y[f]) + 0.5, p.z)).get("id", "out"))


func _build_room_graph() -> void:
	for d in HouseData.DOORS:
		var f: String = d["f"]
		var c := Vector3(d["x"], HouseData.FLOOR_Y[f], d["z"])
		var nrm := Vector3(0, 0, 1) if d["axis"] == "x" else Vector3(1, 0, 0)
		var a := _side_room(f, c - nrm * 0.4)
		var b := _side_room(f, c + nrm * 0.4)
		if a == b:
			continue
		_door_rooms[d["id"]] = [a, b]
		var op := {"a": a, "b": b, "kind": "arch" if d["kind"] == "arch" else "door", "door": d["id"],
			"c": c + Vector3(0, 1.0, 0)}
		# the doorway seen from above, widened a little: the portal that the
		# view must pass through
		var along := Vector2(1, 0) if d["axis"] == "x" else Vector2(0, 1)
		var half: float = float(d["w"]) * 0.5 + 0.35
		op["p1"] = Vector2(c.x, c.z) - along * half
		op["p2"] = Vector2(c.x, c.z) + along * half
		# An outer door: where it is, and which way is out (as for windows).
		if b == "out":
			op["pos"] = c + Vector3(0, 1.1, 0)
			op["n"] = nrm
		elif a == "out":
			op["pos"] = c + Vector3(0, 1.1, 0)
			op["n"] = -nrm
		_openings.append(op)
	# (No windows: their rain-streaked glass is opaque, nothing shows through.)
	_openings.append({"a": "foyer", "b": "galeri", "kind": "hole"})
	_openings.append({"a": "gudang", "b": "cellar", "kind": "hole"})
	_openings.append({"a": "storage2", "b": "attic", "kind": "ladder"})
	for i in _openings.size():
		var o: Dictionary = _openings[i]
		o["i"] = i
		for side in ["a", "b"]:
			var rid: String = o[side]
			if not _room_openings.has(rid):
				_room_openings[rid] = []
			_room_openings[rid].append(o)


## Rooms on floor f whose rectangle (grown a little) holds p.
func _rooms_near(f: String, p: Vector3) -> Array:
	var ids := []
	for r in HouseData.ROOMS:
		if r["f"] != f:
			continue
		var rc: Array = r["rect"]
		if p.x >= rc[0] - 0.3 and p.x <= rc[2] + 0.3 and p.z >= rc[1] - 0.3 and p.z <= rc[3] + 0.3:
			ids.append(r["id"])
	return ids


## Sorts what hangs under the floor nodes into rooms: the room's own merged
## mesh, and everything else by where it stands. Doors between two rooms
## show with either; outer doors, and anything outside every room, keep
## to their floor's visibility.
func _map_room_nodes() -> void:
	for r in HouseData.ROOMS:
		_room_nodes[r["id"]] = []
	for f in ["B", "L1", "L2", "AT"]:
		for c in (floors[f] as Node3D).get_children():
			if not (c is Node3D) or c is CollisionObject3D:
				continue
			var n := c as Node3D
			if n is MeshInstance3D and _room_nodes.has(String(n.name)):
				_room_nodes[String(n.name)].append(n)
				continue
			if n is Door:
				var dr: Array = _door_rooms.get((n as Door).id, [])
				if dr.size() == 2 and not ("out" in dr):
					_multi_nodes.append([n, dr])
				continue
			var ids := _rooms_near(f, n.global_position)
			if ids.size() == 1:
				_room_nodes[ids[0]].append(n)
			elif ids.size() > 1:
				_multi_nodes.append([n, ids])


func _see_through(o: Dictionary, from: String, start: String, p: Vector3) -> bool:
	match String(o["kind"]):
		"arch", "hole":
			return true
		"ladder":
			return Game.flag("ladder_down")
		"door":
			var d: Door = doors.get(o["door"])
			if not (d == null or d.is_open or absf(d.angle) > 0.01):
				return false
			if from != "out" or not o.has("pos"):
				return true
			# From outdoors into a room: only through a door that faces the
			# player and is near (outdoors is one big node, so without this
			# every open outer door anywhere would count).
			return _faces_player(o, p, 34.0 if start == "out" else 12.0)
	return false


func _faces_player(o: Dictionary, p: Vector3, reach: float) -> bool:
	var to_p := p - (o["pos"] as Vector3)
	return to_p.dot(o["n"]) > 0.3 and to_p.length() < reach


## Marks room r seen, then goes on through its open doorways with the view
## angles [lo, hi] (radians, seen from above) narrowed to each doorway.
func _portal_walk(r: String, lo: float, hi: float, doors: int, p2: Vector2, p: Vector3,
		start: String, came: int, depth: int) -> void:
	_vis_seen[r] = true
	if depth >= 8 or _vis_budget <= 0:
		return
	for o in _room_openings.get(r, []):
		if int(o["i"]) == came:
			continue
		var other: String = o["b"] if o["a"] == r else o["a"]
		var nd := doors + (1 if String(o["kind"]) == "door" else 0)
		if nd > 4 or not _see_through(o, r, start, p):
			continue
		var nlo := lo
		var nhi := hi
		if o.has("p1"):
			var iv := _portal_angles(o, p2)
			if not iv.is_empty():
				var cut := _clip_angles(lo, hi, iv[0], iv[1])
				if cut.is_empty():
					continue
				nlo = cut[0]
				nhi = cut[1]
		_vis_budget -= 1
		_portal_walk(other, nlo, nhi, nd, p2, p, start, int(o["i"]), depth + 1)


## The angles under which the doorway is seen from p2; empty when p2 is
## in the doorway itself (then it does not narrow anything).
func _portal_angles(o: Dictionary, p2: Vector2) -> Array:
	var a: Vector2 = o["p1"]
	var b: Vector2 = o["p2"]
	var v1 := a - p2
	var v2 := b - p2
	if absf((b - a).normalized().cross(v1)) < 0.45:
		return []
	var a1 := v1.angle()
	var d := wrapf(v2.angle() - a1, -PI, PI)
	return [a1, a1 + d] if d >= 0.0 else [a1 + d, a1]


func _clip_angles(lo: float, hi: float, clo: float, chi: float) -> Array:
	if hi - lo >= TAU - 0.001:
		return [clo, chi]
	var k := roundf(((lo + hi) - (clo + chi)) * 0.5 / TAU)
	clo += k * TAU
	chi += k * TAU
	var x0 := maxf(lo, clo)
	var x1 := minf(hi, chi)
	if x1 - x0 < 0.003:
		return []
	return [x0, x1]


func _update_room_vis(p: Vector3) -> void:
	var start := "out"
	if not outside:
		start = String(HouseData.room_at(p).get("id", "out"))
	# Portal culling seen from above: from the player's room, through each
	# open doorway, keep only the angles that pass every doorway on the
	# way. Arches and floor holes count as doorways that never close.
	_vis_seen = {}
	_vis_budget = 400
	var p2 := Vector2(p.x, p.z)
	_portal_walk(start, 0.0, TAU, 0, p2, p, start, -1, 0)
	# Standing in a doorway: the room ahead counts as entered already, so
	# what lies beyond it is ready before the next look.
	for o in _room_openings.get(start, []):
		if not o.has("c") or (o["c"] as Vector3).distance_to(p) > 1.7:
			continue
		var nb: String = o["b"] if o["a"] == start else o["a"]
		if _see_through(o, start, start, p):
			_portal_walk(nb, 0.0, TAU, 1, p2, p, start, int(o["i"]), 1)
	var seen := _vis_seen
	visible_rooms = seen
	for id in _room_nodes.keys():
		var vis := seen.has(id)
		for n in _room_nodes[id]:
			if is_instance_valid(n) and (n as Node3D).visible != vis:
				(n as Node3D).visible = vis
	for m in _multi_nodes:
		var n2: Node3D = m[0]
		if not is_instance_valid(n2):
			continue
		var vis2 := false
		for id2 in m[1]:
			if seen.has(id2):
				vis2 = true
				break
		if n2.visible != vis2:
			n2.visible = vis2


## A door started to move: show what is behind it at once.
func on_door_changed() -> void:
	if built:
		_cull(false)


# ---------------------------------------------------------------- queries
## A point on the navmesh inside the room, on its floor (not on top of
## furniture or on the stairs).
func random_room_point(room_id: String) -> Vector3:
	var r := HouseData.room(room_id)
	var rc: Array = r["rect"]
	var y0: float = HouseData.FLOOR_Y[r["f"]]
	var p := Vector3((rc[0] + rc[2]) * 0.5, y0, (rc[1] + rc[3]) * 0.5)
	if not nav_ready:
		return p
	var best := NavigationServer3D.map_get_closest_point(nav_map(), p)
	for i in 8:
		p = Vector3(_rng.randf_range(rc[0] + 0.8, rc[2] - 0.8), y0, _rng.randf_range(rc[1] + 0.8, rc[3] - 0.8))
		var q := NavigationServer3D.map_get_closest_point(nav_map(), p)
		if absf(q.y - Ghost.NAV_LIFT - y0) < 0.3 and q.x > rc[0] and q.x < rc[2] and q.z > rc[1] and q.z < rc[3]:
			return q
	return best


## Blood writing on a wall (HouseData.WRITINGS). fade: seconds to bleed in.
func add_writing(id: String, fade := 0.0) -> void:
	if writings.has(id) or not HouseData.WRITINGS.has(id):
		return
	Game.set_flag("writing_" + id)
	var d: Dictionary = HouseData.WRITINGS[id]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _writing_tex(id)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.3
	mat.metallic_specular = 0.65
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var q := QuadMesh.new()
	q.size = Vector2(d["s"][0], d["s"][1])
	var mi := MeshInstance3D.new()
	mi.name = "Writing_" + id
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n: String = d["n"]
	var normal: Vector3 = {"+z": Vector3.BACK, "-z": Vector3.FORWARD, "+x": Vector3.RIGHT, "-x": Vector3.LEFT}[n]
	var p: Array = d["p"]
	mi.position = Vector3(p[0], HouseData.FLOOR_Y[d["f"]] + float(p[1]), p[2]) + normal * (HouseBuilder.T + 0.006)
	mi.rotation.y = {"+z": 0.0, "-z": PI, "+x": PI * 0.5, "-x": -PI * 0.5}[n]
	(floors[d["f"]] as Node3D).add_child(mi)
	writings[id] = mi
	if fade > 0.0:
		mat.albedo_color = Color(1, 1, 1, 0)
		create_tween().tween_property(mat, "albedo_color:a", 1.0, fade).set_ease(Tween.EASE_IN)


## The writing is daubed in the player's language.
func _writing_tex(id: String) -> Texture2D:
	return load("res://textures/writing_%s%s.png" % [id, "" if Lang.code() == "id" else "_en"])


func _on_lang_changed() -> void:
	for id in writings:
		var mi: MeshInstance3D = writings[id]
		(mi.material_override as StandardMaterial3D).albedo_texture = _writing_tex(id)


## Centre of a writing on its wall, or INF if it is not there.
func writing_pos(id: String) -> Vector3:
	var mi: MeshInstance3D = writings.get(id)
	return mi.global_position if mi else Vector3.INF


## Lights and candle flames still burning near p on floor f, farthest first.
## Each entry: [distance, node] where node is a FlickerLight or a flame mesh.
func burning_near(p: Vector3, f: String, r: float) -> Array:
	var out := []
	var fire: FlickerLight = light_by_name.get("kiln_fire")
	for l in lights:
		if not is_instance_valid(l) or l == fire or l.mode == "dead" or light_floor.get(l, "") != f:
			continue
		var d := l.global_position.distance_to(p)
		if d < r:
			out.append([d, l])
	for m in flames:
		if not is_instance_valid(m) or not m.visible or flame_floor.get(m, "") != f:
			continue
		var d2 := m.global_position.distance_to(p)
		if d2 < r:
			out.append([d2, m])
	out.sort_custom(func(a, b): return a[0] > b[0])
	return out


func is_safe_room(p: Vector3) -> bool:
	var r := HouseData.room_at(p)
	return not r.is_empty() and r.get("safe", false)


## Just outside the safe room's doorway nearest to `from`: where the ghost waits.
func safe_room_door(p: Vector3, from: Vector3) -> Vector3:
	var r := HouseData.room_at(p)
	if r.is_empty():
		return p
	var rc: Array = r["rect"]
	var c := HouseData.room_center(r)
	var best := p
	var best_d := INF
	for d in HouseData.DOORS:
		if d["f"] != r["f"] or not (d["id"] in SAFE_BLOCKERS):
			continue
		var dp := Vector3(d["x"], c.y, d["z"])
		if dp.x < rc[0] - 0.05 or dp.x > rc[2] + 0.05 or dp.z < rc[1] - 0.05 or dp.z > rc[3] + 0.05:
			continue
		var out := dp
		if d["axis"] == "x":
			out.z += signf(dp.z - c.z) * 1.2
		else:
			out.x += signf(dp.x - c.x) * 1.2
		var dd := out.distance_to(from)
		if dd < best_d:
			best_d = dd
			best = out
	return best


func door_list() -> Array:
	return doors.values()
