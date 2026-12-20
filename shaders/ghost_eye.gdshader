shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The glow round one of Sumirah's eyes: a soft white point that always faces
// the camera, drawn a little towards it so her own face does not cut it,
// kept a few pixels wide even far down a corridor, and gone when she looks
// away.

uniform vec4 color : source_color = vec4(0.9, 0.94, 1.0, 1.0);
uniform float intensity = 1.0;
// World size of the glow near to, and how much it grows per metre away.
uniform float base_size = 0.062;
uniform float grow = 0.01;
uniform float pull = 0.045;

varying float facing;

void vertex() {
	vec3 c = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = length(c);
	vec3 fwd = normalize((MODEL_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - NODE_POSITION_WORLD);
	facing = smoothstep(-0.1, 0.35, dot(fwd, to_cam));
	c -= c / max(d, 0.001) * min(pull, d * 0.5);
	POSITION = PROJECTION_MATRIX * vec4(c + vec3(VERTEX.xy * (base_size + grow * d), 0.0), 1.0);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.0, 0.3, r);
	float halo = pow(max(0.0, 1.0 - r), 3.0);
	ALBEDO = color.rgb * intensity;
	ALPHA = clamp((core + halo * 0.6) * facing, 0.0, 1.0);
}
