extends Node
## QA: revive / dissolve interplay. Spawns shamblers (revive 45%) next to the player, kills them with
## physical vs fire damage, and checks: revived ones stand up with their own materials and visible rig,
## burned ones never revive and dissolve away, XP/kill credit arrives exactly once.
## godot --headless --path . --fixed-fps 60 -- --tool=res://tools/playtest_revive.gd
var main

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.new_profile(); Game.new_character("nazarite", "QA", false)
	main.go_run({"name": "QA", "biome": "crypt", "tier": 1, "mods": [], "seed": 4242, "rumor": ""})
	await get_tree().physics_frame
	var d: Dungeon = Game.world
	var p: Player = Game.player
	p.bot = true
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Boss): e.queue_free()
	await get_tree().physics_frame
	var fails = 0
	var revived = 0
	var killed_before = Game.run.kills
	var n = 12
	var list = []
	for i in n:
		var e: Enemy = d.spawn_creature("shambler", p.global_position + Vector3(3 + i * 0.1, 0, (i - n / 2) * 1.2), 1)
		e.revive_chance = 1.0 if i < n / 2 else 0.0
		list.append(e)
	await get_tree().physics_frame
	for i in n:
		var e: Enemy = list[i]
		var ty = "phys" if i % 2 == 0 else "fire"
		e.take_hit({"dmg": {ty: 9999.0}, "src": p})
	# phys + revive_chance 1 -> must revive; fire -> must not
	await _wait(5.0)
	for i in n:
		var e: Enemy = list[i]
		if not is_instance_valid(e): continue
		var should = (i % 2 == 0) and i < n / 2
		if should and not e.alive: print("QA REVIVE FAIL: #%d did not revive" % i); fails += 1
		if not should and e.alive: print("QA REVIVE FAIL: #%d revived but was burned/no chance" % i); fails += 1
		if e.alive:
			revived += 1
			if not e.rig.visible: print("QA REVIVE FAIL: revived #%d rig invisible" % i); fails += 1
			for mi in e.rig.find_children("*", "MeshInstance3D", true, false):
				if mi.material_override is ShaderMaterial and mi.material_override.shader and mi.material_override.shader.code.contains("progress"):
					print("QA REVIVE FAIL: revived #%d still wears the dissolve shader" % i); fails += 1; break
	# kill the revived ones for good with phys (they cannot revive twice)
	for e in list:
		if is_instance_valid(e) and e.alive: e.take_hit({"dmg": {"phys": 9999.0}, "src": p})
	await _wait(4.0)
	for e in list:
		if is_instance_valid(e) and e.alive: print("QA REVIVE FAIL: revived twice"); fails += 1
		if is_instance_valid(e) and not e.alive and not e.reviving and e.rig.visible and e.revive_t > 3.0:
			print("QA REVIVE FAIL: corpse not dissolving (revive_t %.1f)" % e.revive_t); fails += 1
	var credited = Game.run.kills - killed_before
	print("QA REVIVE kills credited %d of %d, revived %d" % [credited, n, revived])
	if credited != n: print("QA REVIVE FAIL: kill credit %d != %d" % [credited, n]); fails += 1
	print("QA REVIVE %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit()

func _wait(s: float) -> void:
	var t = 0.0
	while t < s:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
