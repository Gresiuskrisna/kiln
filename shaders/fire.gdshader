shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
// Animated fire / ember sheet for the kiln mouth.

uniform float intensity = 1.0;

float h(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float n = vnoise(vec2(uv.x * 6.0, uv.y * 4.0 + TIME * 2.2)) * 0.6 + vnoise(vec2(uv.x * 13.0, uv.y * 9.0 + TIME * 3.7)) * 0.4;
	float shape = smoothstep(1.0, 0.1, uv.y * 1.2 - n * 0.55 + 0.2);
	vec3 col = mix(vec3(0.6, 0.08, 0.0), vec3(1.0, 0.65, 0.2), shape * n);
	ALBEDO = col * shape * intensity;
}
