extends SceneTree
## Silhouette distinctness: render every founder species in a fixed-scale orthographic side view (body length 1.0),
## binary-mask against a flat background, then report pairwise 1-IoU. Low = two species look alike at a distance.
const SZ := 160
func _initialize():
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(1, 0, 1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.7, 0.7, 0.8); env.ambient_light_energy = 0.8
	we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); root.add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 1.4; root.add_child(cam)
	await process_frame
	cam.position = Vector3(0.0, 0.35, 4.0); cam.look_at(Vector3(-0.05, 0.35, 0.0), Vector3.UP)
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var masks := {}
	for a in Archetypes.LIST:
		var an := Animal3D.new().setup(Archetypes.make_genome(a, rng, 0.0), a["bp"], 3)
		root.add_child(an)
		for f in 3: await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.resize(SZ, SZ, Image.INTERPOLATE_BILINEAR)
		var m := PackedByteArray(); m.resize(SZ * SZ)
		var minx := SZ; var maxx := 0; var miny := SZ; var maxy := 0; var area := 0
		for y in SZ:
			for x in SZ:
				var c := img.get_pixel(x, y)
				var bg := c.r > 0.8 and c.g < 0.35 and c.b > 0.8
				m[y * SZ + x] = 0 if bg else 1
				if not bg: area += 1; minx = mini(minx, x); maxx = maxi(maxx, x); miny = mini(miny, y); maxy = maxi(maxy, y)
		masks[a["id"]] = {"m": m, "area": area, "w": maxx - minx, "h": maxy - miny}
		an.queue_free()
	var ids: Array = masks.keys()
	var pairs := []
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: PackedByteArray = masks[ids[i]]["m"]; var b: PackedByteArray = masks[ids[j]]["m"]
			var inter := 0; var uni := 0
			for k in a.size():
				if a[k] == 1 and b[k] == 1: inter += 1
				if a[k] == 1 or b[k] == 1: uni += 1
			pairs.append([1.0 - float(inter) / maxf(uni, 1), ids[i], ids[j]])
	pairs.sort_custom(func(x, y): return x[0] < y[0])
	print("species silhouette areas (px at %d): " % SZ, ids.map(func(i): return "%s=%d" % [i, masks[i]["area"]]))
	print("10 MOST SIMILAR pairs (1-IoU; <0.35 = hard to tell apart at a distance):")
	for p in pairs.slice(0, 10): print("  %.2f  %s vs %s" % [p[0], p[1], p[2]])
	var same_bp_min := 1.0
	for p in pairs:
		var ba: int = Archetypes.by_id(p[1])["bp"]; var bb: int = Archetypes.by_id(p[2])["bp"]
		if ba == bb: same_bp_min = minf(same_bp_min, p[0])
	print("closest pair within the SAME body plan: %.2f" % same_bp_min)
	quit()
