// The hill. Everything is measured in world space: move, turn or stretch a stone and the surface stays put, so stones that touch read as one rock.
#include "res://shaders/surface.gdshaderinc"
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray floor_tex : source_color, repeat_enable, filter_linear_mipmap; uniform sampler2D noise : repeat_enable, filter_linear_mipmap; uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; // the forest floor, exactly as ground.gdshader lays it
uniform vec3 stone : source_color = vec3(0.42); uniform vec3 earth : source_color = vec3(0.2); uniform float moss = 1.0; uniform float stir = 0.0;
varying vec3 wp; varying vec3 wn; varying float vary;
void vertex() {
	mat3 m = mat3(MODEL_MATRIX); vec3 o = MODEL_MATRIX[3].xyz; vary = fract(sin(dot(o.xz, vec2(12.99, 78.23))) * 43758.5);
	wn = normalize(m * (NORMAL / vec3(dot(m[0], m[0]), dot(m[1], m[1]), dot(m[2], m[2])))); // a stretched stone needs its normals stretched the other way
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; NORMAL = wn; 
	if (stir > 0.0) { vec3 j = vec3(sin(fx_time * 41.0 + vary * 40.0), sin(fx_time * 53.0 + vary * 70.0), cos(fx_time * 47.0 + vary * 20.0)) * 0.05 * stir; VERTEX += j * m / vec3(dot(m[0], m[0]), dot(m[1], m[1]), dot(m[2], m[2])); }
}
float lum_(vec3 c) { return dot(c, vec3(0.3, 0.55, 0.15)); }
vec3 forest_floor(vec2 p) {
	float a = texture(noise, p * 0.013).r; float b = texture(noise, p * 0.09).r; vec4 t0 = texture(floor_tex, vec3(p * 0.21, 0.0)); vec4 t1 = texture(floor_tex, vec3(p.yx * 0.17 + 0.3, 1.0));
	float u = smoothstep(-0.12, 0.12, (a * 0.6 + b * 0.4 - 0.5) * 1.6 + (t1.a - t0.a) * 0.45); vec3 c = mix(t0, t1, u).rgb / 0.2 * mix(lum_(c1) * 1.15, lum_(c0) * 1.5, u) * (0.72 + 0.56 * a); return mix(vec3(lum_(c)), c, 0.72);
}
vec2 lay(vec3 p, vec3 w, float s) { return texture(tex, p.zy * s).rg * w.x + texture(tex, p.xz * s + 0.37).rg * w.y + texture(tex, p.xy * s + 0.71).rg * w.z; }
void face(vec3 v, mat4 VIEW_M, out vec3 c, out vec3 nn, out float rough, out float sp) {
	vec3 n = normalize(wn); vec3 fl = cross(dFdy(wp), dFdx(wp)); float ll = dot(fl, fl); fl = ll > 1e-16 ? fl * inversesqrt(ll) : n; fl *= sign(dot(fl, n) + 1e-4); n = normalize(mix(n, fl, 0.6)); // broken faces, not melted ones
	 vec3 w = pow(abs(n), vec3(5.0)); w /= w.x + w.y + w.z; vec3 q = vec3(wp.x, wp.y * 1.25, wp.z);
	vec2 a = lay(q, w, 0.21); float big = texture(tex, wp.xz * 0.031 + wp.y * 0.013).r; // near grain, and one broad stain that ignores where one stone ends
	float bed = sin((wp.y + wp.x * 0.12 + wp.z * 0.07) * 2.3 + (big - 0.5) * 7.0) * 0.5 + 0.5; // the beds it was laid down in run straight through every stone
	float hb = a.y; float crack = smoothstep(0.36, 0.16, a.y); float l = (0.60 + a.x * 0.76) * (1.0 - 0.55 * crack); c = stone * l * mix(0.72, 1.16, big) * mix(0.84, 1.08, bed) * mix(0.93, 1.07, vary);
	float wild = texture(tex, wp.xz * 0.12 + 0.6).r; float up = n.y; float g = smoothstep(0.62, 0.86, normalize(wn).y + (wild - 0.5) * 0.75 + (a.y - 0.5) * 0.55 + (big - 0.5) * 0.7) * moss; c = mix(c, forest_floor(wp.xz) * (1.0 - 0.4 * crack), g * 0.95); // what grows up here is what grows down there
	float drip = smoothstep(0.62, 0.8, texture(tex, vec2((wp.x + wp.z) * 0.11, wp.y * 0.012)).r) * (1.0 - abs(up)); c *= 1.0 - 0.35 * drip; // black weeping down the faces
	float foot = smoothstep(0.0, 1.5, wp.y + (a.y - 0.5) * 1.1); c = mix(earth * (0.3 + a.x * 0.6), c, mix(0.25, 1.0, foot)); c *= mix(0.68, 1.0, smoothstep(0.0, 3.0, wp.y)); // earth thrown up at the foot, dark at the bottom of the cut
	nn = bump(v, normalize((VIEW_M * vec4(n, 0.0)).xyz), hb * mix(0.085, 0.05, g)); rough = mix(0.88, 0.96, g); sp = 0.22;
	float soak = wet * smoothstep(-0.2, 0.9, up); c *= 1.0 - 0.18 * soak; rough = mix(rough, 0.48, soak * 0.8); sp = mix(sp, 0.42, soak); c *= cloud_shade(wp.xz);
}
