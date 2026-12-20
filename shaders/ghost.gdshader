shader_type spatial;
render_mode cull_disabled;
// Sumirah: charred skin, black hair and an ash-grey robe, all dusted with
// pale ash specks; vertex sway, fresnel rim, ember glow and dissolve.

uniform vec4 albedo : source_color = vec4(0.82, 0.81, 0.76, 1.0);
uniform float roughness_v = 0.85;
uniform vec4 rim_color : source_color = vec4(0.55, 0.62, 0.72, 1.0);
uniform float rim_strength = 0.35;
uniform float sway = 0.0;
uniform float sway_top = 1.6;
uniform float sway_len = 1.4;
uniform float dissolve = 0.0;
// Embers smouldering in the cracks of her (the finale, when she burns away).
uniform float glow = 0.0;
// 0 = clean colour; 1 = folds, mottling and a dirty hem (the robe).
uniform float grime = 0.0;
uniform float specular_v = 0.5;
// Pale ash specks stuck all over her: 0 = none, 1 = heavy.
uniform float ash = 0.0;
// Light of its own, as a fraction of the colour (her teeth in the dark).
uniform float self_lit = 0.0;
// Hair: the sheen breaks up into strands along the fall of it.
uniform float strands = 0.0;
// Picture noise on her alone: pixels flicker as if the camera can't hold her.
uniform float static_v = 0.0;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
	float hgt = clamp((sway_top - VERTEX.y) / sway_len, 0.0, 1.0);
	float t = TIME * 1.4;
	float w = hgt * hgt * sway;
	VERTEX.x += sin(t + VERTEX.y * 4.0 + VERTEX.z * 3.0) * w;
	VERTEX.z += cos(t * 0.8 + VERTEX.y * 3.0 + VERTEX.x * 2.0) * w * 0.7;
}

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x),
			mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
			mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	if (dissolve > 0.0) {
		vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float n = hash3(floor(wp * 30.0));
		if (n < dissolve) {
			discard;
		}
	}
	vec3 col = albedo.rgb;
	if (grime > 0.0) {
		// vertical folds around the body, blotchy age, mud and soot at the hem
		float folds = 0.82 + 0.18 * sin(atan(lp.x, lp.z) * 9.0 + lp.y * 1.7 + sin(lp.y * 5.0) * 0.6);
		float blot = vnoise(lp * vec3(14.0, 6.0, 14.0)) * 0.6 + vnoise(lp * 38.0) * 0.4;
		float hem = smoothstep(0.6, 0.02, lp.y);
		vec3 dirty = col * mix(1.0, folds, grime) * mix(1.0, 0.72 + 0.4 * blot, grime);
		dirty = mix(dirty, dirty * vec3(0.5, 0.44, 0.38), hem * grime * (0.6 + 0.4 * blot));
		col = dirty;
	}
	float glint = 0.0;
	if (ash > 0.0) {
		// Round specks, one or none per little cube of her own space, denser
		// in drifts. Where a speck would be under a pixel they blend into an
		// even grey instead of crawling.
		const float CELLS = 190.0;
		vec3 cp = lp * CELLS;
		vec3 cell = floor(cp);
		float h = hash3(cell);
		float drift = 0.25 + vnoise(lp * vec3(6.0, 3.0, 6.0) + vec3(3.1, 0.7, 5.3));
		float dens = clamp(0.09 * ash * drift, 0.0, 0.4);
		vec3 ctr = vec3(hash3(cell + 3.7), hash3(cell + 8.1), hash3(cell + 1.9)) * 0.4 + 0.3;
		float dotm = 1.0 - smoothstep(0.16, 0.36, length(fract(cp) - ctr));
		float sp = step(1.0 - dens, h) * dotm;
		float tone = 0.3 + 0.4 * hash3(cell + 5.3);
		float px = 1.0 / (CELLS * max(length(fwidth(lp)), 1e-6));
		float near = smoothstep(0.9, 2.2, px);
		col = mix(col, vec3(0.62, 0.62, 0.6), mix(dens * tone * 0.3, sp * tone, near));
		// Now and then one catches the light and winks out, like dust in a beam.
		float wink = step(0.88, hash3(cell + vec3(floor(TIME * 6.0 + h * 9.0), 0.0, 0.0)));
		glint = sp * wink * near * ash * 0.45;
	}
	float spec = specular_v;
	float rough = roughness_v;
	if (strands > 0.0) {
		float ang = atan(lp.x, lp.z);
		float st = vnoise(vec3(ang * 34.0, lp.y * 1.5, 0.0)) * 0.65 + vnoise(vec3(ang * 90.0, lp.y * 3.0, 4.0)) * 0.35;
		spec *= mix(1.0, 0.25 + 1.5 * st * st, strands);
		rough = mix(rough, rough - 0.2 * st, strands);
	}
	if (static_v > 0.0) {
		// sparse pixels of snow over her, a new pattern every frame or two
		float sn = hash3(vec3(floor(FRAGCOORD.xy * 0.5), floor(TIME * 15.0)));
		glint = max(glint, step(1.0 - 0.007 * static_v, sn) * 0.35);
		col *= 0.8 + 0.4 * hash3(vec3(floor(FRAGCOORD.xy * 0.5) + 7.0, floor(TIME * 15.0)));
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 em = rim_color.rgb * fres * rim_strength + col * self_lit + vec3(0.42) * glint;
	if (glow > 0.0) {
		// Embers: a dull red all over, bright orange in the cracks.
		float cr = vnoise(lp * 24.0) * 0.6 + vnoise(lp * 63.0) * 0.4;
		float crack = 1.0 - smoothstep(0.0, 0.045, abs(cr - 0.5));
		em += vec3(1.0, 0.4, 0.12) * glow * (0.14 + crack * 1.7);
	}
	EMISSION = em;
}
