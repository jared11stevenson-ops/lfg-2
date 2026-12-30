shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// A handful of triangles that beat their wings.
void vertex() { float k = abs(VERTEX.x); VERTEX.y += k * sin(TIME * 24.0 + float(INSTANCE_ID) * 1.7) * 1.1; }
void fragment() { ALBEDO = vec3(0.018, 0.018, 0.026); ROUGHNESS = 0.9; }
