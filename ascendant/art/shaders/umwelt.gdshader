shader_type canvas_item;
// The world as the player's body senses it. Short sight dims and blurs the edge of the view; the lead sense then paints what it can
// perceive beyond sight: echo pings (edges), scent plumes, ground tremors.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 center = vec2(0.5);
uniform float aspect = 1.7778;
uniform float sight_r = 0.6;      // clear radius, in screen heights
uniform float dim = 0.5;          // how dark the unseen edge becomes (0 none .. 1 black)
uniform float blur = 2.5;         // max blur lod at the edge
uniform int mode = 0;             // 0 sight only, 1 echo, 2 scent, 3 tremor
uniform float sense_r = 0.5;      // reach of the lead sense, screen heights
uniform float time = 0.0;
uniform vec4 src[24];             // xy: screen uv, z: +1 food / -1 creature, w: intensity 0..1
uniform int n_src = 0;
uniform float amount = 1.0;       // 0 off (toggle) .. 1 full
uniform vec3 tint = vec3(1.0);    // time-of-day / season grade
uniform float sat = 1.0;
uniform float night = 0.0;
uniform float vig = 0.2;
uniform float hurt = 0.0;
uniform float rim_blur = 1.0;

float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = (uv - center) * vec2(aspect, 1.0);
	float r = length(d);
	float clear = smoothstep(sight_r * 1.3, sight_r * 0.6, r);
	vec3 base = textureLod(screen_tex, uv, 0.0).rgb;
	float br = (1.0 - clear) * blur * amount * 0.0016;
	vec3 soft = base;
	if (br > 0.0004) {
		soft = (base * 2.0
			+ textureLod(screen_tex, uv + vec2(br, 0.0), 0.0).rgb + textureLod(screen_tex, uv - vec2(br, 0.0), 0.0).rgb
			+ textureLod(screen_tex, uv + vec2(0.0, br * 1.78), 0.0).rgb + textureLod(screen_tex, uv - vec2(0.0, br * 1.78), 0.0).rgb) / 6.0;
	}
	vec3 col = mix(vec3(lum(soft)) * vec3(0.7, 0.78, 1.0) * (1.0 - dim * 0.7), soft, clear);
	col = mix(base, col, amount);
	vec3 add = vec3(0.0);
	if (mode == 1) {
		float cyc = fract(time * 0.45);
		float ping = cyc * sense_r * 1.25;
		vec2 px = vec2(1.0 / 1280.0, 1.0 / 720.0) * 2.0;
		float e = abs(lum(textureLod(screen_tex, uv + vec2(px.x, 0.0), 0.0).rgb) - lum(textureLod(screen_tex, uv - vec2(px.x, 0.0), 0.0).rgb))
			+ abs(lum(textureLod(screen_tex, uv + vec2(0.0, px.y), 0.0).rgb) - lum(textureLod(screen_tex, uv - vec2(0.0, px.y), 0.0).rgb));
		float wave = smoothstep(0.09, 0.0, ping - r) * step(r, ping) * (1.0 - cyc);
		float ring = smoothstep(0.012, 0.0, abs(r - ping)) * (1.0 - cyc);
		add += vec3(0.35, 0.8, 1.0) * (smoothstep(0.02, 0.12, e) * wave * 1.6 + ring * 0.5);
		float beyond = smoothstep(sight_r * 0.9, sight_r * 1.4, r) * smoothstep(sense_r * 1.2, sense_r * 0.8, r);
		col = mix(col, col * 0.55, beyond * 0.5 * amount);
	}
	for (int i = 0; i < 24; i++) {
		if (i >= n_src) break;
		vec2 sd = (uv - src[i].xy) * vec2(aspect, 1.0);
		float dist = length(sd);
		if (mode == 2) {
			float s = 0.05 + 0.05 * src[i].w;
			float n = 0.5 + 0.5 * sin(dist * 55.0 - time * 2.4 + float(i));
			float w = exp(-dist * dist / (s * s)) * (0.5 + 0.5 * n) * src[i].w;
			vec3 c = src[i].z > 0.0 ? vec3(1.0, 0.85, 0.25) : vec3(0.95, 0.3, 0.6);
			add += c * w * 0.9;
		} else if (mode == 3) {
			float k = sin(dist * 70.0 - time * 5.0 + float(i) * 1.7) * exp(-dist * 7.0) * src[i].w;
			float w = max(k, 0.0);
			vec3 c = src[i].z > 0.0 ? vec3(0.6, 1.0, 0.7) : vec3(0.7, 0.8, 1.0);
			add += c * w * 0.8;
		}
	}
	col += add * amount;
	// time-of-day and season grade, then the hurt flash (one pass instead of two)
	float gl = lum(col);
	col = mix(vec3(gl), col, sat) * tint;
	col = mix(col, col * vec3(0.32, 0.42, 0.85), night);
	vec2 q = (uv - 0.5) * vec2(1.25, 1.0);
	float vv = smoothstep(0.3, 0.95, length(q));
	col *= 1.0 - vig * vv;
	col = mix(col, vec3(0.75, 0.05, 0.05), hurt * smoothstep(0.5, 1.0, length(q)) * 0.7);
	COLOR = vec4(col, 1.0);
}
