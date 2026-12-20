shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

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
varying float v_gloss;

void vertex() {
	v_gloss = COLOR.a;
}

void fragment() {
	vec3 c = COLOR.rgb * tint.rgb;
	float g = clamp(v_gloss * gloss_mul, 0.0, 1.0);
	ALBEDO = c;
	ROUGHNESS = mix(rough_base, 0.22, g);
	METALLIC = metal * g;
	SPECULAR = 0.35 + 0.4 * g;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, rim_power);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float up = clamp(wn.y * 0.6 + 0.55, 0.0, 1.0);
	float frim = pow(1.0 - ndv, rim_width);
	EMISSION = rim_color.rgb * fres * rim_strength * (0.35 + 0.65 * dot(c, vec3(0.6)))
		+ moon_rim.rgb * frim * up * moon_rim_strength * (0.55 + 0.45 * dot(c, vec3(0.6)))
		+ c * (ghost_glow + 0.045 + cam_fill * (0.35 + 0.65 * ndv) * (0.6 + 0.4 * up))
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
	// warm core shadow tint: the terminator picks up a little red, like skin/cloth scatter
	DIFFUSE_LIGHT += lc * vec3(0.10, 0.03, 0.02) * clamp(1.0 - abs(ndl) * 2.5, 0.0, 1.0);
	vec3 h = normalize(VIEW + LIGHT);
	float shin = mix(6.0, 90.0, 1.0 - ROUGHNESS);
	float s = pow(clamp(dot(NORMAL, h), 0.0, 1.0), shin) * (1.0 - ROUGHNESS) * clamp(ndl * 4.0, 0.0, 1.0);
	SPECULAR_LIGHT += lc * s * (shin + 8.0) / 24.0 * 0.6;
	// back/edge light from the lantern: silhouettes catch light from behind
	float back = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * clamp(dot(-VIEW, LIGHT) + 0.4, 0.0, 1.0);
	DIFFUSE_LIGHT += lc * back * back_light;
}
