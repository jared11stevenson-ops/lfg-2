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
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/prop.gdshader"); m.set_shader_parameter("detail", detail()); m.set_shader_parameter("leaf", load("res://assets/tex/leaf.webp")); m.set_shader_parameter("kit", load("res://assets/tex/kit_a.webp")); m.set_shader_parameter("kitn", load("res://assets/tex/kit_n.webp"))
	for k in p: m.set_shader_parameter(k, p[k])
	return m
static var _scan := {}
static func scan_tex(n: String) -> Texture2D: var q := "res://assets/tex/scan_%s.webp" % n; return load(q) if ResourceLoader.exists(q) else null
static func scan(n: String) -> ShaderMaterial:
	if not _scan.has(n): var m := ShaderMaterial.new(); m.shader = load("res://shaders/scan.gdshader"); m.set_shader_parameter("occlude", 1.0); m.set_shader_parameter("scan", scan_tex(n)); m.set_shader_parameter("scann", scan_tex(n + "_n")); _scan[n] = m
	return _scan[n]
static var _cast := {}
static func cast(n: String) -> ShaderMaterial: ## baked characters, see tools/cast
	if not _cast.has(n): var m := ShaderMaterial.new(); m.shader = load("res://shaders/cast.gdshader"); m.set_shader_parameter("a_tex", load("res://assets/cast/%s_a.webp" % n)); m.set_shader_parameter("b_tex", load("res://assets/cast/%s_b.webp" % n)); _cast[n] = m
	return _cast[n]
static var _crowd := {}
static func crowd(n: String) -> Dictionary: ## {mesh, mat} for a horde creature baked by tools/cast/vat.py, or {} when there is none
	if _crowd.has(n): return _crowd[n]
	var fp := "res://assets/cast/%s.crowd" % n; if not FileAccess.file_exists(fp): return {}
	var f := FileAccess.open(fp, FileAccess.READ); var q := f.get_buffer(20).to_int32_array(); var nv := q[0]; var fr := q[2] + q[3] + q[4]; var uf := f.get_buffer(nv * 8).to_float32_array(); var ix := f.get_buffer(q[1] * 4).to_int32_array()
	for i in range(0, ix.size(), 3): var w := ix[i + 1]; ix[i + 1] = ix[i + 2]; ix[i + 2] = w # the engine faces triangles the other way round: without this they are drawn inside out
	var uv := PackedVector2Array(); uv.resize(nv); for i in nv: uv[i] = Vector2(uf[i * 2], uf[i * 2 + 1])
	var P := PackedFloat32Array(); P.resize(nv * fr * 4); var N := PackedByteArray(); N.resize(nv * fr * 4); var v0 := PackedVector3Array(); v0.resize(nv); var n0 := PackedVector3Array(); n0.resize(nv)
	for k in fr:
		var d := f.get_buffer(nv * 24).to_float32_array()
		for i in nv:
			var s := i * 6; var o := (k * nv + i) * 4; P[o] = d[s]; P[o + 1] = d[s + 1]; P[o + 2] = d[s + 2]; N[o] = int(d[s + 3] * 127.5 + 127.5); N[o + 1] = int(d[s + 4] * 127.5 + 127.5); N[o + 2] = int(d[s + 5] * 127.5 + 127.5); N[o + 3] = 255
			if k == 0: v0[i] = Vector3(d[s], d[s + 1], d[s + 2]); n0[i] = Vector3(d[s + 3], d[s + 4], d[s + 5])
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = v0; A[Mesh.ARRAY_NORMAL] = n0; A[Mesh.ARRAY_TEX_UV] = uv; A[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
	var pi := Image.create_from_data(nv, fr, false, Image.FORMAT_RGBAF, P.to_byte_array()); pi.convert(Image.FORMAT_RGBAH); var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/horde.gdshader"); mt.set_shader_parameter("pos_tex", ImageTexture.create_from_image(pi)); mt.set_shader_parameter("nor_tex", ImageTexture.create_from_image(Image.create_from_data(nv, fr, false, Image.FORMAT_RGBA8, N)))
	mt.set_shader_parameter("a_tex", load("res://assets/cast/%s_a.webp" % n)); mt.set_shader_parameter("b_tex", load("res://assets/cast/%s_b.webp" % n)); mt.set_shader_parameter("frames", Vector3i(q[2], q[3], q[4])); _crowd[n] = {"mesh": m, "mat": mt}; return _crowd[n]
static func tier(n: String, l: int) -> String: return n + str(l) if l > 1 and ResourceLoader.exists(path(n + str(l))) else n ## a building as it looks at level l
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
		if sm and sm.resource_name.begins_with("cast_"): m.material_override = cast(sm.resource_name.substr(5)); continue
		if sm and sm.resource_name == "ashwick_scan": m.material_override = scan(r.name)
		elif sm == null or sm.resource_name == "ashwick_vc": m.material_override = mat() if m.skin else (hand() if String(r.name).begins_with("w_") else pmat()) # custom GLBs keep their own materials
static func meshes(r: Node) -> Array[Node]: return r.find_children("*", "MeshInstance3D", true, false)
static func mesh(n: String) -> Mesh:
	if not _mesh.has(n):
		var r := scene(n).instantiate(); _mesh[n] = (r.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh; r.free()
	return _mesh[n]
