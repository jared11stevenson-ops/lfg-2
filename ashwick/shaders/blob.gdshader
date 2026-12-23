shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
varying float k; // cheap contact shadow: shares the crowd's transforms
void vertex() { k = 1.0 - INSTANCE_CUSTOM.w; vec3 o = MODEL_MATRIX[3].xyz; k *= 1.0 - clamp(o.y * 0.25, 0.0, 0.8); float s = length(MODEL_MATRIX[0].xyz); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(o.x + VERTEX.x * s, 0.05, o.z + VERTEX.z * s, 1.0); }
void fragment() { ALBEDO = vec3(0.0); float r = length(UV * 2.0 - 1.0); ALPHA = 0.85 * k * (1.0 - smoothstep(0.25, 1.0, r)); }
