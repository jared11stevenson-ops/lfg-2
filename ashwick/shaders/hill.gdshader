shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
#include "res://shaders/hill.gdshaderinc"
void fragment() {
	vec3 c; vec3 nn; float r; float s; face(VERTEX, VIEW_MATRIX, c, nn, r, s); NORMAL = nn; ALBEDO = c; ROUGHNESS = r; SPECULAR = s;
}
