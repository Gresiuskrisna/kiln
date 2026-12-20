shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The black of Sumirah's mouth. Its lower edge (UV.y = 1) follows her jaw
// down when she screams; the upper edge stays under her teeth.

uniform float drop = 0.0;

void vertex() {
	VERTEX.y -= drop * UV.y;
	VERTEX.z -= drop * 0.15 * UV.y;
}

void fragment() {
	ALBEDO = vec3(0.0);
}
