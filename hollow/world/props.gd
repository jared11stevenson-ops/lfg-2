class_name Props
extends RefCounted
## Blender-made world props (art/props/*.glb, made by tools/blender/gen_props.py).
## Surfaces are matched by material name to world_* shader materials. Meshes are cached and shared.

const NOISE := "res://art/props/tex/noise.png"
const LITTER := "res://art/props/tex/litter.png"
static var _meshes := {}
static var _mats := {}
static var _globals_done := false
static var _tex := {}
## Render quality for world dressing: 0 low, 1 medium (phone default), 2 high.
## Read from Game.settings.quality when that exists (refresh_quality() runs at every world build).
static var quality := 1
static var force_quality := -1   # tools/tests: pin a level regardless of settings

static func refresh_quality() -> void:
	if force_quality >= 0:
		quality = clampi(force_quality, 0, 2)
		return
	var q = 1
	var g = Engine.get_main_loop().root.get_node_or_null("/root/Game") if Engine.get_main_loop() else null
	if g:
		var st = g.get("settings")
		if st is Dictionary and st.has("quality"): q = int(st.quality)
		elif st is Object and "quality" in st: q = int(st.quality)
	quality = clampi(q, 0, 2)

## Per-quality scalars: pick(low, med, high).
static func qv(lo, med, hi):
	return [lo, med, hi][quality]

## Draw distances scale with quality; the gameplay fog swallows everything past ~60 m anyway.
static func vis_scale() -> float:
	return qv(0.75, 1.0, 1.3)

static func tex(path: String) -> Texture2D:
	if not _tex.has(path): _tex[path] = load(path)
	return _tex[path]

## Global shader parameters every world shader reads; safe to call repeatedly.
static func ensure_globals() -> void:
	if _globals_done: return
	_globals_done = true
	RenderingServer.global_shader_parameter_add("world_moss", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.12, 0.16, 0.07, 0.5))
	RenderingServer.global_shader_parameter_add("world_wet", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.3)
	RenderingServer.global_shader_parameter_add("world_wind", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.8, 0.6, 0.6, 1.0))
	# v0.8: flood line for the Drowned Mill (level, high-water mark, on); off everywhere else
	RenderingServer.global_shader_parameter_add("world_flood", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 0, 0))

static func set_globals(moss: Color, moss_amt: float, wet: float, wind: float) -> void:
	ensure_globals()
	set_flood(0.0, 0.0, false)   # every world build starts dry; the mill turns it on
	RenderingServer.global_shader_parameter_set("world_moss", Vector4(moss.r, moss.g, moss.b, moss_amt))
	RenderingServer.global_shader_parameter_set("world_wet", wet)
	RenderingServer.global_shader_parameter_set("world_wind", Vector4(0.8, 0.6, wind, 1.1))

static func set_flood(level: float, mark: float, on: bool) -> void:
	ensure_globals()
	RenderingServer.global_shader_parameter_set("world_flood", Vector4(level, mark, 1.0 if on else 0.0, 0.0))

static func shader_mat(shader_path: String, params: Dictionary = {}) -> ShaderMaterial:
	ensure_globals()
	var m = ShaderMaterial.new()
	m.shader = load(shader_path)
	m.set_shader_parameter("noise_tex", tex(NOISE))
	for k in params: m.set_shader_parameter(k, params[k])
	return m

## Material by class name (as written by gen_props.py): solid, foliage, emit, metal, flesh, glass, wax, bark.
static func mat(kind: String) -> Material:
	if _mats.has(kind): return _mats[kind]
	var m: Material
	match kind:
		"foliage": m = shader_mat("res://shaders/world_foliage.gdshader", {"wind_mul": 1.0, "sway_height": 12.0})
		"grass": m = shader_mat("res://shaders/world_foliage.gdshader", {"wind_mul": 0.5, "sway_height": 0.6, "backlight": 0.5, "near_fade": 0.0})
		"emit": m = shader_mat("res://shaders/world_prop.gdshader", {"emission_v": 4.0, "detail": 0.2, "moss_mul": 0.0, "roughness_v": 0.6})
		"glow": m = shader_mat("res://shaders/world_prop.gdshader", {"emission_v": 2.2, "detail": 0.3, "moss_mul": 0.0, "roughness_v": 0.5})
		"metal": m = shader_mat("res://shaders/world_prop.gdshader", {"metallic_v": 0.4, "roughness_v": 0.6, "moss_mul": 0.15, "detail": 0.9})
		"flesh": m = shader_mat("res://shaders/world_prop.gdshader", {"wet_gloss": 0.55, "moss_mul": 0.0, "pulse": 0.015, "roughness_v": 0.5})
		"glass": m = shader_mat("res://shaders/world_prop.gdshader", {"emission_v": 1.6, "roughness_v": 0.1, "moss_mul": 0.0, "detail": 0.1})
		"wax": m = shader_mat("res://shaders/world_prop.gdshader", {"roughness_v": 0.55, "moss_mul": 0.0, "detail": 0.25})
		"fire":
			m = ShaderMaterial.new(); m.shader = load("res://shaders/world_fire.gdshader"); m.set_shader_parameter("noise_tex", tex(NOISE))
		"cloth": m = shader_mat("res://shaders/world_prop.gdshader", {"roughness_v": 1.0, "moss_mul": 0.1, "detail": 0.6, "wind_mul": 0.6})
		_: m = shader_mat("res://shaders/world_prop.gdshader", {})
	_mats[kind] = m
	return m

## v0.5: lit windows and lanterns burn brighter after dusk (refuge time of day; 0 restores the defaults).
## The materials are shared with every world, so Refuge resets this when it leaves the tree.
static func night_glow(t: float) -> void:
	if _mats.has("glow"): _mats["glow"].set_shader_parameter("emission_v", 2.2 * (1.0 + 0.9 * t))
	if _mats.has("emit"): _mats["emit"].set_shader_parameter("emission_v", 4.0 * (1.0 + 0.35 * t))

static func mesh(name: String) -> Mesh:
	if _meshes.has(name): return _meshes[name]
	var m: Mesh = null
	var path = "res://art/props/%s.glb" % name
	if ResourceLoader.exists(path):
		var ps = load(path)
		if ps is PackedScene:
			var inst = ps.instantiate()
			var mi = _find_mi(inst)
			if mi: m = mi.mesh
			inst.free()
	if m:
		for i in m.get_surface_count():
			var sm = m.surface_get_material(i)
			var nm = sm.resource_name if sm else "solid"
			if name.begins_with("grass") or name == "fern": nm = "grass" if nm == "foliage" else nm
			m.surface_set_material(i, mat(nm))
	else:
		push_warning("Props: missing " + path)
	_meshes[name] = m
	return m

static func _find_mi(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D: return n
	for c in n.get_children():
		var r = _find_mi(c)
		if r: return r
	return null

## Dithered fade-out over the last stretch of the visibility range (no popping).
static func fade(gi: GeometryInstance3D, end: float, margin: float = -1.0) -> void:
	gi.visibility_range_end = end
	gi.visibility_range_end_margin = margin if margin > 0.0 else clampf(end * 0.15, 3.0, 10.0)
	gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

## Lights switch off smoothly past `begin` metres (Mobile: fewer lights per object, less shading).
static func light_fade(l: Light3D, begin: float) -> void:
	l.distance_fade_enabled = true
	l.distance_fade_begin = begin * vis_scale()
	l.distance_fade_length = 10.0
	l.distance_fade_shadow = begin * 0.5

## v1.0.2 camera: only walls (layer 1) and big occluders (CAM_LAYER) shorten the follow camera's arm.
## A solid prop counts as a big occluder when it stands at least BIG_H tall and BIG_W wide; it then also
## gets a camera-only copy of its box on a sibling body (layer CAM_LAYER, nothing collides with it).
## Small props never pull the camera in: in a world whose prop body is on layer 1 (the town) they go to a
## sibling body on layer 16 instead, which bodies and sight rays still hit (actors mask 1 | 16).
const CAM_LAYER := 64
const SMALL_LAYER := 16
const BIG_H := 1.8
const BIG_W := 1.0

static func _sibling_body(body: StaticBody3D, key: String, layer: int) -> StaticBody3D:
	if body.has_meta(key):
		var b = body.get_meta(key)
		if is_instance_valid(b): return b
	var p := body.get_parent()
	if p == null: return null
	var sb := StaticBody3D.new()
	sb.name = body.name + "_" + key
	sb.collision_layer = layer; sb.collision_mask = 0
	p.add_child(sb)
	sb.transform = body.transform
	body.set_meta(key, sb)
	return sb

## Simple collider for a solid prop: a box from the mesh's footprint (shrunk so it never reaches
## further than the visible silhouette), added to a shared StaticBody3D.
static func add_collider(body: StaticBody3D, name: String, xf: Transform3D, shrink: float = 0.8, min_h: float = 0.6) -> void:
	var m = mesh(name)
	if m == null: return
	var bb: AABB = m.get_aabb()
	var sc = xf.basis.get_scale()
	var cs = CollisionShape3D.new()
	var bs = BoxShape3D.new()
	bs.size = Vector3(maxf(bb.size.x * shrink, 0.2), maxf(bb.size.y, min_h), maxf(bb.size.z * shrink, 0.2)) * sc
	cs.shape = bs
	var ctr = bb.get_center(); ctr.y = maxf(bb.size.y, min_h) * 0.5 + bb.position.y
	var rot = xf.basis.orthonormalized()
	cs.transform = Transform3D(rot, xf.origin + rot * (ctr * sc))
	var big: bool = bs.size.y >= BIG_H and maxf(bs.size.x, bs.size.z) >= BIG_W
	var home := body
	if not big and body.collision_layer & 1:
		var small := _sibling_body(body, "small", SMALL_LAYER)
		if small: home = small
	home.add_child(cs)
	if big and not (body.collision_layer & 1):
		var cb := _sibling_body(body, "cam", CAM_LAYER)
		if cb:
			var cs2 := CollisionShape3D.new()
			cs2.shape = bs
			cs2.transform = cs.transform
			cb.add_child(cs2)

static func add(parent: Node, name: String, pos: Vector3, yaw: float = 0.0, s: float = 1.0, shadow: bool = true) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = mesh(name)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = pos
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * s
	return mi

static func add_xf(parent: Node, name: String, xf: Transform3D, shadow: bool = true) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = mesh(name)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.transform = xf
	return mi

## Many instances of one prop. Split into spatial chunks so each chunk culls and fades on its own.
static func multi(parent: Node, name: String, xfs: Array, chunk: float = 24.0, vis_end: float = 0.0, shadow: bool = true) -> void:
	if xfs.is_empty(): return
	var m = mesh(name)
	if m == null: return
	var buckets := {}
	for xf in xfs:
		var k = Vector2i(int(floor(xf.origin.x / chunk)), int(floor(xf.origin.z / chunk)))
		if not buckets.has(k): buckets[k] = []
		buckets[k].append(xf)
	for k in buckets:
		var arr: Array = buckets[k]
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = arr.size()
		for i in arr.size(): mm.set_instance_transform(i, arr[i])
		var mi = MultiMeshInstance3D.new()
		mi.multimesh = mm
		var proxy = shadow_proxy(name) if shadow and quality < 2 else null
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and proxy == null else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis_end > 0.0: fade(mi, vis_end * vis_scale())
		parent.add_child(mi)
		if proxy:
			# a few-dozen-triangle stand-in draws the shadow instead of the 1-2k triangle tree
			var pm = MultiMesh.new()
			pm.transform_format = MultiMesh.TRANSFORM_3D
			pm.mesh = proxy
			pm.instance_count = arr.size()
			for i in arr.size(): pm.set_instance_transform(i, arr[i])
			var pi = MultiMeshInstance3D.new()
			pi.multimesh = pm
			pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			if vis_end > 0.0: pi.visibility_range_end = vis_end * vis_scale()
			parent.add_child(pi)

## Baked far-forest cards (see tools/shot_world.gd bake_cards). Column world sizes [width, height].
const CARD_TEX := "res://art/props/tex/tree_cards.png"
const CARD_SIZE := [Vector2(6.29, 12.57), Vector2(7.28, 14.56), Vector2(4.95, 9.89), Vector2(7.63, 15.25)]
const CARD_COL := {"pine_0": 0, "pine_1": 1, "pine_2": 2, "dead_tree_0": 3, "dead_tree_1": 3, "dead_tree_2": 3}
static var _card_mesh: QuadMesh

## Impostor trees: items = [[Vector3 pos, int column, float scale], ...]. One quad (2 tris) each, no shadow.
static func cards(parent: Node, items: Array, chunk: float = 40.0, vis_end: float = 0.0) -> void:
	if items.is_empty() or not ResourceLoader.exists(CARD_TEX): return
	if _card_mesh == null:
		_card_mesh = QuadMesh.new(); _card_mesh.size = Vector2(1, 1); _card_mesh.center_offset = Vector3(0, 0.5, 0)
		var m = ShaderMaterial.new(); m.shader = load("res://shaders/world_card.gdshader")
		m.set_shader_parameter("card_tex", tex(CARD_TEX))
		ensure_globals()
		_card_mesh.material = m
	var buckets := {}
	for it in items:
		var k = Vector2i(int(floor(it[0].x / chunk)), int(floor(it[0].z / chunk)))
		if not buckets.has(k): buckets[k] = []
		buckets[k].append(it)
	for k in buckets:
		var arr: Array = buckets[k]
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _card_mesh
		mm.instance_count = arr.size()
		for i in arr.size():
			var it = arr[i]
			var sz: Vector2 = CARD_SIZE[it[1]] * it[2]
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sz.x, sz.y, 1.0)), it[0] + Vector3(0, -0.2 * it[2], 0)))
			mm.set_instance_custom_data(i, Color(it[1] / 4.0, fposmod(it[0].x * 0.37 + it[0].z * 0.11, 1.0), 0, 0))
		var mi = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 8.0
		if vis_end > 0.0: fade(mi, vis_end * vis_scale())
		parent.add_child(mi)

static var _proxies := {}
## Low-poly shadow caster for big props (pines: stacked cones, dead trees: trunk + limbs, houses: box + roof).
static func shadow_proxy(name: String) -> Mesh:
	if _proxies.has(name): return _proxies[name]
	var src = mesh(name)
	var out: Mesh = null
	if src:
		var bb: AABB = src.get_aabb()
		var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var c = bb.get_center()
		if name.begins_with("pine"):
			var r = minf(bb.size.x, bb.size.z) * 0.46
			_cone(st, Vector3(c.x, bb.position.y + bb.size.y * 0.12, c.z), r, bb.size.y * 0.5, 7)
			_cone(st, Vector3(c.x, bb.position.y + bb.size.y * 0.42, c.z), r * 0.72, bb.size.y * 0.58, 7)
			_cone(st, Vector3(c.x, bb.position.y, c.z), 0.25, bb.size.y * 0.2, 5)
		elif name.begins_with("dead_tree"):
			_cone(st, Vector3(0, bb.position.y, 0), 0.35, bb.size.y * 0.75, 5)
			for k in 3:
				var a = TAU * k / 3.0 + 0.4
				var base = Vector3(0, bb.size.y * (0.45 + k * 0.1), 0)
				var tip = base + Vector3(cos(a), 0.7, sin(a)) * minf(bb.size.x, bb.size.z) * 0.45
				_limb(st, base, tip, 0.12)
		elif name.begins_with("orchard_tree"):
			# v0.8: short trunk and a wide spray of limbs (the leaves are sparse; the limbs make the dappled shadow)
			_cone(st, Vector3(0, bb.position.y, 0), 0.3, bb.size.y * 0.5, 5)
			for k in 5:
				var a = TAU * k / 5.0 + 0.3
				var base = Vector3(0, bb.size.y * 0.38, 0)
				var tip = base + Vector3(cos(a) * minf(bb.size.x, bb.size.z) * 0.42, bb.size.y * 0.32, sin(a) * minf(bb.size.x, bb.size.z) * 0.42)
				_limb(st, base, tip, 0.1)
		elif name.begins_with("house") or name in ["farmhouse", "barn"]:
			var bx = BoxMesh.new(); bx.size = Vector3(bb.size.x * 0.92, bb.size.y * 0.62, bb.size.z * 0.92)
			st.append_from(bx, 0, Transform3D(Basis(), Vector3(c.x, bb.position.y + bb.size.y * 0.31, c.z)))
			var pr = PrismMesh.new(); pr.size = Vector3(bb.size.x * 0.95, bb.size.y * 0.38, bb.size.z * 0.95)
			st.append_from(pr, 0, Transform3D(Basis(), Vector3(c.x, bb.position.y + bb.size.y * 0.81, c.z)))
		else:
			_proxies[name] = null
			return null
		out = st.commit()
	_proxies[name] = out
	return out

static func _cone(st: SurfaceTool, base: Vector3, r: float, h: float, seg: int) -> void:
	var tip = base + Vector3(0, h, 0)
	for i in seg:
		var a0 = TAU * i / seg; var a1 = TAU * (i + 1) / seg
		var p0 = base + Vector3(cos(a0) * r, 0, sin(a0) * r); var p1 = base + Vector3(cos(a1) * r, 0, sin(a1) * r)
		st.add_vertex(p0); st.add_vertex(tip); st.add_vertex(p1)
		st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(base)

static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, r: float) -> void:
	var d = (b - a).normalized()
	var s1 = d.cross(Vector3.UP).normalized() * r
	if s1.length() < 0.01: s1 = Vector3(r, 0, 0)
	var s2 = d.cross(s1).normalized() * r
	var q = [s1, s2, -s1, -s2]
	for i in 4:
		var u = q[i]; var v = q[(i + 1) % 4]
		st.add_vertex(a + u); st.add_vertex(b + u); st.add_vertex(b + v)
		st.add_vertex(a + u); st.add_vertex(b + v); st.add_vertex(a + v)
