extends SceneTree
## Turns the raw sculpts from gen_chars.py into compressed, LOD-ed ArrayMesh resources.
func _init() -> void:
	for n in ["ines", "guard", "heavy", "sidekick", "ballast", "glasswing", "marquee", "car"]:
		var f := FileAccess.open("res://assets/chars/%s.bin" % n, FileAccess.READ)
		var h: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
		var b: Array = []
		for s in h.sizes: b.append(f.get_buffer(int(s)))
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = b[0].to_vector3_array(); a[Mesh.ARRAY_NORMAL] = b[1].to_vector3_array()
		a[Mesh.ARRAY_COLOR] = b[2].to_color_array(); a[Mesh.ARRAY_TEX_UV] = b[3].to_vector2_array(); a[Mesh.ARRAY_TEX_UV2] = b[4].to_vector2_array()
		a[Mesh.ARRAY_CUSTOM0] = b[0].to_float32_array(); a[Mesh.ARRAY_INDEX] = b[5].to_int32_array()
		if b.size() > 6: a[Mesh.ARRAY_BONES] = b[6].to_int32_array(); a[Mesh.ARRAY_WEIGHTS] = b[7].to_float32_array()
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, n, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		im.generate_lods(25.0, 60.0, [])
		var m := im.get_mesh()
		m.set_meta("bones", h.bones)
		print(n, " lods ", im.get_surface_lod_count(0), " err ", ResourceSaver.save(m, "res://assets/chars/%s.res" % n, ResourceSaver.FLAG_COMPRESS))
	quit()
