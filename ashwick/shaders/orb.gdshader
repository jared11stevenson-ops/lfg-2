shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void vertex() { vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); float s = length(MODEL_MATRIX[0].xyz); c.xy += VERTEX.xy * s; POSITION = PROJECTION_MATRIX * c; }
void fragment() { float r = length(UV * 2.0 - 1.0); float a = pow(max(0.0, 1.0 - r), 2.2); a = pow(a, 1.35); ALBEDO = COLOR.rgb * a * 0.85 + vec3(pow(max(0.0, 1.0 - r * 3.4), 2.0)) * 0.3; ALPHA = 1.0; }
