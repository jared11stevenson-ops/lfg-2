shader_type spatial;
render_mode specular_disabled;
// The horde. Every pose of every step is stored in two textures (one column a vertex, one row a frame), so hundreds move in one draw call.
// INSTANCE_CUSTOM = (step phase, attack 1 to 0, flash, dissolve). A body knocked off its feet goes limp by how far it leans.
#include "res://shaders/surface.gdshaderinc"
uniform sampler2D a_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D b_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D pos_tex : filter_nearest, repeat_disable;
uniform sampler2D nor_tex : filter_nearest, repeat_disable;
uniform ivec3 frames = ivec3(16, 10, 6);
global uniform vec3 moon; // the colour that catches on the edge of everything alive
varying float fl; varying float ds; varying vec3 rp; varying float cs; varying vec3 tone;
float h(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.7))) * 43758.5); }
void vertex() {
	int id = VERTEX_ID; float atk = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0); fl = INSTANCE_CUSTOM.z; ds = INSTANCE_CUSTOM.w; cs = cloud_shade(MODEL_MATRIX[3].xz);
	float s = length(MODEL_MATRIX[1].xyz); float lean = clamp((0.93 - MODEL_MATRIX[1].y / max(s, 0.001)) * 2.2, 0.0, 1.0);
	float f = fract(INSTANCE_CUSTOM.x / 6.2831853) * float(frames.x); int i = int(f) % frames.x; int k = (i + 1) % frames.x;
	vec3 p = mix(texelFetch(pos_tex, ivec2(id, i), 0).xyz, texelFetch(pos_tex, ivec2(id, k), 0).xyz, fract(f)); int nr = fract(f) < 0.5 ? i : k;
	if (lean > 0.01) { float g = lean * float(frames.z - 1); int a = frames.x + frames.y + int(g); p = mix(p, texelFetch(pos_tex, ivec2(id, a), 0).xyz, smoothstep(0.0, 0.5, lean)); if (lean > 0.25) nr = a; }
	else if (atk > 0.001) { float g = (1.0 - atk) * float(frames.y - 1); int a = min(int(g), frames.y - 2); vec3 q = mix(texelFetch(pos_tex, ivec2(id, frames.x + a), 0).xyz, texelFetch(pos_tex, ivec2(id, frames.x + a + 1), 0).xyz, g - float(a)); float w = smoothstep(0.0, 0.3, atk); p = mix(p, q, w); if (w > 0.5) nr = frames.x + a; }
	VERTEX = p; NORMAL = normalize(texelFetch(nor_tex, ivec2(id, nr), 0).xyz * 2.0 - 1.0); rp = p; float v = fract(s * 371.3); tone = mix(vec3(0.80, 0.86, 0.98), vec3(1.14, 1.04, 0.90), v) * (0.86 + 0.28 * fract(s * 913.7)); // no two quite alike
}
void fragment() {
	float hn = h(rp * 26.0); if (ds > 0.0 && hn < ds) discard;
	vec4 a = texture(a_tex, UV); vec4 b = texture(b_tex, UV); float em = 1.0 - a.a; float raw = dot(normalize(NORMAL), VIEW); NORMAL = face_us(NORMAL, VIEW); vec3 n = NORMAL; float nv = clamp(dot(n, VIEW), 0.0, 1.0); float f = smoothstep(0.08, 0.35, raw) * pow(1.0 - nv, 3.0);
	vec3 c = a.rgb * 1.2 * mix(tone, vec3(1.0), em) * mix(0.55, 1.0, smoothstep(0.0, 0.7, rp.y)); ALBEDO = c * mix(1.0, cs, 0.8); ROUGHNESS = 0.9;
	EMISSION = a.rgb * em * 2.6 + moon * (f * 0.16 + smoothstep(0.35, 0.95, dot(n, normalize(vec3(-0.55, 0.62, -0.30)))) * pow(1.0 - nv, 2.6) * smoothstep(0.0, 0.3, raw) * 0.10) * (1.0 - fl) + (c * 0.30 + vec3(0.42, 0.18, 0.07) * f) * fl + vec3(1.0, 0.28, 0.05) * step(0.001, ds) * step(hn, ds + 0.07) * 0.8; // embers only where it is going
}
void light() {
	float w = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.35, 0.0, 1.0); DIFFUSE_LIGHT += min(LIGHT_COLOR * ATTENUATION, vec3(4.2)) * smoothstep(0.0, 1.0, w) * mix(vec3(1.0, 0.55, 0.42), vec3(1.0), smoothstep(0.0, 0.45, w)) / PI;
}
