shader_type canvas_item;
// Full-screen grade: sharpen (undoes the soft look of a scaled 3D view),
// brightness, colour grade, vignette, film grain, chromatic aberration on
// fear, night-vision (camcorder) mode, damage flash, and a glitch tear used
// by the scare moments.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float brightness = 1.0;
uniform float vignette = 0.5;
uniform float grain = 0.05;
uniform float fear = 0.0;
uniform float nv = 0.0;
uniform float damage = 0.0;
uniform float fade_black = 0.0;
uniform float warmth = 0.0;
uniform float sharpen = 0.0;
// Colour fringe at the edges when nothing is happening (higher tiers only).
uniform float ca_base = 0.0;
uniform float sharpen_px = 1.0;
uniform float glitch = 0.0;
// Her presence nearby (0..1): the picture breaks into dark sliding bars in
// short bursts, like a camcorder losing its signal.
uniform float haunt = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float hbar = 0.0;
	if (haunt > 0.001) {
		float burst = step(0.85 - 0.6 * haunt, hash(vec2(floor(TIME * 5.0), 4.1)));
		float tf = floor(TIME * 16.0);
		float row = floor(uv.y * 36.0);
		float x0 = hash(vec2(row, tf + 1.3)) * 0.9 - 0.1;
		float x1 = x0 + 0.12 + 0.5 * hash(vec2(row, tf + 2.9));
		hbar = burst * step(0.93 - 0.13 * haunt, hash(vec2(row, tf))) * step(x0, uv.x) * step(uv.x, x1);
		uv.x += (hash(vec2(row, tf + 6.1)) - 0.5) * 0.06 * hbar;
	}
	if (glitch > 0.001) {
		// Horizontal tearing: random bands slide sideways, a few frames at a time.
		float t = floor(TIME * 24.0);
		float band = floor(uv.y * (14.0 + 20.0 * hash(vec2(t, 3.0))));
		float r = hash(vec2(band, t));
		uv.x += (r - 0.5) * 0.12 * glitch * step(0.62, r);
		uv.y += (hash(vec2(t, 9.0)) - 0.5) * 0.02 * glitch;
	}
	vec2 dir = uv - 0.5;
	float pulse = 0.5 + 0.5 * sin(TIME * 7.0);
	float ca = ca_base + fear * (0.004 + 0.003 * pulse) + nv * 0.0015 + glitch * 0.012;
	vec3 c0 = texture(screen_tex, uv).rgb;
	vec3 col = c0;
	if (ca > 0.0003) {
		// Two extra full-screen samples: only while there is a fringe to show.
		col.r = texture(screen_tex, uv + dir * ca).r;
		col.b = texture(screen_tex, uv - dir * ca).b;
	}

	if (sharpen > 0.001) {
		// Contrast-limited unsharp mask: clamped to the local min/max so
		// edges get crisper without bright halos.
		vec2 px = SCREEN_PIXEL_SIZE * sharpen_px;
		vec3 a = texture(screen_tex, uv + vec2(0.0, -px.y)).rgb;
		vec3 b = texture(screen_tex, uv + vec2(0.0, px.y)).rgb;
		vec3 c = texture(screen_tex, uv + vec2(-px.x, 0.0)).rgb;
		vec3 d = texture(screen_tex, uv + vec2(px.x, 0.0)).rgb;
		vec3 mn = min(c0, min(min(a, b), min(c, d)));
		vec3 mx = max(c0, max(max(a, b), max(c, d)));
		vec3 sharp = clamp(c0 + (c0 * 4.0 - (a + b + c + d)) * sharpen, mn, mx);
		col += sharp - c0;
	}

	col = pow(max(col, vec3(0.0)), vec3(1.0 / brightness));
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	// Teal-ish shadows, warm highlights, a touch of filmic contrast.
	vec3 shadows = vec3(0.84, 0.95, 1.08);
	vec3 highs = vec3(1.08, 1.0, 0.88) + vec3(0.06, 0.02, -0.04) * warmth;
	col *= mix(shadows, highs, smoothstep(0.0, 0.5, l));
	col = mix(col, col * col * (3.0 - 2.0 * col), 0.18);
	col = mix(col, vec3(l), 0.12 + fear * 0.35);

	if (nv > 0.001) {
		float lum = dot(col, vec3(0.3, 0.6, 0.1));
		vec3 g = vec3(0.32, 1.0, 0.42) * (lum * 2.4 + 0.035);
		float scan = 0.94 + 0.06 * sin(uv.y * 900.0);
		col = mix(col, g * scan, nv);
	}

	float dd = length(dir * vec2(1.0, 0.85));
	float v = 1.0 - smoothstep(0.25, 0.85, dd * (1.0 + vignette * 0.5));
	float vig_amt = clamp(vignette + fear * 0.25 * (0.6 + 0.4 * pulse), 0.0, 1.0);
	col *= mix(1.0, v, vig_amt);

	float n = hash(floor(uv * vec2(640.0, 360.0)) + fract(TIME * 17.0) * 113.0) - 0.5;
	col += n * (grain + nv * 0.1 + fear * 0.03 + glitch * 0.2);
	if (glitch > 0.001) {
		// Dead scanlines and a red smear during the tear.
		float sl = step(0.985, hash(vec2(floor(uv.y * 360.0), floor(TIME * 30.0))));
		col = mix(col, vec3(0.9, 0.1, 0.08) * l * 2.0, sl * glitch);
	}

	col *= 1.0 - hbar * (0.45 + 0.35 * haunt);
	col = mix(col, vec3(0.45, 0.0, 0.0), damage * 0.7 * (1.0 - v * 0.6));
	col *= 1.0 - fade_black;
	COLOR = vec4(col, 1.0);
}
