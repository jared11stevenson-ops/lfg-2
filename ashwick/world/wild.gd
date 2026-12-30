class_name Wild extends Node3D
## The forest's own business: crows that leave when you come, hares, and a lamp that keeps its distance.
var run: Run; var flocks: Array = []; var hares: Array = []; var lamp: Node3D; var lt := 6.0; var t := 0.0
static var _bird: ArrayMesh; static var _bmat: ShaderMaterial
static func bird() -> ArrayMesh:
	if _bird == null:
		var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [Vector3(0, 0, 0.26), Vector3(-0.07, 0, -0.05), Vector3(0.07, 0, -0.05), Vector3(-0.07, 0, -0.05), Vector3(0, 0, -0.32), Vector3(0.07, 0, -0.05), Vector3(0.05, 0, 0.1), Vector3(0.62, 0, -0.06), Vector3(0.05, 0, -0.12), Vector3(-0.05, 0, 0.1), Vector3(-0.05, 0, -0.12), Vector3(-0.62, 0, -0.06)]: s.set_normal(Vector3.UP); s.add_vertex(v)
		_bird = s.commit(); _bmat = ShaderMaterial.new(); _bmat.shader = load("res://shaders/crow.gdshader"); _bird.surface_set_material(0, _bmat)
	return _bird
func setup(r: Run) -> void:
	run = r; var f := r.forest; var lo := int(Game.setting("gfx", 1)) < 1; var spots: Array = []
	for z in f.zones: if z.has("parts") and spots.size() < 4: spots.append(z.c + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7)))
	for i in 3 if lo else 6: spots.append(f._free(6))
	for p: Vector3 in spots:
		var n := randi_range(4, 8); var L: Array = []; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Models.mesh("crow"); mm.instance_count = n; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = Models.hand(); mi.visibility_range_end = 40; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
		for i in n: var a := randf() * TAU; var q := p + Vector3(cos(a), 0, sin(a)) * randf_range(0.3, 2.4); var y := randf() * TAU; L.append({"p": q, "y": y, "v": Vector3.ZERO}); mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, y), q))
		flocks.append({"c": p, "n": mi, "L": L, "up": -1.0})
	if not f.b.ember: for i in 3 if lo else 6: var p := f._free(5); var o := Models.inst("hare"); add_child(o); o.position = p; o.rotation.y = randf() * TAU; for m: MeshInstance3D in Models.meshes(o): m.visibility_range_end = 40; m.material_override = Models.hand(); hares.append({"n": o, "c": p, "run": -1.0, "d": Vector3.ZERO})
func startle(p: Vector3, r: float) -> void: ## something loud happened here
	for k in flocks: if k.up < 0 and k.c.distance_squared_to(p) < r * r: _up(k, p)
func _up(k: Dictionary, from: Vector3) -> void:
	k.up = 0.0; k.n.multimesh.mesh = bird(); k.n.material_override = null; k.n.extra_cull_margin = 30.0; Sfx.play("wings", -5); if randf() < 0.7: Sfx.play("caw", -8, 0.2)
	for q in k.L: var a := atan2(q.p.z - from.z, q.p.x - from.x) + randf_range(-0.7, 0.7); q.v = Vector3(cos(a), 0, sin(a)) * randf_range(6, 9) + Vector3.UP * randf_range(3.2, 5.5)
func tick(d: float) -> void:
	t += d; var h := run.hero.pos
	for i in range(flocks.size() - 1, -1, -1):
		var k: Dictionary = flocks[i]
		if k.up < 0:
			if k.c.distance_squared_to(h) < 64: _up(k, h)
			continue
		k.up += d; for j in k.L.size(): var q: Dictionary = k.L[j]; q.v = q.v.rotated(Vector3.UP, sin(t + j) * 0.5 * d); q.p += q.v * d; var s := minf(1.0, 0.5 + k.up * 3.0) * maxf(0.0, 1.0 - maxf(0.0, k.up - 3.2)); k.n.multimesh.set_instance_transform(j, Transform3D(Basis(Vector3.UP, atan2(q.v.x, q.v.z)).scaled(Vector3.ONE * maxf(s, 0.001)), q.p))
		if k.up > 4.2: k.n.queue_free(); flocks.remove_at(i)
	for i in range(hares.size() - 1, -1, -1):
		var k: Dictionary = hares[i]
		if k.run < 0:
			if k.c.distance_squared_to(h) < 42: k.run = 0.0; var a := atan2(k.c.z - h.z, k.c.x - h.x) + randf_range(-0.5, 0.5); k.d = Vector3(cos(a), 0, sin(a)); k.n.rotation.y = atan2(k.d.x, k.d.z)
			continue
		k.run += d; k.n.position += k.d * 9.5 * d; k.n.position.y = absf(sin(k.run * 11.0)) * 0.42; k.n.rotation.x = -cos(k.run * 11.0) * 0.3; if k.run > 2.6: k.n.queue_free(); hares.remove_at(i)
	_far(d, h)
func _far(d: float, h: Vector3) -> void: ## a hundred paces off, always. It goes out when you get near, and there is another
	if not run.phase in [Run.P.LOOT, Run.P.DONE] or run.dv.inside():
		if lamp: lamp.queue_free(); lamp = null
		return
	if lamp == null:
		lt -= d; if lt > 0: return
		var a := -PI / 2 + randf_range(-0.8, 0.8); var p := h + Vector3(cos(a), 0, sin(a)) * randf_range(17, 21); if absf(p.x) > 112 or absf(p.z) > 112: lt = 4.0; return
		var q := run.forest.push(p.x, p.z, 0.6); lamp = Models.inst("lamp"); add_child(lamp); lamp.position = Vector3(q.x, 0, q.y); return
	var l := lamp.position.distance_to(h); if l < 9.5 or l > 34: run.fx.burst(lamp.position + Vector3.UP * 2.4, Color(0.5, 0.5, 0.55), 6, 1.2); if l < 12: Sfx.play("creak", -14)
	if l < 9.5 or l > 34: lamp.queue_free(); lamp = null; lt = randf_range(9, 20)
