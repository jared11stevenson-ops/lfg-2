shader_type spatial;
render_mode ambient_light_disabled;
uniform vec3 iris : source_color;
uniform float fade = 0.;
void fragment() {
	if (fade > .5) discard; float t = UV.y; vec3 c = mix(vec3(.001), iris, smoothstep(.12, .14, t)); c = mix(c, vec3(.03, .012, .004), smoothstep(.30, .40, t)); c = mix(c, vec3(.004, .003, .002), smoothstep(.40, .44, t));
	ALBEDO = c; ROUGHNESS = .12; SPECULAR = .6; EMISSION = c * .75;
}
