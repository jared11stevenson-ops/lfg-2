shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// Shared by heroes, elites, bosses, props. COLOR.rgb = baked albedo * AO, 1-COLOR.a = emission.
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform float ghost = 0.0;
instance uniform float dissolve = 0.0;
uniform vec3 rim : source_color = vec3(0.35, 0.45, 0.7);
uniform float rim_power = 3.6;
uniform float rim_str = 0.4;
uniform float glow = 2.2;
varying vec3 mp;
float h(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.7))) * 43758.5); }
void vertex() { mp = VERTEX; }
void fragment() {
	float n = h(mp * 24.0);
	if (n < dissolve) discard;
	float em = 1.0 - COLOR.a;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = COLOR.rgb * 1.25 * mix(tint.rgb, vec3(1.0), em);
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
	EMISSION = COLOR.rgb * em * glow + rim * f * rim_str + flash.rgb * flash.a;
	EMISSION += (n < dissolve + 0.12 && dissolve > 0.0) ? vec3(1.6, 0.5, 0.1) : vec3(0.0);
	if (ghost > 0.0) { EMISSION += tint.rgb * (0.25 + f * 1.4) * ghost; if (mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0) < 1.0) discard; }
}
