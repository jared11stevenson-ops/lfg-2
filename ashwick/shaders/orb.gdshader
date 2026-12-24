shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void vertex() { vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); float s = length(MODEL_MATRIX[0].xyz); c.xy += VERTEX.xy * s; POSITION = PROJECTION_MATRIX * c; }
void fragment() { // a small hard bead with a faint halo, so it reads as a thing on the ground and not as a smudge on the lens
	float r = length(UV * 2.0 - 1.0); float core = 1.0 - smoothstep(0.2, 0.3, r); float halo = pow(max(0.0, 1.0 - r), 4.0) * 0.3;
	ALBEDO = min(COLOR.rgb, vec3(1.0)) * (core * 0.75 + halo) + vec3(1.0 - smoothstep(0.0, 0.2, r)) * 0.25; ALPHA = 1.0;
}
