// Every impact effect in one shader; `kind` picks the shape, `t` runs 0 to 1.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform int kind = 0; uniform float t = 0.; uniform float seed = 0.; uniform float dir = 1.; uniform vec3 col = vec3(1.); uniform bool face = true;
void vertex() { if (face) { float s = length(MODEL_MATRIX[0].xyz); MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]); } }
void fragment() {
	vec2 v = vec2(UV.x * 2. - 1., 1. - UV.y * 2.); float l = length(v), an = atan(v.y, v.x) + seed, q = 1. - t, a = 0.;
	if (kind == 0) { float k = pow(abs(sin(an * 3.5 + sin(an * 2. + seed) * 1.5)), 5.); a = smoothstep(.25 + .75 * k, 0., l / (.35 + t * .75)) * q + smoothstep(.3, 0., l) * q * 1.5; }
	else if (kind == 1) a = smoothstep(.10 * q + .01, 0., abs(l - t * .85 - .1)) * q * .8;
	else if (kind == 2) { float hx = max(abs(v.x), abs(v.x) * .5 + abs(v.y) * .866); a = smoothstep(.06, 0., abs(hx - .45 - t * .3)) * q + smoothstep(.6, 0., l) * q * .3; }
	else if (kind == 3) a = pow(abs(cos(an * 2.)), 30.) * smoothstep(1., 0., l) * q + smoothstep(.05, 0., abs(l - t)) * q;
	else if (kind == 4) a = smoothstep(.14 * q + .02, 0., abs(l - t * .9)) * q * (.6 + .4 * sin(an * 9.));
	else if (kind == 5) a = (smoothstep(.09, 0., abs(l - t * .9)) + smoothstep(.07, 0., abs(l - t * .65))) * q * .8;
	else if (kind == 6) { for (int i = 0; i < 3; i++) { vec2 p = v; p.y -= float(i) * .20 - .20; float arc = p.y - .42 * p.x * p.x + .1, x = -p.x * dir; a += smoothstep(.055 * (1. - abs(p.x)), 0., abs(arc)) * step(abs(p.x), .95) * q * 1.4 * smoothstep(t * 3.2 - 1., t * 3.2 - 1.6, x) * smoothstep(t * 2.2 - 1.6, t * 2.2 - .6, x + .6); } }
	else if (kind == 7) a = smoothstep(.5, 0., abs(v.x) + .25 * (v.y + 1.)) * q * smoothstep(-1., -.6, v.y);
	else if (kind == 8) a = smoothstep(.10, 0., abs(length(v * vec2(2.2, 1.)) - .35 - t * .5)) * q;
	else if (kind == 9) { vec2 p = vec2(abs(v.x) * 1.3, v.y * 1.3 + .1); a = smoothstep(.62, .5, p.x * p.x + pow(p.y - sqrt(p.x) * .75, 2.)) * q; }
	ALBEDO = col * a;
}
