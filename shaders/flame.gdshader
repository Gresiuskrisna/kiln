shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
// Candle / ember flame: flickering emissive teardrop. Each flame gets its own
// phase from its world position, so a ring of candles never flickers in sync.

uniform vec4 color : source_color = vec4(1.0, 0.55, 0.18, 1.0);
uniform float intensity = 1.6;
uniform float seed = 0.0;
varying float v_seed;

void vertex() {
	float s = seed + dot(NODE_POSITION_WORLD, vec3(1.7, 3.1, 2.3));
	v_seed = s;
	float f = 0.85 + 0.15 * sin(TIME * 13.0 + s * 7.0) * sin(TIME * 7.3 + s);
	VERTEX.y *= f;
	VERTEX.x += sin(TIME * 5.0 + s) * 0.15 * max(VERTEX.y, 0.0);
}

void fragment() {
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	vec3 c = mix(color.rgb, vec3(1.0, 0.92, 0.7), core * 0.7);
	float fl = 0.9 + 0.1 * sin(TIME * 17.0 + v_seed * 3.0);
	ALBEDO = c * intensity * (0.4 + 0.6 * core) * fl;
}
