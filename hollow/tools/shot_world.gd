extends Node
## World art screenshots. Usage (user args after --):
##   --tool=res://tools/shot_world.gd --w=refuge,refuge_full,pines,crypt,flesh,site,barrow,parish
## Saves /tmp/world_<name>.png for each. Defaults to all.
var main

func _ready() -> void:
	var which = ["refuge", "refuge_full", "pines", "crypt", "flesh", "site", "barrow", "parish"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w="): which = a.substr(4).split(",")
		if a.begins_with("--q="): Props.force_quality = int(a.substr(4))
	for w in which:
		await _shoot(w)
	get_tree().quit()

func _shoot(w: String) -> void:
	if w.begins_with("check:"):
		await _collide_check(w.substr(6))
		return
	if w == "bake_cards":
		await _bake_cards()
		return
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
		r.seed = 777
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--seed="): r.seed = int(a.substr(7))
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
				for k in 4: Loot.drop(lp + Vector3(0.3 * k, 0, 0.2), "item", Items.generate(10, Game.rng, ["magic", "rare", "unique", "magic"][k]))
			if focus == "wall":
				# stand a few metres from a wall of the start room, looking along it
				var st = d.gen.rooms[d.gen.start_room]
				var bestc = null; var bdist = 1e9
				for yy in d.gen.h:
					for xx in d.gen.w:
						if not d.gen.is_floor(xx, yy): continue
						var wd = d._near_wall_dir(xx, yy)
						if wd == Vector2i.ZERO: continue
						var solid = true
						for k in range(1, 4):
							if d.gen.is_floor(xx + wd.x * k, yy + wd.y * k) or d.gen.is_floor(xx + wd.x * k + wd.y, yy + wd.y * k + wd.x) or d.gen.is_floor(xx + wd.x * k - wd.y, yy + wd.y * k - wd.x): solid = false
						if not solid: continue
						var dd = Vector2(xx, yy).distance_to(Vector2(best.c))
						if dd < bdist: bdist = dd; bestc = [Vector2i(xx, yy), wd]
				if bestc:
					var wdv = Vector3(bestc[1].x, 0, bestc[1].y)
					var tang = Vector3(bestc[1].y, 0, bestc[1].x)
					var wc = d.gen.cell_to_world(bestc[0]) + wdv * 1.5
					p.global_position = d.clamp_to_floor(wc - wdv * 3.0 + tang * 2.0) + Vector3(0, 0.1, 0)
					var fc = Camera3D.new(); d.add_child(fc)
					fc.global_position = wc - wdv * 7.5 - tang * 3.0 + Vector3(0, 2.4, 0)
					fc.look_at(wc + tang * 1.5 + Vector3(0, 2.6, 0))
					fc.fov = 70.0
					fc.current = true
			if focus == "boss" and d.boss:
				p.global_position = d.clamp_to_floor(d.boss.global_position + Vector3(0, 0, 9)) + Vector3(0, 0.1, 0); p.yaw = 0.0
		for e in get_tree().get_nodes_in_group("enemies"):
			e.asleep = true
	await get_tree().create_timer(4.5 if not w.begins_with("refuge") else 1.4).timeout
	_stats(w)
	get_viewport().get_texture().get_image().save_png("/tmp/world_%s.png" % w)
	print("SHOT ", w)
	if OS.get_cmdline_user_args().has("--lighttest"):
		var ls = []
		var st3 = [get_tree().root]
		while not st3.is_empty():
			var n3 = st3.pop_back()
			for c in n3.get_children(): st3.append(c)
			if n3 is Light3D and n3.shadow_enabled: ls.append(n3)
		for l in ls:
			l.shadow_enabled = false
			await get_tree().process_frame; await get_tree().process_frame; await get_tree().process_frame
			print("  without ", l.get_class(), " ", l.get("omni_range"), ": shadow_prims=", get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
			l.shadow_enabled = true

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
	var by_mesh := {}
	var cam = get_viewport().get_camera_3d()
	var stack = [Game.world if Game.world else get_tree().root]
	while not stack.is_empty():
		var n = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if n is MultiMeshInstance3D and n.multimesh:
			var t = _tris(n.multimesh.mesh) * n.multimesh.instance_count
			var mk = str(n.multimesh.mesh.resource_path.get_file()) if n.multimesh.mesh else "?"
			for k in Props._meshes:
				if Props._meshes[k] == n.multimesh.mesh: mk = k
			by_mesh[mk] = by_mesh.get(mk, 0) + t
			tris += t; inst += n.multimesh.instance_count; mm += 1
			if cam and n.global_position.distance_to(cam.global_position) < 60.0: cam_tris += t
		elif n is MeshInstance3D and n.mesh:
			var t2 = _tris(n.mesh)
			tris += t2; inst += 1
		elif n is OmniLight3D: lights += 1
	print("STATS %s: tris=%d instances=%d multimeshes=%d omni=%d" % [w, tris, inst, mm, lights])
	var bk = by_mesh.keys(); bk.sort_custom(func(a, b): return by_mesh[a] > by_mesh[b])
	var top = []
	for k in bk.slice(0, 8): top.append("%s=%dk" % [k, by_mesh[k] / 1000])
	print("  TOP ", ", ".join(top))
	var vp = get_viewport()
	print("RENDER %s: visible_prims=%d visible_draws=%d visible_objs=%d | shadow_prims=%d shadow_draws=%d" % [w,
		vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
	if OS.get_cmdline_user_args().has("--diag"): _diag(cam)
	if OS.get_cmdline_user_args().has("--shadiag"): _shadiag()
	if OS.get_cmdline_user_args().has("--lods"):
		for nm in Props._meshes:
			var m: Mesh = Props._meshes[nm]
			if m == null: continue
			var lods = []
			for i in m.get_surface_count():
				var sd = RenderingServer.mesh_get_surface(m.get_rid(), i)
				lods.append(sd.get("lods", []).size())
			print("  MESH %-16s tris=%6d lods=%s" % [nm, _tris(m), str(lods)])

## Per-category breakdown of what the camera frustum holds (approximate draw calls: surfaces per instance node).
func _diag(cam: Camera3D) -> void:
	var planes = cam.get_frustum()
	var cats := {}
	var stack = [get_tree().root]
	while not stack.is_empty():
		var n = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if not (n is GeometryInstance3D) or not n.is_visible_in_tree(): continue
		var aabb: AABB = n.global_transform * n.get_aabb()
		var inside = true
		for pl in planes:
			var cpos = aabb.get_center(); var ext = aabb.size * 0.5
			var r = abs(pl.normal.x) * ext.x + abs(pl.normal.y) * ext.y + abs(pl.normal.z) * ext.z
			if pl.distance_to(cpos) > r: inside = false; break
		if not inside: continue
		var d = aabb.get_center().distance_to(cam.global_position)
		if n.visibility_range_end > 0.0 and d > n.visibility_range_end + n.visibility_range_end_margin: continue
		var key = n.get_class()
		var m = null
		if n is MultiMeshInstance3D and n.multimesh: m = n.multimesh.mesh
		elif n is MeshInstance3D: m = n.mesh
		var nm = ""
		if m:
			for k in Props._meshes:
				if Props._meshes[k] == m: nm = k
		if nm == "":
			var par = n.get_parent()
			nm = (par.get_script().get_global_name() if par.get_script() else par.get_class()) + "/" + (m.get_class() if m else "")
			if par == Game.world: nm = "WORLD/" + (m.get_class() if m else "")
		key += ":" + nm
		if not cats.has(key): cats[key] = [0, 0, 0]
		cats[key][0] += 1
		cats[key][1] += (m.get_surface_count() if m else 1)
		if m is Mesh: cats[key][2] += _tris(m) * (n.multimesh.instance_count if n is MultiMeshInstance3D else 1)
	var keys = cats.keys()
	keys.sort_custom(func(a, b): return cats[a][2] > cats[b][2])
	for k in keys.slice(0, 22): print("  DIAG %-50s nodes=%4d surf=%4d tris=%7d" % [k, cats[k][0], cats[k][1], cats[k][2]])

## Bake far-forest impostor cards: each tree rendered orthographic from the side into one column
## of art/props/tex/tree_cards.png (RGBA, 4 columns). Lighting is flat ambient + soft top light so
## the card shader can relight it in the scene.
func _bake_cards() -> void:
	var names = ["pine_0", "pine_1", "pine_2", "dead_tree_0"]
	var cw = 256; var ch = 512
	var atlas = Image.create(cw * names.size(), ch, false, Image.FORMAT_RGBA8)
	Props.ensure_globals()
	for i in names.size():
		var sv = SubViewport.new()
		sv.size = Vector2i(cw, ch); sv.transparent_bg = true; sv.own_world_3d = true
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sv.msaa_3d = Viewport.MSAA_4X
		main.add_child(sv)
		var e = Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 1.0
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		var we = WorldEnvironment.new(); we.environment = e; sv.add_child(we)
		var dl = DirectionalLight3D.new(); dl.light_energy = 0.6; sv.add_child(dl)
		dl.look_at_from_position(Vector3.ZERO, Vector3(0.2, -1.0, -0.4), Vector3.FORWARD)
		var m = Props.mesh(names[i])
		var mi = MeshInstance3D.new(); mi.mesh = m; sv.add_child(mi)
		var bb: AABB = m.get_aabb()
		var cam = Camera3D.new(); sv.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		var hgt = maxf(bb.size.y, maxf(bb.size.x, bb.size.z) * 2.0) * 1.02
		cam.size = hgt
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.position = Vector3(bb.get_center().x, bb.position.y + hgt * 0.5, 40)
		mi.position.z = -bb.get_center().z
		cam.current = true
		await get_tree().create_timer(0.6).timeout
		var img = sv.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(img, Rect2i(0, 0, cw, ch), Vector2i(i * cw, 0))
		print("CARD ", names[i], " size ", Vector2(hgt * 0.5, hgt), " base ", bb.position.y)
		sv.queue_free()
	# bleed colour into transparent texels so mip filtering doesn't halo
	for y in ch:
		for x in atlas.get_width():
			var c = atlas.get_pixel(x, y)
			if c.a < 0.02: atlas.set_pixel(x, y, Color(0.06, 0.08, 0.06, 0.0))
	atlas.save_png("res://art/props/tex/tree_cards.png")
	print("SHOT bake_cards")

func _shadiag() -> void:
	var cats := {}
	var stack = [get_tree().root]
	while not stack.is_empty():
		var n = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if not (n is GeometryInstance3D) or not n.is_visible_in_tree(): continue
		if n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
		var m = null; var cnt = 1
		if n is MultiMeshInstance3D and n.multimesh: m = n.multimesh.mesh; cnt = n.multimesh.instance_count
		elif n is MeshInstance3D: m = n.mesh
		if not (m is Mesh): continue
		var nm = ""
		for k in Props._meshes:
			if Props._meshes[k] == m: nm = k
		if nm == "": nm = n.get_parent().name + "/" + m.get_class()
		var key = n.get_class() + ":" + nm
		cats[key] = cats.get(key, 0) + _tris(m) * cnt
	var keys = cats.keys(); keys.sort_custom(func(a, b): return cats[a] > cats[b])
	for k in keys.slice(0, 15): print("  SHAD %-50s tris=%7d" % [k, cats[k]])
	for l in get_tree().get_nodes_in_group("__none__"): pass
	var st2 = [get_tree().root]
	while not st2.is_empty():
		var n2 = st2.pop_back()
		for c in n2.get_children(): st2.append(c)
		if n2 is Light3D and n2.shadow_enabled: print("  SHADLIGHT ", n2.get_class(), " ", n2.get_path(), " range=", n2.get("omni_range"))

## Prop colliders vs. walkable cell centres: how many AStar cell centres a 0.45 m actor can't stand on.
func _collide_check(bname: String) -> void:
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	var r = Game.gen_roads()[0].duplicate(); r.biome = bname; r.mods = []; r.tier = 2; r.seed = 777
	main.go_run(r)
	await get_tree().create_timer(0.5).timeout
	var d = Game.world
	var shapes = []
	if d.prop_body:
		for c in d.prop_body.get_children(): shapes.append(c)
	var blocked = 0; var cells = 0
	for y in d.gen.h:
		for x in d.gen.w:
			if not d.gen.is_floor(x, y): continue
			cells += 1
			var cp = d.gen.cell_to_world(Vector2i(x, y)) + Vector3(0, 0.5, 0)
			for cs in shapes:
				var bs: BoxShape3D = cs.shape
				var lp = cs.global_transform.affine_inverse() * cp
				var he = bs.size * 0.5 + Vector3(0.45, 0, 0.45)
				if absf(lp.x) < he.x and absf(lp.z) < he.z: blocked += 1; break
	# wall skin protrusion: rays from the nearest walkable cell centre to each skin vertex; a vertex reached
	# without hitting the wall collision sits in open space, protruding by its distance to the wall behind it
	await get_tree().physics_frame
	var space = d.get_world_3d().direct_space_state
	var worst = 0.0; var over = 0; var nv = 0
	for c in d.get_children():
		if not (c is MeshInstance3D and c.mesh is ArrayMesh): continue
		var verts: PackedVector3Array = c.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vi in range(0, verts.size(), 2):
			var v = verts[vi]
			if v.y < 0.4 or v.y > 3.0: continue
			var cell = d.gen.world_to_cell(v)
			var fc = null; var fd2 = 1e9
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					if not d.gen.is_floor(cell.x + ox, cell.y + oy): continue
					var cc = d.gen.cell_to_world(Vector2i(cell.x + ox, cell.y + oy)); cc.y = v.y
					var dd = cc.distance_squared_to(v)
					if dd < fd2: fd2 = dd; fc = cc
			if fc == null: continue
			nv += 1
			var q = PhysicsRayQueryParameters3D.create(fc, v, 1)
			if not space.intersect_ray(q).is_empty(): continue
			var pr = 9.0
			for k in 12:
				var dir = Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0))
				var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(v, v + dir * 4.0, 1))
				if not hit.is_empty(): pr = minf(pr, hit.position.distance_to(v))
			if pr > 8.0: pr = 0.0
			worst = maxf(worst, pr)
			if pr > 0.25: over += 1
	# omni lights touching each world mesh (Mobile renderer drops lights past 8 per mesh instance)
	var lights = []
	var stl = [d]
	while not stl.is_empty():
		var n4 = stl.pop_back()
		for c4 in n4.get_children(): stl.append(c4)
		if n4 is OmniLight3D: lights.append(n4)
	var over8 = 0; var maxl = 0; var meshes = 0
	for c5 in d.get_children():
		if not (c5 is GeometryInstance3D): continue
		meshes += 1
		var ab: AABB = c5.global_transform * c5.get_aabb()
		var nl = 0
		for l in lights:
			var lp: Vector3 = l.global_position
			var cl = Vector3(clampf(lp.x, ab.position.x, ab.end.x), clampf(lp.y, ab.position.y, ab.end.y), clampf(lp.z, ab.position.z, ab.end.z))
			if cl.distance_to(lp) < l.omni_range: nl += 1
		maxl = maxi(maxl, nl)
		if nl > 8:
			over8 += 1
			print("   >8: ", c5.get_class(), " ", (c5.mesh.get_class() if c5 is MeshInstance3D and c5.mesh else (c5.multimesh.mesh.resource_name if c5 is MultiMeshInstance3D else "")), " aabb ", ab.size, " lights ", nl)
	print("CHECK %s: lights=%d world meshes=%d max lights on one mesh=%d meshes over 8=%d" % [bname, lights.size(), meshes, maxl, over8])
	print("CHECK %s: skin verts=%d worst protrusion=%.2f m, >0.25 m: %d" % [bname, nv, worst, over])
	print("CHECK %s: prop colliders=%d floor cells=%d cell centres blocked=%d mask(player)=%d" % [bname, shapes.size(), cells, blocked, Game.player.collision_mask])
