extends Node
## Renders the baked navmesh per floor to PNGs (user://nav_<floor>.png):
## polygons reachable from the foyer in green, the rest in red, room outlines grey.

const S := 24.0  # pixels per metre
var w: Node

func _ready() -> void:
	Game.new_state()
	await get_tree().process_frame
	w = load("res://scenes/game.tscn").instantiate()
	get_tree().root.add_child(w)
	while not (w.built and w.nav_ready):
		await get_tree().process_frame
	var nm: NavigationMesh = w.nav_region.navigation_mesh
	var verts := nm.get_vertices()
	var map: RID = w.nav_map()
	var start := NavigationServer3D.map_get_closest_point(map, Vector3(0, 0, 7))
	print("polys ", nm.get_polygon_count(), " verts ", verts.size())
	var imgs := {}
	for f in ["B", "L1", "L2", "AT"]:
		var img := Image.create(int(32 * S), int(24 * S), false, Image.FORMAT_RGB8)
		img.fill(Color(0.05, 0.05, 0.06))
		imgs[f] = img
	for r in HouseData.ROOMS:
		var rc: Array = r["rect"]
		_rect_outline(imgs[r["f"]], rc, Color(0.35, 0.35, 0.4))
	var ys := {}
	for i in nm.get_polygon_count():
		var poly := nm.get_polygon(i)
		var c := Vector3.ZERO
		for vi in poly:
			c += verts[vi]
		c /= poly.size()
		var f := HouseData.floor_of_y(c.y + 0.3)
		var key := "%s %.2f" % [f, snappedf(c.y - HouseData.FLOOR_Y[f], 0.05)]
		ys[key] = int(ys.get(key, 0)) + 1
		var q := NavigationServer3D.map_get_closest_point(map, c)
		var path := NavigationServer3D.map_get_path(map, start, q, true)
		var ok := path.size() > 0 and path[path.size() - 1].distance_to(q) < 0.3
		var col := Color(0.2, 0.75, 0.3) if ok else Color(0.9, 0.2, 0.2)
		var pts := PackedVector2Array()
		for vi in poly:
			pts.append(_px(verts[vi]))
		_fill_poly(imgs[f], pts, col)
	print("poly heights above floor: ", ys)
	for f in imgs.keys():
		for d in HouseData.DOORS:
			if d["f"] == f:
				var p := _px(Vector3(d["x"], 0, d["z"]))
				for dx in range(-3, 4):
					for dy in range(-3, 4):
						_put(imgs[f], p + Vector2(dx, dy), Color(1, 0.85, 0.2) if d.get("lock", "") == "" else Color(0.6, 0.3, 1.0))
		imgs[f].save_png("user://nav_%s.png" % f)
	print("saved to ", ProjectSettings.globalize_path("user://"))
	get_tree().quit()


func _px(v: Vector3) -> Vector2:
	return Vector2((v.x + 16.0) * S, (v.z + 12.0) * S)


func _put(img: Image, p: Vector2, c: Color) -> void:
	if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
		img.set_pixelv(Vector2i(p), c)


func _rect_outline(img: Image, rc: Array, c: Color) -> void:
	var a := _px(Vector3(rc[0], 0, rc[1]))
	var b := _px(Vector3(rc[2], 0, rc[3]))
	for x in range(int(a.x), int(b.x) + 1):
		_put(img, Vector2(x, a.y), c)
		_put(img, Vector2(x, b.y), c)
	for y in range(int(a.y), int(b.y) + 1):
		_put(img, Vector2(a.x, y), c)
		_put(img, Vector2(b.x, y), c)


func _fill_poly(img: Image, pts: PackedVector2Array, c: Color) -> void:
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = mn.min(p)
		mx = mx.max(p)
	for y in range(int(mn.y), int(mx.y) + 1):
		for x in range(int(mn.x), int(mx.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts):
				_put(img, Vector2(x, y), c.darkened(0.15) if (x + y) % 7 == 0 else c)
