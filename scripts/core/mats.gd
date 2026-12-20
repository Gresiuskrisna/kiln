class_name Mats
extends RefCounted
## Shared material cache. Textured materials honour vertex colours (sRGB) so one
## material can be tinted per object without extra draw calls.

## World size (metres) covered by one texture tile: Vector2(u, v).
const SIZES := {
	"wallpaper_green": Vector2(1.6, 3.2), "wallpaper_red": Vector2(1.6, 3.2), "wallpaper_cream": Vector2(1.6, 3.2),
	"wood_floor": Vector2(2.0, 2.0), "wood_dark": Vector2(1.2, 1.2), "wood_rough": Vector2(2.0, 2.0),
	"wood_trim": Vector2(1.0, 1.0),
	"plaster": Vector2(2.5, 2.5), "plaster_dark": Vector2(2.5, 2.5), "tile_check": Vector2(2.0, 2.0),
	"tile_white": Vector2(1.2, 1.2), "stone": Vector2(2.5, 2.5), "brick": Vector2(1.0, 1.0),
	"brick_soot": Vector2(1.0, 1.0), "concrete": Vector2(2.5, 2.5), "roof_tile": Vector2(2.4, 2.4),
	"ext_wall": Vector2(3.0, 3.0), "ground": Vector2(4.0, 4.0), "fabric": Vector2(1.0, 1.0),
	"metal_rust": Vector2(1.0, 1.0), "plinth": Vector2(2.5, 2.5), "path_stone": Vector2(2.5, 2.5),
}

const TEXTURED := {
	# name: [texture file, roughness, metallic, normal scale]
	"wallpaper_green": ["wallpaper_green", 0.85, 0.0, 0.6],
	"wallpaper_red": ["wallpaper_red", 0.85, 0.0, 0.6],
	"wallpaper_cream": ["wallpaper_cream", 0.85, 0.0, 0.6],
	"wood_floor": ["wood_floor", 0.55, 0.0, 0.8],
	"wood_dark": ["wood_dark", 0.6, 0.0, 0.6],
	"wood_trim": ["wood_dark", 0.5, 0.0, 0.4],
	"wood_rough": ["wood_rough", 0.9, 0.0, 1.0],
	"plaster": ["plaster", 0.95, 0.0, 0.8],
	"plaster_dark": ["plaster", 0.95, 0.0, 0.8],
	"tile_check": ["tile_check", 0.3, 0.0, 0.7],
	"tile_white": ["tile_white", 0.25, 0.0, 0.7],
	"stone": ["stone", 0.9, 0.0, 1.0],
	"brick": ["brick", 0.9, 0.0, 1.0],
	"brick_soot": ["brick_soot", 0.95, 0.0, 1.0],
	"concrete": ["concrete", 0.9, 0.0, 0.8],
	"roof_tile": ["roof_tile", 0.75, 0.0, 1.0],
	"ext_wall": ["ext_wall", 0.95, 0.0, 0.8],
	"plinth": ["stone", 0.9, 0.0, 1.0],
	"path_stone": ["stone", 0.7, 0.0, 1.0],
	"ground": ["ground", 0.6, 0.0, 1.0],
	"fabric": ["fabric", 0.95, 0.0, 0.5],
	"metal_rust": ["metal_rust", 0.6, 0.45, 0.8],
}

## Drawn with another material's surface: same texture, near enough in
## finish that one draw call can serve both (see MeshKit._surf).
const ALIAS := {"wood_trim": "wood_dark", "plinth": "stone", "path_stone": "stone"}

static var _cache := {}
static var _tex := {}


static func size(name: String) -> Vector2:
	return SIZES.get(name, Vector2(1.0, 1.0))


static func needs_tangents(name: String) -> bool:
	return TEXTURED.has(name)


static func tex(file: String) -> Texture2D:
	if _tex.has(file):
		return _tex[file]
	var path := "res://textures/%s.png" % file
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	_tex[file] = t
	return t


static func get_mat(name: String) -> Material:
	if _cache.has(name):
		return _cache[name]
	var m := _make(name)
	_cache[name] = m
	return m


static func _std(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m


static func _unshaded(c: Color, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = false
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_receive_shadows = true
	return m


static func _make(name: String) -> Material:
	if TEXTURED.has(name):
		var d: Array = TEXTURED[name]
		var m := _std(Color.WHITE, d[1], d[2])
		m.albedo_texture = tex(d[0])
		var nt := tex(String(d[0]) + "_n")
		if nt:
			m.normal_enabled = true
			m.normal_texture = nt
			m.normal_scale = d[3]
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		match name:
			"plaster_dark":
				m.albedo_color = Color(0.45, 0.43, 0.4)
			"wood_trim":
				m.albedo_color = Color(0.8, 0.75, 0.7)
			"plinth":
				m.albedo_color = Color(0.75, 0.75, 0.72)
			"path_stone":
				m.albedo_color = Color(0.7, 0.7, 0.68)
		return m
	match name:
		"brass":
			return _std(Color(0.62, 0.46, 0.2), 0.35, 0.85)
		"iron":
			var mi := _std(Color(0.25, 0.24, 0.23), 0.55, 0.7)
			mi.albedo_texture = tex("metal_rust")
			return mi
		"porcelain":
			return _std(Color(0.86, 0.85, 0.8), 0.15)
		"black":
			return _std(Color(0.03, 0.03, 0.03), 0.9)
		"plain":
			return _std(Color.WHITE, 0.8)
		"glossy":
			return _std(Color.WHITE, 0.25)
		"mirror":
			return _std(Color(0.1, 0.11, 0.12), 0.05, 0.9)
		"water_dark":
			return _std(Color(0.01, 0.012, 0.012), 0.02, 0.2)
		"candle":
			var mc := _std(Color(0.92, 0.88, 0.76), 0.5)
			mc.emission_enabled = true
			mc.emission = Color(0.25, 0.12, 0.03)
			return mc
		"ember":
			return _unshaded(Color(1.0, 0.32, 0.08))
		"glow_warm":
			return _unshaded(Color(1.0, 0.75, 0.42))
		"glow_red":
			return _unshaded(Color(0.9, 0.1, 0.05))
		"glow_green":
			return _unshaded(Color(0.3, 1.0, 0.4))
		"soft_glow":
			var mg := _unshaded(Color(1.0, 0.7, 0.35, 0.6), true)
			mg.albedo_texture = tex("soft_dot")
			mg.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			return mg
		"flame_glow":
			var mfg := _unshaded(Color(1.0, 0.62, 0.3, 0.55), true)
			mfg.albedo_texture = tex("soft_dot")
			mfg.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			return mfg
		"glint":
			var mgl := _unshaded(Color(1.0, 0.95, 0.8, 0.8), true)
			mgl.albedo_texture = tex("soft_dot")
			mgl.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			mgl.no_depth_test = true
			return mgl
		"paper":
			var mp := _std(Color(0.95, 0.93, 0.88), 0.9)
			mp.albedo_texture = tex("paper")
			mp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mp.alpha_scissor_threshold = 0.4
			mp.cull_mode = BaseMaterial3D.CULL_DISABLED
			return mp
		"painting_family", "painting_woman":
			var mpt := _std(Color.WHITE, 0.45)
			mpt.albedo_texture = tex(name)
			return mpt
		"glass":
			var sm := ShaderMaterial.new()
			sm.shader = load("res://shaders/window_rain.gdshader")
			return sm
		"glass_lit":
			var sl := ShaderMaterial.new()
			sl.shader = load("res://shaders/window_rain.gdshader")
			sl.set_shader_parameter("glow_color", Color(0.9, 0.55, 0.25))
			sl.set_shader_parameter("glow", 0.35)
			return sl
		"flame":
			var sf := ShaderMaterial.new()
			sf.shader = load("res://shaders/flame.gdshader")
			return sf
		"fire":
			var sfi := ShaderMaterial.new()
			sfi.shader = load("res://shaders/fire.gdshader")
			return sfi
		"rain":
			var mr := _unshaded(Color(0.55, 0.6, 0.7, 0.35), true)
			return mr
		"rain_drop":
			var rd := ShaderMaterial.new()
			rd.shader = load("res://shaders/rain.gdshader")
			return rd
		"leaf":
			var ml := _std(Color(0.1, 0.16, 0.08), 0.9)
			ml.cull_mode = BaseMaterial3D.CULL_DISABLED
			return ml
		"shadow_blob":
			var ms := StandardMaterial3D.new()
			ms.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ms.albedo_color = Color(0, 0, 0, 0.55)
			ms.albedo_texture = tex("soft_dot")
			ms.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			return ms
	push_warning("unknown material " + name)
	return _std(Color.MAGENTA)
