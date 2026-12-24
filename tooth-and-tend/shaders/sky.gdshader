shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
global uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 top : source_color; uniform vec3 mid : source_color; uniform vec3 hor : source_color; uniform vec3 sun : source_color;
uniform vec3 sun_dir; uniform float night = 0.; uniform float clouds = .5;
varying vec3 d;
void vertex() { d = VERTEX; }
void fragment() {
	vec3 n = normalize(d); float h = max(n.y, 0.);
	vec3 c = mix(hor, mid, smoothstep(0., .16, h)); c = mix(c, top, smoothstep(.10, .62, h));
	float s = max(dot(n, sun_dir), 0.); c += sun * (pow(s, 6.) * .24 + pow(s, 60.) * .5) * (1. - night * .8);
	if (h > .02) { vec2 p = n.xz / (h + .12) * .16; float f = texture(noise_tex, p + TIME * .0012).r * .75 + texture(noise_tex, p * 3.1 - TIME * .002).r * .4;
		float a = smoothstep(.86 - clouds * .5, 1.0 - clouds * .42, f) * smoothstep(.02, .2, h); vec3 k = mix(mix(mid, top, .35), mix(hor, vec3(1.), .4) * 1.1, smoothstep(.5, .85, f + s * s * s * .3)); c = mix(c, k, a * .85 * (1. - night * .6)); }
	c += sun * smoothstep(.9990, .9995, s) * mix(1.6, .8, night);
	if (night > 0.) { vec3 g = floor(n * 150.); float r = fract(sin(dot(g, vec3(12.99, 78.23, 37.7))) * 43758.5); c += step(.9972, r) * night * smoothstep(.05, .3, h); }
	ALBEDO = c;
}
