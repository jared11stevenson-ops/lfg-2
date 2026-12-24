shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, ambient_light_disabled;
global uniform vec3 hemi_sky;
global uniform vec3 hemi_ground;
uniform vec3 col_a : source_color; uniform vec3 col_b : source_color;
varying vec3 c;
void vertex() {
	float h = pow(COLOR.r, 2.2); vec2 p = MODEL_MATRIX[3].xz;
	float g = sin(TIME * 1.7 + p.x * .35 + p.y * .2) + .5 * sin(TIME * 3.9 + p.x * 1.3);
	VERTEX.x += g * .05 * h * h; VERTEX.z += g * .02 * h * h; NORMAL = vec3(0., 1., 0.);
	c = mix(col_a * .7, mix(col_a, col_b, .35 + .65 * (.5 + .5 * sin(p.x * .5 + sin(p.y * .7) * 2.))), h);
}
void fragment() { NORMAL = normalize((VIEW_MATRIX * vec4(0., 1., 0., 0.)).xyz); ALBEDO = c; ROUGHNESS = 1.; EMISSION = c * hemi_sky; }
