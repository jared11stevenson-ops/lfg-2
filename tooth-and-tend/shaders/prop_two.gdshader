// Vertex-coloured scenery. Colours are stored sRGB; the two hemisphere globals stand in for sky light.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, ambient_light_disabled;
global uniform vec3 hemi_sky;
global uniform vec3 hemi_ground;
varying vec3 c;
varying float up;
void vertex() { c = pow(COLOR.rgb, vec3(2.2)); up = normalize(mat3(MODEL_MATRIX) * NORMAL).y * .5 + .5; }
void fragment() { ALBEDO = c; ROUGHNESS = 1.; EMISSION = c * mix(hemi_ground, hemi_sky, up); }
