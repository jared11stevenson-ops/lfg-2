extends Node
## v0.6 masteries / relics / shop / appearance checks:
##   godot --headless --path . --fixed-fps 60 -- --tool=res://tools/mastery_test.gd
## Data (35 skills x 4 transforms), XP and rank thresholds, branch choice and respec, every transform
## changes its skill, every behaviour flag of every transform fires in a live road, the 14 new uniques'
## mechanics and the set bonuses at 2/4 pieces, the Siege Mark shop, appearance, old-save migration and
## a save round trip. Prints "MASTERY TEST OK" or "MASTERY TEST FAILED (n)".
var main
var fails := 0
var p: Player

func ok(c: bool, what: String) -> void:
	if c: print("  ok   ", what)
	else: print("  FAIL ", what); fails += 1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_data_checks()
	_rank_checks()
	_shop_and_looks()
	_save_checks()
	await _live_transforms()
	await _live_relics()
	print("MASTERY TEST %s" % ("OK" if fails == 0 else "FAILED (%d)" % fails))
	get_tree().quit()

func _fresh(cls: String = "nazarite") -> void:
	Game.new_profile()
	Game.new_character(cls, "QA", false)
	Game.profile.intro_seen = true
	Game.profile.story = {"v": 1, "ch": 2, "step": 0, "seen": ["intro"], "hints": [], "walked": [], "tiers": {}, "extracts": 3, "known": ["quartermaster"]}

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

# ------------------------------------------------------------------ data
func _data_checks() -> void:
	print("== data")
	var D = Mastery.data()
	ok(D.skills.size() == Data.skills.size(), "every skill has masteries (%d/%d)" % [D.skills.size(), Data.skills.size()])
	var n = 0
	var unchanged: Array = []
	for sid in Data.skills:
		for t in [3, 5]:
			var opts = Mastery.options(sid, t)
			if opts.size() != 2: ok(false, "%s r%d has 2 options" % [sid, t])
			for o in opts:
				n += 1
				var d: Dictionary = Data.skills[sid].duplicate(true)
				Mastery.apply_option(d, o)
				var changed = not d.get("mflags", []).is_empty() or float(d.get("mmore", 0.0)) != 0.0
				for k in d:
					if k in ["mflags", "mmore"]: continue
					if not Data.skills[sid].has(k) or str(Data.skills[sid][k]) != str(d[k]): changed = true
				if not changed: unchanged.append(o.id)
				if o.get("name", "") == "" or o.get("desc", "") == "": ok(false, "%s has name and desc" % o.id)
	ok(n == 140, "140 transforms (%d)" % n)
	ok(unchanged.is_empty(), "every transform changes its skill %s" % str(unchanged))
	var nu = 0
	for k in Data.items.uniques:
		if Data.items.uniques[k].has("calling"): nu += 1
	ok(nu == 14, "14 new calling uniques (%d)" % nu)
	var callings := {}
	for sid in Data.items.sets: callings[Data.items.sets[sid].get("calling", "")] = true
	ok(callings.size() == 7 and not callings.has(""), "a relic set for every calling %s" % str(callings.keys()))
	for k in Data.items.uniques:
		var u = Data.items.uniques[k]
		if u.has("calling"):
			var it = Items.make_unique(k, 20, Game.rng)
			if Data.items.bases[u.base].slot in ["weapon", "offhand"] and it.vis != k: ok(false, "%s carries vis id" % k)

# ------------------------------------------------------------------ xp / ranks / branches
func _rank_checks() -> void:
	print("== xp, ranks, branches, respec")
	_fresh()
	var c = Game.ch()
	var th = Mastery.thresholds()
	ok(th.size() == 5 and th[0] < th[1] and th[3] < th[4], "five rising thresholds %s" % str(th))
	ok(Mastery.rank_for_xp(th[0] - 1) == 0 and Mastery.rank_for_xp(th[0]) == 1 and Mastery.rank_for_xp(th[4] + 1) == 5, "rank_for_xp")
	Mastery.gain(null, "jaw_cleave", 10.0)
	ok(float(Mastery.entry(c, "jaw_cleave").xp) == 0.0, "no player: no xp")
	var dummy = Node3D.new(); add_child(dummy)
	Mastery.gain(dummy, "jaw_cleave", float(th[0]) + 1.0)
	ok(Mastery.entry(c, "jaw_cleave").rank == 1, "XP gain reaches rank 1")
	Mastery.gain(dummy, "rebuke", 9999.0)
	ok(Mastery.entry(c, "rebuke").rank == 0, "unknown skills gain nothing")
	var base_cost = float(Data.skills.pillars_down.cost)
	Mastery.entry(c, "pillars_down").xp = th[1]; Mastery.entry(c, "pillars_down").rank = 2; Mastery.invalidate()
	var e2 = Mastery.eff("pillars_down")
	ok(float(e2.cost) < base_cost and float(e2.mmore) > 0.0, "rank 2 bonus: cheaper and stronger (cost %.1f, +%d%%)" % [e2.cost, e2.mmore])
	ok(Mastery.pending(c, "pillars_down") == 0, "no branch before rank 3")
	Mastery.gain(dummy, "pillars_down", float(th[2]))
	ok(Mastery.pending(c, "pillars_down") == 3, "rank 3 opens a branch")
	ok(not Mastery.choose(c, "pillars_down", 5, "temple_falls"), "can't take a rank-5 path at rank 3")
	ok(Mastery.choose(c, "pillars_down", 3, "aftershocks"), "choose rank-3 path")
	ok(not Mastery.choose(c, "pillars_down", 3, "rubble_field"), "the other path stays closed")
	ok("echo" in Mastery.eff("pillars_down").mflags, "branch flags reach the effective skill")
	Mastery.add_rank(c, "pillars_down"); Mastery.add_rank(c, "pillars_down")
	ok(Mastery.entry(c, "pillars_down").rank == 5 and Mastery.pending(c, "pillars_down") == 5, "tomes: +1 rank each, rank 5 opens the second path")
	Mastery.choose(c, "pillars_down", 5, "temple_falls")
	var e5 = Mastery.eff("pillars_down")
	ok("echo" in e5.mflags and float(e5.radius) > float(Data.skills.pillars_down.radius) * 1.4, "both paths stack")
	var cost = Mastery.respec_cost(c, "pillars_down")
	ok(cost > 0, "respec costs silver (%d)" % cost)
	Mastery.respec(c, "pillars_down")
	ok(Mastery.entry(c, "pillars_down").rank == 5 and Mastery.pending(c, "pillars_down") == 3 and not Mastery.eff("pillars_down").mflags.has("echo"), "respec clears paths, keeps rank")
	ok(not Mastery.add_rank(c, "pillars_down"), "no tome past rank 5")
	dummy.queue_free()

# ------------------------------------------------------------------ shop / appearance
func _shop_and_looks() -> void:
	print("== siege mark shop, appearance")
	_fresh("shepherd")
	var c = Game.ch()
	Game.profile.siege.marks = 3
	var items = Mastery.shop_items(c)
	ok(items.size() >= 7, "shop lists set pieces, tome, salt, ward kit (%d)" % items.size())
	ok(Mastery.buy(c, "set:s_sp_head", Game.rng) != "", "set piece refused at 3 marks")
	var salt0 = int(Game.profile.mats.salt)
	ok(Mastery.buy(c, "salt", Game.rng) == "" and int(Game.profile.mats.salt) == salt0 + 6 and Mastery.marks() == 1, "salt bought for 2 marks")
	Game.profile.siege.marks = 20
	ok(Mastery.buy(c, "set:s_sp_head", Game.rng) == "" and c.bag.back().get("set", "") == "s_shepherd", "set piece bought into the bag")
	ok(Mastery.buy(c, "tome", Game.rng) == "" and c.mtomes == 1 and Mastery.marks() == 10, "mastery tome bought")
	ok(Mastery.buy(c, "set:s_nz_head", Game.rng) != "", "other callings' sets aren't sold")
	# appearance
	var it = Items.make_unique("u_brook_sling", 12, Game.rng)
	c.bag.append(it)
	var ch_l = Mastery.look_choices(c, "weapon")
	var found = false
	for l in ch_l: if l.look.get("vis", "") == "u_brook_sling": found = true
	ok(found and ch_l.size() >= 2, "weapon looks include found uniques (%d)" % ch_l.size())
	var arm = Mastery.look_choices(c, "head")
	ok(arm.size() >= 1 and arm[0].look.has("set"), "set piece offers its look")
	c.looks["weapon"] = ch_l[0].look
	var li = Models.look_item(c.equip.weapon, c.looks.weapon)
	ok(li is Dictionary and li.vis == ch_l[0].look.vis and li.dmg == c.equip.weapon.dmg, "Models.look_item applies the look, keeps the stats")

func _save_checks() -> void:
	print("== save migration and round trip")
	_fresh("prophet")
	var c = Game.ch()
	c.erase("mastery"); c.erase("looks"); c.erase("mtomes")
	Mastery.ensure(c)
	ok(typeof(c.mastery) == TYPE_DICTIONARY and c.mastery.has("call_fire") and c.mastery.call_fire.rank == 0 and typeof(c.looks) == TYPE_DICTIONARY, "old character gains empty masteries")
	c.mastery.call_fire.xp = 5000.0; c.mastery.call_fire.rank = 4; c.mastery.call_fire.branch3 = "firestorm"
	c.looks["weapon"] = {"vis": "u_horeb_staff"}
	var txt = JSON.stringify(Game.profile)
	Game.profile = JSON.parse_string(txt)
	Game._normalise_ints()
	Mastery.ensure(Game.profile.char)
	var m = Game.profile.char.mastery.call_fire
	ok(typeof(m.rank) == TYPE_INT and m.rank == 4 and m.branch3 == "firestorm" and Game.profile.char.looks.weapon.vis == "u_horeb_staff", "masteries and looks survive save/load")
	ok("multi" in Mastery.eff("call_fire").mflags, "loaded branch is live")

# ------------------------------------------------------------------ live: every transform's behaviour flags
var foes: Array = []
var home := Vector3.ZERO

func _start_road(cls: String) -> void:
	_fresh(cls)
	Game.profile.char.level = 12
	var road = {"name": "QA Road", "biome": Data.biomes.keys()[0], "tier": 1, "mods": [], "seed": 4242, "rumor": ""}
	main.go_run(road)
	await frames(4)
	p = Game.player
	p.bot = true
	p.recalc(); p.hp = p.max_hp
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy: e.queue_free()
	# stand in the boss room (the biggest open floor) facing -Z so every dummy has floor under it
	var dn = Game.world
	if dn.boss and is_instance_valid(dn.boss): dn.boss.queue_free(); dn.boss = null
	home = dn.boss_room_center + Vector3(0, 0.1, 5.0)
	p.global_position = home
	await frames(2)

func _spawn_foes(low_hp: bool, tough: bool = false) -> void:
	for f in foes:
		if is_instance_valid(f): f.queue_free()
	foes.clear()
	# lingering zones / projectiles of the previous case would kill the new dummies first
	for g in ["zones", "projectiles", "mastery_orbit"]:
		for n in get_tree().get_nodes_in_group(g): n.queue_free()
	await frames(1)
	p.dash_t = 0.0; p.dodge_t = 0.0; p.knock = Vector3.ZERO
	p.global_position = home
	await frames(1)
	p.yaw = 0.0
	p.invuln = 999.0
	p.velocity = Vector3.ZERO
	var fwd = Vector3(0, 0, -1)
	var spots = [Vector3(0, 0, -2.4), Vector3(1.1, 0, -3.4), Vector3(-1.1, 0, -3.6), Vector3(0.6, 0, -7.4), Vector3(-0.8, 0, -8.2), Vector3(0.2, 0, -9.0)]
	for s in spots:
		var e: Enemy = Game.world.spawn_creature("shambler", p.global_position + s, 10)
		if e == null: continue
		e.asleep = true
		if low_hp: e.hp = e.max_hp * 0.05
		if tough: e.max_hp = 1e6; e.hp = 1e6
		foes.append(e)
	await frames(2)

func _flag_test(sid: String, tier: int, o: Dictionary) -> void:
	var c = Game.ch()
	if not (sid in c.known): c.known.append(sid)
	c.slots[0] = sid
	var e = Mastery.entry(c, sid)
	e.xp = 99999.0; e.rank = 5; e.branch3 = ""; e.branch5 = ""
	e["branch%d" % tier] = o.id
	Mastery.invalidate()
	p.mcount.clear(); p._orbit_until.clear(); p.combo = 0
	p.buffs.clear(); p.recalc()
	p.cd = [0.0, 0.0, 0.0, 0.0, 0.0]
	p.spirit = p.max_spirit
	var flags: Array = o.get("flags", [])
	var low = "burst_kill" in flags or "mark_burst" in flags
	await _spawn_foes(low)
	var before := {}
	for f in flags: before[f] = int(Mastery.fired.get(f, 0))
	var def = Mastery.eff(sid)
	if "charges" in flags:
		var a = p.try_cast(0)
		await frames(int(p.cast_total * 60.0) + 30)
		var ch1 = p.charges[0]
		var b = p.try_cast(0)
		await frames(int(p.cast_total * 60.0) + 30)
		ok(a and b and p.cd[0] > 0.0, "%s/%s: two uses back to back (%s %s, max %d, left %d -> %d, cd %.1f)" % [sid, o.id, a, b, p.charge_max[0], ch1, p.charges[0], p.cd[0]])
	var casts = int(def.get("nth", 1)) if "nth" in flags else (3 if def.has("combo") else 1)
	for i in casts:
		Skills.execute(p, sid, 0)
		await frames(6)
	if Data.skills[sid].kind == "mark":
		for f in foes:
			if is_instance_valid(f) and f.alive and f.has_meta("mark_burst"):
				f.take_hit({"dmg": {"holy": f.hp + 9999.0}, "src": p})   # holy: shamblers never revive from it
	if Data.skills[sid].kind == "trap":
		for f in foes:
			if is_instance_valid(f) and f.alive:
				f.global_position = p.global_position + Vector3(0, 0, -1.2)
				f.asleep = false
				break
	await frames(100)
	for f in flags:
		var got = int(Mastery.fired.get(f, 0)) > before[f]
		if f == "charges": continue
		ok(got, "%s / %s: '%s' fires" % [sid, o.id, f])

func _live_transforms() -> void:
	print("== live: every transform behaviour")
	var by_class := {}
	for cid in Data.classes:
		for sid in Data.classes[cid].skills: by_class[sid] = cid
	var cur_cls = ""
	for sid in Data.skills:
		var cls = by_class.get(sid, "")
		if cls == "":
			for cid in Data.classes: if sid in Data.classes[cid].get("tome_skills", []): cls = cid
		if cls == "": cls = _class_for(sid)
		if cls != cur_cls:
			await _start_road(cls)
			cur_cls = cls
		for t in [3, 5]:
			for o in Mastery.options(sid, t):
				if o.get("flags", []).is_empty(): continue
				await _flag_test(sid, t, o)

func _class_for(sid: String) -> String:
	var tags: Array = Data.skills[sid].tags
	if "projectile" in tags or "trap" in tags or "vision" in tags: return "watchman"
	if "holy" in tags: return "exorcist"
	if "fire" in tags or "lightning" in tags: return "prophet"
	if "void" in tags or "war" in tags: return "horseman"
	return "judge"

# ------------------------------------------------------------------ live: relic mechanics
func _equip(it: Dictionary) -> void:
	var slot: String = it.slot
	if slot == "ring": slot = "ring1"
	if slot == "weapon" and it.get("hands", 1) == 2: Game.ch().equip.erase("offhand")
	Game.ch().equip[slot] = it
	p.recalc()

func _cast(sid: String, n: int = 1) -> void:
	var c = Game.ch()
	if not (sid in c.known): c.known.append(sid)
	for i in n:
		Skills.execute(p, sid, 0)
		await frames(8)

func _try(sid: String, n: int) -> void:
	var c = Game.ch()
	if not (sid in c.known): c.known.append(sid)
	c.slots[0] = sid
	p.recalc()
	for i in n:
		p.cd = [0.0, 0.0, 0.0, 0.0, 0.0]; p.spirit = p.max_spirit
		p.try_cast(0)
		await frames(int(p.cast_total * 60.0) + 6)

func _fired(f: String, before: int, what: String) -> void:
	ok(int(Mastery.fired.get(f, 0)) > before, what)

func _live_relics() -> void:
	print("== live: unique and set mechanics")
	await _start_road("nazarite")
	var F = Mastery.fired
	# aftershock
	_equip(Items.make_unique("u_dagon_pillar", 20, Game.rng))
	await _spawn_foes(false)
	var b = int(F.get("aftershock", 0)); await _cast("jaw_cleave"); await frames(50)
	_fired("aftershock", b, "Pillar of Dagon's House: aftershock")
	_equip(Items.make_unique("u_gaza_doors", 20, Game.rng))
	await _spawn_foes(false, true)
	b = int(F.get("gate_wave", 0)); await _cast("jaw_cleave", 4); await frames(20)
	_fired("gate_wave", b, "Doors of Gaza: every 4th melee hit hurls a wave")
	# shepherd
	_equip(Items.make_unique("u_brook_sling", 20, Game.rng))
	await _spawn_foes(false)
	for f in foes: f.max_hp = p.max_hp * 4.0; f.hp = f.max_hp
	b = int(F.get("giant_bane", 0)); await _cast("smooth_stone", 2); await frames(30)
	_fired("giant_bane", b, "Sling of the Brook: more damage to bigger foes")
	_equip(Items.make_unique("u_harp_saul", 20, Game.rng))
	b = int(F.get("harp_pulse", 0)); await frames(400)
	_fired("harp_pulse", b, "Harp Before Saul: harp pulse")
	# judge
	Game.ch().equip.erase("offhand")
	_equip(Items.make_unique("u_gideon_sword", 20, Game.rng))
	await _spawn_foes(true)
	b = int(F.get("echo_kill", 0)); await _cast("judgment_strike", 2); await frames(10)
	_fired("echo_kill", b, "Sword of Gideon: killing blows echo")
	_equip(Items.make_unique("u_three_hundred", 20, Game.rng))
	await _spawn_foes(false)
	p.velocity = Vector3.ZERO; p.still_time = 2.0
	b = int(F.get("stand_firm", 0)); await _cast("judgment_strike"); await frames(5)
	_fired("stand_firm", b, "Shield of the Three Hundred: stand firm")
	# prophet
	Game.ch().equip.erase("offhand")
	_equip(Items.make_unique("u_horeb_staff", 20, Game.rng))
	await _spawn_foes(false)
	b = int(F.get("fourth_cast", 0)); await _try("call_fire", 4); await frames(20)
	_fired("fourth_cast", b, "Staff of Horeb: every 4th spell")
	_equip(Items.make_unique("u_raven_book", 20, Game.rng))
	p.add_buff("qa_crit", 60.0, [["crit.chance", "add", 400.0]], [])
	b = int(F.get("storm_ravens", 0)); await _cast("chain_lightning", 2); await frames(10)
	_fired("storm_ravens", b, "Book of the Ravens: spell crits call lightning")
	p.buffs.clear(); p.recalc()
	# exorcist
	Game.ch().equip.erase("offhand")
	_equip(Items.make_unique("u_hyssop", 20, Game.rng))
	await _spawn_foes(false, true)
	b = int(F.get("holy_water", 0)); await _cast("consecrated_blow", 30); await frames(10)
	_fired("holy_water", b, "Branch of Hyssop: holy water")
	_equip(Items.make_unique("u_seven_seals", 20, Game.rng))
	await frames(500)
	await _spawn_foes(false, true)
	ok(p.seals >= 1, "Rosary of Seven Seals: seals gather (%d)" % p.seals)
	p.invuln = 0.0
	var hp0 = p.hp
	b = int(F.get("seal_ward", 0))
	p.take_hit({"dmg": {"phys": 40.0}, "src": foes[0]})
	_fired("seal_ward", b, "a seal absorbs a hit (hp %d -> %d)" % [hp0, p.hp])
	p.invuln = 999.0
	# watchman
	Game.ch().equip.erase("offhand")
	_equip(Items.make_unique("u_lantern_musket", 20, Game.rng))
	await _spawn_foes(false)
	b = int(F.get("lantern_shot", 0)); await _cast("bolt_shot", 3); await frames(30)
	_fired("lantern_shot", b, "Lantern of the Wall: lantern round")
	Game.ch().equip.weapon = Items.make_base("hand_crossbow", 20, Game.rng)
	_equip(Items.make_unique("u_far_glass", 20, Game.rng))
	for f in foes.slice(0, 3): f.queue_free()
	await frames(2)
	b = int(F.get("far_sight", 0)); await _cast("bolt_shot", 2); await frames(30)
	_fired("far_sight", b, "Glass of the Far Wall: distant foes")
	# horseman
	Game.ch().equip.erase("offhand")
	_equip(Items.make_unique("u_black_scales", 20, Game.rng))
	await _spawn_foes(false)
	for f in foes: f.hp = f.max_hp * 0.1
	b = int(F.get("weigh_souls", 0)); await _cast("reap"); await frames(5)
	_fired("weigh_souls", b, "Balances of the Black Horse: weigh souls")
	_equip(Items.make_unique("u_red_sword", 20, Game.rng))
	await _spawn_foes(true)
	b = int(F.get("war_frenzy", 0)); await _cast("reap"); await frames(5)
	_fired("war_frenzy", b, "Great Sword of the Red Horse: frenzy")
	ok(p.has_buff("war_frenzy") and p.frenzy >= 1, "frenzy buff up (%d stacks)" % p.frenzy)
	# sets at 2 and 4 pieces
	for sid in ["s_shepherd", "s_judge", "s_prophet", "s_exorcist"]:
		for s in ["head", "chest", "hands", "feet"]: Game.ch().equip.erase(s)
		var S: Dictionary = Data.items.sets[sid]
		var four_fx: String = S.bonus["4"].fx[0]
		for i in 2: _equip(Items.make_set_piece(S.pieces[i], Game.rng))
		var m2: Array = S.bonus["2"].mods[0]
		var with2 = p.stats.a(m2[0]) if m2[1] == "add" else p.stats.i(m2[0])
		ok(not p.stats.flag(four_fx) and with2 >= float(m2[2]), "%s: 2-piece bonus (%s %.0f), no 4-piece yet" % [sid, m2[0], with2])
		for i in range(2, 4): _equip(Items.make_set_piece(S.pieces[i], Game.rng))
		ok(p.stats.flag(four_fx), "%s: 4-piece mechanic '%s' on" % [sid, four_fx])
	# 4-piece mechanics fire
	for s in ["head", "chest", "hands", "feet"]: Game.ch().equip.erase(s)
	for pid in Data.items.sets.s_shepherd.pieces: _equip(Items.make_set_piece(pid, Game.rng))
	await _spawn_foes(false)
	b = int(F.get("first_crit", 0)); await _cast("smooth_stone"); await frames(20)
	_fired("first_crit", b, "Shepherd King 4pc: first hit crits")
	for s in ["head", "chest", "hands", "feet"]: Game.ch().equip.erase(s)
	for pid in Data.items.sets.s_judge.pieces: _equip(Items.make_set_piece(pid, Game.rng))
	p.add_buff("qa_block", 60.0, [["block", "add", 100.0]], [])
	await _spawn_foes(false, true)
	p.invuln = 0.0
	b = int(F.get("block_fury", 0))
	for i in 12:   # block chance caps at 75%
		p.invuln = 0.0; p.hp = p.max_hp
		p.take_hit({"dmg": {"phys": 30.0}, "src": foes[0]})
	p.invuln = 999.0
	_fired("block_fury", b, "Three Hundred 4pc: blocking grants fury")
	p.buffs.clear()
	for s in ["head", "chest", "hands", "feet"]: Game.ch().equip.erase(s)
	for pid in Data.items.sets.s_prophet.pieces: _equip(Items.make_set_piece(pid, Game.rng))
	b = int(F.get("heaven_fire", 0)); await _try("call_fire", 3); await frames(40)
	_fired("heaven_fire", b, "Mantle of Elijah 4pc: fire from heaven")
	for s in ["head", "chest", "hands", "feet"]: Game.ch().equip.erase(s)
	for pid in Data.items.sets.s_exorcist.pieces: _equip(Items.make_set_piece(pid, Game.rng))
	await _spawn_foes(true)
	b = int(F.get("sanctify", 0)); await _cast("rebuke"); await frames(10)
	_fired("sanctify", b, "Vestments of the Twelve 4pc: sanctify")
	# mastery XP comes from real hits
	var c = Game.ch()
	var x0 = float(Mastery.entry(c, "rebuke").xp)
	c.mastery.rebuke.rank = 0; c.mastery.rebuke.xp = 0.0; Mastery.invalidate()
	await _spawn_foes(false)
	await _cast("rebuke", 2)
	ok(float(Mastery.entry(c, "rebuke").xp) > 0.0, "hits teach mastery (%.1f xp)" % float(Mastery.entry(c, "rebuke").xp))
