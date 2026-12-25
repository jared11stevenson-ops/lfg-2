shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
// UV2.x = 100 + layer means painted kit textures, built by tools/cast/world.py.
// Buildings, props, trees, rocks, undergrowth. UV2.x = material, or -1 foliage card, -2 scanned texture. UV2.y = grain direction, or sway for cards.
#include "res://shaders/surface.gdshaderinc"
uniform sampler2DArray kit : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray kitn : filter_linear_mipmap, repeat_enable, hint_normal;
uniform sampler2D leaf : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D scan : source_color, filter_linear_mipmap;
instance uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 hue : source_color = vec3(1.0);
uniform float dull = 0.0; // 0 own colour, 1 grey (then hue)
uniform float occlude = 0.0;
uniform float stump = 1.2; // what is left standing when the rest fades
uniform float sway = 0.0;
uniform float moss = 0.0;
varying vec3 op; varying vec3 on; varying vec3 wp; varying flat int id; varying flat int ori; varying float up; varying float vary;
void vertex() {
	id = int(round(UV2.x)); ori = int(round(UV2.y)); op = VERTEX; on = NORMAL; vec3 o = MODEL_MATRIX[3].xyz;
	if (sway > 0.0) {
		float t = fx_time * 1.1 + o.x * 0.3 + o.z * 0.2; float k = id == -1 || id >= 100 ? UV2.y * sway : VERTEX.y * VERTEX.y * sway * 0.006;
		VERTEX += vec3(sin(t + VERTEX.y) , sin(t * 1.7 + VERTEX.x * 2.0) * 0.4, cos(t * 0.8 + VERTEX.x)) * k * 0.22 * gust(o.xz);
		vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 a = w0 - player_pos; float d = length(a.xz); if ((id == -1 || id == 120 || id == 119) && VERTEX.y < 1.4) VERTEX.xz += normalize(a.xz + vec2(0.001)) * max(0.0, 1.0 - d) * 0.35 * UV2.y; // undergrowth parts round the hero
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; up = normalize(mat3(MODEL_MATRIX) * NORMAL).y; vec3 o2 = MODEL_MATRIX[3].xyz; vary = fract(sin(dot(o2.xz, vec2(12.99, 78.23))) * 43758.5);
}
void fragment() {
	if (occlude > 0.5 && wp.y > stump && (stump < 1.0 || distance(wp, player_pos) > 2.0) && hidden_by_hero(wp, CAMERA_POSITION_WORLD, FRAGCOORD.xy, 2.7, 3.7)) discard;
	float em = clamp(1.0 - COLOR.a, 0.0, 1.0); vec3 c; float rough = 0.95; float sp = 0.08; vec3 nn = NORMAL; vec3 add = vec3(0.0);
	if (id >= 100) {
		float l = float(id - 100); vec4 t = texture(kit, vec3(UV, l)); bool leafy = id == 111 || (id >= 116 && id <= 121); vec3 face = FRONT_FACING ? NORMAL : -NORMAL;
		if (leafy) {
			float lod = textureQueryLod(kit, UV).x; if (id != 120 && t.a * (1.0 + max(0.0, lod) * 0.35) < 0.45) discard;
			c = t.rgb * COLOR.rgb * (0.80 + 0.40 * vary); c *= mix(0.45, 1.05, smoothstep(0.0, 0.7, op.y)); c = mix(c, c * vec3(1.2, 1.02, 0.68), smoothstep(0.55, 1.0, vary) * 0.5); nn = normalize(mix(face, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.45)); BACKLIGHT = c * vec3(0.7, 0.72, 0.5); rough = 0.75; sp = 0.12;
		} else {
			c = t.rgb * COLOR.rgb; nn = face; float g = dot(t.rgb, vec3(0.33));
			if (id < 116 && id != 112) {
				vec3 q = texture(kitn, vec3(UV, l)).xyz * 2.0 - 1.0; vec3 p1 = dFdx(VERTEX); vec3 p2 = dFdy(VERTEX); vec2 u1 = dFdx(UV); vec2 u2 = dFdy(UV); vec3 a2 = cross(p2, nn); vec3 a1 = cross(nn, p1); vec3 T = a2 * u1.x + a1 * u2.x; vec3 B = a2 * u1.y + a1 * u2.y; float mx = max(dot(T, T), dot(B, B)); if (mx > 1e-12) nn = normalize(mat3(T * inversesqrt(mx), -B * inversesqrt(mx), nn) * vec3(q.xy * 1.3, max(0.2, q.z)));
			}
			rough = 0.9; sp = 0.15; if (id == 108 || id == 110) { rough = 0.5; sp = 0.6; add = sheen(nn, VIEW, INV_VIEW_MATRIX, 0.5) * (0.05 + c); } else if (id == 125 || id == 126 || id == 129) { rough = 0.4; sp = 0.8; add = sheen(nn, VIEW, INV_VIEW_MATRIX, 0.35) * (0.06 + c * 1.5) * (0.6 + g); }
			c = mix(c, vec3(0.10, 0.13, 0.055) * (0.4 + g * 2.0), max(moss, id == 123 ? 0.6 : (id == 105 ? 0.25 : 0.0)) * (1.0 - em) * smoothstep(0.5, 0.9, up + (g - 0.4) * 0.8));
			c *= mix(0.55, 1.0, smoothstep(0.0, 0.8, wp.y + (g - 0.4))); if (em > 0.0) { c = t.rgb * COLOR.rgb; add += t.rgb * COLOR.rgb * em * 1.5; }
		}
	} else if (id == -1) {
		vec4 t = texture(leaf, UV); float lod = textureQueryLod(leaf, UV).x; if (t.a * (1.0 + max(0.0, lod) * 0.35) < 0.45) discard;
		c = t.rgb * COLOR.rgb; nn = FRONT_FACING ? NORMAL : -NORMAL; c *= mix(0.42, 1.06, smoothstep(0.0, 0.75, op.y)) * (0.78 + 0.44 * vary); c = mix(c, c * vec3(1.16, 1.0, 0.72), smoothstep(0.6, 1.0, vary) * 0.5); BACKLIGHT = c * vec3(0.6, 0.62, 0.45); nn = normalize(mix(nn, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.45)); rough = 0.72; sp = 0.18;
	} else if (id == -2) {
		c = texture(scan, UV).rgb * COLOR.rgb; float l = dot(c, vec3(0.33)); nn = bump(VERTEX, nn, l * 0.05); rough = 0.88; sp = 0.2;
		c = mix(c, vec3(0.16, 0.2, 0.09) * (0.3 + l * 2.2), moss * smoothstep(0.45, 0.8, up + l * 0.4));
	} else {
		vec3 s = surf(op, on, id, ori); float k = 1.0 + (s.r - 0.5) * 2.0 * GAIN[id]; c = COLOR.rgb * 1.3 * mix(k, 1.0, em); rough = s.b; if (em < 0.5) nn = bump(VERTEX, nn, s.g * DEEP[id]);
		if (id == 3) { sp = 0.8; add = sheen(nn, VIEW, INV_VIEW_MATRIX, s.b) * (0.08 + COLOR.rgb * 1.4) * k; }
		c = mix(c, vec3(0.12, 0.15, 0.07) * k, moss * (1.0 - em) * smoothstep(0.5, 0.95, up + (s.r - 0.5)) * step(5.5, float(id)));
		c *= mix(0.6, 1.0, smoothstep(0.0, 0.7, wp.y + (s.r - 0.5) * 0.8)); // damp at the foot
	}
	c = mix(c, vec3(dot(c, vec3(0.4, 0.45, 0.15))), dull * (1.0 - em)) * mix(tint.rgb * hue, vec3(1.0), em);
	float soak = wet * smoothstep(0.1, 0.9, up) * (1.0 - em); c *= 1.0 - 0.12 * soak; rough = mix(rough, 0.55, soak * 0.7); sp = mix(sp, 0.35, soak);
	NORMAL = nn; ALBEDO = c * mix(cloud_shade(wp.xz), 1.0, em); ROUGHNESS = rough; SPECULAR = sp; EMISSION = clamp((id >= 100 ? vec3(0.0) : COLOR.rgb * em * 2.2) + add, vec3(0.0), vec3(6.0));
}
