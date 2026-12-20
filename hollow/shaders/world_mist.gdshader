// Ground mist: horizontal sheets that scroll noise and fade with distance; soft against geometry via depth.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 mist_col : source_color = vec4(0.5, 0.55, 0.6, 1.0);
uniform float density = 0.35;
uniform float speed = 0.02;
uniform float fade_near = 2.0;
uniform float fade_far = 45.0;
uniform float soft = 1.2;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	float a = texture(noise_tex, p * 0.03 + vec2(TIME * speed, TIME * speed * 0.4)).r;
	float b = texture(noise_tex, p * 0.09 - vec2(TIME * speed * 1.6, 0.0)).g;
	float m = smoothstep(0.35, 0.85, a * 0.7 + b * 0.5);
	float dist = length(VERTEX);
	float fade = smoothstep(fade_near, fade_near + 4.0, dist) * (1.0 - smoothstep(fade_far * 0.6, fade_far, dist));
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vp.xyz /= vp.w;
	float sd = clamp((VERTEX.z - vp.z) / soft, 0.0, 1.0);
	ALBEDO = mist_col.rgb;
	ALPHA = m * density * fade * sd;
}
