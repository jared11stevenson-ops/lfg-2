shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
global uniform float fx_time; global uniform vec3 player_pos;
uniform float sway = 0.03; uniform float fade = 1.0; uniform float dull = 0.0; uniform vec3 tint : source_color = vec3(1.0);
varying vec3 wp;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float t = fx_time * 1.1 + o.x * 0.3 + o.z * 0.2; float k = VERTEX.y * VERTEX.y * sway * 0.1;
	VERTEX.x += sin(t) * k; VERTEX.z += cos(t * 0.8) * k; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (fade > 0.5 && wp.y > 1.2) { // dither away whatever hides the hero
		vec3 c = CAMERA_POSITION_WORLD; vec3 d = player_pos + vec3(0.0, 1.0, 0.0) - c; float t = dot(wp - c, d) / dot(d, d);
		if (t < 0.97) { float r = length(wp - (c + d * t)); float a = smoothstep(2.0, 5.5, r + max(0.0, t - 0.75) * 9.0); ivec2 q = ivec2(FRAGCOORD.xy) % 2; float th = float(q.x * 2 + q.y * 3 - q.x * q.y * 4) * 0.25 + 0.12; if (a < th) discard; }
	}
	float em = 1.0 - COLOR.a; ALBEDO = mix(COLOR.rgb, vec3(dot(COLOR.rgb, vec3(0.4, 0.45, 0.15))), dull) * mix(tint, vec3(1.0), em); EMISSION = COLOR.rgb * em * 2.2;
}
