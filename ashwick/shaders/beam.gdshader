shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
global uniform float fx_time; varying vec4 cu; varying vec4 co;
void vertex() { cu = INSTANCE_CUSTOM; co = COLOR; float t = clamp((fx_time - cu.x) / max(cu.y, 0.001), 0.0, 1.0); VERTEX.xz *= 1.0 - t * 0.7; }
void fragment() { float t = (fx_time - cu.x) / max(cu.y, 0.001); if (t >= 1.0 || t < 0.0) discard; float s = 0.6 + 0.4 * sin(UV.x * 40.0 + UV.y * 9.0 + fx_time * 22.0); ALBEDO = co.rgb * (1.0 - t) * s * smoothstep(0.0, 0.5, UV.y) * 1.8; ALPHA = 1.0; }
