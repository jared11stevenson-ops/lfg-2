extends SceneTree
## 3D model review sheet: 4 views (side, 3/4 front, front, top) of each requested animal on one image.
## tools/shot.sh res://tools/model_turnaround.gd species=vole tag=v1
func _initialize():
	var ids := ["vole"]; var tag := "v1"; var jitter := 0.0; var close := false; var face := false; var fly := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("species="): ids = a.substr(8).split(",")
		if a.begins_with("tag="): tag = a.substr(4)
		if a == "close": close = true
		if a == "face": face = true
		if a == "fly": fly = true
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.74, 0.78, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.62, 0.66, 0.85); env.ambient_light_energy = 0.55
	we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, -38, 0); sun.light_energy = 1.15; sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(6, 6); ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.58, 0.38); gm.roughness = 1.0; ground.material_override = gm
	root.add_child(ground)
	var cam := Camera3D.new(); cam.fov = 32.0; root.add_child(cam)
	await process_frame
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var views := [["side", Vector3(0.0, 0.28, 2.3), Vector3(0.0, 0.32, 0.0)], ["three_quarter", Vector3(1.5, 0.75, 1.7), Vector3(0.0, 0.3, 0.0)], ["front", Vector3(2.3, 0.35, 0.0), Vector3(0.0, 0.32, 0.0)], ["top", Vector3(0.05, 2.5, 0.35), Vector3(0.0, 0.0, 0.0)]]
	if close:
		views = [["hind_side", Vector3(-0.15, 0.2, 1.1), Vector3(-0.15, 0.17, 0.0)], ["hind_34", Vector3(-1.0, 0.45, 0.9), Vector3(-0.15, 0.18, 0.0)], ["front_leg", Vector3(0.45, 0.2, 1.0), Vector3(0.12, 0.17, 0.0)], ["rear", Vector3(-1.4, 0.3, 0.0), Vector3(-0.15, 0.2, 0.0)]]
	if face:
		views = [["face_front", Vector3(1.0, 0.36, 0.0), Vector3(0.45, 0.34, 0.0)], ["face_side", Vector3(0.45, 0.34, 0.9), Vector3(0.45, 0.33, 0.0)], ["face_34", Vector3(0.95, 0.5, 0.65), Vector3(0.45, 0.33, 0.0)], ["face_top", Vector3(0.48, 1.1, 0.12), Vector3(0.45, 0.3, 0.0)]]
	for id in ids:
		var arch := Archetypes.by_id(id)
		var g := Archetypes.make_genome(arch, rng, 0.0)
		var an := Animal3D.new().setup(g, arch["bp"], 77)
		var sc := 0.9 / maxf(an.ph["L"] / 100.0 * 1.0, 0.2)
		an.scale = Vector3.ONE * (1.0 / 1.0)
		root.add_child(an)
		if fly:
			for i in 40: an.animate(0.03, 1.0)
		print(id, " tris=", an.info["tris"], " errors=", an.info["errors"], " height=", an.model_height)
		var sheet := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
		for vi in views.size():
			cam.position = views[vi][1]; cam.look_at(views[vi][2], Vector3.UP if vi < 3 else Vector3(0, 0, -1))
			for f in 4: await process_frame
			var img := root.get_viewport().get_texture().get_image()
			img.resize(640, 360)
			sheet.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i((vi % 2) * 640, (vi / 2) * 360))
		sheet.save_png("res://captures/model_%s_%s.png" % [id, tag])
		an.queue_free()
	quit()
