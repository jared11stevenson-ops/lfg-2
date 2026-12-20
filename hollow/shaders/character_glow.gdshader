shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform float energy = 3.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha_mul = 1.0;
void fragment() {
	ALBEDO = COLOR.rgb * tint.rgb * energy;
}
