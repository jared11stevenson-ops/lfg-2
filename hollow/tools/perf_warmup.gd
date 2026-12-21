extends Node
## v1.0.2 tech: does the road-load warm-up (core/warmup.gd) take the first-fight shader hitches away?
## Plays the same seeded road twice in separate processes, cold caches each time, with the warm-up on and off,
## and logs every frame: frame time and how many pipelines compiled in it (Vulkan monitors).
## Needs a real renderer and a cold cache per run (fresh user dir, Mesa's own cache off):
##   for w in 0 1; do XDG_DATA_HOME=/tmp/pw$w MESA_SHADER_CACHE_DISABLE=true xvfb-run -a -s "-screen 0 2340x1080x24" \
##     godot --path . --resolution 2340x1080 -- --tool=res://tools/perf_warmup.gd --warm=$w; done
## user args: --warm=0|1  --biome=pines  --class=prophet  --out=/tmp/perf_warmup_<w>.txt
## Phases: "load" (road build + first second), "fight" (a pack of every creature of the road, an elite and the boss
## walk into view and the hero casts every slot for 6 s, loot drops). Lines start with "PERFWARM".
var main
var warm := true
var biome := "pines"
var cls := "prophet"
var out_path := ""
var lines: Array = []
var _frames: Array = []   # [phase, ms, draw, surface, specialization, mesh]
var _phase := "load"
var _last := 0
var _pc := {}
var attrib := false        # --attrib=1: name the new geometry drawn in each fight frame that compiled pipelines
var _seen := {}
var _attrib_lines := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--warm="): warm = a.substr(7) != "0"
		elif a.begins_with("--biome="): biome = a.substr(8)
		elif a.begins_with("--class="): cls = a.substr(8)
		elif a.begins_with("--out="): out_path = a.substr(6)
		elif a.begins_with("--attrib="): attrib = a.substr(9) != "0"
	if out_path == "": out_path = "/tmp/perf_warmup_%d.txt" % (1 if warm else 0)
	Warmup.enabled = warm
	if "--camera=1" in OS.get_cmdline_user_args():
		await _camera_check()
		get_tree().quit()
		return
	await _run()
	var f = FileAccess.open(out_path, FileAccess.WRITE)
	if f: f.store_string("\n".join(lines))
	get_tree().quit()

func out(s: String) -> void:
	lines.append(s)
	print("PERFWARM " + s)

func _pipes() -> Dictionary:
	var o := {}
	for k in ["MESH", "SURFACE", "DRAW", "SPECIALIZATION"]:
		o[k] = RenderingServer.get_rendering_info(ClassDB.class_get_integer_constant("RenderingServer", "RENDERING_INFO_PIPELINE_COMPILATIONS_" + k))
	return o

func _on_drawn() -> void:
	var now := Time.get_ticks_usec()
	var pc := _pipes()
	if _last > 0:
		_frames.append([_phase, (now - _last) / 1000.0, pc.DRAW - _pc.DRAW, pc.SURFACE - _pc.SURFACE, pc.SPECIALIZATION - _pc.SPECIALIZATION, pc.MESH - _pc.MESH])
	_last = now
	if attrib and _phase == "fight" and (pc.SURFACE > _pc.SURFACE or pc.SPECIALIZATION > _pc.SPECIALIZATION):
		_attribute(pc.SURFACE - _pc.SURFACE, pc.SPECIALIZATION - _pc.SPECIALIZATION)
	_pc = pc

func _mark_seen() -> void:
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false): _seen[n.get_instance_id()] = true

func _mat_key(m: Material) -> String:
	if m == null: return "none"
	if m is ShaderMaterial: return "SM:" + (m.shader.resource_path.get_file() if m.shader and m.shader.resource_path != "" else "inline")
	if m is StandardMaterial3D:
		var sm: StandardMaterial3D = m
		return "STD t%d s%d b%d c%d e%d vc%d bb%d nd%d sp%d rim%d" % [sm.transparency, sm.shading_mode, sm.blend_mode, sm.cull_mode, int(sm.emission_enabled),
			int(sm.vertex_color_use_as_albedo), sm.billboard_mode, int(sm.no_depth_test), sm.specular_mode, int(sm.rim_enabled)]
	return m.get_class()

func _attribute(ds: int, dsp: int) -> void:
	var news := []
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var id := n.get_instance_id()
		if _seen.has(id): continue
		_seen[id] = true
		var mk := []
		if n.material_override: mk.append(_mat_key(n.material_override))
		elif n is MeshInstance3D and n.mesh:
			for i in n.mesh.get_surface_count():
				mk.append(_mat_key(n.get_active_material(i)))
		elif n is CPUParticles3D and n.mesh:
			mk.append("cpup " + _mat_key(n.mesh.surface_get_material(0)))
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			mk.append("mm " + _mat_key(n.multimesh.mesh.surface_get_material(0)))
		var key := "%s %s [%s] under %s" % [n.get_class(), n.get("mesh").get_class() if n.get("mesh") else "", ", ".join(mk), n.get_parent().name]
		news.append(key)
	var line := "surface +%d spec +%d: %s" % [ds, dsp, " | ".join(news.slice(0, 8))]
	out("ATTRIB " + line)

func _run() -> void:
	out("adapter %s, warm-up %s, biome %s, class %s" % [RenderingServer.get_video_adapter_name(), "ON" if warm else "OFF", biome, cls])
	Game.new_profile(); Game.new_character(cls, "Perf", false)
	Game.settings.quality = 1; Props.force_quality = 1
	Game.apply_settings()
	await _wait(0.5)
	var r = Game.gen_roads()[0].duplicate()
	r.biome = biome; r.mods = []; r.tier = 3; r.seed = 777
	_pc = _pipes()
	RenderingServer.frame_post_draw.connect(_on_drawn)
	var t0 := Time.get_ticks_usec()
	_last = t0
	_phase = "load"
	main.go_run(r)
	out("road build (synchronous): %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	await _wait(1.5)
	for l in Warmup.frame_log: out(l)
	var d = Game.world
	var p: Player = Game.player
	p.bot = true
	if attrib: _mark_seen()
	_phase = "fight"
	await _fight(d, p)
	# the same again: what still compiles the second time is not a missing warm-up (calibration)
	_phase = "fight2"
	await _fight(d, p)
	RenderingServer.frame_post_draw.disconnect(_on_drawn)
	for ph in ["load", "fight", "fight2"]:
		var fr := _frames.filter(func(x): return x[0] == ph)
		if fr.is_empty(): continue
		var ms: Array = fr.map(func(x): return x[1])
		var tot := 0.0; var mx := 0.0; var spikes := 0
		for m in ms:
			tot += m; mx = maxf(mx, m)
			if m > 100.0: spikes += 1
		var sums := [0, 0, 0, 0]
		for x in fr:
			for i in 4: sums[i] += x[2 + i]
		var sorted := ms.duplicate(); sorted.sort()
		out("%-5s frames %4d  total %6.0f ms  median %5.1f  p95 %6.1f  max %6.1f ms  frames>100ms %3d  pipelines: draw %d surface %d specialization %d mesh %d" % [
			ph, fr.size(), tot, sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.95)], mx, spikes, sums[0], sums[1], sums[2], sums[3]])
	# the worst frames of the fight, with what compiled in them
	var fight := _frames.filter(func(x): return x[0] == "fight")
	fight.sort_custom(func(a, b): return a[1] > b[1])
	var worst := []
	for i in mini(6, fight.size()): worst.append("%.0f ms (draw %d, surface %d, spec %d)" % [fight[i][1], fight[i][2], fight[i][3], fight[i][4]])
	out("fight worst frames: " + "; ".join(worst))


func _fight(d, p: Player) -> void:
	# a pack of every creature of the road, an elite, then the boss, walking in 6-9 m ahead of the hero
	var fwd := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var ids: Array = d.biome.creatures.keys()
	var k := 0
	for cid in ids:
		var pos: Vector3 = p.global_position + fwd * (6.0 + (k % 3)) + fwd.cross(Vector3.UP) * ((k % 5) - 2) * 1.2
		d.spawn_creature(cid, pos, d.area_lvl)
		k += 1
		await _wait(0.25)
	var el = d.spawn_creature(ids[0], p.global_position + fwd * 7.0, d.area_lvl)
	el.make_elite([Data.mods.elite.keys()[0]])
	var bid: String = d.biome.bosses[0]
	var b := Boss.new(); d.add_child(b); b.setup_boss(bid, d.area_lvl, p.global_position + fwd * 10.0)
	var irng := RandomNumberGenerator.new(); irng.seed = 5
	Loot.drop(p.global_position + fwd * 2.0, "item", Items.generate(d.area_lvl, irng, "rare"))
	Loot.drop(p.global_position + fwd * 2.5, "silver", 5)
	var t := 0.0
	while t < 6.0:
		p.max_hp = 1e6; p.hp = 1e6; p.spirit = p.max_spirit
		var tgt: Node3D = null
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.alive and (tgt == null or e.global_position.distance_to(p.global_position) < tgt.global_position.distance_to(p.global_position)): tgt = e
		if tgt:
			var to = tgt.global_position - p.global_position
			p.yaw = atan2(-to.x, -to.z)
		for i in 5: p.bot_cast[i] = fmod(t + i * 0.37, 1.2) < 0.15
		t += get_process_delta_time()
		await get_tree().process_frame

## --camera=1 (headless is fine): the follow camera ignores small props, pulls in at once for big occluders and
## walls, and eases back out. Prints "CAMERA TEST OK".
func _camera_check() -> void:
	Game.new_profile(); Game.new_character("nazarite", "Cam", false)
	var r = Game.gen_roads()[0].duplicate()
	r.biome = "pines"; r.mods = []; r.tier = 1; r.seed = 99
	main.go_run(r)
	await _wait(0.5)
	var d = Game.world
	var p: Player = Game.player
	p.bot = true; p.input_enabled = false
	# an open spot: move the hero to the middle of the largest room, camera looking level
	var best = null
	for rm in d.gen.rooms:
		if best == null or rm.r > best.r: best = rm
	p.global_position = d.gen.cell_to_world(best.c) + Vector3(0, 0.1, 0)
	p.pitch = -0.25; p.yaw = 0.0
	await _phys(20)
	var free_len: float = p.cam.position.z
	var ok := true
	var want: float = p.cam_arm.spring_length
	var behind: Vector3 = p.cam_pivot.global_transform.basis.z
	var at: Vector3 = p.cam_pivot.global_position + behind * 2.5
	# a small prop (barrel-sized) right on the arm
	var body := StaticBody3D.new(); d.add_child(body); body.collision_layer = 1; body.collision_mask = 0
	var small_body := StaticBody3D.new(); d.add_child(small_body)
	var xf := Transform3D(Basis(), Vector3(at.x, 0.0, at.z))
	small_body.collision_layer = 16
	Props.add_collider(small_body, "barrel", xf)
	await _phys(10)
	var l_small: float = p.cam.position.z
	ok = ok and absf(l_small - want) < 0.05
	print("CAM small prop on the arm: %.2f (wanted %.2f)" % [l_small, want])
	# a big occluder (standing stone / pillar) on the arm: pulled in at once
	var big_body := StaticBody3D.new(); d.add_child(big_body); big_body.collision_layer = 16
	var bs := BoxShape3D.new(); bs.size = Vector3(1.6, 3.0, 1.6)
	var mesh_name := ""
	for nm in ["standing_stone", "pillar_broken", "tomb"]:
		if Props.mesh(nm) != null and Props.mesh(nm).get_aabb().size.y * 1.0 >= Props.BIG_H: mesh_name = nm; break
	if mesh_name != "": Props.add_collider(big_body, mesh_name, Transform3D(Basis().scaled(Vector3.ONE * 1.4), Vector3(at.x, 0.0, at.z)))
	else:
		var cs := CollisionShape3D.new(); cs.shape = bs; var cb := StaticBody3D.new(); cb.collision_layer = Props.CAM_LAYER; d.add_child(cb); cb.add_child(cs); cb.global_position = Vector3(at.x, 1.5, at.z)
	await _phys(3)
	var l_big: float = p.cam.position.z
	ok = ok and l_big < 2.5
	print("CAM big occluder (%s) on the arm: %.2f" % [mesh_name if mesh_name != "" else "box", l_big])
	# remove it: eases back out (not a snap), reaches full length within ~1.5 s
	for c in d.get_children():
		if c == big_body or (c is StaticBody3D and String(c.name).ends_with("_cam")): c.queue_free()
	await _phys(2)
	var l_1: float = p.cam.position.z
	await _phys(90)
	var l_end: float = p.cam.position.z
	ok = ok and l_1 < want - 0.5 and absf(l_end - want) < 0.1
	print("CAM after removal: %.2f two frames later, %.2f after 1.5 s" % [l_1, l_end])
	# a wall (layer 1) still pulls in
	var wb := StaticBody3D.new(); d.add_child(wb); wb.collision_layer = 1
	var wcs := CollisionShape3D.new(); var wsh := BoxShape3D.new(); wsh.size = Vector3(6, 6, 0.5); wcs.shape = wsh; wb.add_child(wcs)
	wb.global_transform = Transform3D(p.cam_pivot.global_transform.basis, at)
	await _phys(3)
	var l_wall: float = p.cam.position.z
	ok = ok and l_wall < 2.5
	print("CAM wall on the arm: %.2f" % l_wall)
	print("CAMERA TEST " + ("OK" if ok else "FAILED"))

func _phys(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _wait(s: float) -> void:
	var end = Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < end: await get_tree().process_frame
