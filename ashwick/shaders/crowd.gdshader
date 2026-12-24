shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://shaders/surface.gdshaderinc"
// GPU animated fodder. UV=(signed swing, pivot y) UV2=(pivot z or x, 0 leg/1 arm/2 wing). INSTANCE_CUSTOM=(phase, attack, flash, dissolve)
uniform float leg_amp = 0.75;
uniform float arm_base = 1.35;
uniform float lean = 0.18;
varying float fl; varying float ds; varying vec3 mp; varying float cs; varying flat int id;
void vertex() {
	float ph = INSTANCE_CUSTOM.x; float atk = INSTANCE_CUSTOM.y; fl = INSTANCE_CUSTOM.z; ds = INSTANCE_CUSTOM.w; mp = VERTEX; cs = cloud_shade(MODEL_MATRIX[3].xz);
	id = clamp(int(floor(UV2.y * 0.25 + 0.01)), 0, 11); float a = 0.0; float k = UV2.y - 4.0 * float(id); // UV2.y also carries the material
	if (UV.x != 0.0) {
		if (k < 0.5) a = sin(ph) * leg_amp * UV.x;
		else if (k < 1.5) a = -(arm_base * (0.8 + 0.2 * sin(ph * 0.5 + UV.x)) + atk * 1.1);
		if (k < 1.5) {
			float s = sin(a); float c = cos(a); vec2 p = vec2(VERTEX.y - UV.y, VERTEX.z - UV2.x);
			VERTEX.y = UV.y + p.x * c - p.y * s; VERTEX.z = UV2.x + p.x * s + p.y * c;
			vec2 n = NORMAL.yz; NORMAL.y = n.x * c - n.y * s; NORMAL.z = n.x * s + n.y * c;
		} else {
			a = sin(ph * 2.4) * 0.9 * UV.x; float s = sin(a); float c = cos(a); vec2 p = vec2(VERTEX.x - UV2.x, VERTEX.y - UV.y);
			VERTEX.x = UV2.x + p.x * c - p.y * s; VERTEX.y = UV.y + p.x * s + p.y * c;
		}
	}
	VERTEX.z += VERTEX.y * (lean + atk * 0.35); VERTEX.x += sin(ph * 0.5) * 0.05 * VERTEX.y; VERTEX.y += abs(cos(ph)) * 0.05;
}
float h(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.7))) * 43758.5); }
void fragment() {
	if (ds > 0.0 && h(mp * 14.0) < ds) discard;
	float em = clamp(1.0 - COLOR.a, 0.0, 1.0); float f = smoothstep(0.0, 0.16, dot(normalize(NORMAL), VIEW)) * pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 4.0);
	vec3 s = surf(mp, cross(dFdx(mp), dFdy(mp)), id, 0); float g = 1.0 + (s.r - 0.5) * 2.4 * (1.0 - em); g *= mix(0.6, 1.0, smoothstep(0.0, 0.6, mp.y));
	ALBEDO = COLOR.rgb * 1.35 * g * mix(1.0, cs, 0.8); EMISSION = COLOR.rgb * em * 2.4 + vec3(0.10, 0.13, 0.22) * f * (1.0 - fl) + (COLOR.rgb * 0.22 * g + vec3(0.16, 0.09, 0.05) * pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0)) * fl + vec3(1.0, 0.3, 0.05) * step(0.001, ds) * 0.6 * ds;
}
