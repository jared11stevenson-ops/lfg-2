shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void vertex() { POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.) + vec4(VERTEX.xy * length(MODEL_MATRIX[0].xyz), 0., 0.)); }
void fragment() { float r = length(UV * 2. - 1.); ALBEDO = COLOR.rgb; ALPHA = COLOR.a * smoothstep(1., .3, r); }
