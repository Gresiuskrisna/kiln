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

void vertex() {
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

void fragment() {
	if (dissolve > 0.0) {
		vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float n = hash3(floor(wp * 30.0));
		if (n < dissolve) {
			discard;
		}
	}
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness_v;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color.rgb * fres * rim_strength + albedo.rgb * glow;
}
