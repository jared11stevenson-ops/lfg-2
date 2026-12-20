// Night sky: gradient, moon with halo and maria, stars, layered clouds lit by the moon. Static (no TIME) so the
// radiance map is computed once — cheap on phones.
shader_type sky;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 zenith_col : source_color = vec4(0.02, 0.025, 0.05, 1.0);
uniform vec4 horizon_col : source_color = vec4(0.09, 0.1, 0.13, 1.0);
uniform vec4 ground_col : source_color = vec4(0.02, 0.02, 0.025, 1.0);
uniform vec4 moon_col : source_color = vec4(0.85, 0.88, 0.95, 1.0);
uniform vec4 cloud_col : source_color = vec4(0.12, 0.13, 0.17, 1.0);
uniform vec3 moon_dir = vec3(-0.35, 0.42, -0.84);
uniform float moon_size = 0.035;
uniform float moon_energy = 6.0;
uniform float halo = 0.6;
uniform float cloud_amt = 0.55;
uniform float stars = 1.0;
uniform float clouds_offset = 0.0;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon_col.rgb, zenith_col.rgb, smoothstep(-0.02, 0.55, h));
	vec3 md = normalize(moon_dir);
	float mdot = dot(d, md);
	// halo
	col += moon_col.rgb * (pow(max(mdot, 0.0), 180.0) * 0.5 + pow(max(mdot, 0.0), 14.0) * 0.07) * halo;
	if (!AT_CUBEMAP_PASS) {
		// stars
		vec3 sp = d * 300.0;
		vec3 cid = floor(sp);
		float sh = hash13(cid);
		vec3 fp = fract(sp) - 0.5;
		float star = smoothstep(0.08, 0.0, length(fp)) * step(0.985, sh) * smoothstep(0.05, 0.3, h);
		col += vec3(0.8, 0.85, 1.0) * star * stars * (0.4 + 2.0 * fract(sh * 91.7));
	}
	// moon disc
	float ang = acos(clamp(mdot, -1.0, 1.0));
	float disc = smoothstep(moon_size, moon_size * 0.92, ang);
	if (disc > 0.0) {
		vec3 up = abs(md.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 tx = normalize(cross(up, md));
		vec3 ty = cross(md, tx);
		vec2 muv = vec2(dot(d, tx), dot(d, ty)) / moon_size;
		float maria = texture(noise_tex, muv * 0.18 + 0.3).g;
		float limb = sqrt(max(0.0, 1.0 - dot(muv, muv)));
		vec3 mc = moon_col.rgb * moon_energy * (0.55 + 0.45 * smoothstep(0.35, 0.65, maria)) * (0.55 + 0.45 * limb);
		col = mix(col, mc, disc);
	}
	// clouds: two layers on a virtual plane
	if (h > -0.05) {
		vec2 cuv = d.xz / (h + 0.18);
		float c1 = texture(noise_tex, cuv * 0.11 + vec2(clouds_offset, 0.0)).r;
		float c2 = texture(noise_tex, cuv * 0.37 + vec2(0.3, clouds_offset * 1.7)).g;
		float cm = smoothstep(1.0 - cloud_amt, 1.15 - cloud_amt * 0.5, c1 * 0.75 + c2 * 0.4);
		cm *= smoothstep(-0.05, 0.12, h);
		float lit = pow(max(mdot, 0.0), 6.0) * (1.0 - cm) * 2.0 + pow(max(mdot, 0.0), 30.0) * 1.5;
		vec3 cc = cloud_col.rgb * (0.6 + 0.6 * c2) + moon_col.rgb * lit * 0.35;
		col = mix(col, cc, cm * 0.92);
	}
	col = mix(col, ground_col.rgb, smoothstep(0.0, -0.12, h));
	COLOR = col;
}
