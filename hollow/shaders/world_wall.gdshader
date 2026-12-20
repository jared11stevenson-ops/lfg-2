// Walls, cliffs and ceilings: triplanar. style 0 rock strata, 1 brick/ashlar, 2 concrete panels, 3 flesh.
// Moss/roots on upward faces and the top band, damp streaks running down, dark contact band at the floor.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/world_common.gdshaderinc"

global uniform vec4 world_moss;
global uniform float world_wet;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform int style = 0;
uniform vec4 col_a : source_color = vec4(0.25, 0.24, 0.22, 1.0);
uniform vec4 col_b : source_color = vec4(0.12, 0.11, 0.1, 1.0);
uniform vec4 col_vein : source_color = vec4(0.5, 0.08, 0.1, 1.0);
uniform float moss_amt = 0.6;
uniform float wall_h = 5.0;
uniform float brick_w = 0.9;
uniform float brick_h = 0.42;
uniform float bump = 1.0;
uniform float glow = 0.0;

varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = wnrm;
	if (!FRONT_FACING) n = -n;
	vec3 bw = tri_weights(n);
	vec4 nL = triplanar(noise_tex, wpos * 0.03, bw);
	vec4 nM = triplanar(noise_tex, wpos * 0.13, bw);
	vec4 nH = triplanar(noise_tex, wpos * 0.6, bw);
	float y = wpos.y;
	vec3 col; float hgt; float rough = 0.9; float wet = world_wet;
	// horizontal coordinate along the wall face
	float u = (bw.x > bw.z) ? wpos.z : wpos.x;
	if (style == 0) {
		float warp = (nL.r - 0.5) * 2.5 + (nM.g - 0.5) * 0.6;
		float strata = sin((y + warp) * 3.1) * 0.5 + 0.5;
		float band = smoothstep(0.2, 0.8, strata);
		col = mix(col_b.rgb, col_a.rgb, band * 0.6 + nM.g * 0.5) * (0.8 + 0.4 * nH.b);
		float crack = 1.0 - smoothstep(0.0, 0.06, nM.a);
		col *= 1.0 - crack * 0.55;
		hgt = band * 0.4 + nM.g * 0.35 + nH.b * 0.25 - crack * 0.5;
	} else if (style == 1 || style == 2) {
		float bwid = style == 1 ? brick_w : 2.4;
		float bhei = style == 1 ? brick_h : 1.6;
		vec2 g = vec2(u / bwid, y / bhei);
		if (n.y > 0.7 || n.y < -0.7) g = wpos.xz / vec2(bwid, bwid * 0.8);
		float row = floor(g.y);
		g.x += mod(row, 2.0) * 0.5;
		vec2 cell = floor(g);
		vec2 f = fract(g);
		float hsh = hash12(cell + 3.0);
		vec2 e = min(f, 1.0 - f) * vec2(bwid, bhei);
		float edge = min(e.x, e.y);
		float jag = (nH.b - 0.5) * (style == 1 ? 0.05 : 0.01);
		float mortar = 1.0 - smoothstep(0.015, style == 1 ? 0.05 : 0.022, edge + jag);
		vec3 bc = mix(col_b.rgb, col_a.rgb, 0.35 + 0.65 * hsh) * (0.75 + 0.45 * nM.g) * (0.85 + 0.3 * nH.b);
		float crumble = smoothstep(0.6, 0.8, nL.g + (hsh - 0.5) * 0.3) * (style == 1 ? 1.0 : 0.3);
		col = mix(bc, col_b.rgb * 0.45, max(mortar, crumble * 0.6));
		hgt = (1.0 - mortar) * (0.7 + 0.3 * nH.b) - crumble * 0.4;
		if (style == 2) {
			// rust/water stains running down from seams
			float streak = smoothstep(0.55, 0.85, texture(noise_tex, vec2(u * 0.35, y * 0.02)).g) * smoothstep(0.0, wall_h, y);
			col = mix(col, col * vec3(0.55, 0.45, 0.35), streak * 0.8);
		}
	} else {
		// flesh: folds, veins, wet membrane, faint pulse
		float fold = sin(y * 2.0 + (nL.r - 0.5) * 6.0 + u * 0.3) * 0.5 + 0.5;
		// veins: ridges of smooth noise (thin where the noise crosses its midpoint), masked so they branch and fade
		vec4 vw = triplanar(noise_tex, wpos * 0.05, bw);
		vec4 vw2 = triplanar(noise_tex, wpos * 0.16, bw);
		float vein = (1.0 - smoothstep(0.0, 0.035, abs(vw.r - 0.5))) * smoothstep(0.4, 0.65, vw2.g);
		float vein2 = (1.0 - smoothstep(0.0, 0.03, abs(vw2.r - 0.5))) * smoothstep(0.5, 0.7, nM.b);
		col = mix(col_b.rgb, col_a.rgb, fold * 0.5 + nM.g * 0.5) * (0.7 + 0.5 * nH.b);
		col = mix(col, col_vein.rgb * 0.8, vein * 0.7 + vein2 * 0.35);
		hgt = fold * 0.6 + nM.g * 0.4 + vein * 0.25;
		wet = max(wet, 0.45);
		rough = 0.75;
		float pul = 0.5 + 0.5 * sin(TIME * 1.8 + y * 0.8 + u * 0.15);
		EMISSION = col_vein.rgb * vein * pul * glow;
	}
	// damp streaks from above
	float st = smoothstep(0.6, 0.9, texture(noise_tex, vec2(u * 0.2, y * 0.015 + 0.3)).r) * (1.0 - abs(n.y));
	col *= 1.0 - st * 0.35;
	wet = clamp(wet + st * 0.4, 0.0, 1.0);
	// moss on up-facing and the top band, roots/grime at the bottom
	float top = smoothstep(wall_h * 0.55, wall_h, y + (nM.r - 0.5) * 2.0);
	float m = clamp(max(smoothstep(0.35, 0.8, n.y), top * 0.8) * moss_amt * smoothstep(0.3, 0.6, nM.g + nH.b * 0.3), 0.0, 1.0);
	col = mix(col, world_moss.rgb * (0.6 + 0.7 * nH.g), m * world_moss.a);
	hgt += m * 0.3;
	float ao = mix(0.35, 1.0, smoothstep(0.0, 1.2, y + (nM.g - 0.5) * 0.4));
	col *= ao;
	ALBEDO = col;
	ROUGHNESS = mix(rough, 0.25, wet * 0.75 * (1.0 - m));
	SPECULAR = 0.3 + wet * 0.2;
	NORMAL = bump_from_height(VERTEX, NORMAL, hgt, bump * 0.045);
}
