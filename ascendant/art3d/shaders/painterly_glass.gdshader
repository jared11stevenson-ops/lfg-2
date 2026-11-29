shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, depth_draw_always;
// GLASS variant (jellyfish): same ramp shading, but see-through at the centre and opaque toward the silhouette (fresnel).
uniform float opacity = 0.62;
// "Illuminated Bestiary" 3D: hue-shifted 3-band ramp, cool rim, fur-stroke speckle. Vertex colour = albedo.
// COLOR.a is a "soft" channel: 1 = fur/feather/skin fuzz (rim + speckle), 0 = hard (eye, claw, nose).
uniform vec3 shadow_tint : source_color = vec3(0.5, 0.46, 0.74);
uniform vec3 warm_tint : source_color = vec3(1.08, 0.98, 0.82);
uniform vec3 rim_color : source_color = vec3(0.65, 0.78, 1.0);
uniform float rim_power = 2.6;
uniform float rim_amount = 0.18;
uniform float fur_scale = 70.0;
uniform float fur_amount = 0.05;
varying vec3 obj_pos;
varying float soft;
varying vec2 fuv;

float h31(vec3 p){ p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 p){ vec3 i = floor(p); vec3 f = fract(p); f = f*f*(3.0-2.0*f);
  return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x), mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x), f.y),
             mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x), mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x), f.y), f.z); }

void vertex(){ obj_pos = VERTEX; soft = COLOR.a; fuv = UV; }

void fragment(){
  vec3 base = COLOR.rgb;
  // directional fur strokes: stretched noise along body axis (x) gives a combed look
  // strokes run along each part's own length (UV.x = distance along the loft), fine across it (UV.y = around)
  float strokes = vn(vec3(fuv.x * 14.0, fuv.y * 260.0, 0.5)) * 0.5 + vn(vec3(fuv.x * 40.0 + 3.0, fuv.y * 520.0, 1.5)) * 0.5;
  // soft tonal clumps (large scale) + faint directional strokes (small scale): reads as fur, not grain
  float clump = vn(obj_pos * 22.0) * 0.5 + vn(obj_pos * 55.0 + 5.0) * 0.5;
  base *= 1.0 + (clump - 0.5) * 0.3 * soft + (strokes - 0.5) * fur_amount * 2.0 * soft;
  ALBEDO = base;
  ROUGHNESS = 1.0;
  float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
  EMISSION = rim_color * rim * (rim_amount + 0.25) * base;
  ALPHA = clamp(opacity + rim * 0.55, 0.0, 1.0);
}

void light(){
  float d = dot(NORMAL, LIGHT) * 0.5 + 0.5;
  float ramp = smoothstep(0.30, 0.58, d) * 0.62 + smoothstep(0.62, 0.92, d) * 0.38;
  vec3 shadow = ALBEDO * shadow_tint;
  vec3 lit = ALBEDO * warm_tint;
  DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * mix(shadow, lit, ramp) * 0.55;
}
