// Ground: world-space blended layers driven by tileable noise.
// pattern 0 forest floor (mud/moss/leaf litter/puddles), 1 flagstones, 2 concrete slabs, 3 cobbles, 4 flesh.
// mask_tex (over mask_rect): R = walkable floor (1) vs off-floor (0), G = trodden path.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/world_common.gdshaderinc"

global uniform vec4 world_moss;
global uniform float world_wet;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D litter_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : hint_default_white, filter_linear, repeat_disable;
uniform vec4 mask_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform int pattern = 0;
uniform vec4 col_mud : source_color = vec4(0.16, 0.13, 0.1, 1.0);
uniform vec4 col_moss : source_color = vec4(0.12, 0.16, 0.08, 1.0);
uniform vec4 col_litter : source_color = vec4(0.28, 0.17, 0.09, 1.0);
uniform vec4 col_stone : source_color = vec4(0.3, 0.29, 0.28, 1.0);
uniform vec4 col_path : source_color = vec4(0.22, 0.18, 0.14, 1.0);
uniform float litter_amt = 0.6;
uniform float moss_amt = 0.5;
uniform float puddle_amt = 0.3;
uniform float pebble_amt = 0.3;
uniform float tile_size = 1.6;
uniform float bump = 1.0;
uniform float offfloor_dark = 0.55;

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wp.xz;
	vec4 nL = texture(noise_tex, p * 0.012);
	vec4 nM = texture(noise_tex, p * 0.07);
	vec4 nH = texture(noise_tex, p * 0.45);
	vec4 lt = texture(litter_tex, p * 0.16);
	vec4 lt2 = texture(litter_tex, p * 0.43 + 0.37);
	vec2 muv = (p - mask_rect.xy) / mask_rect.zw;
	vec4 mk = texture(mask_tex, muv);
	float onfloor = mk.r;
	float path = mk.g;

	vec3 col = col_mud.rgb;
	float hgt = nM.g * 0.5 + nH.b * 0.5;
	float rough = 0.92;
	float wetness = world_wet;
	float puddle = 0.0;

	if (pattern == 0 || pattern == 4) {
		// mud base with variation
		col = col_mud.rgb * (0.65 + 0.7 * nM.g) * (0.85 + 0.3 * nH.b);
		float mossm = smoothstep(0.45, 0.7, nL.r * 0.7 + nM.r * 0.5 - path * 0.6) * moss_amt;
		col = mix(col, col_moss.rgb * (0.6 + 0.8 * nH.g), mossm);
		hgt += mossm * 0.4;
		if (pattern == 0) {
			// leaf litter: small voronoi cells, each a leaf with its own hue
			float lm = smoothstep(0.42, 0.62, nL.g * 0.8 + nM.b * 0.4) * litter_amt * (1.0 - path * 0.8);
			float leaf = smoothstep(0.08, 0.35, lt.r) * smoothstep(0.95, 0.4, lt.b);
			vec3 lc = col_litter.rgb * mix(vec3(0.5, 0.55, 0.6), vec3(1.4, 1.1, 0.8), lt.g);
			col = mix(col, lc, lm * leaf);
			float leaf2 = smoothstep(0.1, 0.35, lt2.r) * smoothstep(0.9, 0.4, lt2.b);
			col = mix(col, lc * 0.7, lm * leaf2 * 0.6);
			hgt += lm * (leaf * 0.3 + leaf2 * 0.2);
		} else {
			// flesh: veins along voronoi edges, glossy membrane
			vec4 vw = texture(noise_tex, p * 0.035);
			vec4 vw2 = texture(noise_tex, p * 0.12);
			float vein = (1.0 - smoothstep(0.0, 0.03, abs(vw.r - 0.5))) * smoothstep(0.4, 0.65, vw2.g);
			float vein2 = (1.0 - smoothstep(0.0, 0.025, abs(vw2.r - 0.5))) * smoothstep(0.5, 0.7, nM.b);
			col = mix(col, col_litter.rgb, vein * 0.7 + vein2 * 0.35);
			hgt = nM.a * 0.6 + nH.g * 0.3 - vein * 0.3;
			wetness = max(wetness, 0.55 + 0.3 * nM.b);
		}
		// pebbles
		float peb = smoothstep(0.55, 0.85, nH.a) * smoothstep(0.55, 0.75, nM.b) * pebble_amt;
		col = mix(col, col_stone.rgb * (0.6 + 0.6 * nH.g), peb);
		hgt += peb * 0.6;
		// puddles in low spots
		puddle = smoothstep(0.62, 0.7, (1.0 - nL.g) * 0.75 + (1.0 - nM.g) * 0.45 - 0.1) * puddle_amt;
	} else if (pattern == 1 || pattern == 2) {
		// flagstones (1) or concrete slabs (2)
		float ts = pattern == 1 ? tile_size : tile_size * 2.2;
		vec2 g = p / ts;
		float row = floor(g.y);
		if (pattern == 1) g.x += mod(row, 2.0) * 0.5 + (hash12(vec2(row, 7.0)) - 0.5) * 0.3;
		vec2 cell = floor(g);
		vec2 f = fract(g);
		float hsh = hash12(cell);
		vec2 e = min(f, 1.0 - f);
		float edge = min(e.x, e.y);
		float jag = (nH.b - 0.5) * (pattern == 1 ? 0.06 : 0.015);
		float mortar = 1.0 - smoothstep(0.015, pattern == 1 ? 0.05 : 0.025, edge + jag);
		vec3 sc = col_stone.rgb * (0.75 + 0.5 * hsh) * (0.75 + 0.45 * nM.g) * (0.85 + 0.3 * nH.b);
		if (pattern == 2) sc *= 0.9 + 0.2 * smoothstep(0.3, 0.9, nL.b);  // stains
		col = mix(sc, col_mud.rgb * 0.5, mortar);
		float crack = (1.0 - smoothstep(0.0, 0.025, nM.a)) * smoothstep(0.55, 0.8, hsh * 0.6 + nL.r * 0.6);
		col *= 1.0 - crack * 0.6;
		hgt = (1.0 - mortar) * (0.6 + 0.4 * nH.b) * (0.9 + 0.2 * hsh) - crack * 0.4;
		// dirt and moss creeping in the joints
		float dirt = smoothstep(0.5, 0.8, nL.g * 0.6 + nM.r * 0.5) * 0.7;
		col = mix(col, col_mud.rgb * (0.7 + 0.5 * nH.g), dirt * (0.3 + mortar * 0.7));
		col = mix(col, col_moss.rgb, mortar * moss_amt * smoothstep(0.4, 0.7, nM.r));
		float lm = litter_amt * smoothstep(0.55, 0.8, nL.g) * smoothstep(0.1, 0.35, lt.r) * smoothstep(0.95, 0.4, lt.b);
		col = mix(col, col_litter.rgb * mix(vec3(0.6), vec3(1.3, 1.1, 0.9), lt.g), lm);
		puddle = smoothstep(0.66, 0.74, (1.0 - nL.g) * 0.7 + (1.0 - nM.g) * 0.4) * puddle_amt;
	} else {
		// cobbles: voronoi cells
		vec4 c2 = texture(noise_tex, p * 0.22);
		float stone = smoothstep(0.03, 0.18, c2.a);
		vec3 sc = col_stone.rgb * (0.7 + 0.6 * c2.b) * (0.8 + 0.4 * nH.g);
		col = mix(col_mud.rgb * 0.6, sc, stone);
		hgt = stone * (0.5 + c2.a);
		col = mix(col, col_moss.rgb, (1.0 - stone) * moss_amt * 0.8);
		float lm = litter_amt * smoothstep(0.5, 0.75, nL.g) * smoothstep(0.1, 0.35, lt.r) * smoothstep(0.95, 0.4, lt.b);
		col = mix(col, col_litter.rgb * mix(vec3(0.6), vec3(1.3, 1.1, 0.9), lt.g), lm);
		puddle = smoothstep(0.64, 0.72, (1.0 - nL.g) * 0.7 + (1.0 - nM.g) * 0.4) * puddle_amt;
	}
	// trodden path: packed earth, fewer details
	vec3 pc = col_path.rgb * (0.7 + 0.5 * nM.g) * (0.85 + 0.3 * nH.b);
	col = mix(col, pc, path * 0.85 * (pattern == 0 ? 1.0 : 0.5));
	// off-floor ground (behind walls / under trees): darker and mossier
	col = mix(col * (1.0 - offfloor_dark * (1.0 - onfloor)), col_moss.rgb * 0.5, (1.0 - onfloor) * 0.4);
	// puddles: dark, mirror-smooth, flat
	puddle *= onfloor;
	col = mix(col, col * 0.25, puddle);
	hgt = mix(hgt, 0.15, puddle);
	rough = mix(0.95 - wetness * 0.45, 0.14, puddle);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.35 + wetness * 0.2, 0.7, puddle);
	NORMAL = bump_from_height(VERTEX, NORMAL, hgt, bump * 0.05 * (1.0 - puddle));
}
