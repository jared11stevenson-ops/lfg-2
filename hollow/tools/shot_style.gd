extends Node
## v0.95 "Ashen" look: style review shots. One shot per run (one render at a time on the build box).
## usage: godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_style.gd --shot=<name> [--tag=after] [--low]
##   classes      6 player classes, front row + 3/4 row
##   survivors    the refuge survivors (home models) in a row
##   face         close portraits: 3 classes + 2 survivors
##   creatures    a creature lineup (biome 1 + a few later ones)
##   bosses       the bosses
##   bosses2      the humanoid bosses at one height, closer
##   plate, mail  every class in a full set of that armour family
##   faces        head-and-shoulders of the seven callings at 3/4 (faces_town: townsfolk and survivors)
##   townsfolk    the town NPCs + road variants of survivors
##   road         in-game road shot near a pack (seeded)
##   refuge       in-game refuge shot
## Saves /tmp/style/<shot>_<tag>.png and prints STYLE <shot> tris/draw info.
var main
var shot := "classes"
var tag := "after"
var root: Node3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="): shot = a.substr(7)
		if a.begins_with("--tag="): tag = a.substr(6)
	DirAccess.make_dir_recursive_absolute("/tmp/style")
	var q := 2
	if "--low" in OS.get_cmdline_user_args():
		q = 0; tag += "_low"
	Game.new_profile(); Game.new_character("judge", "Bot", false)
	Game.settings.quality = q
	Game.apply_settings()
	Props.quality = q
	match shot:
		"road": await _road(); return
		"refuge": await _refuge(); return
	root = Node3D.new(); add_child(root)
	_stage()
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	match shot:
		"plate", "mail":   # v1.0.2: every class in a full set of one armour family (plate lineup re-check)
			var row := []
			for cid in Data.class_order:
				var cl: Dictionary = Data.classes[cid]
				var eq := {"weapon": Items.make_base(cl.weapon, 1, rng)}
				if cl.offhand != "": eq["offhand"] = Items.make_base(cl.offhand, 1, rng)
				for slot in ["head", "chest", "hands", "feet"]: eq[slot] = Items.make_armor(slot, shot, 10, rng)
				row.append(Models.player_rig(cid, eq))
			_row(row, 0.35, 0.0, 0.7)
			_cam(Vector3(0, 1.7, -8.2), Vector3(0, 1.0, 0), 40.0)
		"classes", "classes34":
			var row := []
			for cid in Data.class_order: row.append(_class_rig(cid, rng))
			_row(row, 0.0 if shot == "classes" else 0.65, 0.0, 0.7)
			_cam(Vector3(0, 1.7, -8.2), Vector3(0, 1.0, 0), 40.0)
		"survivors":
			var row := []
			for sid in Data.survivors: row.append(Models.build({"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": Data.survivors[sid].color, "hair": "#3a2a1a", "eyes": "#201010"}))
			_row(row, 0.45, 0.0, 1.35)
			_cam(Vector3(0, 1.6, -8.6), Vector3(0, 1.05, 0), 42.0)
		"face":
			var row := []
			for cid in ["nazarite", "exorcist"]: row.append(_class_rig(cid, rng))
			for sid in ["blacksmith", "physician"]:
				row.append(Models.build({"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": Data.survivors[sid].color, "hair": "#3a2a1a", "eyes": "#201010"}))
			_row(row, 0.3, 0.0, 0.0, 0.62)
			_cam(Vector3(0, 1.86, -3.7), Vector3(0, 1.78, 0), 19.0)
		"faces", "faces_town":   # v1.0.2: head-and-shoulders of all seven callings (or townsfolk), 3/4 view
			var row := []
			if shot == "faces":
				for cid in Data.class_order: row.append(_class_rig(cid, rng))
			else:
				for id in ["npc_town_innkeeper", "npc_town_widow", "npc_town_miller", "npc_town_bellringer", "npc_scout", "npc_cook", "npc_occultist"]:
					row.append(Models.build({"rig": "humanoid", "id": id, "scale": 1.0, "skin": "#c8a888", "cloth": "#555555"}))
			_row(row, 0.45, 0.0, 0.0, 0.6)
			_cam(Vector3(0, 1.9, -6.2), Vector3(0, 1.72, 0), 21.0)
		"creatures":
			var row := []
			for id in ["shambler", "runner", "thrall", "carrion_rat", "dire_wolf", "werewolf", "wendigo", "harpy", "imp", "draugr"]:
				if Data.creatures.has(id): row.append(Models.build(Data.creatures[id].model))
			_row(row, 0.5, 0.0, 0.25)
			_cam(Vector3(0, 2.4, -12.5), Vector3(0, 0.9, 0), 42.0)
		"bosses":
			var row := []
			for id in Data.bosses: row.append(Models.build(Data.bosses[id].model))
			_row(row, 0.5, 0.0, 0.3)
			_cam(Vector3(0, 3.5, -17.0), Vector3(0, 1.4, 0), 45.0)
		"bosses2":   # v1.0.2: the humanoid bosses side by side at a common height (the blob/quad bosses hide them in "bosses")
			var row := []
			for id in ["moon_alpha", "pale_count", "mother_of_stone", "tally_keeper", "keeper_of_site", "orchardist", "millwife", "knocker"]:
				if Data.bosses.has(id):
					var r: Rig = Models.build(Data.bosses[id].model)
					r.scale = Vector3.ONE * 1.25
					row.append(r)
			_row(row, 0.35, 0.0, 0.5, 1.15)
			_cam(Vector3(0, 2.2, -10.5), Vector3(0, 1.45, 0), 42.0)
		"townsfolk":
			var row := []
			for id in ["npc_town_innkeeper", "npc_town_widow", "npc_town_miller", "npc_town_bellringer", "npc_scout_road", "npc_cook_road5", "npc_physician_road"]:
				row.append(Models.build({"rig": "humanoid", "id": id, "scale": 1.0, "skin": "#c8a888", "cloth": "#555555"}))
			_row(row, 0.45, 0.0, 1.3)
			_cam(Vector3(0, 1.7, -9.5), Vector3(0, 1.0, 0), 42.0)
	for k in 40:
		await get_tree().process_frame
		for r in root.get_children():
			if r is Rig: r.tick(1.0 / 60.0, 0.0)
	_save()
	get_tree().quit()

func _class_rig(cid: String, rng: RandomNumberGenerator) -> Rig:
	var cl: Dictionary = Data.classes[cid]
	var eq := {"weapon": Items.make_base(cl.weapon, 1, rng)}
	if cl.offhand != "": eq["offhand"] = Items.make_base(cl.offhand, 1, rng)
	return Models.player_rig(cid, eq)

func _row(rigs: Array, ang: float, z: float, gap: float, fixed := 0.0) -> void:
	var widths := []
	var total := 0.0
	for r in rigs:
		var w: float = fixed if fixed > 0.0 else 0.9 * maxf(r.scale.x, 1.0)
		if r.kind != "humanoid" and fixed <= 0.0: w *= 1.5
		widths.append(w); total += w + gap * 0.5
	var x := -total / 2.0
	for i in rigs.size():
		var r: Rig = rigs[i]
		root.add_child(r)
		r.position = Vector3(-(x + widths[i] / 2.0), 0, z)   # camera looks down +Z: flip so the list reads left to right
		r.rotation.y = ang
		x += widths[i] + gap * 0.5

func _cam(pos: Vector3, at: Vector3, fov: float) -> void:
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = fov; cam.position = pos
	cam.look_at(at, Vector3.UP)
	cam.make_current()

## Neutral review stage in the game's light language: cool moon fill, warm lantern key, cool back rim.
func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.36, 0.42)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	Models.ashen_grade(env, root)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.62, 0.72, 0.9); sun.light_energy = 0.7
	sun.rotation = Vector3(-0.9, 2.5, 0.0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.7, 0.4); lamp.light_energy = 2.6; lamp.omni_range = 16.0
	lamp.position = Vector3(-3.0, 2.8, -4.0)
	root.add_child(lamp)
	var back := OmniLight3D.new()
	back.light_color = Color(0.5, 0.62, 0.9); back.light_energy = 1.6; back.omni_range = 14.0
	back.position = Vector3(3.0, 3.2, 4.0)
	root.add_child(back)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(80, 40); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.13, 0.13, 0.12); fm.roughness = 0.95
	fl.material_override = fm
	root.add_child(fl)

func _road() -> void:
	seed(4242)
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	main.go_run(Game.gen_roads()[1])
	await get_tree().create_timer(3.2).timeout   # let the road title card fade
	var p = Game.player
	var best = null; var bd := 1e9
	for e in get_tree().get_nodes_in_group("enemies"):
		var d: float = e.global_position.distance_to(p.global_position)
		if d < bd: bd = d; best = e
	if best: p.global_position = best.global_position + Vector3(0, 0.2, 4.0); p.yaw = 0.0
	await get_tree().create_timer(0.7).timeout
	var seen := []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(p.global_position) < 12.0: seen.append(str(e.get("cid")))
	print("STYLE road enemies near: ", seen)
	_info()
	_save()
	get_tree().quit()

func _refuge() -> void:
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	main.go_refuge(false)
	await get_tree().create_timer(2.2).timeout
	_info()
	_save()
	get_tree().quit()

func _info() -> void:
	var vp := get_viewport()
	print("STYLE %s draws=%d prims=%d" % [shot, vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])

func _save() -> void:
	var p := "/tmp/style/%s_%s.png" % [shot, tag]
	get_viewport().get_texture().get_image().save_png(p)
	print("saved ", p)
