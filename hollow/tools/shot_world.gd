extends Node
## World art screenshots. Usage (user args after --):
##   --tool=res://tools/shot_world.gd --w=refuge,refuge_full,pines,crypt,flesh,site,barrow,parish
## Saves /tmp/world_<name>.png for each. Defaults to all.
var main

func _ready() -> void:
	var which = ["refuge", "refuge_full", "pines", "crypt", "flesh", "site", "barrow", "parish"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w="): which = a.substr(4).split(",")
	for w in which:
		await _shoot(w)
	get_tree().quit()

func _shoot(w: String) -> void:
	if w.begins_with("gallery:"):
		await _gallery(w.substr(8).split("+"))
		return
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	if w.begins_with("refuge"):
		if w == "refuge_full":
			for sid in Data.survivors: Game.rescue(sid)
			for b in Data.buildings: Game.profile.buildings[b] = 3
		main.go_refuge(false)
		await get_tree().create_timer(0.6).timeout
		var p = Game.player
		if w == "refuge_full":
			p.global_position = Vector3(2, 0.1, 16); p.yaw = 0.1
		else:
			p.global_position = Vector3(1, 0.1, 12); p.yaw = 0.0
	else:
		var focus = ""
		var bname = w
		if "@" in w:
			focus = w.split("@")[1]; bname = w.split("@")[0]
		var roads = Game.gen_roads()
		var r = roads[0].duplicate()
		r.biome = bname; r.mods = []; r.tier = 2
		main.go_run(r)
		await get_tree().create_timer(0.6).timeout
		var d = Game.world
		var p = Game.player
		# park in the biggest non-start room looking across it
		var best = null
		for rm in d.gen.rooms:
			if rm.role in ["start", "boss"]: continue
			if best == null or rm.r > best.r: best = rm
		var c = d.gen.cell_to_world(best.c)
		p.global_position = c + Vector3(0, 0.1, best.r * 2.2)
		p.yaw = 0.0
		if focus != "":
			for it in get_tree().get_nodes_in_group("interactables"):
				if it.kind == focus or (focus == "boss" and false):
					p.global_position = d.clamp_to_floor(it.global_position + Vector3(0, 0, 5.5)) + Vector3(0, 0.1, 0); p.yaw = 0.0
					break
			if focus == "loot":
				var lp = p.global_position + Vector3(0, 0, -3.5)
				Loot.drop(lp + Vector3(-1.2, 0, 0), "item", Items.generate(10, Game.rng, "rare"))
				Loot.drop(lp + Vector3(0.0, 0, -0.5), "item", Items.generate(10, Game.rng, "unique"))
				Loot.drop(lp + Vector3(1.2, 0, 0), "silver", 30)
				Loot.drop(lp + Vector3(0.6, 0, 1.0), "mat", ["iron", 2])
				Loot.drop(lp + Vector3(-0.6, 0, 1.0), "orb", 1)
			if focus == "boss" and d.boss:
				p.global_position = d.clamp_to_floor(d.boss.global_position + Vector3(0, 0, 9)) + Vector3(0, 0.1, 0); p.yaw = 0.0
		for e in get_tree().get_nodes_in_group("enemies"):
			e.asleep = true
	await get_tree().create_timer(4.5 if not w.begins_with("refuge") else 1.4).timeout
	_stats(w)
	get_viewport().get_texture().get_image().save_png("/tmp/world_%s.png" % w)
	print("SHOT ", w)

## Close-up gallery of props in a neutral lit scene: --w=gallery:lodge_3+forge_3+tower_3
func _gallery(names: Array) -> void:
	var root = Node3D.new(); main.add_child(root)
	var at = Atmos.new()
	var v = Atmos.REFUGE.duplicate(); v.mist_density = 0.0; v.particles = ""; v.fog_density = 0.004; v.ambient_energy = 1.6; v.moonlight_energy = 1.4
	at.build(root, v)
	var gp = PlaneMesh.new(); gp.size = Vector2(200, 200)
	var g = MeshInstance3D.new(); g.mesh = gp; g.material_override = Models.mat(Color(0.12, 0.12, 0.12)); root.add_child(g)
	var x = 0.0
	var maxr = 1.0
	for nm in names:
		var m = Props.mesh(nm)
		if m == null: continue
		var r = maxf(m.get_aabb().size.x, m.get_aabb().size.z) * 0.6 + 0.5
		x += r
		Props.add(root, nm, Vector3(x, 0, 0), 0.0)
		var l = OmniLight3D.new(); l.omni_range = 14; l.light_energy = 1.5; root.add_child(l); l.position = Vector3(x, 4, 5)
		x += r
		maxr = maxf(maxr, m.get_aabb().size.y)
	var cam = Camera3D.new(); root.add_child(cam)
	var dist = maxf(x * 0.42, maxr * 1.3)
	cam.position = Vector3(x / 2, maxr * 0.7 + dist * 0.25, dist)
	cam.look_at(Vector3(x / 2, maxr * 0.35, 0))
	cam.current = true
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/world_gallery.png")
	print("SHOT gallery")
	root.queue_free()

var _tri_cache := {}
func _tris(m: Mesh) -> int:
	if m == null: return 0
	if _tri_cache.has(m): return _tri_cache[m]
	var t = 0
	for i in m.get_surface_count():
		var a = m.surface_get_arrays(i)
		var idx = a[Mesh.ARRAY_INDEX]
		t += (idx.size() if idx else a[Mesh.ARRAY_VERTEX].size()) / 3
	_tri_cache[m] = t
	return t

func _stats(w: String) -> void:
	var tris = 0; var inst = 0; var mm = 0; var lights = 0; var cam_tris = 0
	var cam = get_viewport().get_camera_3d()
	var stack = [Game.world]
	while not stack.is_empty():
		var n = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if n is MultiMeshInstance3D and n.multimesh:
			var t = _tris(n.multimesh.mesh) * n.multimesh.instance_count
			tris += t; inst += n.multimesh.instance_count; mm += 1
			if cam and n.global_position.distance_to(cam.global_position) < 60.0: cam_tris += t
		elif n is MeshInstance3D and n.mesh:
			var t2 = _tris(n.mesh)
			tris += t2; inst += 1
		elif n is OmniLight3D: lights += 1
	print("STATS %s: tris=%d instances=%d multimeshes=%d omni=%d" % [w, tris, inst, mm, lights])
