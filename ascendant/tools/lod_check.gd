extends SceneTree
## LOD table + frame-time measurement with many animals (software GL: relative numbers only, NOT a GPU benchmark).
func _initialize():
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var a := Archetypes.by_id("vole")
	var g := Archetypes.make_genome(a, rng, 0.0)
	for lod in 3:
		var an := Animal3D.new().setup(g, a["bp"], 5, lod)
		print("LOD%d tris=%d" % [lod, an.info["tris"]])
		an.free()
	var we := WorldEnvironment.new(); var env := Environment.new(); env.background_color = Color(0.5, 0.58, 0.36); env.background_mode = Environment.BG_COLOR; we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, -38, 0); sun.shadow_enabled = true; root.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 38.0; root.add_child(cam)
	await process_frame
	var n := 90
	var animals := []
	for i in n:
		var lod := 0 if i < 12 else (1 if i < 40 else 2)
		var an := Animal3D.new().setup(Archetypes.make_genome(Archetypes.LIST[i % 6], rng, 0.02), 0, i, lod)
		an.position = Vector3((i % 10) * 0.9 - 4.0, 0, (i / 10) * 0.9 - 4.0)
		root.add_child(an); animals.append(an)
	cam.position = Vector3(0, 9.0, 6.0); cam.look_at(Vector3(0, 0, 0), Vector3.UP)
	for f in 5: await process_frame
	var ta := Time.get_ticks_msec()
	for f in 20:
		for an in animals: an.animate(0.016, 0.6)
	print("animation only: %.1f ms/frame for 90 animals (GDScript IK)" % (float(Time.get_ticks_msec() - ta) / 20.0))
	var t0 := Time.get_ticks_msec()
	for f in 20:
		for an in animals: an.animate(0.016, 0.6)
		await process_frame
	var ms := float(Time.get_ticks_msec() - t0) / 20.0
	print("90 animals (12 LOD0, 28 LOD1, 50 LOD2): %.0f ms/frame incl. animation, software GL (llvmpipe), 1280x720" % ms)
	root.get_viewport().get_texture().get_image().save_png("res://captures/model3d_crowd90.png")
	quit()
