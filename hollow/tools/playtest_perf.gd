extends Node
## QA r4 phone frame-cost probe. Renders three scenes (refuge with every building, a crowded pines fight,
## a boss fight) at each quality level, reads Viewport render info (objects / primitives / draw calls,
## colour + shadow passes) and the measured CPU/GPU render time, counts the costly node kinds
## (real-time lights, shadowed lights, particles, transparent full-screen sheets), then at one quality
## toggles each category off in turn to see what it costs.
## Needs a real renderer (not --headless):
##   xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 -- --tool=res://tools/playtest_perf.gd
##   user args: --q=0,1,2 (qualities to sample)  --ablate=1 (quality to ablate, -1 = none)  --scenes=refuge,pines,boss
## GPU time on llvmpipe is software rasterisation: compare ratios, not absolute ms.
var main
var quals := [0, 1, 2]
var ablate_q := 1
var scenes := ["refuge", "pines", "boss"]
var lines: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--q="): quals = Array(a.substr(4).split(",")).map(func(x): return int(x))
		elif a.begins_with("--ablate="): ablate_q = int(a.substr(9))
		elif a.begins_with("--scenes="): scenes = Array(a.substr(9).split(","))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await _run()
	var f = FileAccess.open("/tmp/qa2/perf.txt", FileAccess.WRITE)
	f.store_string("\n".join(lines))
	get_tree().quit()

func out(s: String) -> void:
	lines.append(s)
	print("PERF " + s)

func _run() -> void:
	for sc in scenes:
		for q in quals:
			get_tree().paused = false
			await _setup(sc, q)
			get_tree().paused = true    # freeze: identical frames for every sample
			var m = await _measure(9)
			var c = _counts()
			out("%-7s q%d  %s  | %s" % [sc, q, _fmt(m), _fmt_counts(c)])
			if q == ablate_q:
				await _ablate(sc, q, m)

func _setup(sc: String, q: int) -> void:
	Props.force_quality = q
	Game.settings.quality = q
	Game.new_profile(); Game.new_character("prophet", "Perf", false)
	if sc == "refuge":
		for sid in Data.survivors: Game.rescue(sid)
		for b in Data.buildings: Game.profile.buildings[b] = 3
		Game.apply_settings()   # as at startup / from the menu: before the world (and its player) exist
		main.go_refuge(false)
		await _wait(0.8)
		var p = Game.player
		p.global_position = Vector3(2, 0.1, 16); p.yaw = 0.1
	else:
		var r = Game.gen_roads()[0].duplicate()
		r.biome = "pines"; r.mods = []; r.tier = 1; r.seed = 4242
		Game.apply_settings()
		main.go_run(r)
		await _wait(0.6)
		var d = Game.world
		var p: Player = Game.player
		p.bot = true
		p.max_hp = 1e6; p.hp = 1e6
		if sc == "pines":
			# the room with the most enemies; pull the pack together around the hero
			var best = null; var bn = -1
			for rm in d.gen.rooms:
				if rm.role in ["start", "boss"]: continue
				var n = 0
				for e in get_tree().get_nodes_in_group("enemies"):
					if d.gen.world_to_cell(e.global_position).distance_to(Vector2(rm.c)) <= rm.r + 1: n += 1
				if n > bn: bn = n; best = rm
			var c = d.gen.cell_to_world(best.c)
			p.global_position = c + Vector3(0, 0.1, 3.0)
			var k = 0
			for e in get_tree().get_nodes_in_group("enemies"):
				if e is Boss: continue
				if e.global_position.distance_to(c) < 18.0 or k < 8:
					e.global_position = d.clamp_to_floor(c + Vector3(cos(k * 0.9) * 4.0, 0.0, sin(k * 0.9) * 4.0 - 2.0))
					k += 1
		else:
			p.global_position = d.clamp_to_floor(d.boss.global_position + Vector3(0, 0, 7.0))
		p.yaw = 0.0
		# a few seconds of fighting so projectiles, zones, hit sparks and lights are in flight
		var t = 0.0
		while t < 3.0:
			p.max_hp = 1e6; p.hp = 1e6; p.spirit = p.max_spirit
			var tgt: Node3D = null
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.alive and (tgt == null or e.global_position.distance_to(p.global_position) < tgt.global_position.distance_to(p.global_position)): tgt = e
			if tgt:
				var to = tgt.global_position - p.global_position
				p.yaw = atan2(-to.x, -to.z)
				if p.cam_pivot: p.cam_pivot.rotation = Vector3(p.pitch, p.yaw, 0)
			for i in 5: p.bot_cast[i] = (i == 0) or (i == 1 and fmod(t, 1.0) < 0.1)
			t += get_process_delta_time()
			await get_tree().process_frame
		for i in 5: p.bot_cast[i] = false
		p.bot_cast[1] = true   # leave a Fire From Heaven pillar burning
		await get_tree().process_frame
		p.bot_cast[1] = false

func _wait(s: float) -> void:
	var end = Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < end: await get_tree().process_frame

func _median(a: Array) -> float:
	a.sort()
	return a[a.size() / 2] if a.size() > 0 else 0.0

func _measure(n: int) -> Dictionary:
	var vp = get_viewport()
	var rid = vp.get_viewport_rid()
	for i in 3: await get_tree().process_frame
	var cpu = 0.0; var gpus = []; var fr = 0.0
	var obj = 0; var prim = 0; var dc = 0; var sobj = 0; var sprim = 0; var sdc = 0
	for i in n:
		var t0 = Time.get_ticks_usec()
		await get_tree().process_frame
		fr += (Time.get_ticks_usec() - t0) / 1000.0
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		gpus.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		obj += vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
		prim += vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		dc += vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		sobj += vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
		sprim += vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		sdc += vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	return {"frame": fr / n, "cpu": cpu / n, "gpu": _median(gpus), "obj": obj / n, "prim": prim / n, "dc": dc / n, "sobj": sobj / n, "sprim": sprim / n, "sdc": sdc / n}

func _fmt(m: Dictionary) -> String:
	return "frame %6.1fms gpu %6.1fms cpu %5.1fms | draws %4d obj %4d tris %6dk | shadow draws %4d tris %5dk" % [m.frame, m.gpu, m.cpu, m.dc, m.obj, m.prim / 1000, m.sdc, m.sprim / 1000]

## Visible node census by cost category.
func _counts() -> Dictionary:
	var c = {"omni": 0, "omni_shadow": 0, "omni_in_view": 0, "spot": 0, "dir_shadow": 0, "cpu_parts": 0, "cpu_amount": 0, "gpu_parts": 0, "gpu_amount": 0, "sheets": 0, "decals": 0, "fogvol": 0, "transp": 0}
	var cam = get_viewport().get_camera_3d()
	for n in get_tree().root.find_children("*", "", true, false):
		if n is Node3D and not n.is_visible_in_tree(): continue
		if n is OmniLight3D:
			c.omni += 1
			if n.shadow_enabled: c.omni_shadow += 1
			# "live": not culled by distance fade (what the renderer actually shades with)
			if cam and (not n.distance_fade_enabled or cam.global_position.distance_to(n.global_position) < n.distance_fade_begin + n.distance_fade_length): c.omni_in_view += 1
		elif n is SpotLight3D: c.spot += 1
		elif n is DirectionalLight3D and n.shadow_enabled: c.dir_shadow += 1
		elif n is CPUParticles3D and n.emitting: c.cpu_parts += 1; c.cpu_amount += n.amount
		elif n is GPUParticles3D and n.emitting: c.gpu_parts += 1; c.gpu_amount += n.amount
		elif n is Decal: c.decals += 1
		elif n is FogVolume: c.fogvol += 1
		elif n is MeshInstance3D:
			if _is_transparent(n):
				c.transp += 1
				var ab: AABB = n.get_aabb()
				if ab.size.x * n.global_transform.basis.get_scale().x > 30.0: c.sheets += 1
	var env = get_viewport().world_3d.environment if get_viewport().world_3d else null
	if env == null:
		for we in get_tree().root.find_children("*", "WorldEnvironment", true, false): env = we.environment
	if env:
		c["glow"] = env.glow_enabled; c["vfog"] = env.volumetric_fog_enabled; c["ssao"] = env.ssao_enabled
	return c

func _is_transparent(mi: MeshInstance3D) -> bool:
	var m = mi.material_override
	if m == null and mi.mesh and mi.mesh.get_surface_count() > 0: m = mi.get_active_material(0)
	if m is StandardMaterial3D: return m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.blend_mode != BaseMaterial3D.BLEND_MODE_MIX
	if m is ShaderMaterial and m.shader:
		var code: String = m.shader.code
		return code.contains("blend_add") or code.contains("ALPHA")
	return false

func _fmt_counts(c: Dictionary) -> String:
	return "omni %d (shadowed %d, live %d) dirshadow %d cpuFX %d/%d gpuFX %d/%d transp %d sheets %d glow %s" % [c.omni, c.omni_shadow, c.omni_in_view, c.dir_shadow, c.cpu_parts, c.cpu_amount, c.gpu_parts, c.gpu_amount, c.transp, c.sheets, str(c.get("glow", "?"))]

## Toggle one category at a time; report the delta against the baseline.
func _ablate(sc: String, q: int, base: Dictionary) -> void:
	var cats = ["omni_lights", "omni_shadows", "dir_shadow", "particles", "transparent", "sheets", "glow", "fog"]
	for cat in cats:
		var undo: Array = []
		var cam = get_viewport().get_camera_3d()
		for n in get_tree().root.find_children("*", "", true, false):
			match cat:
				"omni_lights":
					if n is OmniLight3D and n.visible: n.visible = false; undo.append([n, "visible", true])
				"omni_shadows":
					if n is OmniLight3D and n.shadow_enabled: n.shadow_enabled = false; undo.append([n, "shadow_enabled", true])
				"dir_shadow":
					if n is DirectionalLight3D and n.shadow_enabled: n.shadow_enabled = false; undo.append([n, "shadow_enabled", true])
				"particles":
					if (n is CPUParticles3D or n is GPUParticles3D) and n.visible: n.visible = false; undo.append([n, "visible", true])
				"transparent":
					if n is MeshInstance3D and n.visible and _is_transparent(n): n.visible = false; undo.append([n, "visible", true])
				"sheets":
					if n is MeshInstance3D and n.visible and _is_transparent(n) and n.get_aabb().size.x * n.global_transform.basis.get_scale().x > 30.0: n.visible = false; undo.append([n, "visible", true])
				"glow", "fog":
					if n is WorldEnvironment and n.environment:
						var prop = "glow_enabled" if cat == "glow" else "fog_enabled"
						if n.environment.get(prop): n.environment.set(prop, false); undo.append([n.environment, prop, true])
		var gb = []; var ga = []
		var m = {}
		for rep in 3:
			m = await _measure(5)
			ga.append(m.gpu)
			for u in undo: if is_instance_valid(u[0]): u[0].set(u[1], u[2])
			gb.append((await _measure(5)).gpu)
			for u in undo: if is_instance_valid(u[0]): u[0].set(u[1], not u[2])
		base = base.duplicate(); base.gpu = _median(gb); m.gpu = _median(ga)
		out("   ablate %-13s n=%3d  gpu %+6.1fms (%+4.0f%%) draws %+4d tris %+5dk shadow draws %+4d" % [cat, undo.size(), m.gpu - base.gpu, (m.gpu - base.gpu) / maxf(base.gpu, 0.01) * 100.0, m.dc - base.dc, (m.prim - base.prim) / 1000, m.sdc - base.sdc])
		for u in undo: if is_instance_valid(u[0]): u[0].set(u[1], u[2])
