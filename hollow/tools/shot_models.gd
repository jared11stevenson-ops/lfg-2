extends Node
## Model turntable: lines up rigs in a lit row and saves /tmp/models_<group>.png.
## usage: godot --path . -- --tool=res://tools/shot_models.gd --group=classes|biome1|creatures|bosses|npcs|armor|weapons [--angle=0.6] [--prim]
var main
var group := "classes"
var angle := 0.55
var root: Node3D
var rigs: Array = []
var ids: Array = []
var high := false
var close := false
var face := false
var hands := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--group="): group = a.substr(8)
		if a.begins_with("--angle="): angle = float(a.substr(8))
		if a == "--prim": Models.use_authored = false
		if a == "--nomerge": Models.merge_rigs = false
		if a == "--nolod": Models.merge_lods = false
		if a.begins_with("--ids="): ids = a.substr(6).split(",")
		if a == "--high": high = true
		if a == "--close": close = true
		if a == "--face": close = true; face = true
		if a == "--hands": close = true; hands = true
	if group == "game":
		await _game_shot(); return
	if group == "crowd":
		await _crowd_shot(); return
	Game.new_profile(); Game.new_character("judge", "Bot", false)
	root = Node3D.new(); add_child(root)
	_stage()
	var list := _items()
	var n := list.size()
	var spacing := 1.6
	var maxh := 2.2
	for i in n:
		var r: Rig = list[i]
		root.add_child(r)
		var sc: float = r.scale.x
		var extra: float = maxf(sc, 1.0)
		r.position = Vector3(0, 0, 0)
		r.set_meta("w", 1.2 * extra)
		maxh = maxf(maxh, 2.1 * sc)
		rigs.append(r)
	var total := 0.0
	for r in rigs: total += float(r.get_meta("w")) + 0.4
	var x := -total / 2.0
	for r in rigs:
		var w: float = r.get_meta("w")
		r.position.x = x + w / 2.0
		x += w + 0.4
		r.rotation.y = angle
	var cam := Camera3D.new(); root.add_child(cam)
	var dist := maxf(total * 0.62, maxh * 1.6) + 1.0
	cam.fov = 40.0
	cam.position = Vector3(0, maxh * (1.6 if high else 0.55), -dist)
	cam.look_at(Vector3(0, maxh * 0.42, 0), Vector3.UP)
	if close:   # head-and-shoulders portrait row (use with 2-5 --ids)
		cam.fov = 17.0
		cam.position = Vector3(0, 1.75, -maxf(total / 0.62, 3.5))
		cam.look_at(Vector3(0, 1.62, 0), Vector3.UP)
		if hands:   # waist-high detail row: hands, belts, weapon grips
			cam.fov = 8.0
			cam.position = Vector3(0, 1.0, -maxf(total / 0.4, 6.0))
			cam.look_at(Vector3(0, 0.95, 0), Vector3.UP)
		if face:
			cam.fov = 6.5
			cam.position = Vector3(0, 1.86, -maxf(total / 0.24, 9.0))
			cam.look_at(Vector3(0, 1.8, 0), Vector3.UP)
	cam.make_current()
	if group == "anim":
		# 0 walk, 1 wind-up, 2 strike, 3 cast, 4 dying, 5 dead
		var frames := [30, 15, 24, 20, 14, 70]
		rigs[1].play("swing", 0.6, 0.5); rigs[2].play("swing", 0.6, 0.5); rigs[3].play("cast", 0.8, 0.7)
		rigs[4].die(); rigs[5].die()
		for k in 70:
			await get_tree().process_frame
			for i in rigs.size():
				if k < frames[i]: rigs[i].tick(1.0 / 60.0, 4.5 if i == 0 else 0.0)
	if "--zones" in OS.get_cmdline_user_args():   # debug: colour by material zone (skin/cloth/leather/metal/hair/bone/smooth/wood)
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			for i in (mi.mesh.get_surface_count() if mi.mesh else 0):
				var m = mi.get_active_material(i)
				if m is ShaderMaterial: m.set_shader_parameter("debug_zone", 1)
	for k in 40:
		if group == "anim": break
		await get_tree().process_frame
		for r in rigs: r.tick(1.0 / 60.0, 0.0)
	get_viewport().get_texture().get_image().save_png("/tmp/models_%s%s.png" % [group, ("_prim" if not Models.use_authored else "") + ("_back" if absf(angle) > 1.6 else "") + ("_close" if close else "")])
	print("saved /tmp/models_%s.png" % group)
	get_tree().quit()

func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.055, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.34, 0.42)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.75, 0.8, 1.0); sun.light_energy = 1.1
	sun.rotation = Vector3(-0.8, 2.6, 0.0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.4); lamp.light_energy = 2.2; lamp.omni_range = 14.0
	lamp.position = Vector3(-2.5, 2.6, -3.5)
	root.add_child(lamp)
	var back := OmniLight3D.new()
	back.light_color = Color(0.5, 0.6, 1.0); back.light_energy = 1.4; back.omni_range = 12.0
	back.position = Vector3(3.0, 3.0, 3.0)
	root.add_child(back)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(60, 30); floor.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.16, 0.15, 0.14); fm.roughness = 0.95
	floor.material_override = fm
	root.add_child(floor)

func _items() -> Array:
	var out := []
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	match group:
		"classes", "armor":
			for cid in (ids if not ids.is_empty() else Data.class_order):
				var cl: Dictionary = Data.classes[cid]
				var eq := {"weapon": Items.make_base(cl.weapon, 1, rng)}
				if cl.offhand != "": eq["offhand"] = Items.make_base(cl.offhand, 1, rng)
				if group == "armor":
					var fams := ["cloth", "hide", "mail", "plate"]
					var f: String = fams[out.size() % 4]
					for slot in ["head", "chest", "hands", "feet"]:
						eq[slot] = Items.make_armor(slot, f, 10, rng)
				out.append(Models.player_rig(cid, eq))
		"biome1":
			for id in ["shambler", "runner", "carrion_rat", "dire_wolf", "thrall", "bat_swarm"]:
				out.append(Models.build(Data.creatures[id].model))
		"creatures", "creatures2", "creatures3":
			var ks: Array = Data.creatures.keys()
			var a := 0; var b := 10
			if group == "creatures2": a = 10; b = 20
			if group == "creatures3": a = 20; b = 30
			for i in range(a, mini(b, ks.size())):
				out.append(Models.build(Data.creatures[ks[i]].model))
		"bosses":
			for id in Data.bosses:
				out.append(Models.build(Data.bosses[id].model))
		"npcs":
			for sid in Data.survivors:
				out.append(Models.build({"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": Data.survivors[sid].color, "hair": "#3a2a1a", "eyes": "#201010"}))
		"anim":
			var id: String = ids[0] if not ids.is_empty() else "shambler"
			for k in 6:
				if Data.classes.has(id):
					var cl: Dictionary = Data.classes[id]
					out.append(Models.player_rig(id, {"weapon": Items.make_base(cl.weapon, 1, rng)}))
				else:
					out.append(Models.build((Data.creatures[id] if Data.creatures.has(id) else Data.bosses[id]).model))
		_:
			for id in (ids if not ids.is_empty() else [group]):
				if String(id).begins_with("npc_"):
					out.append(Models.build({"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": Data.survivors[String(id).substr(4)].color, "hair": "#3a2a1a", "eyes": "#201010"}))
				else:
					out.append(Models.build((Data.creatures[id] if Data.creatures.has(id) else Data.bosses[id]).model))
	return out


## In-game look: start a run as a class, stand near the nearest pack, save /tmp/models_game_<class>.png
func _game_shot() -> void:
	seed(4242)
	var cid: String = ids[0] if not ids.is_empty() else "nazarite"
	var road := int(ids[1]) if ids.size() > 1 else 1
	Game.new_profile(); Game.new_character(cid, "Bot", false)
	main.go_run(Game.gen_roads()[road])
	await get_tree().create_timer(1.0).timeout
	var p = Game.player
	var best = null; var bd := 1e9
	for e in get_tree().get_nodes_in_group("enemies"):
		var d: float = e.global_position.distance_to(p.global_position)
		if d < bd: bd = d; best = e
	if best:
		p.global_position = best.global_position + Vector3(0, 0.2, 4.0); p.yaw = 0.0
	if "--hpbars" in OS.get_cmdline_user_args():
		await get_tree().create_timer(0.3).timeout
		var k := 0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.global_position.distance_to(p.global_position) > 14.0: continue
			if k == 0 and not ("elite" in e.tags): e.make_elite(Data.mods.elite.keys().slice(0, 2))
			e.hp = e.max_hp * (0.75 - 0.2 * k)
			k += 1
			if k >= 4: break
	await get_tree().create_timer(1.4).timeout
	var vp := get_viewport()
	print("GAME draws=%d objects=%d prims=%d enemies=%d" % [vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME), vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		get_tree().get_nodes_in_group("enemies").size()])
	get_viewport().get_texture().get_image().save_png("/tmp/models_game_%s.png" % cid)
	print("saved /tmp/models_game_%s.png" % cid)
	get_tree().quit()


## Draw-cost check: a fixed "crowded room" (hero + 14 creatures + 3 survivors) seen from the chase camera.
## Prints Viewport render info (draw calls / objects / primitives) and saves /tmp/models_crowd.png.
func _crowd_shot() -> void:
	Game.new_profile(); Game.new_character("judge", "Bot", false)
	root = Node3D.new(); add_child(root)
	_stage()
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var cl: Dictionary = Data.classes["judge"]
	var hero := Models.player_rig("judge", {"weapon": Items.make_base(cl.weapon, 1, rng)})
	root.add_child(hero); hero.position = Vector3(0, 0, 3.0); hero.rotation.y = PI
	var pack := ["shambler", "runner", "carrion_rat", "dire_wolf", "thrall", "shambler", "runner", "dire_wolf", "thrall", "shambler", "carrion_rat", "runner", "thrall", "dire_wolf"]
	for i in pack.size():
		var r := Models.build(Data.creatures[pack[i]].model)
		root.add_child(r)
		r.position = Vector3(-4.5 + (i % 5) * 2.2, 0, -1.0 - int(i / 5) * 2.4)
		r.rotation.y = 0.3 * (i % 3)
		rigs.append(r)
	var sids: Array = Data.survivors.keys()
	for k in 3:
		var npc := Models.build({"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": Data.survivors[sids[k]].color, "hair": "#3a2a1a", "eyes": "#201010"})
		root.add_child(npc); npc.position = Vector3(-3.0 + k * 3.0, 0, -8.5)
		rigs.append(npc)
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = 55.0
	cam.position = Vector3(0, 3.6, 8.5)
	cam.look_at(Vector3(0, 1.0, -2.0), Vector3.UP)
	cam.make_current()
	for k in 30:
		await get_tree().process_frame
		hero.tick(1.0 / 60.0, 0.0)
		for r in rigs: r.tick(1.0 / 60.0, 2.0)
	var vp := get_viewport()
	var dc := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var ob := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
	var pr := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var sdc := vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var nm := 0; var nsurf := 0; var npass := 0
	for n in root.find_children("*", "MeshInstance3D", true, false):
		nm += 1
		if n.mesh == null: continue
		for i in n.mesh.get_surface_count():
			nsurf += 1
			var m: Material = n.get_active_material(i)
			while m != null:
				npass += 1; m = m.next_pass
	print("CROWD draws=%d objects=%d prims=%d shadow_draws=%d mesh_instances=%d surfaces=%d material_passes=%d" % [dc, ob, pr, sdc, nm, nsurf, npass])
	vp.get_texture().get_image().save_png("/tmp/models_crowd%s.png" % ("" if Models.use_authored else "_prim"))
	print("saved /tmp/models_crowd.png")
	get_tree().quit()
