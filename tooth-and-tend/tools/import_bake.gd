extends SceneTree
# godot --path . -s tools/import_bake.gd -- <bake dir>
# Needs a real renderer (not --headless), or instance positions are lost. Converts the output of tools/bake/bake.cjs into meshes and scenes under assets/.
var data: PackedByteArray
const HARD := {"nose": "#191414", "tooth": "#f3ead2", "claw": "#2b2420", "horn": "#6d6152", "tongue": "#b8434a"}
const BANNER := {"redrock": "#c23a22", "frost": "#1f6f86", "jungle": "#d8a020", "caldera": "#b01c14"}
const GRASS := {"meadow": ["#4d6e20", "#a3b84c"], "redrock": ["#9a7a34", "#d8b45c"], "jungle": ["#2f5a1c", "#8ab040"]}

func f32(r) -> PackedFloat32Array: return data.slice(r[0], r[0] + r[1]).to_float32_array()
func i32(r) -> PackedInt32Array: return data.slice(r[0], r[0] + r[1]).to_int32_array()
func v3(r) -> PackedVector3Array:
	var f := f32(r); var o := PackedVector3Array(); o.resize(f.size() / 3)
	for i in o.size(): o[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return o
func cols(r) -> PackedColorArray:
	var o := PackedColorArray(); var n: int = r[1] / 4; o.resize(n)
	for i in n: o[i] = Color8(data[r[0] + i * 4], data[r[0] + i * 4 + 1], data[r[0] + i * 4 + 2], data[r[0] + i * 4 + 3])
	return o
# Floats rather than packed bytes: the OpenGL fallback renderer reads a packed custom channel as zero.
func unorm(r) -> PackedFloat32Array:
	var o := PackedFloat32Array(); o.resize(r[1])
	for i in o.size(): o[i] = data[r[0] + i] / 255.
	return o
func flip(a: PackedInt32Array) -> PackedInt32Array: # Godot's front faces wind clockwise
	for i in range(0, a.size(), 3): var t := a[i + 1]; a[i + 1] = a[i + 2]; a[i + 2] = t
	return a

func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	noise()
	for k in ["wolf", "tiger", "bear", "lion", "rhino", "gorilla"]: beast(dir, k)
	for k in ["meadow", "redrock", "frost", "jungle", "caldera"]: place(dir, k)
	items(dir); quit()

func noise() -> void:
	var n := FastNoiseLite.new(); n.noise_type = FastNoiseLite.TYPE_PERLIN; n.frequency = .035; n.fractal_octaves = 4; n.seed = 7
	var im := n.get_seamless_image(256, 256); im.convert(Image.FORMAT_L8); im.save_png("res://assets/noise/noise.png")

func beast(dir: String, k: String) -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/beasts/%s.json" % k)); data = FileAccess.get_file_as_bytes(dir + "/beasts/%s.bin" % k)
	var J: Array = m.joints
	for lod in m.lods:
		var L: Dictionary = m.lods[lod]; var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v3(L.pos); a[Mesh.ARRAY_NORMAL] = v3(L.nor); a[Mesh.ARRAY_TANGENT] = f32(L.tan); a[Mesh.ARRAY_COLOR] = cols(L.col); a[Mesh.ARRAY_CUSTOM0] = f32(L.c0); a[Mesh.ARRAY_CUSTOM1] = unorm(L.c1); a[Mesh.ARRAY_BONES] = i32(L.si); a[Mesh.ARRAY_WEIGHTS] = f32(L.sw); a[Mesh.ARRAY_INDEX] = flip(i32(L.idx))
		var mesh := ArrayMesh.new(); var fl := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fl)
		var P := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var B := PackedInt32Array(); var W := PackedFloat32Array(); var I := PackedInt32Array()
		for h in m.hard:
			var p := v3(h.pos); var o := Vector3(J[h.b][0], J[h.b][1], J[h.b][2]); var s := P.size()
			for i in p.size(): P.append(p[i] + o); C.append(Color(HARD[h.mat])); B.append_array([int(h.b), 0, 0, 0]); W.append_array([1., 0., 0., 0.]); I.append(s + i)
			N.append_array(v3(h.nor))
		var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = P; b[Mesh.ARRAY_NORMAL] = N; b[Mesh.ARRAY_COLOR] = C; b[Mesh.ARRAY_BONES] = B; b[Mesh.ARRAY_WEIGHTS] = W; b[Mesh.ARRAY_INDEX] = flip(I)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b); mesh.custom_aabb = AABB(Vector3(-2.5, -1, -2.5), Vector3(5, 4.5, 5))
		print(k, " ", lod, " ", a[Mesh.ARRAY_INDEX].size() / 3, " err ", ResourceSaver.save(mesh, "res://assets/beasts/%s_%s.res" % [k, lod], ResourceSaver.FLAG_COMPRESS))
	m.erase("lods"); m.erase("hard"); FileAccess.open("res://assets/beasts/%s.json" % k, FileAccess.WRITE).store_string(JSON.stringify(m))

func geo(it: Dictionary) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v3(it.pos); a[Mesh.ARRAY_NORMAL] = v3(it.nor); a[Mesh.ARRAY_COLOR] = cols(it.col); a[Mesh.ARRAY_INDEX] = flip(i32(it.idx))
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
func mat(n: String) -> ShaderMaterial: var s := ShaderMaterial.new(); s.shader = load("res://shaders/%s.gdshader" % n); return s

func place(dir: String, k: String) -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/places/%s.json" % k)); data = FileAccess.get_file_as_bytes(dir + "/places/%s.bin" % k)
	var root := Node3D.new(); root.name = k; var cache := {}
	for it in m["items"]:
		var fx: String = it.fx; var node: Node3D
		if fx == "flame": node = Marker3D.new(); node.position = Vector3(it.at[0], it.at[1], it.at[2]); node.set_meta("size", it.s)
		else:
			var name: String = {"two": "prop_two"}.get(fx, fx); var M: Material = cache.get(fx)
			if M == null:
				if fx == "ice": var s := StandardMaterial3D.new(); s.albedo_color = Color("#9fdbe8"); s.roughness = .15; s.emission_enabled = true; s.emission = Color("#2c7a8c"); s.emission_energy_multiplier = .7; M = s
				else: M = mat(name)
				if fx == "ground": M.set_shader_parameter("lava", 1. if k == "caldera" else 0.)
				if fx == "banner": M.set_shader_parameter("col", Color(BANNER[k]))
				if fx == "grass": M.set_shader_parameter("col_a", Color(GRASS[k][0])); M.set_shader_parameter("col_b", Color(GRASS[k][1]))
				cache[fx] = M
			var g := geo(it); g.surface_set_material(0, M)
			if it.has("inst"):
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = g; mm.instance_count = int(it.inst); var x := f32(it.xf)
				for i in mm.instance_count: var o := i * 16; mm.set_instance_transform(i, Transform3D(Vector3(x[o], x[o + 1], x[o + 2]), Vector3(x[o + 4], x[o + 5], x[o + 6]), Vector3(x[o + 8], x[o + 9], x[o + 10]), Vector3(x[o + 12], x[o + 13], x[o + 14])))
				node = MultiMeshInstance3D.new(); node.multimesh = mm
			else: node = MeshInstance3D.new(); node.mesh = g
			if fx == "banner": var t: Array = it.m; node.transform = Transform3D(Vector3(t[0], t[1], t[2]), Vector3(t[4], t[5], t[6]), Vector3(t[8], t[9], t[10]), Vector3(t[12], t[13], t[14]))
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if fx in ["prop", "two", "ice", "banner"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node, true); node.owner = root; node.name = fx; node.set_meta("fx", fx)
	var ps := PackedScene.new(); ps.pack(root); print(k, " err ", ResourceSaver.save(ps, "res://assets/places/%s.scn" % k, ResourceSaver.FLAG_COMPRESS)); root.free()

func items(dir: String) -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/places/items.json")); data = FileAccess.get_file_as_bytes(dir + "/places/items.bin")
	for it in m["items"]: var g := geo(it); g.surface_set_material(0, mat("prop")); ResourceSaver.save(g, "res://assets/places/item_%s.res" % it.fx, ResourceSaver.FLAG_COMPRESS)
