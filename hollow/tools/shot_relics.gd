extends Node
## v0.6 relic visuals: every calling in its full relic set with one of its relics in hand, the relic weapon/off-hand
## lineup, and transform effects mid-cast. Saves /tmp/relics_<part>.png.
## usage: godot --path . -- --tool=res://tools/shot_relics.gd [--part=sets|weapons|fx|all] [--angle=0.5] [--back] [--prim]
var main
var part := "all"
var angle := 0.45
var root: Node3D
var cam: Camera3D

const CALLING_SET := {"nazarite": "s_nazarite", "shepherd": "s_shepherd", "judge": "s_judge", "prophet": "s_prophet",
	"exorcist": "s_exorcist", "watchman": "s_watch", "horseman": "s_horse"}
## which relics each calling holds in the set shot: [weapon unique or "", offhand unique or ""]
const CALLING_RELICS := {"nazarite": ["u_dagon_pillar", ""], "shepherd": ["u_brook_sling", "u_harp_saul"], "judge": ["u_gideon_sword", "u_three_hundred"],
	"prophet": ["u_horeb_staff", ""], "exorcist": ["u_hyssop", "u_seven_seals"], "watchman": ["u_lantern_musket", ""], "horseman": ["u_red_sword", ""]}
const WEAPONS := ["u_dagon_pillar", "u_gaza_doors", "u_brook_sling", "u_gideon_sword", "u_horeb_staff", "u_hyssop", "u_lantern_musket", "u_red_sword"]
const OFFHANDS := ["u_harp_saul", "u_three_hundred", "u_raven_book", "u_seven_seals", "u_far_glass", "u_black_scales"]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="): part = a.substr(7)
		if a.begins_with("--angle="): angle = float(a.substr(8))
		if a == "--back": angle = PI + 0.35
		if a == "--prim": Models.use_authored = false
	Game.new_profile(); Game.new_character("judge", "Bot", false)
	var parts: Array = ["sets", "weapons", "fx"] if part == "all" else [part]
	for p in parts:
		await _shot(p)
	get_tree().quit()

func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = 11; return r

func _unique(uid: String) -> Dictionary:
	if uid == "" or not Data.items.uniques.has(uid): return {}
	var it: Dictionary = Items.make_unique(uid, 30, _rng())
	if Data.items.uniques[uid].has("vis"): it.vis = Data.items.uniques[uid].vis   # until items.gd copies it
	return it

func _set_equip(cid: String) -> Dictionary:
	var cl: Dictionary = Data.classes[cid]
	var eq := {}
	var rel: Array = CALLING_RELICS.get(cid, ["", ""])
	var w := _unique(rel[0])
	eq["weapon"] = w if not w.is_empty() else Items.make_base(cl.weapon, 30, _rng())
	var o := _unique(rel[1])
	if not o.is_empty(): eq["offhand"] = o
	elif cl.offhand != "" and int(eq.weapon.get("hands", 1)) < 2: eq["offhand"] = Items.make_base(cl.offhand, 30, _rng())
	var sid: String = CALLING_SET.get(cid, "")
	if Data.items.sets.has(sid):
		for pid in Data.items.sets[sid].pieces:
			var it: Dictionary = Items.make_set_piece(pid, _rng())
			eq[it.slot] = it
	return eq

func _shot(p: String) -> void:
	if root: root.queue_free(); await get_tree().process_frame
	root = Node3D.new(); add_child(root)
	Game.world = root   # Fx spawns under Game.world
	_stage()
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 40.0
	var rigs: Array = []
	match p:
		"sets":
			var ids: Array = Data.class_order
			var n := ids.size()
			for i in n:
				var cid: String = ids[i]
				var r: Rig = Models.player_rig(cid, _set_equip(cid))
				root.add_child(r)
				r.position = Vector3((i - (n - 1) / 2.0) * 1.35, 0, 0)
				r.rotation.y = angle
				rigs.append(r)
			cam.position = Vector3(0, 1.5, -7.6); cam.look_at(Vector3(0, 1.05, 0), Vector3.UP)
			if "--close" in OS.get_cmdline_user_args():
				cam.fov = 13.0; cam.position = Vector3(0, 1.9, -20.0); cam.look_at(Vector3(0, 1.62, 0), Vector3.UP)
		"weapons":
			var all: Array = WEAPONS + OFFHANDS
			var n2 := all.size()
			for i in n2:
				var vis: String = String(Data.items.uniques.get(all[i], {}).get("vis", all[i]))
				var holder := Node3D.new(); root.add_child(holder)
				var x := (i - (n2 - 1) / 2.0) * 0.52
				if i < WEAPONS.size():
					var w := Models.weapon(holder, vis, Color(0.7, 0.7, 0.75), Color(0.38, 0.26, 0.14))
					w.rotation = Vector3(0, 0, 0)   # stand the weapon upright, grip at the floor
					holder.position = Vector3(x, 0.38, 0)
					holder.rotation.y = 0.5
					if Models.vis_base(vis) in ["musket", "crossbow", "pistol", "bow"]: holder.position.y = 0.35
				else:
					var o := Models.offhand(holder, vis)
					o.rotation = Vector3.ZERO
					holder.position = Vector3(x, 1.0 if Models.vis_base(vis) in ["rosary", "scales"] else 0.8, 0)
					if Models.vis_base(vis) in ["book", "spyglass"]: holder.rotation = Vector3(-1.1, 0.4, 0)
					if Models.vis_base(vis) == "shield_tower": holder.position.y = 0.75
				for mi in holder.find_children("*", "MeshInstance3D", true, false):
					mi.layers = 1
				var lbl := Label3D.new(); lbl.text = String(Data.items.uniques.get(all[i], {}).get("name", all[i]))
				lbl.font_size = 26; lbl.pixel_size = 0.0028; lbl.position = Vector3(x, 0.02, -0.35 if i % 2 == 0 else -0.75)
				lbl.modulate = Color(1, 0.78, 0.4); lbl.outline_size = 8; lbl.rotation = Vector3(-1.2, PI, 0)
				root.add_child(lbl)
			cam.fov = 36.0
			cam.position = Vector3(0, 1.25, -6.4); cam.look_at(Vector3(0, 0.72, 0), Vector3.UP)
		"fx":
			await _fx_scene(rigs)
			return
	cam.make_current()
	for k in 40:
		await get_tree().process_frame
		for r in rigs: r.tick(1.0 / 60.0, 0.0)
	get_viewport().get_texture().get_image().save_png("/tmp/relics_%s%s%s.png" % [p, "_back" if absf(angle) > 1.6 else "", "_close" if "--close" in OS.get_cmdline_user_args() else ""])
	print("saved /tmp/relics_%s.png" % p)

## Transform effects frozen mid-cast: fissure, orbiting stones, echo ghost, chain arcs, fan trails, rank-up flare.
func _fx_scene(rigs: Array) -> void:
	var floor_y := 0.0
	var spots := [Vector3(-6.0, 0, 0), Vector3(-3.6, 0, 0), Vector3(-1.2, 0, 0), Vector3(1.2, 0, 0), Vector3(3.6, 0, 0), Vector3(6.0, 0, 0)]
	var classes := ["nazarite", "shepherd", "exorcist", "prophet", "watchman", "judge"]
	for i in spots.size():
		var r: Rig = Models.player_rig(classes[i], _set_equip(classes[i]))
		root.add_child(r); r.position = spots[i]; r.rotation.y = PI * 0.85 if i != 2 else PI
		rigs.append(r)
	cam.position = Vector3(0, 4.2, -10.5); cam.look_at(Vector3(0, 0.6, 1.2), Vector3.UP)
	cam.fov = 50.0
	cam.make_current()
	for k in 6: await get_tree().process_frame
	# 0 fissure ahead of the nazarite
	# 1 orbiting stones around the shepherd
	Fx.orbit(rigs[1], 5, 1.0, Color(0.85, 0.9, 1.0), 3.0)
	# 2 echo ghost of the exorcist mid-swing
	rigs[2].play("swing", 0.6, 0.5)
	for k in 14:
		await get_tree().process_frame
		for r in rigs: r.tick(1.0 / 60.0, 0.0)
	Fx.echo(rigs[2], 0.0)
	# 5 rank-up flare on the judge
	Fx.rank_up(spots[5], Color(1.0, 0.8, 0.35))
	for k in 5:
		await get_tree().process_frame
		for r in rigs: r.tick(1.0 / 60.0, 0.0)
	Fx.fissure(spots[0] + Vector3(0, floor_y, 0.6), spots[0] + Vector3(0.6, floor_y, 4.2), Color(1.0, 0.5, 0.15), 1.6)
	for k in 7:
		await get_tree().process_frame
		for r in rigs: r.tick(1.0 / 60.0, 0.0)
	# 3 chain arcs from the prophet through three points
	var c3: Vector3 = spots[3] + Vector3(0, 1.3, 0.5)
	var hops := [spots[3] + Vector3(-0.8, 1.0, 2.6), spots[3] + Vector3(0.6, 1.0, 3.6), spots[3] + Vector3(-0.3, 1.0, 4.8)]
	var prev := c3
	for h in hops:
		Fx.arc(prev, h, Color(0.6, 0.8, 1.0)); prev = h
	# 4 fan of trails from the watchman
	Fx.fan_trail(spots[4] + Vector3(0, 1.3, 0.4), Vector3(0, 0, 1), 50.0, 5, Color(1.0, 0.8, 0.45))
	for k in 3:
		await get_tree().process_frame
		for r in rigs: r.tick(1.0 / 60.0, 0.0)
	print("FXDBG world=", Game.world, " root=", root, " orbit=", rigs[1].get_node_or_null("orbit"), " kids=", root.get_child_count(), " ts=", Engine.time_scale, " paused=", get_tree().paused)
	get_viewport().get_texture().get_image().save_png("/tmp/relics_fx.png")
	print("saved /tmp/relics_fx.png")
	# a second, later frame (effects in their tail)
	for k in 20:
		await get_tree().process_frame
		for r in rigs: r.tick(1.0 / 60.0, 0.0)
	get_viewport().get_texture().get_image().save_png("/tmp/relics_fx2.png")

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
