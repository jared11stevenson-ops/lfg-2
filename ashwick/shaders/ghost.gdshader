shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// Spirits. Light with no body: a faint fill, a bright edge, and a slow drift through it.
#include "res://shaders/surface.gdshaderinc"
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float ghost = 0.0;
varying vec3 rp; varying float hy;
void vertex() { rp = VERTEX; hy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0); float up = clamp(dot(normalize(NORMAL), normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz)) * 0.5 + 0.5, 0.0, 1.0);
	float drift = 0.8 + 0.2 * sin(rp.y * 7.0 - fx_time * 2.6 + sin(rp.x * 5.0 + fx_time)); float edge = pow(1.0 - nv, 2.2);
	ALBEDO = mix(tint.rgb, vec3(1.0), edge * 0.35) * (0.09 + 0.13 * up * up + edge * 0.62) * drift * min(ghost, 1.6) * smoothstep(-0.05, 0.5, hy); ALPHA = 1.0;
}
