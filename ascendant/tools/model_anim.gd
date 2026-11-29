extends SceneTree
## Walk-cycle review strip: 8 frames across one gait cycle, side view (+ one 3/4 frame row).
## tools/shot.sh res://tools/model_anim.gd species=vole tag=a1 speed=0.7
func _initialize():
	var id := "vole"; var tag := "a1"; var spd := 0.7; var mode := "gait"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("species="): id = a.substr(8)
		if a.begins_with("tag="): tag = a.substr(4)
		if a.begins_with("speed="): spd = float(a.substr(6))
		if a.begins_with("mode="): mode = a.substr(5)
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.74, 0.78, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.62, 0.66, 0.85); env.ambient_light_energy = 0.55
	we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, -38, 0); sun.light_energy = 1.15; sun.shadow_enabled = true; root.add_child(sun)
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(6, 6); ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.58, 0.38); ground.material_override = gm; root.add_child(ground)
	var cam := Camera3D.new(); cam.fov = 32.0; root.add_child(cam)
	await process_frame
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var arch := Archetypes.by_id(id)
	var an := Animal3D.new().setup(Archetypes.make_genome(arch, rng, 0.0), arch["bp"], 77)
	root.add_child(an)
	# frame every model by its own bounds (fixed cameras cropped spiders, oarfish, bats and shrank seahorses)
	var bb: AABB = (an.info["mesh"] as ArrayMesh).get_aabb()
	var sc: float = an.skel.scale.x
	var ctr: Vector3 = (bb.position + bb.size * 0.5) * sc
	var ext := maxf(bb.size.x, maxf(bb.size.y * 1.6, bb.size.z)) * sc
	var dist := clampf(ext * 1.15 / (2.0 * tan(deg_to_rad(cam.fov * 0.5))) + bb.size.z * sc * 0.5, 0.8, 6.0)
	cam.position = Vector3(ctr.x, ctr.y + 0.05, dist); cam.look_at(ctr, Vector3.UP)
	var sheet := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
	# warm up so speed ramps to target
	for i in 60: an.animate(1.0 / 30.0, spd)
	# one full cycle of THIS animation family (gait_phase rate differs per family), so the 8 frames actually differ
	var rates := {"quad": [3.0, 7.0], "fish": [2.5, 7.0], "medusa": [2.2, 2.6], "mollusc": [1.6, 2.0], "crab": [3.5, 8.0], "bat": [7.0, 9.0], "worm": [2.0, 4.0], "turtle": [1.4, 3.0], "spider": [4.0, 10.0], "insect": [5.0, 12.0], "seahorse": [0.6, 0.6], "bird": [6.0, 8.0]}
	var fam: String = str(an.info.get("anim", "quad"))
	var rt: Array = rates.get(fam, [3.0, 7.0])
	var cycle := TAU / (float(rt[0]) + float(rt[1]) * maxf(spd, 0.0)) if spd > 0.05 else 5.0
	if mode == "hop": cycle = 1.0 / 1.4 * 1.05
	for f in 8:
		if mode == "attack" and f == 1: an.attack()
		if mode == "hop" and f == 0: an.hop()
		var tr := 0.0
		if mode == "turn": tr = 1.0 if f < 4 else -1.0
		for i in 3: an.animate(cycle / 8.0 / 3.0, spd, tr)
		for i in 3: await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.resize(320, 180)
		sheet.blit_rect(img, Rect2i(0, 0, 320, 180), Vector2i((f % 4) * 320, (f / 4) * 180))
	cam.position = ctr + Vector3(dist * 0.62, dist * 0.32, dist * 0.7); cam.look_at(ctr, Vector3.UP)
	for f in 8:
		if mode == "hop" and f == 0: an.hop()
		var tr2 := 0.0
		if mode == "turn": tr2 = 1.0 if f < 4 else -1.0
		for i in 3: an.animate(cycle / 8.0 / 3.0, spd, tr2)
		for i in 3: await process_frame
		var img2 := root.get_viewport().get_texture().get_image()
		img2.resize(320, 180)
		sheet.blit_rect(img2, Rect2i(0, 0, 320, 180), Vector2i((f % 4) * 320, 360 + (f / 4) * 180))
	sheet.save_png("res://captures/anim_%s_%s.png" % [id, tag])
	quit()
