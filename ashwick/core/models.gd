class_name Models
## Loads GLBs from assets/models. Swap any GLB for another: keep the file name, bone names (handR) and animation names.
static var _mesh := {}
static var _scene := {}
static var char_mat: ShaderMaterial
static func mat() -> ShaderMaterial:
	if char_mat == null:
		char_mat = ShaderMaterial.new(); char_mat.shader = load("res://shaders/character.gdshader")
	return char_mat
static var prop_mat: ShaderMaterial
static func pmat() -> ShaderMaterial:
	if prop_mat == null: prop_mat = ShaderMaterial.new(); prop_mat.shader = load("res://shaders/character.gdshader"); prop_mat.set_shader_parameter("rim_str", 0.0)
	return prop_mat
static func path(n: String) -> String: return "res://assets/models/%s.glb" % n
static func scene(n: String) -> PackedScene:
	if not _scene.has(n): _scene[n] = load(path(n))
	return _scene[n]
static func inst(n: String) -> Node3D:
	var r: Node3D = scene(n).instantiate(); r.name = n; paint(r); return r
static func paint(r: Node) -> void:
	for m: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		var sm := m.mesh.surface_get_material(0)
		if sm == null or sm.resource_name == "ashwick_vc": m.material_override = mat() if m.skin else pmat() # custom GLBs keep their own materials
static func meshes(r: Node) -> Array[Node]: return r.find_children("*", "MeshInstance3D", true, false)
static func mesh(n: String) -> Mesh:
	if not _mesh.has(n):
		var r := scene(n).instantiate(); _mesh[n] = (r.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh; r.free()
	return _mesh[n]
