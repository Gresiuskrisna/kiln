shader_type canvas_item;
// Full-screen grade: brightness, colour grade, vignette, film grain,
// chromatic aberration on fear, night-vision (camcorder) mode, damage flash.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float brightness = 1.0;
uniform float vignette = 0.5;
uniform float grain = 0.05;
uniform float fear = 0.0;
uniform float nv = 0.0;
uniform float damage = 0.0;
uniform float fade_black = 0.0;
uniform float warmth = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = uv - 0.5;
	float pulse = 0.5 + 0.5 * sin(TIME * 7.0);
	float ca = 0.0015 + fear * (0.004 + 0.003 * pulse) + nv * 0.0015;
	vec3 col;
	col.r = texture(screen_tex, uv + dir * ca).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - dir * ca).b;

	col = pow(max(col, vec3(0.0)), vec3(1.0 / brightness));
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 shadows = vec3(0.84, 0.95, 1.08);
	vec3 highs = vec3(1.08, 1.0, 0.88) + vec3(0.06, 0.02, -0.04) * warmth;
	col *= mix(shadows, highs, smoothstep(0.0, 0.5, l));
	col = mix(col, vec3(l), 0.12 + fear * 0.35);

	if (nv > 0.001) {
		float lum = dot(col, vec3(0.3, 0.6, 0.1));
		vec3 g = vec3(0.32, 1.0, 0.42) * (lum * 2.4 + 0.035);
		float scan = 0.94 + 0.06 * sin(uv.y * 900.0);
		col = mix(col, g * scan, nv);
	}

	float d = length(dir * vec2(1.0, 0.85));
	float v = 1.0 - smoothstep(0.25, 0.85, d * (1.0 + vignette * 0.5));
	float vig_amt = clamp(vignette + fear * 0.25 * (0.6 + 0.4 * pulse), 0.0, 1.0);
	col *= mix(1.0, v, vig_amt);

	float n = hash(floor(uv * vec2(640.0, 360.0)) + fract(TIME * 17.0) * 113.0) - 0.5;
	col += n * (grain + nv * 0.1 + fear * 0.03);

	col = mix(col, vec3(0.45, 0.0, 0.0), damage * 0.7 * (1.0 - v * 0.6));
	col *= 1.0 - fade_black;
	COLOR = vec4(col, 1.0);
}
