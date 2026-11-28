extends SceneTree
## Game-camera lineup of all 3D quadruped species (at in-game pitch/distance) + per-species triangle table.
func _initialize():
	var tag := "l1"
	for a in OS.get_cmdline_user_args(): if a.begins_with("tag="): tag = a.substr(4)
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.5, 0.58, 0.36)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.62, 0.66, 0.85); env.ambient_light_energy = 0.55
	we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, -38, 0); sun.light_energy = 1.15; sun.shadow_enabled = true; root.add_child(sun)
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(12, 8); ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.6, 0.36); ground.material_override = gm; root.add_child(ground)
	var cam := Camera3D.new(); cam.fov = 38.0; root.add_child(cam)
	await process_frame
	var ids := ["vole", "hare", "reedgnaw", "mole", "squirrel", "stoat"]
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var x := -2.5
	print("species      tris   height")
	for i in ids.size():
		var a := Archetypes.by_id(ids[i])
		var an := Animal3D.new().setup(Archetypes.make_genome(a, rng, 0.0), a["bp"], 50 + i)
		an.position = Vector3(x + i * 1.0, 0, (i % 2) * 0.6 - 0.3); an.rotation_degrees = Vector3(0, -25 + i * 9, 0)
		root.add_child(an)
		an.animate(0.0, 0.0)
		print("%-12s %5d  %.2f" % [ids[i], an.info["tris"], an.model_height])
	# game camera: steep top-down-ish perspective
	cam.position = Vector3(0.0, 4.6, 3.0); cam.look_at(Vector3(0, 0.2, 0), Vector3.UP)
	for f in 4: await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://captures/model3d_gamecam_%s.png" % tag)
	# low-angle hero lineup
	cam.position = Vector3(0.0, 1.0, 5.2); cam.look_at(Vector3(0, 0.3, 0), Vector3.UP)
	for f in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/model3d_lineup_%s.png" % tag)
	quit()
