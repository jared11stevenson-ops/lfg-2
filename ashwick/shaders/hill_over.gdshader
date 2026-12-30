shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
#include "res://shaders/hill.gdshaderinc"
void fragment() {
	if (wp.y > 1.2 && hidden_by_hero(wp, CAMERA_POSITION_WORLD, FRAGCOORD.xy, 3.6, 5.0)) discard;
	vec3 c; vec3 nn; float r; float s; face(VERTEX, VIEW_MATRIX, c, nn, r, s); NORMAL = nn; ALBEDO = c; ROUGHNESS = r; SPECULAR = s;
}
