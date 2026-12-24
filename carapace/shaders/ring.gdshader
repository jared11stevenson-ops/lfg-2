shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float t = 0.0;
void fragment() { float d = length(UV - 0.5) * 2.0; float e = 1.0 - pow(1.0 - t, 3.0); float w = 0.16 * (1.0 - t) + 0.01; float a = smoothstep(w, 0.0, abs(d - e * 0.92)) + smoothstep(e, 0.0, d) * 0.18; ALBEDO = color.rgb * 1.8; ALPHA = a * (1.0 - t) * step(d, 1.0) * color.a; }
