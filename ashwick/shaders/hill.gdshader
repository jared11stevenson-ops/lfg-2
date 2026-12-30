shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
#include "res://shaders/hill.gdshaderinc"
void fragment() {
	vec3 c; vec3 nn; float r; float s; float o; vec3 e; face(VERTEX, VIEW_MATRIX, c, nn, r, s, o, e); AO = o; AO_LIGHT_AFFECT = 0.2; EMISSION = e; vec3 dn = fwidth(nn); r = min(1.0, sqrt(r * r + min(dot(dn, dn), 0.4))); NORMAL = nn; ALBEDO = c; ROUGHNESS = r; SPECULAR = s;
}
