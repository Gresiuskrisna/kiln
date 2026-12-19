shader_type spatial;
render_mode unshaded, cull_disabled;
// Night window glass with running rain and lightning flashes.

global uniform float lightning;
uniform vec3 sky_color : source_color = vec3(0.025, 0.035, 0.06);
uniform vec3 glow_color : source_color = vec3(0.0);
uniform float glow = 0.0;
uniform float figure = 0.0;

float h1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	vec3 col = sky_color * (0.55 + 0.7 * (1.0 - uv.y));
	// silhouettes of trees / ridge in the lower part
	float ridge = 0.72 + 0.06 * sin(uv.x * 9.0 + 1.3) + 0.03 * sin(uv.x * 23.0);
	col *= mix(1.0, 0.35, smoothstep(ridge - 0.02, ridge + 0.02, uv.y));
	// rain streaks
	float cols = 34.0;
	float cid = floor(uv.x * cols);
	float speed = 0.5 + h1(vec2(cid, 3.1));
	float y = uv.y * 3.0 - TIME * speed + h1(vec2(cid, 7.7)) * 10.0;
	float seg = fract(y);
	float on = step(0.55, h1(vec2(cid, floor(y))));
	float lx = 1.0 - smoothstep(0.0, 0.12, abs(fract(uv.x * cols) - 0.5));
	float streak = on * lx * smoothstep(0.0, 0.15, seg) * (1.0 - smoothstep(0.2, 0.9, seg));
	col += vec3(0.07, 0.08, 0.1) * streak;
	// static droplets
	vec2 g = uv * vec2(22.0, 30.0);
	vec2 cell = floor(g);
	float dr = h1(cell);
	vec2 c = vec2(h1(cell + 1.7), h1(cell + 4.3));
	float dd = length(fract(g) - c);
	col += vec3(0.05, 0.055, 0.07) * step(0.8, dr) * (1.0 - smoothstep(0.05, 0.12, dd));
	col += vec3(0.5, 0.56, 0.72) * lightning * (0.6 + 0.4 * (1.0 - uv.y));
	col += glow_color * glow * (0.85 + 0.15 * sin(TIME * 6.0) * sin(TIME * 2.3));
	// silhouette of a woman with long hair, for the haunted lit window
	if (figure > 0.001) {
		vec2 p = uv - vec2(0.5, 0.0);
		float head = length((p - vec2(0.0, 0.36)) * vec2(1.0, 0.8)) - 0.085;
		float hair = max(abs(p.x) - (0.09 + (p.y - 0.36) * 0.08), max(0.36 - p.y, p.y - 0.78));
		float body = max(abs(p.x) - (0.1 + (p.y - 0.5) * 0.45), 0.5 - p.y);
		float d = min(min(head, hair), body);
		float m = 1.0 - smoothstep(0.0, 0.01, d);
		col = mix(col, vec3(0.005), m * figure);
	}
	ALBEDO = col;
}
