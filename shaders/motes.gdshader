shader_type spatial;
// Dust motes that only show inside the flashlight beam. Billboarded,
// additive, unshaded; brightness from the angle to the beam axis and the
// distance from the camera (view space).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D dot_tex : source_color, filter_linear;
uniform vec3 beam_dir = vec3(0.0, 0.0, -1.0);
uniform float intensity = 1.0;
uniform float cos_outer = 0.86;
uniform float cos_inner = 0.95;

varying float bright;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	vec3 vp = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float d = length(vp);
	float c = dot(vp / max(d, 0.001), normalize(beam_dir));
	bright = smoothstep(cos_outer, cos_inner, c);
	// Too close looks like a bug on the lens; far away the beam is weak.
	bright *= smoothstep(0.35, 1.1, d) * (1.0 - smoothstep(3.5, 7.0, d));
	bright *= COLOR.a;
}

void fragment() {
	float a = texture(dot_tex, UV).r;
	ALBEDO = vec3(1.0, 0.93, 0.8) * a * bright * intensity * 0.9;
}
