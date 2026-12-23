shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap; uniform sampler2D mask : repeat_disable, filter_linear, hint_default_black; // r path, g water, b clearing
uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; uniform vec3 path : source_color; uniform vec3 water : source_color; uniform float ember = 0.0; uniform float size = 260.0;
global uniform float fx_time; varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(noise, w.xz * 0.013).r; float b = texture(noise, w.xz * 0.09).r; float d = texture(noise, w.zx * 0.37).r;
	vec3 m = texture(mask, w.xz / size + 0.5).rgb; float n = a * 0.5 + b * 0.35 + d * 0.3;
	vec3 c = mix(c0, c1, smoothstep(0.38, 0.72, n)); c *= 0.62 + 0.76 * smoothstep(0.25, 0.75, d); c *= mix(0.82, 1.1, smoothstep(0.42, 0.52, b));
	float p = smoothstep(0.35, 0.65, m.r + (b - 0.5) * 0.5); c = mix(c, path * (0.6 + 0.8 * d), p);
	vec2 lw = w.xz * 1.7; vec2 ci = floor(lw); vec2 hh = fract(sin(vec2(dot(ci, vec2(127.1, 311.7)), dot(ci, vec2(269.5, 183.3)))) * 43758.5); // one fallen leaf or pebble per cell
	vec2 lp = fract(lw) - 0.25 - hh * 0.5; float la = hh.x * 6.283; lp = vec2(lp.x * cos(la) - lp.y * sin(la), lp.x * sin(la) + lp.y * cos(la)); float leaf = (1.0 - smoothstep(0.8, 1.0, length(lp * vec2(8.0, 15.0)))) * step(0.45, hh.y);
	c = mix(c, mix(path * 1.7, c * 1.9, step(0.75, hh.y)) * (0.75 + 0.5 * step(0.0, lp.y)), leaf * 0.75);
	c *= clamp(1.0 + (texture(noise, (w.zx + vec2(0.07, 0.045)) * 0.37).r - d) * 2.0, 0.7, 1.3); c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.62); // relief from one offset sample
	float wt = smoothstep(0.45, 0.6, m.g + (b - 0.5) * 0.3); float rip = texture(noise, w.xz * 0.06 + fx_time * 0.012).r * texture(noise, w.zx * 0.09 - fx_time * 0.016).r;
	c = mix(c, water * (0.5 + rip * 1.5), wt); ALBEDO = c; ROUGHNESS = mix(0.95, 0.12, wt); SPECULAR = mix(0.1, 0.6, wt);
	EMISSION = 0.62 * ember * vec3(1.0, 0.25, 0.04) * smoothstep(0.46, 0.5, b) * smoothstep(0.54, 0.5, b) * smoothstep(0.52, 0.62, a) * (0.7 + 0.5 * sin(fx_time * 1.7 + a * 30.0)) * (1.0 - p) + water * wt * 0.12;
}
