shader_type spatial;
// Rain streaks for CPUParticles3D (world-space particles). Y-axis billboard.
// Drops whose centre is under the house roof or the porch roofs collapse to a
// point, so rain never falls inside the house however the emitter is placed.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform float lightning;
uniform vec4 tint : source_color = vec4(0.55, 0.6, 0.72, 1.0);
uniform float alpha = 0.32;
uniform vec4 house = vec4(-15.6, -11.6, 15.6, 11.6);
uniform float eave_y = 6.8;
uniform float pitch_k = 0.7;
uniform vec4 porch = vec4(-6.5, 11.0, 6.5, 14.5);
uniform vec4 back_porch = vec4(8.7, -12.3, 11.3, -11.0);
// The gandhok (servants' wing) and the covered walkway to it.
uniform vec4 annex = vec4(-34.6, -6.6, -21.4, 9.6);
uniform float annex_eave = 3.5;
uniform vec4 walkway = vec4(-22.0, 0.05, -15.0, 2.95);

bool in_rect(vec2 p, vec4 r) {
	return p.x > r.x && p.x < r.z && p.y > r.y && p.y < r.w;
}

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	bool hidden = false;
	if (in_rect(c.xz, house)) {
		float d = min(house.z - abs(c.x), house.w - abs(c.z));
		hidden = c.y < eave_y + d * pitch_k;
	}
	if (c.y < 4.0 && (in_rect(c.xz, porch) || in_rect(c.xz, back_porch))) {
		hidden = true;
	}
	if (in_rect(c.xz, annex)) {
		float da = min(min(c.x - annex.x, annex.z - c.x), min(c.z - annex.y, annex.w - c.z));
		hidden = hidden || c.y < annex_eave + da * 0.55;
	}
	if (c.y < 3.2 && in_rect(c.xz, walkway)) {
		hidden = true;
	}
	if (hidden) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float edge = 1.0 - abs(UV.x - 0.5) * 2.0;
	float len = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.55, UV.y);
	ALBEDO = tint.rgb * (1.0 + lightning * 3.0);
	ALPHA = alpha * edge * len;
}
