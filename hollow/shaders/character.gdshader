shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// ASHWICK character surface (round 4): one material for a whole rig. Vertex colour = baked albedo/AO, COLOR.a = gloss,
// UV.x = material zone, UV.y = baked cavity (<.5 convex edge, >.5 crease). Each zone gets cheap procedural detail
// in rest-pose object space (CUSTOM0 on merged skinned rigs, VERTEX otherwise) and a screen-derivative bump
// (no tangents, no textures): skin pores + warm scatter, woven cloth + fuzz, leather grain + creases,
// brushed metal + edge wear, hair/fur strands, bone/horn ridges, smooth (eyes, wet), wood grain.

uniform vec4 tint : source_color = vec4(1.0);
uniform float metal = 0.0;
uniform float wrap = 0.55;
uniform float gloss_mul = 1.0;
uniform float rough_base = 0.88;
uniform vec4 rim_color : source_color = vec4(0.52, 0.6, 0.78, 1.0);
uniform float rim_strength = 0.45;
uniform float rim_power = 3.2;
uniform float alpha_mul = 1.0;
uniform float ghost_glow = 0.0;
uniform vec4 flash : source_color = vec4(0.0);
// hero readability: cool moon rim biased to upper edges + soft fill from the camera side
uniform vec4 moon_rim : source_color = vec4(0.55, 0.68, 1.0, 1.0);
uniform float moon_rim_strength = 0.22;
uniform float cam_fill = 0.0;
uniform float back_light = 0.6;
uniform float rim_width = 2.4;
uniform vec4 lift : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float detail = 1.0;          // 0 = flat (low quality), 1 = full procedural detail
uniform float detail_far = 9.0;      // metres: bump fades out by here
uniform int debug_zone = 0;
varying float v_gloss;
varying flat float v_zone;
varying float v_cav;
varying vec3 v_op;
varying float v_sss;
varying float v_spec;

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
	vec3 p = v_op;
	float dist = -VERTEX.z;
	float fade = detail * (1.0 - smoothstep(detail_far * 0.45, detail_far, dist));
	// pixel footprint in object space: high-frequency patterns fade out before they alias
	float fw = length(fwidth(p)) + 1e-5;
	float h = 0.0;
	float rough = mix(rough_base, 0.22, g);
	float spec = 0.35 + 0.4 * g;
	float met = metal * g;
	float sheen = 0.0;
	float sss = 0.0;
	float cav = v_cav;
	float edge = clamp((0.5 - cav) * 2.0, 0.0, 1.0);     // convex
	float crease = clamp((cav - 0.5) * 2.0, 0.0, 1.0);   // concave
	if (z == 0) {            // skin: pores + soft mottling, warm creases, subsurface-ish terminator
		float pf = 260.0;
		float n1 = vnoise(p * pf);
		float mott = vnoise(p * 38.0);
		h = (n1 - 0.5) * 0.0005 * clamp(1.6 - fw * pf, 0.0, 1.0) + (mott - 0.5) * 0.0003;
		c *= 0.95 + 0.09 * mott;
		c = mix(c, c * vec3(1.06, 0.88, 0.86), crease * 0.5);
		rough = mix(0.7, 0.44, g); spec = 0.34 + 0.16 * g;
		sss = 1.0;
	} else if (z == 1) {     // cloth: woven threads + fibre noise + fuzz
		float wf = 210.0;
		float aa = clamp(1.5 - fw * wf, 0.0, 1.0);
		float wa = sin((p.x + p.z) * wf); float wb = sin((p.y + 0.5 * p.x - 0.5 * p.z) * wf);
		float weave = (wa * 0.5 + 0.5) * (wb * 0.5 + 0.5);
		float fib = vnoise(p * vec3(120.0, 60.0, 120.0));
		float fold = vnoise(p * vec3(16.0, 3.5, 16.0));               // soft drapery folds (mostly vertical)
		h = (weave - 0.25) * 0.0009 * aa + (fib - 0.5) * 0.0008 + (fold - 0.5) * 0.006;
		c *= (0.92 + 0.12 * fib - 0.08 * aa * (1.0 - weave)) * (0.88 + 0.24 * fold);
		c = mix(c, c * 0.6, crease * 0.5);
		rough = 0.93; spec = 0.22; met = 0.0;
		sheen = 0.6; sss = 0.25;
	} else if (z == 2) {     // leather: pebbled grain + broad creases, darker in folds, rubbed bright on edges
		float gf = 150.0;
		float gr = vnoise(p * gf);
		float cr = abs(vnoise(p * vec3(26.0, 48.0, 26.0)) - 0.5);
		float crl = smoothstep(0.035, 0.0, cr) * clamp(1.5 - fw * 48.0, 0.0, 1.0);
		h = (gr - 0.5) * 0.0005 * clamp(1.5 - fw * gf, 0.0, 1.0) - crl * 0.0007;
		c *= (0.93 + 0.1 * gr) * (1.0 - 0.12 * crl);
		c = mix(c, c * 1.35 + vec3(0.02, 0.015, 0.01), edge * 0.55);
		rough = mix(0.72, 0.42, edge * 0.7 + g * 0.3); spec = 0.36;
	} else if (z == 3) {     // metal: brushed streaks, polished worn edges, dirt in recesses
		float bf = 320.0;
		float br = vnoise(p * vec3(bf, 9.0, bf));
		float pit = vnoise(p * 70.0);
		h = (br - 0.5) * 0.0005 * clamp(1.5 - fw * bf, 0.0, 1.0) + (pit - 0.5) * 0.0009;
		c *= 0.88 + 0.2 * br;
		c = mix(c, c * 0.45 + vec3(0.015, 0.012, 0.01), crease * 0.6 + smoothstep(0.62, 0.8, pit) * 0.25);
		c = mix(c, c * 1.5 + vec3(0.05), edge * 0.6);
		met = 0.8; rough = mix(0.5, 0.22, edge) + 0.12 * pit; spec = 0.65;
	} else if (z == 4) {     // hair / fur: strands along the growth axis
		float sf = 300.0;
		float aa = clamp(1.5 - fw * sf * 0.5, 0.0, 1.0);
		float stn = vnoise(p * vec3(sf, 14.0, sf));
		float cl = vnoise(p * vec3(70.0, 5.0, 70.0));
		float grooves = abs(stn - 0.5) * 2.0;                       // dark partings between strand bundles
		h = (stn - 0.5) * 0.0026 * aa + (cl - 0.5) * 0.003;
		c *= mix(1.0, 0.62 + 0.55 * stn, aa) * (0.82 + 0.3 * cl) * (1.0 - 0.25 * aa * smoothstep(0.75, 1.0, grooves));
		c = mix(c, c * 0.55, crease * 0.6);
		rough = mix(0.78, 0.58, g); spec = 0.26 + 0.14 * g;
		sheen = 0.3;
	} else if (z == 5) {     // bone / horn / teeth: growth ridges + mottled stain
		float rf = 90.0;
		float r = sin(dot(p, vec3(0.3, 1.0, 0.2)) * rf + vnoise(p * 20.0) * 4.0);
		float m2 = vnoise(p * 30.0);
		h = r * 0.0004 * clamp(1.5 - fw * rf, 0.0, 1.0) + (m2 - 0.5) * 0.0012;
		c *= (0.9 + 0.16 * m2) * 0.8;   // ivory/bone albedo is near white: keep it from blowing out under the hero fill
		c = mix(c, c * vec3(0.7, 0.62, 0.5), crease * 0.6);
		rough = 0.46; spec = 0.5; sss = 0.3;
	} else if (z == 6) {     // smooth: eyes, lenses, wet flesh
		rough = 0.12; spec = 0.7;
	} else {                 // wood (and stone): long grain
		float wf2 = 60.0;
		float gr2 = vnoise(p * vec3(wf2, 4.0, wf2));
		float ring = sin(gr2 * 18.0);
		h = ring * 0.0008 * clamp(1.5 - fw * wf2 * 3.0, 0.0, 1.0) + (gr2 - 0.5) * 0.001;
		c *= 0.85 + 0.25 * gr2;
		c = mix(c, c * 1.25, edge * 0.35);
		rough = 0.8; spec = 0.3;
	}
	h *= fade;
	// derivative bump (Mikkelsen 2010): perturb the interpolated normal by the screen-space gradient of h
	vec3 dpx = dFdx(VERTEX); vec3 dpy = dFdy(VERTEX);
	float dhx = dFdx(h); float dhy = dFdy(h);
	vec3 r1 = cross(dpy, NORMAL); vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	if (abs(det) > 1e-14) {
		vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad);
	}
	if (debug_zone == 1) {
		vec3 zc[8] = {vec3(0.9, 0.6, 0.5), vec3(0.2, 0.4, 0.9), vec3(0.5, 0.3, 0.1), vec3(0.8, 0.8, 0.85), vec3(0.9, 0.85, 0.1), vec3(1.0, 1.0, 0.9), vec3(0.1, 0.9, 0.9), vec3(0.2, 0.7, 0.2)};
		c = zc[clamp(z, 0, 7)];
	}
	v_sss = sss * (0.4 + 0.6 * fade);
	v_spec = spec;
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = max(met, metal * g);
	SPECULAR = spec;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, rim_power);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float up = clamp(wn.y * 0.6 + 0.55, 0.0, 1.0);
	float frim = pow(1.0 - ndv, rim_width);
	float lum = dot(c, vec3(0.6));
	EMISSION = rim_color.rgb * fres * rim_strength * (0.35 + 0.65 * lum)
		+ moon_rim.rgb * frim * up * moon_rim_strength * (0.55 + 0.45 * lum)
		+ c * (ghost_glow + 0.045 + cam_fill * (0.35 + 0.65 * ndv) * (0.6 + 0.4 * up))
		+ c * sheen * pow(1.0 - ndv, 2.0) * 0.22 * (0.5 + 0.5 * up)
		+ lift.rgb * (0.45 + 0.55 * up) * (0.6 + 0.4 * ndv)
		+ flash.rgb * flash.a;
#ifdef GHOST
	ALPHA = alpha_mul * (0.35 + 0.65 * fres);
#endif
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float w = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	w = w * w * (3.0 - 2.0 * w);                       // soft terminator (half-lambert-ish, sss feel)
	vec3 lc = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += lc * w;
	// warm core shadow tint: the terminator picks up red, strongest on skin (cheap subsurface look)
	float term = clamp(1.0 - abs(ndl) * 2.5, 0.0, 1.0);
	DIFFUSE_LIGHT += lc * (vec3(0.10, 0.03, 0.02) + vec3(0.2, 0.06, 0.035) * v_sss) * term;
	vec3 h = normalize(VIEW + LIGHT);
	float shin = mix(6.0, 90.0, 1.0 - ROUGHNESS);
	float s = pow(clamp(dot(NORMAL, h), 0.0, 1.0), shin) * (1.0 - ROUGHNESS) * clamp(ndl * 4.0, 0.0, 1.0);
	vec3 sc = mix(vec3(1.0), ALBEDO * 1.6 + 0.1, METALLIC);   // metals tint their highlight
	SPECULAR_LIGHT += lc * sc * s * (shin + 8.0) / 24.0 * (0.3 + v_spec * 0.65);
	// back/edge light from the lantern: silhouettes catch light from behind
	float back = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * clamp(dot(-VIEW, LIGHT) + 0.4, 0.0, 1.0);
	DIFFUSE_LIGHT += lc * back * back_light;
}
