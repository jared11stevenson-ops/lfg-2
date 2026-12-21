shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// ASHWICK character surface, v0.95 "Ashen" look: a hand-painted, softly banded stylised shader for a whole rig.
// Vertex colour = baked painted albedo (per-zone vertical gradient, top-edge highlights, cavity), COLOR.a = gloss,
// UV.x = material zone, UV.y = baked cavity (<.5 convex edge, >.5 crease).
// Lighting: 3 soft bands (lit / half / core shadow) with a warm key and cool shadow fill, a cool fresnel rim,
// a sharp stylised highlight band on metal only. No per-pixel noise or bump: cheaper than the round-4 shader.
// "detail" (quality) only scales a single low-frequency brush-value pass and the painted edge accents.

uniform vec4 tint : source_color = vec4(1.0);
uniform float metal = 0.0;
uniform float wrap = 0.55;
uniform float gloss_mul = 1.0;
uniform float rough_base = 0.88;
uniform vec4 rim_color : source_color = vec4(0.46, 0.62, 0.72, 1.0);
uniform float rim_strength = 0.45;
uniform float rim_power = 3.2;
uniform float alpha_mul = 1.0;
uniform float ghost_glow = 0.0;
uniform vec4 flash : source_color = vec4(0.0);
// hero readability: cool moon rim biased to upper edges + soft fill from the camera side
uniform vec4 moon_rim : source_color = vec4(0.52, 0.68, 0.86, 1.0);
uniform float moon_rim_strength = 0.22;
uniform float cam_fill = 0.0;
uniform float back_light = 0.6;
uniform float rim_width = 2.4;
uniform vec4 lift : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float detail = 1.0;          // 0 = flat (low quality), 1 = full painted accents
uniform float detail_far = 9.0;      // metres: brush value variation fades out by here
uniform int debug_zone = 0;
// Ashen palette: overall desaturation, extra on skin, cool shadow fill and band softness
uniform float sat = 0.84;
uniform float skin_sat = 0.62;
uniform vec4 shadow_tint : source_color = vec4(0.36, 0.48, 0.52, 1.0);
uniform float band_soft = 0.09;
varying float v_gloss;
varying flat float v_zone;
varying float v_cav;
varying vec3 v_op;
varying float v_metal;
varying float v_band;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float vnoise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	v_gloss = COLOR.a;
	v_zone = floor(UV.x * 8.0);
	v_cav = UV.y;
	v_op = CUSTOM0.w > 0.5 ? CUSTOM0.xyz : VERTEX;
}

void fragment() {
	vec3 c = COLOR.rgb * tint.rgb;
	float g = clamp(v_gloss * gloss_mul, 0.0, 1.0);
	int z = int(v_zone + 0.5);
	float dist = -VERTEX.z;
	float fade = detail * (1.0 - smoothstep(detail_far * 0.45, detail_far, dist));
	float cav = v_cav;
	float edge = clamp((0.5 - cav) * 2.0, 0.0, 1.0);     // convex
	float crease = clamp((cav - 0.5) * 2.0, 0.0, 1.0);   // concave
	// palette: muted, never plastic. Skin loses most of its orange-pink.
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float s = (z == 0) ? skin_sat : sat;
	c = mix(vec3(lum), c, s);
	if (z == 0) c *= vec3(0.98, 0.95, 0.93);
	c *= 1.0 / (1.0 + 0.45 * lum);            // painted value range: whites settle to bone, never glare
	// one low-frequency "brush" value pass (big soft patches, never pores or weave); skipped on Low
	float brush = 0.0;
	if (fade > 0.01) brush = (vnoise(v_op * 7.0) - 0.5) * fade;
	float met = 0.0;
	float spec = 0.0;
	float paint_edge = 0.25;
	if (z == 1) {            // cloth: soft, matte, folds read through the bake
		c *= 1.0 + brush * 0.16;
		paint_edge = 0.18;
	} else if (z == 2) {     // leather: rubbed bright on edges
		c *= 1.0 + brush * 0.14;
		paint_edge = 0.4;
	} else if (z == 3) {     // metal: dark body, strong painted edge, dirty recesses
		c *= 0.64 + brush * 0.12;     // dark metal body: the painted edge and the highlight band carry it
		paint_edge = 0.9;
		met = 1.0; spec = 1.0;
	} else if (z == 4) {     // hair/fur: chunky locks, darker partings come from the bake
		c *= 1.0 + brush * 0.1;
		paint_edge = 0.32;
	} else if (z == 5) {     // bone/horn: keep near-white albedo from blowing out
		c *= 0.8 + brush * 0.1;
		paint_edge = 0.3;
	} else if (z == 6) {     // smooth: eyes, glints, wet (the glint is modelled; no highlight band on beads)
		paint_edge = 0.0;
	} else if (z == 7) {     // wood/stone
		c *= 1.0 + brush * 0.16;
		paint_edge = 0.3;
	} else {                 // skin
		c *= 1.0 + brush * 0.06;
		paint_edge = 0.14;
	}
	// painted edge highlight (convex, mostly top-facing) + cool cavity darkening
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float up = clamp(wn.y * 0.6 + 0.55, 0.0, 1.0);
	c = mix(c, c * 1.45 + vec3(0.025, 0.022, 0.018), edge * paint_edge * (0.5 + 0.5 * up) * (0.4 + 0.6 * detail));
	c = mix(c, c * vec3(0.55, 0.6, 0.64), crease * 0.32);
	if (debug_zone == 1) {
		vec3 zc[8] = {vec3(0.9, 0.6, 0.5), vec3(0.2, 0.4, 0.9), vec3(0.5, 0.3, 0.1), vec3(0.8, 0.8, 0.85), vec3(0.9, 0.85, 0.1), vec3(1.0, 1.0, 0.9), vec3(0.1, 0.9, 0.9), vec3(0.2, 0.7, 0.2)};
		c = zc[clamp(z, 0, 7)];
	}
	v_metal = max(met, metal * g);
	v_band = max(spec, metal * g) * (0.5 + 0.5 * g);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = smoothstep(0.08, 0.6, pow(1.0 - ndv, rim_power));      // painted rim: a soft band, not a glow
	float frim = smoothstep(0.1, 0.65, pow(1.0 - ndv, rim_width));
	float clum = dot(c, vec3(0.6));
	float glint = (z == 6) ? smoothstep(0.6, 0.85, clum) * 0.25 : 0.0;  // eye glints stay bright in shadow
	EMISSION = rim_color.rgb * fres * rim_strength * (0.3 + 0.7 * clum)
		+ moon_rim.rgb * frim * up * moon_rim_strength * (0.5 + 0.5 * clum)
		+ c * (ghost_glow + 0.04 + cam_fill * (0.35 + 0.65 * ndv) * (0.6 + 0.4 * up) + glint)
		+ c * shadow_tint.rgb * 0.06 * (1.0 - up)
		+ lift.rgb * (0.45 + 0.55 * up) * (0.6 + 0.4 * ndv)
		+ flash.rgb * flash.a;
#ifdef GHOST
	ALPHA = alpha_mul * (0.35 + 0.65 * fres);
#endif
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wl = (ndl + wrap * 0.5) / (1.0 + wrap * 0.5);
	// three soft bands: core shadow / half-tone / lit
	float b1 = smoothstep(-band_soft, band_soft, wl);
	float b2 = smoothstep(0.5 - band_soft, 0.5 + band_soft, wl);
	float w = b1 * 0.5 + b2 * 0.36;
	vec3 lc = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += lc * w;
	// shadow side keeps a little of the light, pushed cool (blue-green): coloured shadows, not black
	DIFFUSE_LIGHT += lc * shadow_tint.rgb * 0.22 * (1.0 - b1) * clamp(ndl + 0.9, 0.0, 1.0);
	// warm terminator line where the bands meet (painterly)
	DIFFUSE_LIGHT += lc * vec3(0.07, 0.035, 0.015) * b1 * (1.0 - b2);
	// stylised highlight band: metal (sharp) and eyes only
	if (v_band > 0.0) {
		vec3 h = normalize(VIEW + LIGHT);
		float nh = dot(NORMAL, h);
		float band = smoothstep(0.86, 0.9, nh) * b1;
		float soft = smoothstep(0.55, 0.9, nh) * 0.18 * b1;
		vec3 sc = mix(vec3(1.0), ALBEDO * 1.4 + 0.25, v_metal * 0.6);
		SPECULAR_LIGHT += lc * sc * (band * 0.9 + soft) * v_band;
	}
	// back/edge light from lanterns behind: silhouettes catch a warm line
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float back = smoothstep(0.55, 0.85, 1.0 - ndv) * clamp(dot(-VIEW, LIGHT) + 0.3, 0.0, 1.0);
	DIFFUSE_LIGHT += lc * back * back_light * 0.8;
}
