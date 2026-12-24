// Each instance drifts and wraps inside a box, entirely on the GPU.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform vec3 col = vec3(1.); uniform vec2 vel; uniform float size = .05;
varying float a;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz, p = o; p.x += TIME * vel.x + sin(TIME * .9 + o.z * 3.) * .5; p.y += TIME * vel.y + sin(TIME * 1.3 + o.x) * .25;
	p = vec3(mod(p.x, 36.) - 18., mod(p.y, 12.) - .2, mod(p.z, 26.) - 19.); a = .45 + .55 * sin(TIME * 3. + o.x * 9.);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.) + vec4(VERTEX.xy * size * (.6 + .8 * fract(o.x * 7.)), 0., 0.));
}
void fragment() { float k = smoothstep(1., .2, length(UV * 2. - 1.)); ALBEDO = col; ALPHA = k * max(a, 0.) * .85; }
