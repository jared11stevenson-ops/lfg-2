shader_type spatial;
// Chitin: baked albedo (alpha = glow mask), ORM and normal, plus thin-film sheen, hit flash, tint and death dissolve.
render_mode cull_back;
uniform sampler2D tex_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap;
uniform sampler2D tex_nrm : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 film_a : source_color = vec3(0.2, 0.9, 0.7);
uniform vec3 film_b : source_color = vec3(0.8, 0.2, 0.9);
uniform float film = 0.35;
uniform vec3 glow_color : source_color = vec3(1.0, 0.7, 0.2);
uniform float glow = 1.5;
uniform vec3 tint : source_color = vec3(1.0);
uniform float hue_mix = 0.0;
uniform vec3 hue_color : source_color = vec3(0.5);
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dissolve_color : source_color = vec3(1.0, 0.45, 0.1);
uniform float rim = 0.5;
uniform float ghost = 0.0;   // screen-door fade when this bug hides the one it is fighting
uniform vec4 edge : source_color = vec4(0.0);
varying vec3 rest;
void vertex() { rest = VERTEX; }
float h31(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void fragment() {
	if (ghost > 0.01) { vec2 g = mod(floor(FRAGCOORD.xy), 4.0); float b = mod(g.x * 2.0 + g.y * 3.0 + floor(g.y * 0.5) * 5.0 + g.x * g.y * 7.0, 16.0) / 16.0; if (b < ghost) discard; }
	vec4 c = texture(tex_col, UV); vec3 orm = texture(tex_orm, UV).rgb;
	NORMAL_MAP = texture(tex_nrm, UV).rgb; NORMAL_MAP_DEPTH = 1.25;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 a = c.rgb * tint;
	a = mix(a, hue_color * dot(a, vec3(0.45, 0.8, 0.35)) * 1.6, hue_mix);
	a = mix(a, mix(film_a, film_b, clamp(fr * 1.6, 0.0, 1.0)) * (0.35 + a), film * orm.b * (0.25 + fr));
	ALBEDO = a; ROUGHNESS = orm.g; METALLIC = orm.b * 0.75; SPECULAR = 0.6;
	AO = orm.r; AO_LIGHT_AFFECT = 0.45;
	vec3 e = glow_color * c.a * glow + mix(film_a, a * 3.0, 0.6) * fr * rim * orm.r * 0.35;
	e += edge.rgb * edge.a * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 1.1;
	e = mix(e, flash.rgb * 1.5, flash.a * (0.07 + 0.45 * fr));
	if (dissolve > 0.001) {
		float n = vn(rest * 9.0) * 0.65 + vn(rest * 31.0) * 0.35;
		float k = n - dissolve * 1.05; if (k < 0.0) discard;
		e += dissolve_color * smoothstep(0.09, 0.0, k) * 6.0;
	}
	EMISSION = e;
}
