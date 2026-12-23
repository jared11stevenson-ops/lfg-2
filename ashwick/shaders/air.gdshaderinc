// What the weather does to every surface: time, rain, wind and cloud.
global uniform float fx_time;
global uniform float wet;     // 0 dry, 1 soaked
global uniform float cloud;   // depth of the drifting cloud shadows
float cloud_shade(vec2 p) { // broad soft shadows that slide over the ground, trees and people alike
	vec2 q = p * 0.045 + fx_time * vec2(0.055, 0.03); float n = sin(q.x * 1.3 + sin(q.y * 1.7)) * 0.5 + sin(q.y * 2.1 - q.x * 0.6 + sin(q.x * 2.3) * 0.7) * 0.35 + sin((q.x + q.y) * 3.7) * 0.15;
	return 1.0 - cloud * smoothstep(-0.05, 0.6, n);
}
float gust(vec2 p) { float a = dot(p, vec2(0.09, 0.05)) - fx_time * 0.9; return 0.35 + 0.65 * pow(0.5 + 0.5 * sin(a + sin(p.y * 0.07) * 1.5), 3.0) + 0.35 * wet; } // wind crossing the forest in waves
float puddle(vec3 m, float a, float b, float h) { // standing water: hollows of the paths and clearings, more of it when it rains
	float low = max(m.r, m.b * 0.75) * (1.0 - m.g); return smoothstep(0.0, 0.07, (b * 0.55 + a * 0.45 - h * 0.16) - mix(0.61, 0.525, wet)) * smoothstep(0.35, 0.7, low);
}
