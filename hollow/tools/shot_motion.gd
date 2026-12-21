extends Node
## Motion contact sheets (v1.0.3): poses one rig at a time in a small lit stage, steps a motion at 60 fps and
## grabs N evenly spaced frames per motion into one row; rows stack into /tmp/motion_<set>.png.
## usage: godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_motion.gd --set=hero|attacks|attacks2|deaths|creatures|creatures2|bosses|props [--frames=10] [--low]
## Each row's label is printed (row index: what it shows).
var main
var set_name := "hero"
var frames := 10
var vp: SubViewport
var stage: Node3D
var cam: Camera3D
const TW := 200
const TH := 220

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--set="): set_name = a.substr(6)
		if a.begins_with("--frames="): frames = int(a.substr(9))
		if a == "--low": Props.quality = 0
	Game.new_profile(); Game.new_character("judge", "Bot", false)
	vp = SubViewport.new()
	vp.size = Vector2i(TW * 2, TH * 2)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_2X
	add_child(vp)
	stage = Node3D.new(); vp.add_child(stage)
	_stage()
	cam = Camera3D.new(); stage.add_child(cam); cam.fov = 38.0; cam.make_current()
	var rows := _rows()
	var sheet := Image.create(TW * frames, TH * rows.size(), false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.03, 0.03, 0.04))
	for ri in rows.size():
		var row: Dictionary = rows[ri]
		print("ROW %d: %s" % [ri, row.label])
		await _shoot_row(row, sheet, ri)
	var path := "/tmp/motion_%s%s.png" % [set_name, "_low" if Props.quality == 0 else ""]
	sheet.save_png(path)
	print("saved %s" % path)
	get_tree().quit()

func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.065, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.42, 0.5)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.85, 0.85, 1.0); sun.light_energy = 1.3
	sun.rotation = Vector3(-0.7, 0.9, 0.0)
	sun.shadow_enabled = true
	stage.add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.75, 0.45); lamp.light_energy = 2.0; lamp.omni_range = 16.0
	lamp.position = Vector3(3.0, 3.0, -3.0)
	stage.add_child(lamp)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); floor.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.2, 0.19, 0.18); fm.roughness = 0.95
	floor.material_override = fm
	stage.add_child(floor)
	# a stripe grid on the floor so root motion / sinking reads
	for i in range(-6, 7):
		var ln := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.02, 0.005, 12.0); ln.mesh = bm
		var lm := StandardMaterial3D.new(); lm.albedo_color = Color(0.3, 0.28, 0.25); ln.material_override = lm
		ln.position = Vector3(i * 1.0, 0.003, 0); stage.add_child(ln)

## rows: {label, rig: Callable -> Rig, motion: String, dur, ...}
func _rows() -> Array:
	var R := []
	var hero := func(cid: String) -> Rig:
		var rng := RandomNumberGenerator.new(); rng.seed = 7
		var cl: Dictionary = Data.classes[cid]
		var eq := {"weapon": Items.make_base(cl.weapon, 1, rng)}
		if cl.offhand != "": eq["offhand"] = Items.make_base(cl.offhand, 1, rng)
		var r := Models.player_rig(cid, eq)
		return r
	var mob := func(id: String) -> Rig:
		var d: Dictionary = Data.creatures[id] if Data.creatures.has(id) else Data.bosses[id]
		var r := Models.build(d.model)
		r.set_meta("spd", float(d.get("speed", 3.0)))
		r.set_meta("boss", Data.bosses.has(id))
		return r
	match set_name:
		"hero":
			R.append({"label": "judge idle (breath, weight shift) 3 s", "rig": hero.bind("judge"), "motion": "idle", "dur": 3.0})
			R.append({"label": "judge walk 1 stride", "rig": hero.bind("judge"), "motion": "walk", "mv": 0.8, "dur": 0.85})
			R.append({"label": "judge run 1 stride", "rig": hero.bind("judge"), "motion": "walk", "mv": 1.5, "dur": 0.5})
			R.append({"label": "judge run + turning left", "rig": hero.bind("judge"), "motion": "turn", "mv": 1.3, "dur": 0.8})
			R.append({"label": "judge dodge roll 0.34 s", "rig": hero.bind("judge"), "motion": "roll", "dur": 0.42})
			R.append({"label": "judge flinch, hit from the front", "rig": hero.bind("judge"), "motion": "flinch", "dir": Vector3(0, 0, -1), "dur": 0.4})
			R.append({"label": "judge flinch, hit from the right", "rig": hero.bind("judge"), "motion": "flinch", "dir": Vector3(1, 0, 0), "dur": 0.4})
		"attacks":
			for sh in ["slash", "backslash", "thrust", "overhead", "sweep", "slam", "grapple"]:
				R.append({"label": "judge %s (0.45 s, windup 0.5)" % sh, "rig": hero.bind("judge"), "motion": "attack", "shape": sh, "kind": "swing", "dur": 0.45, "wind": 0.5})
		"attacks2":
			for sh in ["throw", "draw", "aim", "aim_heavy", "hurl", "invoke", "point", "nova", "plant"]:
				R.append({"label": "watchman %s (0.45 s, windup 0.5)" % sh, "rig": hero.bind("watchman") if Data.classes.has("watchman") else hero.bind("judge"), "motion": "attack", "shape": sh, "kind": "shoot", "dur": 0.45, "wind": 0.5})
		"deaths":
			for f in ["back", "fwd", "side"]:
				R.append({"label": "judge death %s 1.6 s" % f, "rig": hero.bind("judge"), "motion": "death", "fall": f, "dur": 1.6})
			R.append({"label": "shambler death fwd", "rig": mob.bind("shambler"), "motion": "death", "fall": "fwd", "dur": 1.6})
			R.append({"label": "dire_wolf death", "rig": mob.bind("dire_wolf"), "motion": "death", "dur": 1.4})
			R.append({"label": "banshee death", "rig": mob.bind("banshee"), "motion": "death", "dur": 1.2})
			R.append({"label": "judge death back then rise (revive)", "rig": hero.bind("judge"), "motion": "rise", "fall": "back", "dur": 2.6})
		"creatures":
			R.append({"label": "shambler shamble (limp)", "rig": mob.bind("shambler"), "motion": "walk", "mv": 1.0, "dur": 1.3})
			R.append({"label": "runner lope", "rig": mob.bind("runner"), "motion": "walk", "mv": 1.4, "dur": 0.55})
			R.append({"label": "gravedigger heavy walk", "rig": mob.bind("gravedigger"), "motion": "walk", "mv": 1.0, "dur": 1.3})
			R.append({"label": "carrion_rat skitter", "rig": mob.bind("carrion_rat"), "motion": "walk", "mv": 1.0, "dur": 0.35})
			R.append({"label": "dire_wolf gallop", "rig": mob.bind("dire_wolf"), "motion": "walk", "mv": 1.4, "dur": 0.55})
			R.append({"label": "eel_mother slither", "rig": mob.bind("eel_mother"), "motion": "walk", "mv": 1.0, "dur": 1.1})
			R.append({"label": "banshee drift", "rig": mob.bind("banshee"), "motion": "walk", "mv": 0.6, "dur": 2.4})
			R.append({"label": "harpy glide", "rig": mob.bind("harpy"), "motion": "walk", "mv": 1.0, "dur": 0.6})
		"creatures2":
			R.append({"label": "shambler claw (0.7 s, windup 0.57)", "rig": mob.bind("shambler"), "motion": "attack", "kind": "swing", "dur": 0.7, "wind": 0.57})
			R.append({"label": "draugr weapon swing", "rig": mob.bind("draugr"), "motion": "attack", "kind": "swing", "dur": 0.7, "wind": 0.57})
			R.append({"label": "werewolf lunge (leap)", "rig": mob.bind("werewolf"), "motion": "attack", "kind": "leap", "dur": 0.8, "wind": 0.5})
			R.append({"label": "dire_wolf bite", "rig": mob.bind("dire_wolf"), "motion": "attack", "kind": "bite", "dur": 0.6, "wind": 0.5})
			R.append({"label": "banshee scream (cast)", "rig": mob.bind("banshee"), "motion": "attack", "kind": "cast", "dur": 0.9, "wind": 0.7})
			R.append({"label": "bat_swarm dive", "rig": mob.bind("bat_swarm"), "motion": "attack", "kind": "bite", "dur": 0.6, "wind": 0.5})
			R.append({"label": "spore_choir pulse attack", "rig": mob.bind("spore_choir"), "motion": "attack", "kind": "cast", "dur": 0.8, "wind": 0.6})
			R.append({"label": "mimic hop", "rig": mob.bind("mimic"), "motion": "walk", "mv": 1.0, "dur": 0.9})
		"bosses":
			R.append({"label": "knocker overhead wind-up (1.3 s, windup 0.77)", "rig": mob.bind("knocker"), "motion": "attack", "kind": "swing", "dur": 1.3, "wind": 0.77})
			R.append({"label": "moon_alpha claw (1.1 s, windup 0.73)", "rig": mob.bind("moon_alpha"), "motion": "attack", "kind": "swing", "dur": 1.1, "wind": 0.73})
			R.append({"label": "keeper_of_site cast (1.2 s, windup 0.7)", "rig": mob.bind("keeper_of_site"), "motion": "attack", "kind": "cast", "dur": 1.2, "wind": 0.7})
			R.append({"label": "antlered_one charge (1.2 s, windup 0.75)", "rig": mob.bind("antlered_one"), "motion": "attack", "kind": "bite", "dur": 1.2, "wind": 0.75})
			R.append({"label": "orchardist heavy walk", "rig": mob.bind("orchardist"), "motion": "walk", "mv": 1.0, "dur": 1.6})
			R.append({"label": "antlered_one heavy walk", "rig": mob.bind("antlered_one"), "motion": "walk", "mv": 1.0, "dur": 1.6})
		"props":
			R.append({"label": "relic shard drop (tinted by shard colour), turning", "node": _shard_node, "dur": 4.0, "h": 1.5, "spin": true})
			R.append({"label": "wayside marker, turning", "node": func() -> Node3D: return _prop_node("ws_marker"), "dur": 4.0, "h": 1.6, "spin": true})
	return R

func _shard_node() -> Node3D:
	var root := Node3D.new()
	var ids: Array = Forge.defs().keys()
	for k in 3:
		var mi := MeshInstance3D.new()
		var sm: Mesh = Props.mesh("shard")
		mi.mesh = sm
		var col := Forge.shard_color(str(ids[k * 2 % maxi(ids.size(), 1)]) if not ids.is_empty() else "")
		for i in sm.get_surface_count():
			if sm.surface_get_material(i) == Props.mat("emit"): mi.set_surface_override_material(i, Models.mat(col, 0.3, 1.5))
		mi.scale = Vector3.ONE * 1.35; mi.rotation.z = 0.28
		mi.position = Vector3((k - 1) * 0.55, 0.3, 0)
		root.add_child(mi)
	return root

func _prop_node(nm: String) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new(); mi.mesh = Props.mesh(nm); root.add_child(mi)
	return root

func _shoot_node(row: Dictionary, sheet: Image, ri: int) -> void:
	var n: Node3D = row.node.call()
	stage.add_child(n)
	var h: float = row.get("h", 1.0)
	cam.position = Vector3(h * 1.6, h * 0.8, -h * 1.4)
	cam.look_at(Vector3(0, h * 0.35, 0), Vector3.UP)
	for fi in frames:
		n.rotation.y = TAU * float(fi) / float(frames)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.resize(TW, TH, Image.INTERPOLATE_BILINEAR); img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(0, 0, TW, TH), Vector2i(fi * TW, ri * TH))
	n.queue_free()
	await get_tree().process_frame

func _shoot_row(row: Dictionary, sheet: Image, ri: int) -> void:
	if row.has("node"):
		await _shoot_node(row, sheet, ri); return
	var r: Rig = row.rig.call()
	stage.add_child(r)
	r.rotation.y = 0.0
	r.configure(float(r.get_meta("spd", 3.0)), bool(r.get_meta("boss", false)), r.has_meta("spd"))
	var sc: float = r.scale.x
	var h := 2.0 * sc
	var dist := 4.6 * maxf(sc, 0.8) + (1.0 if r.kind == "quad" else 0.0)
	# three-quarter side view from the rig's right-front, so swings, leans and rolls all read
	cam.position = Vector3(dist * 0.82, h * 0.55, -dist * 0.58)
	cam.look_at(Vector3(0, h * 0.4, -0.2 * sc), Vector3.UP)
	var motion: String = row.motion
	var dur: float = row.dur
	var mv: float = row.get("mv", 0.0)
	# settle into the pose
	for k in 20: r.tick(1.0 / 60.0, mv * 5.0, 5.0)
	match motion:
		"attack":
			r.shape_hint = str(row.get("shape", ""))
			r.play(str(row.kind), dur, float(row.wind))
		"roll": r.roll(0.34)
		"flinch": r.flinch(row.dir)
		"death", "rise":
			r.die(); r.fall = str(row.get("fall", r.fall))
	var dt := 1.0 / 60.0
	var tcur := 0.0
	for fi in frames:
		var target := dur * float(fi) / float(maxi(frames - 1, 1))
		while tcur + dt * 0.5 < target:
			if motion == "turn": r.rotation.y += dt * 3.2
			if motion == "rise" and tcur >= 1.3 and r.dead:
				r.dead = false; r.rise_t = 0.0
			r.tick(dt, mv * 5.0, 5.0)
			tcur += dt
		if motion != "walk" and motion != "turn" and motion != "idle": r.tick(0.0, mv * 5.0, 5.0)
		r.sync_skeleton()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
		img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(0, 0, TW, TH), Vector2i(fi * TW, ri * TH))
	r.queue_free()
	await get_tree().process_frame
