extends Node
## v0.5 Night Siege logic checks (headless):
##   godot --headless --path . --fixed-fps 60 -- --tool=res://tools/siege_test.gd
## Cadence (every third road from chapter III, never twice in a row), old-save migration, autotest skip,
## the main.gd hook, build mode (cost, refund, forge freebies), targeting (palisade -> survivors -> hearth,
## player when close), ward effects, a full won night (rewards, marks, counters), a lost night (material
## share, shaken survivor, closed service, recovery after a road), boss night every third siege with The
## Knocker (only hurt in the light, knocks break wards, guaranteed rare+ drop).
## Prints "SIEGE TEST OK" or "SIEGE TEST FAILED (n)".
var main
var fails := 0

func ok(c: bool, what: String) -> void:
	if c: print("  ok   ", what)
	else: print("  FAIL ", what); fails += 1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_static_checks()
	await _hook_and_night()
	await _lost_night()
	await _boss_night()
	print("SIEGE TEST %s" % ("OK" if fails == 0 else "FAILED (%d)" % fails))
	get_tree().quit()

func _fresh(ch: int, lvl: int = 6) -> void:
	Game.new_profile()
	Game.new_character("nazarite", "QA", false)
	Game.profile.intro_seen = true
	var c = Game.ch()
	while c.level < lvl: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.story = {"v": 1, "ch": ch, "step": 0, "seen": ["intro"], "hints": [], "walked": [], "tiers": {}, "extracts": 3, "known": ["quartermaster"]}
	Game.profile.tier_max = 2

func _static_checks() -> void:
	print("== cadence and migration")
	# migration: an old profile without siege state
	_fresh(2)
	Game.profile.erase("siege")
	Game.ensure_siege()
	var s: Dictionary = Game.profile.siege
	ok(s.next_in == 3 and s.count == 0 and s.marks == 0 and s.shaken == "", "old save gains siege defaults %s" % str(s))
	Game.profile.siege = {"count": 2.0, "wins": 1.0, "marks": 3.0, "next_in": 1.0}
	Game.ensure_siege()
	ok(typeof(Game.profile.siege.count) == TYPE_INT and Game.profile.siege.count == 2 and Game.profile.siege.rank == 0 and Game.profile.siege.shaken == "", "JSON floats restored to ints, missing keys filled")
	# load_game path end to end (backs up any real save)
	var had = Game.has_save()
	var backup = FileAccess.get_file_as_string(Game.SAVE_PATH) if had else ""
	var p = Game.profile.duplicate(true); p.erase("siege")
	var f = FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE); f.store_string(JSON.stringify(p)); f.close()
	ok(Game.load_game() and typeof(Game.profile.get("siege")) == TYPE_DICTIONARY and Game.profile.siege.next_in == 3, "load_game migrates a pre-0.5 save")
	if had:
		var f2 = FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE); f2.store_string(backup); f2.close()
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))
	# chapter gating
	_fresh(1)
	for i in 5: Siege.on_road_done({})
	ok(not Siege.due() and Game.profile.siege.next_in == 3, "no countdown before chapter III")
	_fresh(2)
	Siege.on_road_done({}); Siege.on_road_done({})
	ok(not Siege.due(), "two roads: not yet")
	Siege.on_road_done({})
	ok(Siege.due(), "third road from chapter III: the bell rings")
	Game.autotest = true
	ok(not Siege.due(), "autotest never starts a siege on its own")
	Game.autotest = false
	ok(not Siege.is_boss_night(0) and not Siege.is_boss_night(1) and Siege.is_boss_night(2) and not Siege.is_boss_night(3) and Siege.is_boss_night(5), "boss night is every third siege")

func _settle(n: int = 3) -> void:
	for i in n: await get_tree().physics_frame

func _hook_and_night() -> void:
	print("== main hook, build mode, targeting, a won night")
	_fresh(2)
	Game.profile.siege.next_in = 0
	for sid in ["blacksmith", "physician", "scout", "cook", "occultist"]: Game.rescue(sid)
	Game.profile.buildings.wall = 2
	Game.profile.mats.salt = 12; Game.profile.mats.iron = 14; Game.profile.mats.timber = 10
	main.go_refuge()
	await _settle(4)
	var sg: Siege = Siege.current
	ok(sg != null and is_instance_valid(sg) and sg.phase == "dusk", "go_refuge started a siege at dusk")
	if sg == null: return
	ok(not sg.boss_night and sg.waves == 4, "first night: 4 waves, no boss")
	ok(sg.gates.size() >= 2 and sg.gates.size() <= 3, "%d gates" % sg.gates.size())
	ok(sg.spots.size() >= 8, "%d ward spots" % sg.spots.size())
	ok(sg.hearth != null and sg.survivors.size() >= 5, "hearth and %d survivors at posts" % sg.survivors.size())
	main.open_roads()
	ok(main.panel == null, "milepost shut until dawn")
	sg.phase_t = 0.0
	await _settle(3)
	ok(sg.phase == "prep", "prep follows dusk")
	ok(Game.player.has_buff("siege_meal"), "kitchen meal buff for the night")
	var free_n = sg.wards.filter(func(w): return w.free).size()
	ok(free_n == Game.btier("forge"), "forge laid %d free caltrops" % free_n)
	var salt0 = int(Game.profile.mats.salt)
	var idx = -1
	for i in sg.spots.size():
		if sg.ward_at(i).is_empty(): idx = i; break
	ok(sg.place_ward(idx, "salt") and int(Game.profile.mats.salt) == salt0 - 2, "salt line costs 2 salt")
	ok(not sg.place_ward(idx, "brazier"), "one ward per mark")
	ok(sg.remove_ward(idx) and int(Game.profile.mats.salt) == salt0, "taking a ward up refunds it")
	Game.profile.mats.salt = 1
	ok(not sg.can_place("salt") and not sg.place_ward(idx, "salt"), "cannot place without materials")
	Game.profile.mats.salt = 12
	# a few wards in front of gate 0
	var near = range(sg.spots.size())
	near.sort_custom(func(a, b): return sg.spots[a].distance_to(sg.gates[0]) < sg.spots[b].distance_to(sg.gates[0]))
	var placed = 0
	for i in near:
		if sg.ward_at(i).is_empty():
			sg.place_ward(i, ["salt", "brazier"][placed % 2]); placed += 1
			if placed >= 2: break
	# the HUD's tap path (radial) works on a spot
	var hud: SiegeHud = sg.hud
	ok(hud != null and hud.mouse_filter == Control.MOUSE_FILTER_STOP, "build mode HUD takes taps")
	sg.ready_up()
	await _settle(2)
	ok(sg.phase == "wave" and sg.wave == 1 and not sg.queue.is_empty(), "READY rings in wave 1 (%d queued)" % sg.queue.size())
	ok(not Game.paused_ui, "player controls back after prep")
	# targeting: player far away -> gate creature goes for the palisade / a survivor / the hearth
	Game.player.global_position = Vector3(-14, 0.1, 4)
	sg.queue.clear()
	var e: Enemy = sg.spawn("shambler", 0)
	await _settle(2)
	e._find_target()
	var t = e.target
	var want = "palisade" if not sg.gate_segs[0].is_empty() else ""
	ok(t is SiegeTarget and (want == "" or t.kind == want), "gate creature targets %s" % (t.kind if t is SiegeTarget else str(t)))
	# player close -> player
	Game.player.global_position = e.global_position + Vector3(2, 0, 0)
	e._find_target()
	ok(e.target == Game.player, "a creature attacks the player when close")
	Game.player.global_position = Vector3(-14, 0.1, 4)
	e.siege_aggro = 0.0
	# breached gate -> survivors / hearth
	for sgm in sg.gate_segs[0]: sgm.take_hit({"dmg": {"phys": 1e7}, "src": e})
	ok(sg.gate_breached(0), "gate 0 breached")
	e.global_position = Vector3(0, 0, -8)
	e._find_target()
	ok(e.target is SiegeTarget and e.target.kind in ["survivor", "hearth"], "inside the wall: %s" % (e.target.kind if e.target is SiegeTarget else "?"))
	# ward effects: salt burns and halves undead speed
	var salt_w = {}
	for w in sg.wards:
		if w.kind == "salt": salt_w = w
	if not salt_w.is_empty():
		e.global_position = salt_w.pos
		sg._ward_tick(0.25)
		ok(e.ward_slow <= 0.5 and e.statuses.has("burn"), "salt line: undead slowed and burning")
	var cal = {}
	for w in sg.wards:
		if w.kind == "caltrops": cal = w
	if not cal.is_empty():
		var wolf = sg.spawn("dire_wolf", 0)
		wolf.global_position = cal.pos
		sg._ward_tick(0.25)
		ok(wolf.ward_slow < 1.0 and wolf.statuses.has("bleed"), "caltrops: bleed and slow")
	# the tower shoots
	var hp0 = e.hp
	e.global_position = Vector3(5, 0, 6)
	sg.tower_t = 0.0
	sg._tower_tick(0.016)
	ok(e.hp < hp0 or not e.alive, "watchtower bolt hits")
	# win the night: clear every wave fast
	var silver0 = int(Game.profile.silver)
	var guard = 0
	while sg.phase != "dawn" and guard < 4000:
		guard += 1
		sg.queue.clear()
		for x in sg.enemies:
			if is_instance_valid(x) and x.alive: x.take_hit({"dmg": {"holy": 1e7}, "src": Game.player})
		if sg.phase == "lull": sg.phase_t = 0.0
		if sg.hearth.hp < sg.hearth.max_hp * 0.5: sg.hearth.heal(1e6)
		await get_tree().physics_frame
	ok(sg.phase == "dawn" and sg.won, "the night is held (wave %d of %d)" % [sg.wave, sg.waves])
	ok(int(Game.profile.silver) > silver0 and int(Game.profile.siege.marks) == 1, "dawn pays silver and a Siege Mark")
	ok(int(Game.profile.siege.count) == 1 and int(Game.profile.siege.wins) == 1 and int(Game.profile.siege.next_in) == 3, "counters: count 1, wins 1, next in 3")
	ok(not Game.player.has_buff("siege_meal"), "meal buff ends at dawn")
	ok(not Siege.due(), "never two nights in a row")
	sg.close()
	await _settle(3)
	ok(Siege.current == null and not is_instance_valid(sg), "siege closes at dawn")
	ok(Game.world is Refuge and Game.player.alive, "refuge carries on in daylight")

func _lost_night() -> void:
	print("== a lost night")
	_fresh(3)
	for sid in ["blacksmith", "physician", "cook"]: Game.rescue(sid)
	Game.profile.mats = {"timber": 40, "iron": 20, "ichor": 4, "salt": 8, "cloth": 12, "residue": 0}
	Game.profile.siege.next_in = 0
	main.go_refuge()
	await _settle(3)
	var sg: Siege = Siege.current
	ok(sg != null, "siege started")
	if sg == null: return
	sg.phase_t = 0.0
	await _settle(2)
	sg.ready_up()
	await _settle(2)
	sg.hearth.take_hit({"dmg": {"phys": 1e8}, "src": null})
	await _settle(2)
	ok(sg.phase == "dawn" and not sg.won and sg.lost_reason == "hearth", "hearth falls -> night lost")
	ok(int(Game.profile.mats.timber) == 30 and int(Game.profile.mats.iron) == 15, "a quarter of materials lost (timber %d, iron %d)" % [Game.profile.mats.timber, Game.profile.mats.iron])
	var sh: String = Game.profile.siege.shaken
	ok(sh != "" and sh != "quartermaster", "a survivor is shaken: %s" % sh)
	ok(int(Game.profile.siege.next_in) == 3 and int(Game.profile.siege.wins) == 0, "count advances, no win")
	sg.close()
	await _settle(3)
	if sh != "":
		main.open_station(sh)
		await _settle(1)
		ok(main.panel != null and main.panel_title != null and main.panel_title.text.ends_with("is shaken"), "shaken survivor's service is closed")
		main._close_panel()
		Siege.on_road_done({})
		ok(Game.profile.siege.shaken == "", "shaken survivor recovers after one road")
	# death also loses the night and the refuge is rebuilt with a living player
	Game.profile.siege.next_in = 0
	main.go_refuge()
	await _settle(3)
	sg = Siege.current
	sg.phase_t = 0.0
	await _settle(2)
	sg.ready_up()
	await _settle(2)
	Game.player.hp = 0; Game.player._die(null)
	await _settle(2)
	ok(sg.phase == "dawn" and not sg.won and sg.lost_reason == "player", "player death -> night lost")
	sg.close()
	await _settle(6)
	ok(Game.world is Refuge and Game.player != null and Game.player.alive and Siege.current == null, "a fresh body by the fire after a lost night")

func _boss_night() -> void:
	print("== boss night")
	_fresh(3, 10)
	Game.profile.tier_max = 3
	Game.profile.siege.count = 2
	Game.profile.siege.next_in = 0
	Game.profile.mats.salt = 10; Game.profile.mats.iron = 10
	main.go_refuge()
	await _settle(3)
	var sg: Siege = Siege.current
	ok(sg != null and sg.boss_night and sg.waves == 5, "third siege is a boss night with 5 waves")
	if sg == null: return
	sg.phase_t = 0.0
	await _settle(2)
	ok(sg.place_ward(0, "brazier") and sg.place_ward(1, "salt"), "wards placed")
	sg.ready_up()
	await _settle(2)
	var last = sg._build_wave(sg.waves)
	ok(last.size() > 0 and last[0][0] == "knocker", "the last wave brings The Knocker")
	sg.queue.clear()
	Game.player.global_position = Vector3(-14, 0.1, 4)
	var k: Enemy = sg.spawn("knocker", 0)
	ok(k is Boss and k.mechanic == "knock", "The Knocker is a Boss with the knock mechanic")
	await _settle(2)
	k._find_target()
	ok(k.target is SiegeTarget and k.target.kind == "ward", "it walks to the wards first")
	# shadow vs light
	k.global_position = Vector3(0, 0, -20)
	await _settle(2)
	ok(k.dmg_taken_mult < 0.2, "in shadow it barely feels a blow (x%.2f)" % k.dmg_taken_mult)
	k.global_position = sg.hearth.global_position + Vector3(2, 0, 0)
	await _settle(2)
	ok(k.dmg_taken_mult >= 0.99, "on lit ground it can be hurt")
	var n0 = sg.wards.size()
	var broke = sg.knock_at(sg.wards[0].pos)
	ok(broke != "" and sg.wards.size() == n0 - 1, "a knock breaks a ward (%s)" % broke)
	# finish the night
	var bag0 = Game.bag().size() + Game.profile.stash.size()
	var guard = 0
	while sg.phase != "dawn" and guard < 4000:
		guard += 1
		sg.queue.clear()
		for x in sg.enemies:
			if is_instance_valid(x) and x.alive: x.take_hit({"dmg": {"holy": 1e8}, "src": Game.player})
		if sg.phase == "lull": sg.phase_t = 0.0
		sg.hearth.heal(1e6)
		await get_tree().physics_frame
	ok(sg.won and not sg.tally.item.is_empty() and sg.tally.item.get("rarity", "") in ["rare", "unique", "set"], "boss night pays a rare+ item (%s)" % str(sg.tally.item.get("rarity", "-")))
	ok(Game.bag().size() + Game.profile.stash.size() == bag0 + 1, "the item is in the bag or stash")
	ok(int(Game.profile.siege.marks) == 2 and int(Game.profile.siege.get("knocker", 0)) == 1, "boss night: 2 marks, knocker counted")
	ok(not Game.profile.bosses.has("knocker"), "the Knocker does not count as a woods lord for the story")
	sg.close()
	await _settle(2)
