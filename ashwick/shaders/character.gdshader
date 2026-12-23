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
uniform float occlude = 0.0;
uniform float grain = 0.16;
global uniform vec3 player_pos;
varying vec3 mp; varying vec3 wp;
float h(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.7))) * 43758.5); }
float sn(vec3 p) { // smooth value noise: weave, scuffs and wood grain without textures
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { mp = VERTEX; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (occlude > 0.5 && wp.y > 1.2 && distance(wp, player_pos) > 3.0) { // dither away roofs and rocks that hide the hero
		vec3 c = CAMERA_POSITION_WORLD; vec3 d = player_pos + vec3(0.0, 1.0, 0.0) - c; float t = dot(wp - c, d) / dot(d, d);
		if (t < 0.97) { float r = length(wp - (c + d * t)); float a = smoothstep(1.6, 4.6, r + max(0.0, t - 0.75) * 9.0); ivec2 q = ivec2(FRAGCOORD.xy) % 2; float th = float(q.x * 2 + q.y * 3 - q.x * q.y * 4) * 0.25 + 0.12; if (a < th) discard; }
	}
	float n = h(mp * 24.0);
	float gr = 1.0 + (sn(mp * vec3(38.0, 14.0, 38.0)) * 0.6 + sn(mp * 7.0) * 0.7 - 0.65) * grain * 2.0;
	if (n < dissolve) discard;
	float em = 1.0 - COLOR.a;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = COLOR.rgb * 1.25 * gr * mix(tint.rgb, vec3(1.0), em);
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
	EMISSION = COLOR.rgb * em * glow + rim * f * rim_str + flash.rgb * flash.a;
	EMISSION += (n < dissolve + 0.12 && dissolve > 0.0) ? vec3(1.6, 0.5, 0.1) : vec3(0.0);
	if (ghost > 0.0) { EMISSION += tint.rgb * (0.25 + f * 1.4) * ghost; if (mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0) < 1.0) discard; }
}
