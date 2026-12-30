extends Node
## Visual check: xvfb-run godot res://tests/shots.tscn -- outdir what...
var out := ""
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); out = a[0]; Game.save_path = "user://shots_%s.save" % a[1].replace(":", "_"); Game.new_game(); Game.s.seen = Db.version(); Game.s.settings.gfx = int(OS.get_environment("GFX")) if OS.has_environment("GFX") else 2
	if OS.has_environment("RT"): Game.s.settings.rt = int(OS.get_environment("RT"))
	if OS.has_environment("SC"): get_viewport().scaling_3d_scale = float(OS.get_environment("SC"))
	if OS.has_environment("AA"): get_viewport().msaa_3d = int(OS.get_environment("AA"))
	for w in a.slice(1):
		var q: PackedStringArray = w.split(":")
		if q[0] == "run": await run(q[1], q[2], int(q[3]), q[4])
		else: await ui(q)
	get_tree().quit()
func save(n: String) -> void:
	await get_tree().create_timer(0.5).timeout
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
func run(cls: String, bio: String, lvl: int, stage: String) -> void:
	Game.pick_class(cls); Game.hero().level = lvl; TownSim.start(); Game.s.town.siege = stage in ["siege", "square"]
	if Game.s.town.siege: for i in 7: TownSim.add_survivor()
	if Game.s.town.siege: for k in ["bunkhouse", "chapel", "smithy", "kitchen", "tavern"]: Game.s.town.buildings[k] = 1
	if Game.s.town.siege: var ks := ["4,1", "2,1", "6,1", "3,0", "5,0", "4,2", "3,1", "5,1"]; var kk := ["trench", "barricade", "barricade", "ballista", "ballista", "pit", "salt", "barricade"]; Game.s.town.buildings.walls = 2; for i in 8: Game.s.town.defs[ks[i]] = {"k": kk[i], "lv": 2, "hp": 1.0}; TownSim.ppl()[i].post = ks[i] if i < 5 else "w%d" % (i - 5)
	if stage in ["party", "ride"]: var pv := TownSim.add_survivor(); pv.skill = "healer" if Db.t.survivor_skills.has("healer") else pv.skill; Game.s.town.mate = pv.id; Game.s.town.beasts.append({"id": 9001, "kind": {"pines": "elk", "marsh": "bear", "ashen": "kinglion"}[bio], "name": "Ember", "lv": 4, "xp": 0.0, "fed": 100.0, "hurt": 0}); Game.s.town.beast = 9001
	for x in OS.get_environment("NODES").split(",", false): Game.hero().nodes[x] = 1; Game.hero().stance = int(x[1]) if x[0] == "t" and x.ends_with("_0") else Game.hero().get("stance", -1)
	var r := Run.new(); add_child(r); var bo := stage if Db.t.bosses.has(stage) else ""; r.start({"biome": bio, "seed": 9, "mode": "siege" if stage == "square" else (stage if stage in ["siege", "raid"] else "forest"), "boss": bo}); r.paused = true; r.auto = true; r.hero.hp = 99999; r.hero.st.max_hp = 99999; var b = load("res://tests/bot.gd").new(); b.r = r
	var n: int = {"horde": 330, "ult": 400, "siege": 400, "raid": 400}.get(stage, 120)
	if stage == "pause": r.hud.call_deferred("show_pause")
	if stage == "loot": r.kills = 400; r._cleared(); n = 420
	if stage == "boss" or bo != "": r.phase = Run.P.LOOT; r.ring_bell(); n = 420
	if bo != "": r.crowd.clear_all(); r.arn.t = 4.2; r.boss.hp = 1e9; r.boss.max_hp = 1e9; r.boss.warded = false; n = 480 if bo in ["ferry", "oldwick", "mire"] else 400
	if stage == "lamps": r.kills = 400; r._cleared(); r.ev.start({"k": "ev_lamps", "p": r.hero.pos}); n = 60
	if stage == "omen": r.auto = false
	if stage == "zoo": # the horde, close enough to see what is wrong with it
		r.grit = null; r.auto = true; r.crowd.clear_all(); r.hud.visible = false; var K: Array = OS.get_environment("ZOO").split(",") if OS.has_environment("ZOO") else r.biome.fodder; r.hero.pos += Vector3(0, 0, 6)
		for i in K.size() * 2: r.crowd.spawn(K[i % K.size()], r.hero.pos.x - 4.0 + i % K.size() * 1.9, r.hero.pos.z - 6.0 - (i / K.size()) * 2.4)
		for i in 50: r.hero.iframe = 1; r.step(1 / 60.0, 1 / 60.0)
		r.cam.position = r.hero.pos + Vector3(0, 2.4, 1.0); r.cam.rotation_degrees = Vector3(-22, 0, 0); await save("%s_zoo" % bio); return
	if stage == "arts": # each of the four new skills in a crowd, part way through
		Game.hero().kit = [5, 6, 7, 8]; r.hero.craft.build(); r.grit = null; r.auto = true; var at := r.hero.pos; var ago := OS.get_environment("AGO").split(",", false)
		for ak in 4:
			r.crowd.clear_all(); for a in r.arts.L: r.arts._gone(a)
			r.arts.L.clear(); r.zones.clear(); r.shots.clear(); r.crowd.hpmul = 12.0; r.hero.pos = at; r.hero.dash = {}; r.hero.in_atk = false
			for i in 70: var q := i * 2.4; var rr := 2.0 + sqrt(i) * 1.15; r.crowd.spawn(["shambler", "ghoul"][i % 2], at.x + cos(q) * rr, at.z + sin(q) * rr)
			for i in 6: r.step(1 / 60.0, 1 / 60.0)
			r.hero.cds = [0.0, 0.0, 0.0]; r.hero.ult = 100; r.hero.res = 90; r.hero.hp = r.hero.st.max_hp; r.hero.skill(ak); var fr := int(ago[ak]) if ak < ago.size() else 55
			for i in fr:
				if i % 20 == 5: r.arts.absorb(10)
				if i > 25 and r.hero.craft.part.get(ak + 5, 0) > 0 and r.hero.cds[ak] <= 0: r.hero.skill(ak)
				if ak == 2 and i % 4 == 0: r.kills += 1
				r.hero.queued = r.arts.L.any(func(q): return q.k in ["double", "nail"]); r.hero.hp = r.hero.st.max_hp; r.step(1 / 60.0, 1 / 60.0)
			r.fx.shake = 0; r.cam_p = r.hero.pos; r._camera(0.0); await save("%s_a%d" % [cls, ak + 5])
		return
	if stage in ["wear", "found"]: r.crowd.clear_all(); n = 90
	if stage == "wear": for k in ["digger", "weight", "wolf", "nails", "toll", "cinder"]: var it := Boons.make(k, lvl); Game.give(it); Game.equip(it)
	if stage == "wear": r.hero.st = Game.stats(); r.hero.ac.weapon(Game.hero().equip.weapon.base); Boons.dress(r.hero.ac); r.grit.hush = true
	if stage in ["quest", "choice"]: r.free(); Game.s.town.quests = [{"id": "vow", "who": TownSim.ppl()[0].id, "an": "A", "o": "Osric", "biome": bio, "due": 9, "on": true}]; Game.hero().equip.weapon = Game.make_weapon(Game.cls().weapons[0], 2, lvl); r = Run.new(); add_child(r); r.start({"biome": bio, "seed": 9}); r.paused = true; r.auto = true; r.hero.hp = 99999; r.hero.st.max_hp = 99999; b.r = r; r.kills = 400; r._cleared(); r.crowd.clear_all(); r.hero.pos = r.qu.p + Vector3(0, 0, 2); r.cam_p = r.hero.pos; r._collect(r.qu.node); n = 560
	if stage in ["road", "crossing"]: r.free(); Game.s.town.wagon = 1; var rc := Wagon.first(); rc.biome = bio; rc.seed = 9; rc.road.leg = 2; r = Run.new(); add_child(r); r.start(rc); r.paused = true; r.auto = true; r.hero.hp = 99999; r.hero.st.max_hp = 99999; b.r = r; n = 300
	if stage == "party" or stage == "ride": r.kills = 400; r._cleared(); r.crowd.clear_all(); n = 60
	if stage == "siege": n = 700
	if stage == "square": for i in 60: r.step(1 / 60.0, 1 / 60.0)
	if stage == "square": r.sg.breach(false); n = 330
	if stage.begins_with("in_"): r.kills = 400; r._cleared(); r.dv.enter({"in": stage.substr(3).trim_suffix("3"), "p": Vector3(30, 0, 0)}); n = 150
	if stage == "in_lair3": r.dv.h.open = 2; r.dv.room = 2; r.hero.pos = r.dv.h.rooms[2].c; r.cam_p = r.hero.pos; r.dv.h.plugs.map(func(g): g.queue_free()); n = 200
	if stage == "tree": r.kills = 400; r._cleared(); r.auto = true; r.crowd.clear_all(); for q in r.forest.nodes: if q.k == "hollow": r.hero.pos = q.p + Vector3(1, 0, 2.5); r.cam_p = r.hero.pos; n = 30
	for i in n:
		b.bot()
		if stage == "ult" and i == n - 40: r.hero.ult = 100; r.hero.skill(3)
		r.step(1 / 60.0, 1 / 60.0)
	if stage == "wear": r.cam.position = r.hero.pos + Vector3(0, 4.6, 4.4); r.cam.rotation_degrees = Vector3(-39, 0, 0); r.hero.ac.rotation.y = 0.5; r.hud.visible = false; await save("wear_front"); r.hero.ac.rotation.y = 3.6; await save("wear_back"); return
	if stage == "found": r.auto = false; r.grit.found(Boons.make("returner", lvl)); for i in 25: await get_tree().process_frame
	if stage == "omen": for k in ["teeth", "frost", "teeth"]: r.omens.take(r.omens.card(k))
	if stage == "omen": r.offer(); for i in 25: await get_tree().process_frame
	if stage == "choice": r.auto = false; r.ev.k = ""; r.qu.won(); for i in 45: r.step(1 / 60.0, 1 / 60.0)
	if stage == "crossing": r.auto = false; r.phase = Run.P.DONE; r.wg.choose()
	if stage in ["choice", "crossing"]: for i in 25: await get_tree().process_frame
	if stage == "siege": r.hero.pos = Vector3(1, 0, -4.5); r.cam_p = r.hero.pos
	if stage == "ride": r.co.ba.p = r.hero.pos; r.co.ride(); r.hero.in_move = Vector2(1, 0.4); for i in 30: r.step(1 / 60.0, 1 / 60.0)
	if stage == "party": r.co.ma.p = r.hero.pos + Vector3(2.4, 0, 0.4); r.co.ba.p = r.hero.pos + Vector3(-3, 0, 0.6); r.co.rouse(r.hero.pos + Vector3(0, 0, -7)); r.step(0.016, 0.016)
	if OS.has_environment("VISTA"): r.hud.visible = false; r.crowd.visible = false; r.fx.visible = false; r.hero.visible = false; for f in r.foes: f.visible = false
	r.fx.shake = 0; r.hero.hp = r.hero.st.max_hp * 0.7; r._camera(0.0); if OS.has_environment("VISTA"): r.cam.position = r.hero.pos + Vector3(0, 2.6, 10); r.cam.rotation_degrees = Vector3(-3, 0, 0)
	await save("%s_%s" % [cls, stage]); print(stage, " alive ", r.crowd.alive, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, "k vram ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, "MB"); b.free(); r.queue_free(); await get_tree().process_frame
func ui(q: PackedStringArray) -> void:
	Game.pick_class("judge"); Game.hero().level = 14; TownSim.start(); var t: Dictionary = Game.s.town; t.level = 5
	for i in 9: TownSim.add_survivor()
	for k in ["wood", "stone", "iron", "cloth", "herbs", "gold", "salt", "food", "water", "bone"]: Game.s.res[k] = 90
	for k in ["bunkhouse", "smithy", "chapel", "tavern", "infirmary", "walls", "watchtower", "stage", "kitchen", "archive", "workshop", "storehouse", "graveyard"]: t.buildings[k] = 1 + randi() % 2
	for i in 12: Game.give(Game.make_item(12, i % 6, "judge"))
	for i in 7: Game.unlock_lore("relic")
	TownSim.go_rogue(TownSim.add_survivor()); TownSim.end_day(); t.siege = false; t.pending = {}; for k in ["weapon", "head", "chest", "feet", "trinket"]: Game.hero().equip[k] = Game.make_item(9, 2, "judge") if k == "" else (Game.make_weapon("w_gavel", 2, 9) if k == "weapon" else Game.make_armor(k, 1 + randi() % 3, 9))
	for k in ["s1_0", "s1_0", "s1_1", "t0_0", "t0_1", "t1_0", "k_0", "s1_4", "s2_0"]: Game.learn("judge", k)
	var m = load("res://core/main.tscn").instantiate(); add_child(m)
	for s in q.slice(1):
		match s:
			"title": m.title()
			"choose": m.enter("arms"); m._choose(Lessons.tracks("arms")[1], "s2_4")
			"carry": m.enter("arms"); m._carry(0)
			"swap": m.enter("arms"); m._choose(Lessons.tracks("arms")[0], "s1_4")
			"forms": m.enter("arms"); m._road(Lessons.tracks("arms")[0])
			"class": m.sel = "watchman"; m.classes()
			"town":
				m.town()
				for i in 40: await get_tree().process_frame
			"mad":
				t.sanity = 20.0; t.bodies = 5; t.cult = {"on": true, "power": 60.0, "found": true}; m.town(true); m.hub.pos = Vector3(0, 0, 7); m.hub.cp = m.hub.pos
				for i in 150: await get_tree().process_frame
				for f in m.hub.folk.slice(0, 3): m.hub.speak(f, TownEvents.bark(f.v))
				for i in 10: await get_tree().process_frame
			"event": t.sanity = 60.0; m.town(true); m.event_popup({"id": "r_gate", "a": TownSim.ppl()[0].id, "b": TownSim.ppl()[1].id, "r": t.rivals[0].name})
			"event2": m.town(true); m.event_popup({"id": "bread", "a": TownSim.ppl()[0].id, "b": TownSim.ppl()[1].id})
			"roads": m.town(); m.roads()
			"come", "scene", "visit", "gone", "tell", "nightask", "notebook", "well", "stage", "yard", "soultalk", "story", "nightwalk", "welcome":
				t.pending = {}; t.duties = []; t.siege = false; t.siege_day = 0; t.told_seats = ["steward", "sheriff", "foreman", "physician", "spirits"]; Game.s.scenes = {"burial": 1, "night": 1, "caller": 1, "grey": 1, "counter": 1}
				for id in ["maud", "ansel", "osie", "thorne", "bess", "dov", "jonah"]: if Souls.who(id).is_empty() and not id in t.met: Souls.join(id)
				t.queue = []; t.way = {}; Way.start(); t.queue = []; Way.stake("pines"); Way.stake("marsh"); Souls.flag("order"); m.town(true)
				match s:
					"come": t.queue = [{"k": "come", "id": "maud"}]; m.tale.next()
					"scene": t.queue = [{"k": "scene", "id": "thorne", "i": 0}]; m.tale.next()
					"visit": t.thing = {"k": "counter", "who": "thorne"}; Souls.who("thorne").hold = 62.0; t.queue = [{"k": "visit"}]; m.tale.next()
					"gone": TownSim.kill(Souls.who("jonah"), "is dead."); m.tale.next()
					"tell": t.queue = [{"k": "tell"}]; m.tale.next()
					"nightask": t.queue = [{"k": "walk"}]; m.tale.next()
					"notebook": Way.stake("ashen"); Way.knock(Way.ROAD.map(func(k): return Way.w().n[k])); Way.ring(Way.w().tune.duplicate()); Way.hear("caller"); Way.hear("grey"); m.enter("you"); m.town_panel("codex"); m.sel = "note"; m.again()
					"well": m.enter("well")
					"stage": Way.stake("ashen"); Way.knock(Way.ROAD.map(func(k): return Way.w().n[k])); m.enter("stage")
					"yard": Way.stake("ashen"); Way.knock(Way.ROAD.map(func(k): return Way.w().n[k])); Way.ring(Way.w().tune.duplicate()); m.enter("graveyard")
					"soultalk": m.talk(Souls.who("maud"))
					"story": m.screen(); Story.play(m.ui, "intro"); for i in 12: await get_tree().process_frame
					"nightwalk": t.graves = [{"id": "jonah", "name": "Jonah Reed", "day": 3, "why": "", "said": ""}]; m.start_night(); m.hub.pos = m.hub.nw.out[0].p + Vector3(3, 0, 1); m.hub.cp = m.hub.pos; m.hub.nw.ip = m.hub.pos + Vector3(-4, 0, -4.5); for i in 5: m.hub.nw.tick(0.06)
					"welcome": m.hub.welcome(); for i in 6: await get_tree().process_frame
			"mate": m.town(); m.choose_party("mate")
			"arms", "body", "calling", "board", "kitchen", "smithy", "workshop", "chapel", "you", "walls": m.town(true); m.enter(s)
			"smithy2": m.town(true); m.enter("smithy"); m.cmode = "mend"; m.sel = Game.hero().equip.weapon; m.again()
			"places": m.town(true); m.places()
			"lead", "pick", "seat", "vacancy", "quarrel", "square", "leadtalk", "morning", "bunk2":
				while TownSim.ppl().size() < 12: TownSim.ppl().append(TownSim.make())
				for x in Game.s.res: Game.s.res[x] = maxi(int(Game.s.res[x]), 40)
				var PP := TownSim.ppl(); for i in 4: PP[i + 3].flaw = ["paranoid", "glutton", "drunk", "gossip"][i]; Leaders.appoint(["sheriff", "steward", "spirits", "physician"][i], PP[i + 3])
				Leaders.all().sheriff.known = true; Leaders.all().sheriff.trust = 66.0; Leaders.all().steward.trust = 24.0; t.quarrel = {"id": "loaf", "a": PP[3].id, "b": PP[4].id}; t.sanity = 70.0
				if s == "morning": Leaders.act("sheriff"); Leaders.act("spirits")
				m.town(true); m.hub.pos = Vector3(-0.8, 0, 14.6); m.hub.cp = m.hub.pos
				match s:
					"lead": m.sel = "sheriff"; m.place = "board"; m.tab = "lead"; m.town_panel("lead")
					"pick": m.sel = "foreman"; m.place = "board"; m.tab = "lead"; m.town_panel("lead")
					"seat": m.enter("tavern")
					"bunk2": m.enter("kitchen")
					"vacancy": m.vacancy("foreman")
					"quarrel": m.quarrel_popup()
					"leadtalk": m.talk(PP[3])
					"morning": Game.last_run = {}; m.day_report()
					"square": for i in 110: await get_tree().process_frame
			"road": m.town(true); m.enter("arms"); m._road(Lessons.tracks("arms")[0])
			"ask", "promised": Game.s.town.day = 9; var pq := Promises.roll(true); if s == "promised": Promises.accept(pq)
			"ask2": m.town(true); m.promise(Promises.who(Promises.L()[0]), Promises.L()[0])
			"wagon": for k in ["pale", "mire", "stag"]: Game.s.stats.get_or_add("slain", {})[k] = 1
			"wagon2": m.town(true); m.wagon()
			"talk": m.town(true); m.talk(TownSim.ppl()[4])
			"teach": m.town(true); m.hub.pos = Vector3(2.6, 0, 3.4); m.hub.cp = m.hub.pos; for i in 40: await get_tree().process_frame
			"home", "homelow", "kennel", "yard":
				var hh := House.h(); hh.lv = 3 if s != "homelow" else 1; for k in Db.t.house.items: if s != "homelow" or k in ["oakbed", "hearth"]: hh.owned.append(k); hh.items[Db.t.house.items[k].slot] = k
				Game.s.stats.slain = {}; for k in ["pale", "stag", "mire", "knocker", "oldtooth", "choir"]: Game.s.stats.slain[k] = 1; if s != "homelow": hh.trophies.append(k)
				if s != "homelow": hh.stand = Game.make_armor("chest", 4, 9); hh.spouse = TownSim.ppl()[0].id; hh.guest = TownSim.ppl()[1].id
				t.buildings.kennel = 2; t.beasts = []; for k in ["elk", "bear", "cinder"]: t.beasts.append({"id": 50 + t.beasts.size(), "kind": k, "name": ["Ember", "Boaz", "Hush"][t.beasts.size()], "lv": 3, "xp": 40.0, "fed": 70.0, "hurt": 0})
				t.beast = 50; m.town(true)
				if s == "yard": m.hub.pos = Vector3(20, 0, -6); m.hub.cp = m.hub.pos; for i in 60: await get_tree().process_frame
				else: m.enter("kennel" if s == "kennel" else "house")
			"defend": var ks := ["4,1", "2,1", "6,1", "3,0", "5,0", "4,2"]; var kk := ["barricade", "ballista", "barricade", "pit", "salt", "trench"]; for i in 6: t.defs[ks[i]] = {"k": kk[i], "lv": 1 + i % 2, "hp": 1.0 - 0.15 * i}; if i < 3: TownSim.ppl()[i].post = ks[i]
			"defend2": m.sel = "7,1"; m.tab = "defend"; m.town_panel("defend")
			"fall": m.fallen({"fall": {"day": 34, "souls": TownSim.ppl().map(func(v): return v.name), "cls": "judge", "level": 17, "won": 4, "codex": 12}})
			"drums": m.town(true); TownSim.call_siege("", 2); m.drums()
			"cmp": m.town(); m.slot = "weapon"; m.sel = Game.s.inv.filter(func(i): return i.slot == "weapon" and Game.fits(i))[0]; m.tab = "gear"; m.town_panel("gear")
			"won2": m.results({"mode": "forest", "win": true, "kills": 412, "elites": 5, "time": 233.0, "omens": ["Storm Bell", "Grave Frost"], "loot": {"res": {"food": 22, "wood": 14, "iron": 9, "gold": 160, "pale_wool": 3}, "items": Game.s.inv.slice(0, 11), "surv": [TownSim.make()], "lore": ["l40"], "xp": 100, "levels": 2}})
			_: if m.hub == null: m.town()
		if m.has_method("_p_" + s) and s != "home": m.town_panel(s)
		await save("ui_" + s)
	m.queue_free()
