shader_type spatial;
// A titan's hide. UV2 says which leg a point belongs to; `leg` holds how whole each one is. The rest is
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
uniform float leg[7];      // 0 is the body, then L1 R1 L2 R2 L3 R3: 1 whole, 0 broken
uniform int mark = 0;      // the one you are facing
uniform float near = 0.4;  // anything between the camera and your bug thins out, so a leg never hides the fight
uniform float dark = 0.0;  // lights out: only what glows is seen
varying vec3 rest;
void vertex() { rest = VERTEX; }
float h31(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void fragment() {
	float gone = smoothstep(near, near - 1.4, -VERTEX.z); if (gone > 0.0) { vec2 fc = floor(FRAGCOORD.xy); if (fract(52.9829189 * fract(dot(fc, vec2(0.06711056, 0.00583715)))) < gone * 0.92) discard; }
	if (ghost > 0.01) { vec2 g = mod(floor(FRAGCOORD.xy), 4.0); float b = mod(g.x * 2.0 + g.y * 3.0 + floor(g.y * 0.5) * 5.0 + g.x * g.y * 7.0, 16.0) / 16.0; if (b < ghost) discard; }
	vec4 c = texture(tex_col, UV); vec3 orm = texture(tex_orm, UV).rgb;
	NORMAL_MAP = texture(tex_nrm, UV).rgb; NORMAL_MAP_DEPTH = 1.25;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 a = c.rgb * tint;
	a = mix(a, hue_color * dot(a, vec3(0.45, 0.8, 0.35)) * 1.6, hue_mix);
	a = mix(a, mix(film_a, film_b, clamp(fr * 1.6, 0.0, 1.0)) * (0.35 + a), film * orm.b * (0.25 + fr));
	ALBEDO = a; ROUGHNESS = orm.g; METALLIC = orm.b * 0.75; SPECULAR = 0.6;
	AO = orm.r; AO_LIGHT_AFFECT = 0.45;
	int id = clamp(int(UV2.x * 8.0), 0, 6); float hp = leg[id]; float beat = 0.5 + 0.5 * sin(TIME * mix(13.0, 3.0, hp));
	float lit = id == 0 ? 0.55 + 0.12 * sin(TIME * 1.7) : (hp <= 0.0 ? 0.0 : (id == mark ? 1.15 : 0.45) * (0.75 + 0.5 * beat * (1.4 - hp)));
	if (id > 0 && hp <= 0.0) { ALBEDO *= 0.38; ROUGHNESS = 0.9; }
	ALBEDO *= 1.0 - 0.7 * dark; c.a *= lit;
	vec3 e = glow_color * c.a * glow * (1.0 + dark) + mix(film_a, a * 3.0, 0.6) * fr * rim * orm.r * 0.35 * (1.0 - 0.6 * dark);
	e += edge.rgb * edge.a * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 1.1;
	e = mix(e, flash.rgb * 1.5, flash.a * (0.07 + 0.45 * fr));
	if (dissolve > 0.001) {
		float n = vn(rest * 9.0) * 0.65 + vn(rest * 31.0) * 0.35;
		float k = n - dissolve * 1.05; if (k < 0.0) discard;
		e += dissolve_color * smoothstep(0.09, 0.0, k) * 6.0;
	}
	EMISSION = e;
}
