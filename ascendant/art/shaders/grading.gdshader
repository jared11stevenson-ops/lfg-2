shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform float sat = 1.0;
uniform float dark = 0.0;
uniform float vig = 0.2;
uniform float hurt = 0.0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(l), c, sat) * tint;
	c = mix(c, c * vec3(0.32, 0.42, 0.85), dark);
	vec2 q = (SCREEN_UV - 0.5) * vec2(1.25, 1.0);
	float v = smoothstep(0.3, 0.95, length(q));
	c *= 1.0 - vig * v;
	c = mix(c, vec3(0.75, 0.05, 0.05), hurt * smoothstep(0.5, 1.0, length(q)) * 0.7);
	COLOR = vec4(c, 1.0);
}
