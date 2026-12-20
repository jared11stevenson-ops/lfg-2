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

static func set_globals(moss: Color, moss_amt: float, wet: float, wind: float) -> void:
	ensure_globals()
	RenderingServer.global_shader_parameter_set("world_moss", Vector4(moss.r, moss.g, moss.b, moss_amt))
	RenderingServer.global_shader_parameter_set("world_wet", wet)
	RenderingServer.global_shader_parameter_set("world_wind", Vector4(0.8, 0.6, wind, 1.1))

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
		"grass": m = shader_mat("res://shaders/world_foliage.gdshader", {"wind_mul": 0.5, "sway_height": 0.6, "backlight": 0.5})
		"emit": m = shader_mat("res://shaders/world_prop.gdshader", {"emission_v": 4.0, "detail": 0.2, "moss_mul": 0.0, "roughness_v": 0.6})
		"glow": m = shader_mat("res://shaders/world_prop.gdshader", {"emission_v": 2.2, "detail": 0.3, "moss_mul": 0.0, "roughness_v": 0.5})
		"metal": m = shader_mat("res://shaders/world_prop.gdshader", {"metallic_v": 0.75, "roughness_v": 0.5, "moss_mul": 0.15, "detail": 0.9})
		"flesh": m = shader_mat("res://shaders/world_prop.gdshader", {"wet_gloss": 0.55, "moss_mul": 0.0, "pulse": 0.015, "roughness_v": 0.5})
		"glass": m = shader_mat("res://shaders/world_prop.gdshader", {"emission_v": 1.6, "roughness_v": 0.1, "moss_mul": 0.0, "detail": 0.1})
		"wax": m = shader_mat("res://shaders/world_prop.gdshader", {"roughness_v": 0.55, "moss_mul": 0.0, "detail": 0.25})
		"fire":
			m = ShaderMaterial.new(); m.shader = load("res://shaders/world_fire.gdshader"); m.set_shader_parameter("noise_tex", tex(NOISE))
		"cloth": m = shader_mat("res://shaders/world_prop.gdshader", {"roughness_v": 1.0, "moss_mul": 0.1, "detail": 0.6, "wind_mul": 0.6})
		_: m = shader_mat("res://shaders/world_prop.gdshader", {})
	_mats[kind] = m
	return m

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

## One static prop instance.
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
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis_end > 0.0:
			mi.visibility_range_end = vis_end
			mi.visibility_range_end_margin = 6.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		parent.add_child(mi)
