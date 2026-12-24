// Vignette, ultimate darkening and impact flash as one cheap overlay (no screen read, so tile GPUs stay fast).
shader_type canvas_item;
uniform float dark = 0.; uniform float flash = 0.; uniform float vig = .3;
void fragment() { vec2 d = UV - .5; float r = dot(d, d), a = clamp(vig * smoothstep(.12, .62, r) + dark * (.35 + .5 * smoothstep(.02, .3, r)), 0., 1.); COLOR = mix(vec4(0., 0., 0., a), vec4(1., .97, .9, 1.), clamp(flash, 0., .8)); }
