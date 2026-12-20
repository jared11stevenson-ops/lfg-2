extends Node
## v0.8 Deeper Woods logic checks (woodslogic), headless:
##   godot --headless --path . --fixed-fps 60 -- --tool=res://tools/woods_test.gd
## Unlock tiers and road rolls, every new creature spawning and using each of its abilities, both bosses reaching every
## phase (canopy, flood, sluice stagger), water rising with dread and falling with a sluice, deep-water rules, grasp
## rooting and the dodge escape, hand-fruit, all six road modifiers, and save round trips. Prints "WOODS TEST OK".
var main
var fails := 0

func ok(c: bool, what: String) -> void:
	if c: print("  ok   ", what)
	else: print("  FAIL ", what); fails += 1

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func secs(t: float) -> void:   # game time (the tool runs with --fixed-fps 60)
	for i in int(ceil(t * Engine.physics_ticks_per_second)): await get_tree().physics_frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.autotest = true
	await get_tree().process_frame
	_data_checks()
	_roads()
	await _orchard()
	await _mill()
	await _bosses()
	await _mods()
	_saves()
	print("WOODS TEST %s" % ("OK" if fails == 0 else "FAILED (%d)" % fails))
	get_tree().quit()

func _fresh(lvl: int, tier: int) -> void:
	Game.new_profile()
	Game.new_character("nazarite", "QA", false)
	Game.profile.intro_seen = true
	var c = Game.ch()
	while c.level < lvl: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.tier_max = tier
	Game.profile.runs = 5

func _go(biome: String, tier: int, mods: Array = [], seed_ := 4242) -> Dungeon:
	var road = {"name": "Test Road", "biome": biome, "tier": tier, "mods": mods, "seed": seed_, "rumor": ""}
	main.go_run(road)
	await frames(3)
	return Game.world

func _kill_all() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and not (e is Boss): e.queue_free()

# ------------------------------------------------------------------ data
func _data_checks() -> void:
	print("== data")
	for cid in ["grasper", "scarecrow_saint", "picker", "drowned_one", "eel_mother", "lamplighter_wisp", "pilgrim"]:
		ok(Data.creatures.has(cid) and Data.creatures[cid].model.get("id", "") == cid, "creature %s with model id" % cid)
	for bid in ["orchardist", "millwife"]:
		var b: Dictionary = Data.bosses.get(bid, {})
		ok(b.get("phases", []).size() == 3 and b.model.get("id", "") == bid and Data.codex.has(b.lore), "boss %s: 3 phases, model, lore" % bid)
		for u in b.drops: ok(Data.items.uniques.has(u), "%s drop %s exists" % [bid, u])
	ok(Data.biomes.orchard.unlock_tier == 4 and Data.biomes.mill.unlock_tier == 5, "orchard opens at tier 4, mill at 5")
	for b in ["orchard", "mill"]:
		for cid in Data.biomes[b].creatures: ok(Data.creatures.has(cid), "%s pool creature %s exists" % [b, cid])
		var notes = Data.codex_order.filter(func(id): return Data.codex[id].biome == b and Data.codex[id].kind == "note")
		ok(notes.size() >= 3, "%s has codex notes (%d)" % [b, notes.size()])
	for m in ["rain", "harvest_moon", "hungry_ground", "short_night", "echoes", "pilgrims"]: ok(Data.mods.road.has(m), "road mod %s" % m)
	Quests.load_data()
	ok(not Quests.q("ezra_4").is_empty() and not Quests.q("mill_4").is_empty(), "two quests point into the new woods")

# ------------------------------------------------------------------ roads
func _roads() -> void:
	print("== unlock tiers and roads")
	_fresh(10, 3)
	var seen := {}
	var low_mod := false
	for s in 60:
		Game.profile.road_seed = 1000 + s
		for r in Game.gen_roads():
			seen[r.biome] = true
			for m in r.mods:
				if int(Data.mods.road[m].get("min_tier", 0)) > r.tier: low_mod = true
	ok(not seen.has("orchard") and not seen.has("mill"), "tier 3: no deeper woods")
	ok(not low_mod, "tier 3: no mod above its min tier")
	Game.profile.tier_max = 4
	seen = {}
	var below := false
	var new_mod := false
	for s in 80:
		Game.profile.road_seed = 2000 + s
		for r in Game.gen_roads():
			seen[r.biome] = true
			if r.tier < int(Data.biomes[r.biome].get("unlock_tier", 1)): below = true
			for m in r.mods: if Data.mods.road[m].has("min_tier"): new_mod = true
	ok(seen.has("orchard") and not seen.has("mill"), "tier 4: the orchard rolls, the mill does not")
	ok(not below, "a deeper wood never rolls below its tier")
	ok(new_mod, "tier 4: new road mods roll")
	Game.profile.tier_max = 6
	seen = {}
	for s in 80:
		Game.profile.road_seed = 3000 + s
		for r in Game.gen_roads(): seen[r.biome] = true
	ok(seen.has("mill") and seen.has("orchard"), "tier 6: both deeper woods roll")
	ok(Data.area_level(5) == 17 and Data.area_level(6) == 21, "tier 5/6 area levels continue the formula")

# ------------------------------------------------------------------ orchard
func _spawn_near(dun: Dungeon, cid: String, off: Vector3) -> Enemy:
	var p: Player = Game.player
	var e: Enemy = dun.spawn_creature(cid, p.global_position + off, dun.area_lvl)
	e.aware = true; e.target = p
	return e

func _force(e: Enemy, kind: String) -> bool:
	for i in e.abilities.size():
		if e.abilities[i].kind == kind:
			e.target = Game.player
			e._start_ability(i)
			return true
	return false

func _orchard() -> void:
	print("== orchard: grasp, fruit, creatures")
	_fresh(16, 4)
	var dun = await _go("orchard", 4)
	var w: Woods = dun.woods
	var p: Player = Game.player
	p.invuln = 0.0
	ok(w != null and w.patches.size() >= 4, "orchard lays grasp patches (%d)" % (w.patches.size() if w else 0))
	ok(w.fruits.size() >= 4, "hand-fruit on the ground (%d)" % w.fruits.size())
	_kill_all()
	await frames(2)
	# grasp: standing in a patch roots after the delay; a dodge tears free
	p.global_position = Vector3(p.global_position.x, 0.05, p.global_position.z)
	var g = w.add_patch(p.global_position, 2.2, 1.5, -1.0)
	await secs(0.5)
	ok(g.state == "charging" and not p.statuses.has("bind"), "patch charges before it grabs")
	await secs(0.8)
	ok(p.statuses.has("bind") and w.grasps >= 1, "standing in a patch roots you")
	p.dodge_cd = 0.0; p.bot = true; p.bot_dodge = true
	await frames(3)
	ok(not p.statuses.has("bind") and w.escapes >= 1, "a dodge tears free of the grasp")
	p.bot = false
	# leaving during the charge escapes
	await secs(0.3)
	var g2 = w.add_patch(p.global_position + Vector3(0, 0, 8), 2.0, 1.5, -1.0)
	p.global_position = g2.pos + Vector3(0, 0.05, 0)
	await secs(0.4)
	p.global_position = g2.pos + Vector3(4, 0.05, 0)
	await secs(1.0)
	ok(g2.state == "armed" and w.grasps == 1, "stepping out during the stir escapes")
	w.patches.erase(g); w.patches.erase(g2)
	# fruit
	var good = w.eat_fruit(p, true); var bad = w.eat_fruit(p, false)
	ok(good in ["warm_hand", "open_hand", "quick_hand"] and bad in ["cold_hand", "seed"], "hand-fruit blesses (%s) or curses (%s)" % [good, bad])
	_kill_all(); await frames(2)
	p.buffs.clear(); p.recalc(); p.hp = p.max_hp
	# creatures
	await _creature_abilities(dun, "grasper", ["grasp", "melee"])
	await _creature_abilities(dun, "scarecrow_saint", ["sickle", "melee"])
	await _creature_abilities(dun, "picker", ["snatch", "melee"])
	await _creature_abilities(dun, "lamplighter_wisp", ["douse", "melee"])
	# grasper burrows and erupts
	var gr = _spawn_near(dun, "grasper", Vector3(12, 0, 0))
	ok(gr.burrowed and gr.disguised and not gr.rig.visible, "grasper spawns burrowed (hidden, untargetable)")
	await secs(2.5)
	ok(gr.dist_to(p) < 9.0 or not gr.burrowed, "grasper tunnels toward you")
	gr.global_position = p.global_position + Vector3(3, 0, 0)
	await secs(1.0)
	ok(not gr.burrowed and gr.rig.visible, "grasper erupts when close")
	gr.queue_free()
	# picker steals and gives back
	Game.run.silver = 200
	var pk = _spawn_near(dun, "picker", Vector3(0, 0, -1.6))
	pk.rig.rotation.y = atan2(-(p.global_position - pk.global_position).x, -(p.global_position - pk.global_position).z)
	p.invuln = 0.0
	_force(pk, "snatch")
	await secs(0.8)
	ok(pk.carried_silver > 0 and Game.run.silver < 200, "picker snatches silver (%d)" % pk.carried_silver)
	var took: int = pk.carried_silver
	pk.take_hit({"dmg": {"phys": 1e7}, "src": p, "status": {}, "tags": []})
	await frames(3)
	var back := 0
	for n in dun.get_children():
		if n is Loot and n.kind == "silver": back += n.amount
	ok(back >= took, "killing the picker drops the silver back (%d >= %d)" % [back, took])
	# lamplighter douse snuffs the lantern, its death restores it
	var lw = _spawn_near(dun, "lamplighter_wisp", Vector3(0, 0, -5))
	p.invuln = 0.0
	p._unlit = 1.0
	lw.take_hit({"dmg": {"phys": 1e7}, "src": p, "status": {}, "tags": []})
	await frames(2)
	ok(p._unlit == 0.0, "killing a lamplighter gives the lantern back")
	_kill_all(); await frames(2)

func _creature_abilities(dun: Dungeon, cid: String, kinds: Array) -> void:
	var p: Player = Game.player
	for k in kinds:
		var e = _spawn_near(dun, cid, Vector3(0, 0, -2.0))
		if e.burrowed: e._erupt()
		e.observed = true
		await frames(2)
		p.invuln = 0.0; p.hp = p.max_hp
		ok(_force(e, k), "%s has %s" % [cid, k])
		await secs(float(e.cur_ab.get("windup", 0.6)) + 0.3)
		ok(int(e.used_kinds.get(k, 0)) >= 1, "%s used %s" % [cid, k])
		e.queue_free()
		await frames(1)

# ------------------------------------------------------------------ mill
func _mill() -> void:
	print("== mill: water, landings, sluices, creatures")
	_fresh(20, 5)
	var dun = await _go("mill", 5)
	var w: Woods = dun.woods
	var p: Player = Game.player
	ok(w.water_on and w.landings.size() >= 4 and w.sluices.size() >= 4, "mill: water on, landings %d, sluices %d" % [w.landings.size(), w.sluices.size()])
	_kill_all(); await frames(2)
	Game.run.dread = 0.0
	await frames(20)
	ok(w.step == 0 and dun.water_y < 0.3, "low dread: puddles only (step %d, y %.2f)" % [w.step, dun.water_y])
	Game.run.dread = 62.0
	await secs(0.5)
	ok(w.warn_t > 0.0 and w.step == 0, "a rise is warned before it starts")
	await secs(3.5)
	ok(w.step == 2, "dread 62: water at step 2 (%d)" % w.step)
	Game.run.dread = 95.0
	await secs(3.6)
	await secs(3.2)
	ok(w.step == 3 and dun.water_y > 1.0, "dread 95: waist-deep (y %.2f)" % dun.water_y)
	# deep-water rules on open floor
	var floor_pos = dun.gen.cell_to_world(dun.gen.rooms[dun.gen.start_room].c)
	p.global_position = Vector3(floor_pos.x, 0.05, floor_pos.z)
	await frames(12)
	ok(w.p_state == 2 and p.dodge_cd > 0.0 and p.has_buff("water"), "deep water: no dodging, slowed")
	var sp0 = p.spirit
	await secs(0.5)
	ok(p.spirit < sp0 or sp0 <= 0.0, "deep water drains spirit")
	# a landing lifts you out
	var l = w.landings[0]
	ok(w.depth_at(Vector3(0, l.top, 0)) < 0.85, "a landing is above the deep line")
	# sluice lowers the water for a while
	var it: Interactable = w.sluices[0].it
	dun.on_interact(it, p)
	ok(w.drain_t > 0.0 and w.sluice_uses == 1, "throwing a sluice opens the gate")
	await secs(3.5)
	ok(w.step <= 1, "the water falls two steps (%d)" % w.step)
	ok(not w.use_sluice(it), "a thrown sluice needs time to reset")
	w.sluices[0].cd = 0.01
	await frames(3)
	ok(it.prompt != "" and not it.used, "the sluice resets")
	w.drain_t = 0.0
	await secs(3.6)
	ok(w.step == 3, "when the gate closes the flood returns")
	await frames(10)
	# creatures
	await _creature_abilities(dun, "drowned_one", ["pull", "melee"])
	await _creature_abilities(dun, "eel_mother", ["charge", "melee"])
	var eel = _spawn_near(dun, "eel_mother", Vector3(6, 0, 0))
	eel.aware = false
	await frames(2)
	eel.state = "chase"; eel.charge_t = 0.0
	eel._swim_tick(0.016)
	ok(eel.submerged and eel.dmg_taken_mult < 1.0, "eel swims sunk in deep water (taken x%.1f)" % eel.dmg_taken_mult)
	var dr = _spawn_near(dun, "drowned_one", Vector3(-6, 0, 0))
	var bl = _spawn_near(dun, "draugr", Vector3(-6, 0, 3))
	await frames(14)
	ok(dr.water_mult > 1.0 and bl.water_mult < 1.0, "the flood speeds the drowned (x%.2f) and slows the rest (x%.2f)" % [dr.water_mult, bl.water_mult])
	# pulled under
	var pl = _spawn_near(dun, "drowned_one", Vector3(0, 0, -6))
	await frames(2)
	# stand the victim squarely in front of it, on open floor
	p.global_position = pl.global_position + Actor.flat_dir(pl.global_position, p.global_position) * 6.0 + Vector3(0, 0.05, 0)
	await frames(1)
	p.invuln = 0.0; p.statuses.clear(); p.knock = Vector3.ZERO
	_force(pl, "pull")
	var d0 = pl.dist_to(p)
	await secs(1.4)
	ok(pl.dist_to(p) < d0 - 1.0, "the rope pulls you in (%.1f -> %.1f)" % [d0, pl.dist_to(p)])
	_kill_all(); await frames(2)
	Game.run.dread = 0.0

# ------------------------------------------------------------------ bosses
func _boss_phases(dun: Dungeon, bid: String) -> Boss:
	var p: Player = Game.player
	if dun.boss: dun.boss.queue_free()
	var b := Boss.new()
	dun.add_child(b)
	b.setup_boss(bid, dun.area_lvl + 2, p.global_position + Vector3(0, 0, -7))
	dun._collide_with_props(b)
	dun.boss = b
	b.activate()
	await secs(0.3)
	ok(b.phase_idx == 0, "%s starts in phase 1" % bid)
	for i in range(1, b.phases.size()):
		b.hp = b.max_hp * (float(b.phases[i].hp) - 0.02)
		await secs(0.2)
		ok(b.phase_idx == i, "%s reaches phase %d" % [bid, i + 1])
	return b

func _bosses() -> void:
	print("== bosses")
	_fresh(18, 4)
	var dun = await _go("orchard", 4)
	_kill_all(); await frames(2)
	var w: Woods = dun.woods
	var p: Player = Game.player
	var n0 = w.patches.size()
	var b = await _boss_phases(dun, "orchardist")
	b.field_t = 0.0
	b.phase_idx = 1
	b._mechanic_tick(0.05)
	ok(w.patches.size() > n0, "orchardist phase 2: the orchard grabs (patches %d -> %d)" % [n0, w.patches.size()])
	b.phase_idx = 2
	b.canopy_t = 99.0
	b.state = "chase"
	b._mechanic_tick(0.05)
	ok(b.in_canopy and b.dmg_taken_mult < 0.5 and b.abilities.any(func(a): return a.kind == "fruit"), "orchardist phase 3: climbs into the canopy")
	await secs(1.0)
	_force(b, "fruit")
	await secs(1.4)
	var hatched = b.summons.filter(func(s): return is_instance_valid(s) and s.cid == "grasper").size()
	ok(int(b.used_kinds.get("fruit", 0)) >= 1 and hatched >= 1, "falling fruit hatch into graspers (%d)" % hatched)
	b.canopy_t = 99.0
	b._mechanic_tick(0.05)
	ok(not b.in_canopy and b.dmg_taken_mult == 1.0, "and drops back down")
	b.queue_free(); _kill_all(); await frames(2)
	# Millwife
	_fresh(22, 5)
	dun = await _go("mill", 5)
	_kill_all(); await frames(2)
	w = dun.woods
	Game.run.dread = 0.0
	var m = await _boss_phases(dun, "millwife")
	await secs(1.8)
	ok(w.boss_floor == 3, "millwife phase 2 floods the room (floor %d)" % w.boss_floor)
	m.water_t = 99.0; m.phase_idx = 0; w.boss_floor = 1
	m._mechanic_tick(0.05)
	ok(w.boss_floor == 2, "in phase 1 the water climbs on a timer")
	m.phase_idx = 2
	m.statuses.clear()
	w.use_sluice(w.sluices[w.sluices.size() - 1].it)
	ok(m.statuses.has("stun") and m.sluice_stuns == 1, "a sluice staggers the Millwife")
	ok(_force(m, "pull"), "millwife phase 3 pulls with ropes")
	m.take_hit({"dmg": {"phys": 1e9}, "src": Game.player, "status": {}, "tags": []})
	await frames(3)
	ok(w.boss_floor == -1 and w.drain_t > 30.0, "her death drains the flood")
	_kill_all(); await frames(2)

# ------------------------------------------------------------------ modifiers
func _mods() -> void:
	print("== road modifiers")
	_fresh(16, 4)
	var dun = await _go("pines", 4, ["harvest_moon", "hungry_ground", "short_night"])
	var w: Woods = dun.woods
	ok(dun._elite_mult() == 2.0, "Harvest Moon doubles the elite chance")
	ok(w.patches.size() >= 8, "Hungry Ground: hands in a wood that has none (%d)" % w.patches.size())
	ok(float(Game.run.get("dread_rate", 1.0)) == 2.0, "Short Night: dread rises twice as fast")
	Game.run.silver = 100
	var bag0 = Game.ch().bag.size()
	w.on_finish(true)
	ok(int(Game.run.silver) >= 150 and Game.ch().bag.size() == bag0 + 1, "Short Night: extraction pays more (%d) and a rare find" % int(Game.run.silver))
	_fresh(20, 5)
	dun = await _go("mill", 5, ["rain", "echoes", "pilgrims"])
	w = dun.woods
	ok(w.rain_step == 1 and dun.player.lantern_dim < 1.0, "Rain: higher water, lower lantern")
	_kill_all(); await frames(2)
	var p: Player = Game.player
	var e = _spawn_near(dun, "draugr", Vector3(0, 0, -4))
	w.echo_chance = 1.0
	e.take_hit({"dmg": {"phys": 1e7}, "src": p, "status": {}, "tags": []})
	await secs(1.8)
	var shade = get_tree().get_nodes_in_group("enemies").filter(func(x): return x is Enemy and x.alive and x.has_meta("shade"))
	ok(shade.size() == 1 and shade[0].def.lootw == 0, "Echoes: the slain rise once as a shade")
	if shade.size() == 1:
		shade[0].take_hit({"dmg": {"phys": 1e7}, "src": p, "status": {}, "tags": []})
		await secs(1.8)
		ok(get_tree().get_nodes_in_group("enemies").filter(func(x): return x is Enemy and x.alive and x.has_meta("shade")).is_empty(), "a shade does not rise again")
	ok(w.pilgrim != null and w.pilgrim.team == "player", "Pilgrims: a lost pilgrim waits on the road")
	p.global_position = w.pilgrim.global_position + Vector3(2, 0.05, 0)
	await secs(0.4)
	ok(w.pilgrim_following and w.pilgrim.owner_actor == p, "the pilgrim follows once found")
	p.global_position += Vector3(8, 0, 0)
	await secs(1.5)
	ok(w.pilgrim.dist_to(p) < 8.0, "and keeps up")
	var s0 = int(Game.run.silver)
	w.on_finish(true)
	ok(Game.run.get("pilgrim_home", false) and int(Game.run.silver) > s0, "bringing them home pays")
	_kill_all()

# ------------------------------------------------------------------ saves
func _saves() -> void:
	print("== saves")
	_fresh(20, 6)
	Quests.ensure(Game.profile)
	var txt = JSON.stringify(Game.profile)
	var back = JSON.parse_string(txt)
	Game.profile = back
	Game._normalise_ints()
	Quests.ensure(Game.profile)
	ok(typeof(Game.profile.tier_max) == TYPE_INT and Game.profile.tier_max == 6, "tier 6 survives a save round trip")
	var roads = Game.gen_roads()
	ok(roads.size() == 3 and roads.all(func(r): return Data.biomes.has(r.biome)), "roads roll after load")
	# an old (v0.7) profile at a high tier loads and rolls the new woods
	var old = JSON.parse_string(txt)
	old.erase("quests"); old.tier_max = 9.0
	Game.profile = old
	Game._normalise_ints()
	Quests.ensure(Game.profile)
	Game.ensure_siege()
	ok(Game.profile.tier_max == 9 and Game.gen_roads().size() == 3, "an old high-tier save loads and rolls roads")
