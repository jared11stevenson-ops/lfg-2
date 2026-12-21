extends Node
## v1.0.3 Paths checks:
##   godot --headless --path . --fixed-fps 60 -- --tool=res://tools/paths_test.gd
## Data (7 callings x 2 Paths, each reworks two of the calling's own skills, verse/line/capstone), the effective
## skill overlay (kind changes, removed keys, conversion, charges) without touching the base data, choosing,
## changing at the refuge for silver, old-save migration (level 12+ without a Path -> the choice is open) and a save
## round trip, the level-24 capstone in the stats, the choice card and the Skills panel strip, the minimap marker
## for wayside spots, and every Path behaviour firing in a live road. Prints "PATHS TEST OK" or "PATHS TEST FAILED (n)".
var main
var fails := 0
var p: Player
var foes: Array = []
var home := Vector3.ZERO
var aim := Vector3.ZERO

func ok(c: bool, what: String) -> void:
	if c: print("  ok   ", what)
	else: print("  FAIL ", what); fails += 1

func _wait_s(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0): await get_tree().process_frame

func panel_title_is(m, t: String) -> bool:
	return m.panel_title != null and is_instance_valid(m.panel_title) and m.panel_title.text == t

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_data_checks()
	_state_checks()
	_save_checks()
	await _ui_checks()
	await _live_paths()
	print("PATHS TEST %s" % ("OK" if fails == 0 else "FAILED (%d)" % fails))
	get_tree().quit()

func _fresh(cls: String) -> void:
	Game.new_profile()
	Game.new_character(cls, "QA", false)

# ------------------------------------------------------------------ data
func _data_checks() -> void:
	print("== data")
	var all: Dictionary = Paths.all()
	ok(all.size() == 14, "14 Paths (%d)" % all.size())
	var handled := FileAccess.get_file_as_string("res://core/paths.gd")
	for cid in Data.classes:
		var ids = Paths.for_calling(cid)
		ok(ids.size() == 2, "%s has two Paths %s" % [cid, str(ids)])
		var touched := {}
		for pid in ids:
			var d: Dictionary = Paths.get_def(pid)
			ok(str(d.get("name", "")) != "" and str(d.get("line", "")) != "" and str(d.get("verse", "")).contains("—"), "%s: name, line and verse" % pid)
			ok(d.get("skills", {}).size() == 2, "%s reworks two skills" % pid)
			for sid in d.skills:
				ok(sid in Data.classes[cid].skills, "%s: %s is one of the calling's own skills" % [pid, sid])
				touched[sid] = true
				var o: Dictionary = d.skills[sid]
				ok(str(o.get("name", "")) != "" and str(o.get("desc", "")).length() > 30, "%s/%s: named and described" % [pid, sid])
				var fl: Array = o.get("flags", [])
				ok(not fl.is_empty(), "%s/%s: has a behaviour flag (not numbers only)" % [pid, sid])
				for f in fl:
					ok(str(f).begins_with("pt_") and handled.contains('"%s"' % f), "%s: flag %s is handled in core/paths.gd" % [pid, f])
			var cap: Dictionary = d.get("capstone", {})
			ok(str(cap.get("name", "")) != "" and str(cap.get("desc", "")) != "" and not cap.get("flags", []).is_empty(), "%s: capstone" % pid)
			for f in cap.get("flags", []): ok(handled.contains('"%s"' % f), "%s capstone flag %s handled" % [pid, f])
		ok(touched.size() >= 2, "%s: the two Paths touch %d skills" % [cid, touched.size()])
	# no name clashes with mastery forms
	var mnames := {}
	for sid in Mastery.data().get("skills", {}):
		for t in [3, 5]:
			for o in Mastery.options(sid, t): mnames[str(o.name)] = true
	for pid in all:
		ok(not mnames.has(str(all[pid].name)), "%s: name differs from every mastery form" % pid)

# ------------------------------------------------------------------ state, eff, capstone
func _state_checks() -> void:
	print("== choose / eff / capstone")
	_fresh("shepherd")
	var c = Game.ch()
	ok(Paths.path_of(c) == "" and not Paths.pending(c), "new level-1 character: no Path, nothing open")
	ok(not Paths.choose(c, "hinds_feet"), "can't choose below level 12")
	c.level = 12
	ok(Paths.pending(c), "level 12: the choice is open")
	ok(not Paths.choose(c, "bulwark"), "can't take another calling's Path")
	var base_snap := JSON.stringify(Data.skills)
	ok(Paths.choose(c, "hinds_feet") and Paths.path_of(c) == "hinds_feet" and not Paths.pending(c), "choose Hinds' Feet")
	var rg = Paths.eff("run_to_giant")
	ok(int(rg.get("charges", 1)) == 2 and "pt_volley" in rg.mflags, "Over the Brook: two charges + volley flag")
	var ss = Paths.eff("scatter_stones")
	ok(int(ss.count) == 10 and float(ss.spread) > 300.0, "Ring of Stones: 10 stones in a ring")
	ok(Paths.eff("smooth_stone").get("path", "") == "", "a skill the Path leaves alone is untouched")
	ok(JSON.stringify(Data.skills) == base_snap, "base skill data unchanged")
	# masteries stack under the path
	var e = Mastery.entry(c, "scatter_stones"); e.xp = 99999.0; e.rank = 5
	Mastery.invalidate()
	var ss2 = Paths.eff("scatter_stones")
	ok(int(ss2.count) == 10 and float(ss2.get("mmore", 0.0)) > 0.0, "path overlay keeps the mastery rank bonus")
	_fresh("nazarite"); c = Game.ch(); c.level = 30
	Paths.choose(c, "jawbone")
	ok(Paths.eff("wrestle").kind == "pt_boomerang", "Hurled Jawbone: Wrestle becomes a throw")
	_fresh("prophet"); c = Game.ch(); c.level = 20
	Paths.choose(c, "stormborne")
	ok(not Paths.eff("chariot_dash").has("trail"), "Chariot of Storm: no burning trail")
	c.path = ""; Paths.invalidate(); Paths.choose(c, "carmel")
	var cl = Paths.eff("chain_lightning")
	ok(cl.get("convert", {}).get("light", "") == "fire" and int(cl.chain) == 5 and not cl.status.has("shock") and cl.status.has("burn"), "Fire Runs the Line: fire, +2 chains, burns")
	ok(float(Paths.eff("call_fire").get("lingers", 0.0)) == 4.0, "The Altar: the pillar lingers")
	# refuge change for silver
	Game.profile.silver = 10
	ok(Paths.unchoose(c) != "" and Paths.path_of(c) == "carmel", "change refused without the silver")
	var cost = Paths.change_cost(c)
	Game.profile.silver = cost + 5
	ok(Paths.unchoose(c) == "" and Paths.path_of(c) == "" and Game.profile.silver == 5 and Paths.pending(c), "change at the refuge: %d silver, choice open again" % cost)
	Game.run = {"x": 1}
	Paths.choose(c, "carmel")
	ok(Paths.unchoose(c) == "Only at the refuge.", "no change on the road")
	Game.run = {}

func _save_checks() -> void:
	print("== save migration and round trip")
	_fresh("judge")
	var c = Game.ch()
	c.erase("path"); c.level = 17
	Paths.ensure(c)
	ok(c.path == "" and Paths.pending(c), "old level-17 character: no Path, the choice card is due")
	Paths.choose(c, "bulwark")
	var txt = JSON.stringify(Game.profile)
	Game.profile = JSON.parse_string(txt)
	Game._normalise_ints()
	Mastery.ensure(Game.profile.char); Paths.ensure(Game.profile.char)
	ok(Paths.path_of() == "bulwark" and "pt_bash" in Paths.eff("raise_shield").mflags, "round trip keeps the Path")
	var c2 = Game.ch(); c2.path = "unshorn"
	Paths.ensure(c2)
	ok(c2.path == "", "a Path of another calling is cleared on load")
	c2["path"] = 42
	Paths.ensure(c2)
	ok(c2.path == "", "a broken path field is cleared on load")

# ------------------------------------------------------------------ ui
func _ui_checks() -> void:
	print("== ui")
	_fresh("watchman")
	Game.ch().level = 12
	main.go_refuge()
	await frames(4)
	if main.panel: main._close_panel()
	# the watcher (attached by main in real play) opens the card on its own at a calm moment
	PathsUi.attach(main)
	Game.player.bot = false
	await _wait_s(2.6)
	ok(main.panel != null and panel_title_is(main, "Choose your Path"), "the watcher opens the choice card at level 12 in the refuge")
	var lb = main.panel.find_children("*", "Button", true, false).filter(func(b): return b.text == "Later") if main.panel else []
	if not lb.is_empty(): lb[0].pressed.emit()
	await _wait_s(2.6)
	ok(main.panel == null, "'Later' keeps it closed in this area")
	main.get_node("PathsWatch").queue_free()
	PathsUi.open(main)
	await frames(2)
	ok(main.panel != null, "the choice card opens")
	var btns: Array = main.panel.find_children("*", "Button", true, false)
	var walk = btns.filter(func(b): return b.text.begins_with("Walk the"))
	ok(walk.size() == 2, "two 'Walk the ... Path' buttons")
	for b in walk: ok(b.custom_minimum_size.y >= 90, "big touch target (%s)" % b.text)
	walk[1].pressed.emit()
	await frames(2)
	ok(Paths.path_of() == "hunter", "pressing the second card walks the Hunter Path (%s)" % Paths.path_of())
	main.open_skills()
	await frames(2)
	var labels: Array = main.panel.find_children("*", "Label", true, false).map(func(l): return l.text)
	ok(labels.any(func(t): return t.contains("HUNTER")), "the Skills panel shows the Path")
	ok(labels.any(func(t): return t.begins_with("Pinning Bolt:")), "the reworked skill shows its Path note")
	main._close_panel()
	ok(PathsUi.sheet_line().contains("Hunter"), "character sheet line names the Path")
	Game.ch().level = 24
	Game.player.recalc()
	ok(Game.player.stats.flag("pt_mighty") and Game.player.stats.i("move") > 0.0, "level 24: the capstone is in the stats")
	Game.ch().level = 23
	Game.player.recalc()
	ok(not Game.player.stats.flag("pt_mighty"), "level 23: no capstone yet")
	# wayside marker: the hud draws the kind even after the spot is used
	var hud_src := FileAccess.get_file_as_string("res://ui/hud.gd")
	ok(hud_src.contains('"wayside": _draw_wayside_marker'), "minimap draws wayside spots")

# ------------------------------------------------------------------ live
func _start_road(cls: String, pid: String) -> void:
	_fresh(cls)
	Game.profile.char.level = 24
	Paths.choose(Game.ch(), pid)
	var road = {"name": "QA Road", "biome": Data.biomes.keys()[0], "tier": 1, "mods": [], "seed": 4242, "rumor": ""}
	main.go_run(road)
	await frames(4)
	p = Game.player
	p.bot = true
	p.recalc(); p.hp = p.max_hp
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy: e.queue_free()
	var dn = Game.world
	if dn.boss and is_instance_valid(dn.boss): dn.boss.queue_free(); dn.boss = null
	home = dn.boss_room_center + Vector3(0, 0.1, 5.0)
	p.global_position = home
	Paths.reset_world()
	await frames(2)

const NEAR := [Vector3(0, 0, -2.4), Vector3(1.1, 0, -3.4), Vector3(-1.1, 0, -3.6), Vector3(0.6, 0, -7.4), Vector3(-0.8, 0, -8.2), Vector3(0.2, 0, -9.0)]
const FAR := [Vector3(0, 0, -6.0), Vector3(2.0, 0, -7.0), Vector3(-2.0, 0, -7.5)]

func _spawn(low_hp: bool, tough: bool = false, spots: Array = NEAR, cid: String = "dire_wolf") -> void:
	for f in foes:
		if is_instance_valid(f): f.queue_free()
	foes.clear()
	for g in ["zones", "projectiles", "mastery_orbit"]:
		for n in get_tree().get_nodes_in_group(g): n.queue_free()
	await frames(1)
	p.dash_t = 0.0; p.dodge_t = 0.0; p.knock = Vector3.ZERO
	p.global_position = home
	await frames(1)
	p.yaw = 0.0; p.invuln = 999.0; p.velocity = Vector3.ZERO
	p.aim_dir = Vector3(0, 0, -1)
	aim = home + Vector3(0, 0, -4.0)
	for s in spots:
		var e: Enemy = Game.world.spawn_creature(cid, p.global_position + s, 10)
		if e == null: continue
		e.asleep = true
		if low_hp: e.hp = e.max_hp * 0.05
		if tough: e.max_hp = 1e6; e.hp = 1e6
		foes.append(e)
	await frames(2)

func _cast(sid: String, n: int = 1, gap: int = 8) -> void:
	var c = Game.ch()
	if not (sid in c.known): c.known.append(sid)
	for i in n:
		p.spirit = p.max_spirit
		p.aim_dir = Vector3(0, 0, -1)
		p.aim_point = aim
		Skills.execute(p, sid, 0)
		await frames(gap)

func _f(flag: String) -> int:
	return int(Paths.fired.get(flag, 0))

func _expect(flags: Array, before: Dictionary, pid: String) -> void:
	for f in flags: ok(_f(f) > int(before.get(f, 0)), "%s: '%s' fires" % [pid, f])

func _snap(flags: Array) -> Dictionary:
	var d := {}
	for f in flags: d[f] = _f(f)
	return d

func _live_paths() -> void:
	print("== live: every Path behaviour")
	var b: Dictionary
	# --- Nazarite
	await _start_road("nazarite", "unshorn")
	await _spawn(false, true)
	b = _snap(["pt_multigrab", "pt_fury_spend", "pt_twice", "pt_locks"])
	await _cast("wrestle", 1, 40)
	ok(p.fury >= 30.0, "Many Hands: throwing gives Fury (%.0f)" % p.fury)
	p.fury = 90.0
	await _cast("pillars_down", 1, 110)
	await frames(5)
	ok(p.fury < 90.0 and p.fury >= 30.0, "The House Falls spends the Fury, Seven Locks keeps 30 (%.0f)" % p.fury)
	ok(Paths.incoming(p, 100.0, {}) < 100.0, "Seven Locks: less damage taken with Fury")
	_expect(["pt_multigrab", "pt_fury_spend", "pt_twice", "pt_locks"], b, "unshorn")
	await _start_road("nazarite", "jawbone")
	await _spawn(true)
	b = _snap(["pt_tally", "pt_tally_wave", "pt_boomerang", "pt_boomerang_back", "pt_heaps"])
	await _cast("jaw_cleave", 2, 30)
	ok(int(p.get_meta("pt_tally", 0)) > 0 and p.has_buff("pt_tally"), "The Tally counts kills (%d)" % int(p.get_meta("pt_tally", 0)))
	p.set_meta("pt_tally", 10)
	await _spawn(false, true)
	await _cast("jaw_cleave", 1, 30)
	await _spawn(false, true, FAR)
	await _cast("wrestle", 1, 70)
	_expect(["pt_tally", "pt_tally_wave", "pt_boomerang", "pt_boomerang_back", "pt_heaps"], b, "jawbone")
	# --- Shepherd
	await _start_road("shepherd", "giantslayer")
	await _spawn(false, true, FAR)
	for f in foes: f.tags.append("elite")
	b = _snap(["pt_sure", "pt_stagger", "pt_five"])
	await _cast("run_to_giant", 1, 20)
	p.global_position = home
	await _cast("smooth_stone", 5, 25)
	_expect(["pt_sure", "pt_stagger", "pt_five"], b, "giantslayer")
	await _start_road("shepherd", "hinds_feet")
	var c = Game.ch()
	c.slots[2] = "run_to_giant"; p.recalc()
	ok(p.charge_max[2] == 2, "Over the Brook: two charges on the bar")
	await _spawn(false, true)
	b = _snap(["pt_ring", "pt_volley", "pt_swift"])
	await _cast("scatter_stones", 1, 30)
	await _cast("run_to_giant", 1, 40)
	p.global_position = home
	await _cast("scatter_stones", 1, 30)
	ok(p.stats.i("move") >= 12.0, "Swift as Roes: move speed")
	_expect(["pt_ring", "pt_volley", "pt_swift"], b, "hinds_feet")
	# --- Judge
	await _start_road("judge", "bulwark")
	await _spawn(false, true)
	b = _snap(["pt_bash", "pt_store", "pt_stored", "pt_fortress"])
	await _cast("raise_shield", 1, 20)
	p.hp = p.max_hp * 0.5
	var hp0 = p.hp
	Paths.on_block(p, {}); Paths.on_block(p, {})
	ok(int(p.get_meta("pt_stored", 0)) == 2 and p.hp > hp0, "blocks store Judgments and heal (Rock and Fortress)")
	await _cast("judgment_strike", 1, 30)
	ok(int(p.get_meta("pt_stored", 0)) == 0, "Judgment Strike spends the stored Judgments")
	_expect(["pt_bash", "pt_store", "pt_stored", "pt_fortress"], b, "bulwark")
	await _start_road("judge", "three_hundred")
	await _spawn(false, true)
	b = _snap(["pt_rout", "pt_terror", "pt_host"])
	await _cast("pitchers_break", 1, 70)
	ok(foes.any(func(f): return is_instance_valid(f) and f.statuses.has("marked")), "Torches in the Night marks the foes")
	var mf0 = foes.filter(func(f): return is_instance_valid(f) and f.statuses.has("marked"))
	ok(not mf0.is_empty() and Paths.incoming(p, 100.0, {"src": mf0[0]}) < 100.0, "Marked foes deal less to the Three Hundred")
	await _cast("judgment_strike", 1, 20)
	await _spawn(true)
	await _cast("judgment_strike", 1, 20)
	ok(p.stats.i("area") >= 15.0, "The Host Fled: +area")
	_expect(["pt_rout", "pt_terror", "pt_host"], b, "three_hundred")
	# --- Prophet
	await _start_road("prophet", "stormborne")
	await _spawn(false, true)
	b = _snap(["pt_cyclone", "pt_storm_dash", "pt_mantle"])
	await _cast("chain_lightning", 1, 40)
	ok(get_tree().get_nodes_in_group("zones").size() > 0, "The Eye of It: a storm zone stands")
	await _cast("chariot_dash", 1, 40)
	p.global_position = home
	await _cast("chain_lightning", 4, 10)
	_expect(["pt_cyclone", "pt_storm_dash", "pt_mantle"], b, "stormborne")
	await _start_road("prophet", "carmel")
	await _spawn(false, true)
	b = _snap(["pt_altar", "pt_altar_near", "pt_fire_chain"])
	await _cast("call_fire", 2, 70)
	await _cast("chain_lightning", 1, 20)
	ok(foes.any(func(f): return is_instance_valid(f) and f.statuses.has("burn")), "Fire Runs the Line burns")
	_expect(["pt_altar", "pt_altar_near", "pt_fire_chain"], b, "carmel")
	await _spawn(true)
	for f in foes: f.apply_status("burn", 4.0, 1.0, p)
	b = _snap(["pt_pyre"])
	await _cast("chain_lightning", 1, 20)
	_expect(["pt_pyre"], b, "carmel capstone")
	# --- Exorcist
	await _start_road("exorcist", "binder")
	await _spawn(false, true)
	aim = home
	b = _snap(["pt_centre", "pt_heaven", "pt_heaven_heal", "pt_grow"])
	await _cast("binding_circle", 1, 10)
	ok(Paths._in_circle(p), "the Binder remembers the circle you stand in")
	p.hp = p.max_hp * 0.5
	await _cast("rebuke", 2, 20)
	ok(p.hp > p.max_hp * 0.5, "Bound in Heaven: you heal in your circle")
	await _spawn(true, false, [Vector3(0, 0, -1.5), Vector3(1.2, 0, -2.0)])
	aim = home
	await _cast("binding_circle", 1, 10)
	var z = Paths._circle(p)
	var r0 = z.radius if z else 0.0
	await _cast("rebuke", 1, 20)
	ok(z != null and is_instance_valid(z) and z.radius > r0, "The Widening Circle grows when foes die in it (%.1f -> %.1f)" % [r0, z.radius if is_instance_valid(z) else 0.0])
	_expect(["pt_centre", "pt_heaven", "pt_heaven_heal", "pt_grow"], b, "binder")
	await _start_road("exorcist", "swine_driver")
	await _spawn(false, true, NEAR, "dire_wolf")
	b = _snap(["pt_brand", "pt_leap", "pt_come_out"])
	aim = home + Vector3(0, 0, -3.0)
	await _cast("rebuke", 1, 10)
	var branded = foes.filter(func(f): return is_instance_valid(f) and f.alive and Paths.branded(f))
	ok(not branded.is_empty(), "Name It brands beasts too (%d)" % branded.size())
	for f in foes: if is_instance_valid(f) and f.alive: f.hp = f.max_hp * 0.3
	await _cast("cast_out", 1, 50)
	ok(foes.filter(func(f): return is_instance_valid(f) and f.alive).size() < branded.size(), "Cast Out executes a branded beast")
	_expect(["pt_brand", "pt_leap", "pt_come_out"], b, "swine_driver")
	# --- Watchman
	await _start_road("watchman", "sentinel")
	await _spawn(false, true, FAR)
	for f in foes: f.process_mode = Node.PROCESS_MODE_DISABLED   # stand still: a foe stepping on the snare springs it
	b = _snap(["pt_sentry", "pt_post", "pt_post_near", "pt_walls"])
	await _cast("bear_trap", 1, 160)
	await _cast("watchful_mark", 1, 10)
	await frames(70)
	await _cast("bolt_shot", 2, 30)
	_expect(["pt_sentry", "pt_post", "pt_post_near", "pt_walls"], b, "sentinel")
	await _start_road("watchman", "hunter")
	await _spawn(false, true)
	b = _snap(["pt_pin", "pt_pin_crit", "pt_quarry", "pt_quarry_cdr", "pt_mighty"])
	await _cast("bolt_shot", 2, 8)
	c = Game.ch()
	c.slots[1] = "watchful_mark"
	p.cd = [0.0, 0.0, 0.0, 0.0, 0.0]; p.spirit = p.max_spirit
	p.try_cast(1)
	await frames(30)
	var cd0: float = p.cd[1]
	for i in 30:
		await _cast("bolt_shot", 1, 4)
	await _spawn(true)
	for f in foes: f.apply_status("marked", 8.0, 0.0, p)
	p.cd[1] = 10.0
	await _cast("bolt_shot", 2, 20)
	var mk = Skills.build_template(p, "smooth_stone", Skills.supports_of(p, "smooth_stone"))
	var tough_f = Game.world.spawn_creature("dire_wolf", home + Vector3(0, 0, -3), 10)
	tough_f.asleep = true; tough_f.apply_status("marked", 8.0, 0.0, p)
	var nc := 0
	for i in 200: if Paths.force_crit(p, mk, tough_f): nc += 1
	ok(nc > 15 and nc < 70, "Mighty Hunter: about one in five hits on a marked foe is a certain crit (%d/200)" % nc)
	tough_f.queue_free()
	ok(p.cd[1] < 10.0, "The Quarry: a marked kill takes time off Watchman's Eye (%.1f, was %.1f)" % [p.cd[1], cd0])
	_expect(["pt_pin", "pt_pin_crit", "pt_quarry", "pt_quarry_cdr", "pt_mighty"], b, "hunter")
	# --- Horseman
	await _start_road("horseman", "plaguebringer")
	await _spawn(false, true, FAR)
	b = _snap(["pt_drift", "pt_contagion", "pt_seal"])
	aim = home + Vector3(0, 0, -2.0)
	await _cast("pestilence", 1, 90)
	await _spawn(false, true)
	foes[0].apply_status("poison", 6.0, 5.0, p)
	await _cast("reap", 1, 20)
	ok(foes.filter(func(f): return is_instance_valid(f) and f.statuses.has("poison")).size() > 1, "Contagion spreads the poison")
	_expect(["pt_drift", "pt_contagion", "pt_seal"], b, "plaguebringer")
	await _start_road("horseman", "black_horse")
	await _spawn(false, true, FAR)
	b = _snap(["pt_tether", "pt_harvest", "pt_harvest_sweep", "pt_scales"])
	await _cast("famine_touch", 2, 10)
	await _spawn(true)
	await _cast("reap", 2, 25)
	p.set_meta("pt_harvest", 5)
	await _spawn(false, true)
	p.hp = p.max_hp * 0.95
	await _cast("reap", 1, 25)
	ok(p.shield > 0.0, "Scales in His Hand: overheal becomes a shield (%.0f)" % p.shield)
	_expect(["pt_tether", "pt_harvest", "pt_harvest_sweep", "pt_scales"], b, "black_horse")
	for f in foes:
		if is_instance_valid(f): f.queue_free()
