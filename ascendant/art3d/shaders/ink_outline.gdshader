shader_type spatial;
render_mode cull_front, unshaded;
// Inverted-hull ink line. Width in model units; colour set per animal from its palette.
uniform vec4 ink : source_color = vec4(0.08, 0.06, 0.14, 1.0);
uniform float width = 0.012;
void vertex(){ VERTEX += NORMAL * width; }
void fragment(){ ALBEDO = ink.rgb; }
