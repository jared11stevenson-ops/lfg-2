class_name Models
## Loads GLBs from assets/models. Swap any GLB for another: keep the file name, bone names (handR) and animation names.
static var _mesh := {}
static var _scene := {}
static var char_mat: ShaderMaterial
static func mat() -> ShaderMaterial:
	if char_mat == null:
		char_mat = ShaderMaterial.new(); char_mat.shader = load("res://shaders/character.gdshader"); char_mat.set_shader_parameter("detail", detail())
	return char_mat
static var prop_mat: ShaderMaterial
static func pmat() -> ShaderMaterial:
	if prop_mat == null: prop_mat = surface({"occlude": 1.0, "sway": 0.6})
	return prop_mat
static var _hand: ShaderMaterial
static func hand() -> ShaderMaterial: ## things people hold: never sway, never fade out
	if _hand == null: _hand = surface()
	return _hand
static func detail() -> Texture2DArray: return load("res://assets/tex/detail.webp")
static func surface(p := {}) -> ShaderMaterial: ## the material every static thing uses
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/prop.gdshader"); m.set_shader_parameter("detail", detail()); m.set_shader_parameter("leaf", load("res://assets/tex/leaf.webp"))
	for k in p: m.set_shader_parameter(k, p[k])
	return m
static var _scan := {}
static func scan_tex(n: String) -> Texture2D: var q := "res://assets/tex/scan_%s.webp" % n; return load(q) if ResourceLoader.exists(q) else null
static func scan(n: String) -> ShaderMaterial:
	if not _scan.has(n): _scan[n] = surface({"occlude": 1.0, "scan": scan_tex(n)})
	return _scan[n]
static func path(n: String) -> String: return "res://assets/models/%s.glb" % n
static func scene(n: String) -> PackedScene:
	if not _scene.has(n): _scene[n] = load(path(n))
	return _scene[n]
static func inst(n: String) -> Node3D:
	var r: Node3D = scene(n).instantiate(); r.name = n; paint(r); if FIRES.has(n): r.add_child(flame(FIRES[n][0], FIRES[n][1])); var fl := Flicker.make(Color("ff9a48"), 2.6, 9.0); fl.position = FIRES[n][0] + Vector3.UP * 1.1; r.add_child(fl)
	if LAMPS.has(n): var fl := Flicker.make(Color("ffb465"), LAMPS[n][1], LAMPS[n][2]); fl.position = LAMPS[n][0]; r.add_child(fl)
	return r
const LAMPS := {"wagon": [Vector3(0, 1.5, -2.0), 2.2, 7.5], "lamp": [Vector3(0.62, 2.3, 0), 4.6, 7.8], "lantern": [Vector3(0, 0.6, 0), 1.6, 5.5], "f_hearth": [Vector3(0, 0.8, 0.9), 2.0, 6.0]}
const FIRES := {"bonfire": [Vector3(0, 0.12, 0), 1.9], "camp": [Vector3(0, 0.12, 1.2), 1.15]}
static var fire_mat: ShaderMaterial
static func flame(p: Vector3, s: float) -> MeshInstance3D:
	if fire_mat == null: fire_mat = ShaderMaterial.new(); fire_mat.shader = load("res://shaders/flame.gdshader")
	var m := MeshInstance3D.new(); var q := QuadMesh.new(); m.mesh = q; m.material_override = fire_mat; m.position = p; m.scale = Vector3.ONE * s; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.extra_cull_margin = 2.0; return m
static func paint(r: Node) -> void:
	for m: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		var sm := m.mesh.surface_get_material(0)
		if sm and sm.resource_name == "ashwick_scan": m.material_override = scan(r.name)
		elif sm == null or sm.resource_name == "ashwick_vc": m.material_override = mat() if m.skin else (hand() if String(r.name).begins_with("w_") else pmat()) # custom GLBs keep their own materials
static func meshes(r: Node) -> Array[Node]: return r.find_children("*", "MeshInstance3D", true, false)
static func mesh(n: String) -> Mesh:
	if not _mesh.has(n):
		var r := scene(n).instantiate(); _mesh[n] = (r.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh; r.free()
	return _mesh[n]
