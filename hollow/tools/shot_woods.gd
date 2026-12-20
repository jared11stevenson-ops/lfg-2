extends Node
## v0.8 Deeper Woods screenshots (woodsart). Usage:
##   --tool=res://tools/shot_woods.gd [--only=orchard,mill] [--q=0|1|2] [--seed=N]
## Saves /tmp/woods_*.png: each biome from the gameplay camera, the mill flood low and high, a grasp patch and a hand
## burst, every new creature close up, and both bosses.
var main

func _ready() -> void:
	var only := ["orchard", "mill"]
	var sd := 777
	var mods: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = Array(a.substr(7).split(","))
		if a.begins_with("--q="): Props.force_quality = int(a.substr(4))
		if a.begins_with("--seed="): sd = int(a.substr(7))
		if a.begins_with("--mods="): mods = Array(a.substr(7).split(","))
	for b in only: await _biome(b, sd, mods)
	get_tree().quit()

func _snap(nm: String, wait: float = 0.6) -> void:
	await get_tree().create_timer(wait).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/woods_%s.png" % nm)
	print("SHOT woods_", nm)

func _sleep_all() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.asleep = true
		e.global_position.y = -60.0   # out of frame: each close-up stages its own subject

func _biome(b: String, sd: int, mods: Array = []) -> void:
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	var roads = Game.gen_roads()
	var r = roads[0].duplicate()
	r.biome = b; r.mods = mods; r.tier = 5; r.seed = sd
	var tag := "" if mods.is_empty() else "_" + "_".join(mods)
	if tag != "":   # modifier look only: the biome view, then stop
		main.go_run(r)
		await get_tree().create_timer(0.8).timeout
		_sleep_all()
		var dd = Game.world
		var bst = null
		for rm in dd.gen.rooms:
			if rm.role in ["start", "boss"]: continue
			if bst == null or rm.r > bst.r: bst = rm
		Game.player.global_position = dd.clamp_to_floor(dd.gen.cell_to_world(bst.c) + Vector3(0, 0, bst.r * 2.2)) + Vector3(0, 0.1, 0)
		await _snap(b + tag, 3.0)
		return
	main.go_run(r)
	await get_tree().create_timer(0.8).timeout
	var d = Game.world
	var p: Player = Game.player
	var boss = d.boss
	var boss_pos: Vector3 = boss.global_position if is_instance_valid(boss) else Vector3.ZERO
	_sleep_all()
	var best = null
	for rm in d.gen.rooms:
		if rm.role in ["start", "boss"]: continue
		if best == null or rm.r > best.r: best = rm
	var c: Vector3 = d.gen.cell_to_world(best.c)
	p.global_position = d.clamp_to_floor(c + Vector3(0, 0, best.r * 2.2)) + Vector3(0, 0.1, 0)
	p.yaw = 0.0
	await _snap(b, 3.5)
	var fc := Camera3D.new(); d.add_child(fc); fc.fov = 55.0
	if b == "orchard":
		var gp: Vector3 = p.global_position + Vector3(0, 0, -4.0)
		Fx.grasp_patch(gp, 2.2, -1.0)
		await _snap("grasp_patch", 1.2)
		Fx.hand_burst(p.global_position + Vector3(2.5, 0, -3.0))
		await _snap("hand_burst", 0.3)
	else:
		# flood: low (ankle film), then high (above the waist), with the rise in between
		d.set_water_level(0.12, 0.1)
		await _snap("mill_low", 0.6)
		d.set_water_level(1.1, 1.5)
		await _snap("mill_rising", 0.8)
		await _snap("mill_high", 1.6)
		# a landing with its sluice lever, if the rules placed any
		var ls = d.get("landings")
		if ls is Array and not ls.is_empty():
			var lp: Vector3 = ls[0].pos
			p.global_position = d.clamp_to_floor(lp + Vector3(0, 0, 6.0)) + Vector3(0, 0.1, 0); p.yaw = 0.0
			await _snap("mill_landing", 1.4)
		d.set_water_level(0.5, 0.1)
	# creatures, close (staged in front of the player, frozen)
	var ids: Array = ["grasper", "scarecrow_saint", "picker", "lamplighter_wisp", "pilgrim"] if b == "orchard" else ["drowned_one", "eel_mother", "lamplighter_wisp"]
	for cid in ids:
		if not Data.creatures.has(cid): continue
		var at: Vector3 = d.clamp_to_floor(c + Vector3(0, 0, 2.0))
		var e = d.spawn_creature(cid, at, 10)
		await get_tree().process_frame
		e.asleep = true
		e.set_physics_process(false); e.set_process(false)
		e.global_position = at
		if e.rig:
			e.rig.visible = true; e.rig.position = Vector3.ZERO
		var sc: float = float(Data.creatures[cid].model.get("scale", 1.0))
		var hgt := 1.8 * sc if Data.creatures[cid].model.rig != "quad" else 0.9 * sc
		fc.global_position = at + Vector3(1.3 * sc, hgt * 0.75 + 0.4, 3.2 * sc + 0.6)
		fc.look_at(at + Vector3(0, hgt * 0.5, 0))
		fc.current = true
		p.global_position = at + Vector3(0, 0, 40)
		await _snap("c_" + cid, 1.0)
		e.queue_free()
	# the boss in its own hall
	if is_instance_valid(boss):
		boss.asleep = true
		boss.set_physics_process(false); boss.set_process(false)
		boss.global_position = boss_pos
		if boss.rig: boss.rig.visible = true; boss.rig.position.y = 0.0
		var bsc: float = float(Data.bosses[boss.cid].model.get("scale", 2.5)) if Data.bosses.has(str(boss.get("cid"))) else 2.5
		p.global_position = d.clamp_to_floor(boss_pos + Vector3(0, 0, 9.0)) + Vector3(0, 0.1, 0); p.yaw = 0.0
		fc.global_position = boss_pos + Vector3(2.5, 1.9 * bsc * 0.55 + 0.8, 2.6 * bsc + 1.5)
		fc.look_at(boss_pos + Vector3(0, 1.9 * bsc * 0.5, 0))
		fc.current = true
		await _snap("boss_" + b, 1.2)
		fc.current = false
		await _snap("boss_" + b + "_game", 0.8)
	fc.queue_free()
