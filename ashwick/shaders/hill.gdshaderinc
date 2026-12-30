// The hill. Everything is measured in world space: move, turn or stretch a stone and the surface stays put, so stones that touch read as one rock.
#include "res://shaders/surface.gdshaderinc"
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D ntex : filter_linear_mipmap, repeat_enable; uniform bool fine = true; uniform vec3 bounce = vec3(0.0); // light thrown back up off the road
uniform sampler2DArray floor_tex : source_color, repeat_enable, filter_linear_mipmap; uniform sampler2D noise : repeat_enable, filter_linear_mipmap; uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; // the forest floor, exactly as ground.gdshader lays it
uniform sampler2D land : repeat_disable, filter_linear; uniform vec2 land_o; uniform vec3 dip = vec3(0.0, 1.0, 0.0); // r height of the soil, g how wet, b road
uniform vec3 stone : source_color = vec3(0.42); uniform vec3 earth : source_color = vec3(0.2); uniform float moss = 1.0; uniform float stir = 0.0;
varying vec3 wp; varying vec3 wn; varying float vary; varying vec2 own; // what each corner can see past its own stone, and whether it sticks out
void vertex() {
	own = COLOR.rg;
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
vec3 relief(vec3 p, vec3 w, vec3 n, float s) { // the scan's own bumps, laid on from three sides
	vec2 x = texture(ntex, p.zy * s).rg * 2.0 - 1.0; vec2 y = texture(ntex, p.xz * s + 0.37).rg * 2.0 - 1.0; vec2 z = texture(ntex, p.xy * s + 0.71).rg * 2.0 - 1.0;
	return vec3(0.0, -x.y, x.x) * w.x + vec3(y.x, 0.0, -y.y) * w.y + vec3(z.x, -z.y, 0.0) * w.z;
}
void face(vec3 v, mat4 VIEW_M, out vec3 c, out vec3 nn, out float rough, out float sp, out float open, out vec3 glow) {
	vec3 n = normalize(wn); vec3 fl = cross(dFdy(wp), dFdx(wp)); float ll = dot(fl, fl); fl = ll > 1e-16 ? fl * inversesqrt(ll) : n; fl *= sign(dot(fl, n) + 1e-4); n = normalize(mix(n, fl, 0.4)); // broken faces, not melted ones
	 vec3 w = pow(abs(n), vec3(5.0)); w /= w.x + w.y + w.z; vec3 q = vec3(wp.x, wp.y * 1.25, wp.z);
	vec2 a = lay(q, w, 0.21); float big = texture(tex, wp.xz * 0.031 + wp.y * 0.013).r; // near grain, and one broad stain that ignores where one stone ends
float at = dot(wp, dip); float bed = sin(at * 2.73 + (big - 0.5) * 3.0) * 0.5 + 0.5; float seam = mix(texture(tex, vec2((at + (big - 0.5) * 0.9) * 0.10, 0.31)).r, texture(tex, vec2(at * 0.33, 0.13)).r, 0.3); float seam2 = texture(tex, vec2(at * 0.045, 0.77)).r; // one bed, one colour, right across the hill, whichever stone it happens to be in
	vec2 lu = (wp.xz - land_o) / 88.0; vec4 L = lu.x > 0.0 && lu.y > 0.0 && lu.x < 1.0 && lu.y < 1.0 ? texture(land, lu) : vec4(0.0);
	float worn = smoothstep(0.56, 0.80, own.g + (a.y - 0.5) * 0.35); float fold = smoothstep(0.46, 0.22, own.g + (a.y - 0.5) * 0.2); float crack = smoothstep(0.36, 0.16, a.y) * (1.0 - 0.75 * smoothstep(0.5, 0.9, n.y)); float l = (0.60 + a.x * 0.76) * (1.0 - 0.55 * crack); c = stone * l * mix(0.72, 1.16, big) * mix(0.80, 1.10, smoothstep(0.15, 0.6, bed)) * mix(1.0, mix(0.70, 1.26, smoothstep(0.28, 0.72, seam)), 0.35 + 0.65 * smoothstep(0.35, 0.62, texture(tex, vec2(wp.x + wp.z, wp.y) * 0.05 + 0.4).r)) * (1.0 - 0.45 * smoothstep(0.93, 1.0, sin(at * 5.1 + (a.y - 0.5) * 2.0)) * (1.0 - abs(dot(n, dip)))) * mix(vec3(0.86, 0.92, 1.04), vec3(1.08, 1.01, 0.91), smoothstep(0.3, 0.7, seam2));
	float soft = textureLod(tex, wp.xz * 0.21 + 0.37, 3.5).g; c *= 0.80 + 0.36 * worn; c = mix(c, c * vec3(0.62, 0.60, 0.58), fold); // edges rub pale, folds hold dirt
	float wild = texture(tex, wp.xz * 0.12 + 0.6).r; float up = n.y; float g = smoothstep(0.66, 0.98, normalize(wn).y + (wild - 0.5) * 0.75 + (soft - 0.5) * 0.6 - (a.y - 0.5) * 0.35 - worn * 0.18 + fold * 0.12 + (big - 0.5) * 0.7 + L.g * 0.22) * moss; c = mix(c, forest_floor(wp.xz) * (1.0 - 0.4 * crack), g * 0.95); // what grows up here is what grows down there
	c = mix(c, vec3(0.045, 0.068, 0.028) * (0.5 + a.x), moss * (1.0 - g) * smoothstep(0.25, 0.8, L.g + (wild - 0.5) * 0.9 - 0.25 * abs(n.y))  * 0.75); // moss where the water runs
	float drip = smoothstep(0.62, 0.8, texture(tex, vec2((wp.x + wp.z) * 0.11, wp.y * 0.012)).r) * (1.0 - abs(up)); c *= 1.0 - 0.35 * drip; // black weeping down the faces
	float over = wp.y - L.r; vec3 low = mix(forest_floor(wp.xz) * 0.8, earth * (0.3 + a.x * 0.6), smoothstep(0.3, 0.6, L.b)); c = mix(low, c, smoothstep(-0.05, 0.62, over + (soft - 0.5) * 0.9 + (wild - 0.5) * 0.5)); c *= mix(0.62, 1.0, smoothstep(-0.1, 1.6, over)); // the soil creeps up every stone from wherever the soil really is
	vec3 wn2 = n; if (fine) wn2 = normalize(n + relief(q, w, n, 0.21) * mix(1.25, 0.8, g)); nn = fine ? normalize((VIEW_M * vec4(wn2, 0.0)).xyz) : bump(v, normalize((VIEW_M * vec4(n, 0.0)).xyz), a.y * mix(0.085, 0.05, g));
	float deep = smoothstep(0.2, 5.5, L.a - wp.y) * step(0.01, L.a); open = mix(own.r, 1.0, 0.15) * (1.0 - 0.62 * deep) * mix(0.6, 1.0, smoothstep(-0.1, 1.2, over)) * (1.0 - 0.5 * crack); c *= mix(0.72, 1.0, open); rough = mix(0.88, 0.96, g); sp = 0.22;
	float soak = max(wet * smoothstep(-0.2, 0.9, up), smoothstep(0.35, 0.9, L.g) * 0.8); c *= 1.0 - 0.18 * soak; rough = mix(rough, 0.48, soak * 0.8); sp = mix(sp, 0.42, soak); c *= cloud_shade(wp.xz); glow = c * bounce * clamp(0.55 - wn2.y * 0.6, 0.0, 1.0) * exp(-max(over, 0.0) * 0.28) * mix(0.5, 1.0, own.r);
}
