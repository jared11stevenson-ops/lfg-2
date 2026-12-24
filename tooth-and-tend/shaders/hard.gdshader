// Teeth, claws, noses, horns: glossy, rigidly skinned.
shader_type spatial;
render_mode ambient_light_disabled;
global uniform vec3 hemi_sky;
uniform float fade = 0.;
varying vec3 c;
void vertex() { c = pow(COLOR.rgb, vec3(2.2)); }
void fragment() { if (fade > .5) discard; ALBEDO = c; ROUGHNESS = .35; SPECULAR = .5; EMISSION = c * hemi_sky * .7; }
