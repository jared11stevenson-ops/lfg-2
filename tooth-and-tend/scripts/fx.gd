class_name FX extends Node3D
# Impact flashes and particles. Everything is pooled: nothing is allocated while a fight is running.
const CAP := 260
enum { STAR, HALO, HEX, CROSS, RING, WAVE, SLASH, PILLAR, OVAL, HEART }
var sparks := Emit.new("spark", CAP)
var puffs := Emit.new("puff", 130)
var quads: Array[Dictionary] = []
var shake := 0.0
var flash := 0.0

class Emit extends MultiMeshInstance3D:
	var p: Array[PackedFloat32Array] = [] # x y z vx vy vz g drag size grow life max r g b a
	var n := 0
	var buf := PackedFloat32Array()
	func _init(sh: String, cap: int) -> void:
		var q := QuadMesh.new(); q.size = Vector2(1, 1); var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % sh); q.material = m; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = q; mm.instance_count = cap; mm.visible_instance_count = 0; multimesh = mm; buf.resize(cap * 16)
		custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 30, 60)); cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in cap: var a := PackedFloat32Array(); a.resize(16); p.append(a)
	func add(pos: Vector3, v: Vector3, c: Color, size: float, life: float, g := 0.0, drag := 1.5, grow := 0.0) -> void:
		var i := n if n < p.size() else randi() % n
		if n < p.size(): n += 1
		var a := p[i]; a[0] = pos.x; a[1] = pos.y; a[2] = pos.z; a[3] = v.x; a[4] = v.y; a[5] = v.z; a[6] = g; a[7] = drag; a[8] = size; a[9] = grow; a[10] = life; a[11] = life; a[12] = c.r; a[13] = c.g; a[14] = c.b; a[15] = c.a; p[i] = a
	func update(dt: float) -> void:
		var i := 0
		while i < n:
			var a := p[i]; a[10] -= dt
			if a[10] <= 0: n -= 1; p[i] = p[n]; p[n] = a; continue
			a[4] -= a[6] * dt; var k := exp(-a[7] * dt); a[3] *= k; a[4] *= k; a[5] *= k; a[0] += a[3] * dt; a[1] += a[4] * dt; a[2] += a[5] * dt; a[8] += a[9] * dt
			if a[1] < .02 and a[4] < 0: a[1] = .02; a[4] *= -.3
			p[i] = a; var o := i * 16; var s := a[8]; buf[o] = s; buf[o + 5] = s; buf[o + 10] = s; buf[o + 3] = a[0]; buf[o + 7] = a[1]; buf[o + 11] = a[2]; buf[o + 12] = a[12]; buf[o + 13] = a[13]; buf[o + 14] = a[14]; buf[o + 15] = a[15] * minf(1, a[10] / a[11] * 1.8); i += 1
		if n or multimesh.visible_instance_count: multimesh.buffer = buf
		multimesh.visible_instance_count = n

func _init() -> void:
	add_child(sparks); add_child(puffs); var q := QuadMesh.new()
	for i in 34:
		var m := MeshInstance3D.new(); m.mesh = q; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var world := i < 10; var s := ShaderMaterial.new(); s.shader = load("res://shaders/fx_world.gdshader" if world else "res://shaders/fx.gdshader"); s.render_priority = 6; m.material_override = s; m.visible = false; m.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6)); add_child(m); quads.append({"m": m, "s": s, "t": 1.0, "life": 0.0, "rise": 0.0, "world": world})
func quad(kind: int, at: Vector3, life: float, size: float, col: Color, hdr := 3.0, world := false, face := true, tilt := 0.0, dir := 1.0, rise := 0.0) -> void:
	var best := quads[0 if world else 10]
	for q in quads:
		if q.world != world: continue
		if not q.m.visible: best = q; break
		if q.t / q.life > best.t / maxf(best.life, .01): best = q
	var c := col.srgb_to_linear() * hdr; best.t = 0.0; best.life = life; best.rise = rise; var m: MeshInstance3D = best.m; m.visible = true; m.position = at; m.rotation = Vector3(-PI / 2, 0, 0) if world and kind == RING else Vector3(0, 0, tilt); m.scale = Vector3.ONE * size
	var s: ShaderMaterial = best.s; s.set_shader_parameter("kind", kind); s.set_shader_parameter("t", 0.0); s.set_shader_parameter("seed", randf() * TAU); s.set_shader_parameter("dir", dir); s.set_shader_parameter("col", Vector3(c.r, c.g, c.b)); s.set_shader_parameter("face", face)
func burst(at: Vector3, n: int, col: Color, speed := 5.0, size := .08, life := .5, g := 9.0, hdr := 1.0, dir := 0.0, glow := true) -> void:
	var c := col.srgb_to_linear(); c = Color(c.r * hdr, c.g * hdr, c.b * hdr)
	for i in n: var a := randf() * TAU; var s := randf_range(.3, 1) * speed; (sparks if glow else puffs).add(at + Vector3(randf_range(-.1, .1), randf_range(-.1, .1), randf_range(-.1, .1)), Vector3(cos(a) * s * .8 + dir * s * .7, randf_range(-.4, 1) * s, sin(a) * s * .6), c, randf_range(1, 2.4) * size, randf_range(.5, 1) * life, g)
func dust(at: Vector3, n := 10, col := Color("#b89a78"), s := 2.6) -> void:
	var c := col.srgb_to_linear(); c.a = .38
	for i in n: var a := randf() * TAU; var v := randf_range(.3, 1) * s; puffs.add(at, Vector3(cos(a) * v, .15 * v, sin(a) * v * .6), c, randf_range(.25, .55), randf_range(.5, 1), -.4, 3, 1.1)
func hit(at: Vector3, col: Color, s := 1.0, dir := 0.0) -> void: quad(STAR, at, .2, 2.2 * s, col); quad(HALO, at, .3, 2.8 * s, col, 1.6); burst(at, roundi(13 * s), col, 8 * s, .05, .5, 9, 3, dir)
func block(at: Vector3) -> void: quad(HEX, at, .22, 2, Color("#8fe0ff"), 2); burst(at, 8, Color("#bfeaff"), 5, .035, .3, 9, 2)
func parry(at: Vector3) -> void: quad(CROSS, at, .45, 5, Color("#fff2c0"), 4); flash = .35; burst(at, 34, Color("#ffe9a0"), 9, .04, .6, 9, 4)
func ring(at: Vector3, col: Color, size := 7.0, life := .55) -> void: quad(RING, Vector3(at.x, .07, at.z), life, size, col, 3, true, false)
func wave(at: Vector3, col: Color, size := 3.0, life := .5) -> void: quad(WAVE, at, life, size, col, 1.8)
func slash(at: Vector3, col: Color, dir := 1.0, tilt := 0.0, size := 2.6) -> void: quad(SLASH, at, .2, size, col, 3.2, false, false, tilt, dir)
func update(dt: float) -> void:
	sparks.update(dt); puffs.update(dt)
	for q in quads:
		if not q.m.visible: continue
		q.t += dt; if q.rise: q.m.position.y += dt * q.rise
		if q.t >= q.life: q.m.visible = false
		elif q.t >= 0: q.s.set_shader_parameter("t", q.t / q.life)
	shake *= exp(-7 * dt); flash *= exp(-9 * dt)
