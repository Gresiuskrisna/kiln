shader_type spatial;
render_mode cull_disabled;
// Sumirah: pale fabric / skin / hair with sway, fresnel rim, dissolve.

uniform vec4 albedo : source_color = vec4(0.82, 0.81, 0.76, 1.0);
uniform float roughness_v = 0.85;
uniform vec4 rim_color : source_color = vec4(0.55, 0.62, 0.72, 1.0);
uniform float rim_strength = 0.35;
uniform float sway = 0.0;
uniform float sway_top = 1.6;
uniform float sway_len = 1.4;
uniform float dissolve = 0.0;
uniform float glow = 0.0;
// 0 = clean colour; 1 = folds, mottling and a dirty hem (the dress).
uniform float grime = 0.0;
uniform float specular_v = 0.5;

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
		// old dried stains seeping down the front: rust-brown, ragged edges
		float sn = vnoise(lp * vec3(8.0, 3.2, 8.0) + vec3(4.7, 1.3, 2.1)) * 0.75 + vnoise(lp * 26.0) * 0.25;
		float front = smoothstep(0.05, -0.12, lp.z);
		float stain = smoothstep(0.6, 0.68, sn) * front * grime;
		dirty = mix(dirty, vec3(0.2, 0.09, 0.06), stain * 0.85);
		col = dirty;
	}
	ALBEDO = col;
	ROUGHNESS = roughness_v;
	SPECULAR = specular_v;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color.rgb * fres * rim_strength + col * glow;
}
