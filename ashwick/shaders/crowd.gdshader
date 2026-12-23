shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// GPU animated fodder. UV=(signed swing, pivot y) UV2=(pivot z or x, 0 leg/1 arm/2 wing). INSTANCE_CUSTOM=(phase, attack, flash, dissolve)
uniform float leg_amp = 0.75;
uniform float arm_base = 1.35;
uniform float lean = 0.18;
varying float fl; varying float ds; varying vec3 mp;
void vertex() {
	float ph = INSTANCE_CUSTOM.x; float atk = INSTANCE_CUSTOM.y; fl = INSTANCE_CUSTOM.z; ds = INSTANCE_CUSTOM.w; mp = VERTEX;
	float a = 0.0; float k = UV2.y;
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
	float em = 1.0 - COLOR.a; float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = COLOR.rgb * 1.55; EMISSION = COLOR.rgb * em * 2.4 + vec3(0.10, 0.13, 0.22) * f + vec3(0.8, 0.42, 0.24) * fl * 0.42 + vec3(1.0, 0.3, 0.05) * step(0.001, ds) * 0.6 * ds;
}
