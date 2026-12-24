shader_type spatial;
// Swarm mitelings: one MultiMesh, legs and body animated in the vertex stage. INSTANCE_CUSTOM = (phase, speed, state, team)
uniform sampler2D tex_col : source_color, filter_linear_mipmap;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap;
uniform sampler2D tex_nrm : hint_normal, filter_linear_mipmap;
uniform vec3 team_a : source_color = vec3(1.0, 0.7, 0.25);
uniform vec3 team_b : source_color = vec3(0.9, 0.15, 0.1);
uniform float crowd = 0.0;
varying float team; varying float dead;
void vertex() {
	float ph = INSTANCE_CUSTOM.x, sp = INSTANCE_CUSTOM.y, st = INSTANCE_CUSTOM.z; team = INSTANCE_CUSTOM.w;
	ph += crowd * TIME * 9.0; sp *= mix(1.0, 0.5 + 0.5 * sin(TIME * 1.7 + INSTANCE_CUSTOM.x), crowd);
	float leg = smoothstep(0.13, 0.30, abs(VERTEX.x));
	float g = ph + step(0.0, VERTEX.x) * PI + VERTEX.z * 7.0;
	VERTEX.z += sin(g) * 0.10 * leg * sp; VERTEX.y += max(0.0, cos(g)) * 0.10 * leg * sp;
	VERTEX.y += abs(sin(ph)) * 0.03 * sp * (1.0 - leg);
	float lunge = clamp(1.0 - abs(st - 1.6) * 2.0, 0.0, 1.0);
	VERTEX.z += lunge * 0.30 * (1.0 - leg); VERTEX.y += lunge * 0.16 * smoothstep(-0.1, 0.4, VERTEX.z);
	dead = clamp(st - 3.0, 0.0, 1.0);
}
void fragment() {
	vec4 c = texture(tex_col, UV); vec3 o = texture(tex_orm, UV).rgb; vec3 t = mix(team_a, team_b, team);
	ALBEDO = mix(c.rgb, t * dot(c.rgb, vec3(0.6)) * 2.6, 0.55); ROUGHNESS = o.g; METALLIC = 0.1; AO = o.r; NORMAL_MAP = texture(tex_nrm, UV).rgb;
	EMISSION = t * (c.a * 2.0 + pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * 0.5) + vec3(1.0, 0.8, 0.5) * dead * 0.4;
	float near = smoothstep(2.6, 1.3, length(VERTEX));   // never wall off the lens
	float dz = fract(sin(dot(floor(FRAGCOORD.xy * 0.5), vec2(12.98, 78.2))) * 43758.5); if (dz < near) discard;
	if (dead > 0.35 && fract(sin(dot(floor(FRAGCOORD.xy * 0.5), vec2(12.98, 78.2))) * 43758.5) < (dead - 0.35) * 1.6) discard;
}
