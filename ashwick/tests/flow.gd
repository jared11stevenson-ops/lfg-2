extends Node
## Drives the real screens with touch events: title -> class -> town -> every panel -> run -> results -> day report.
var bad := 0
func ok(c: bool, m: String) -> void: print("ok   " if c else "FAIL ", m); if not c: bad += 1
func touch(p: Vector2, i := 0, down := true) -> void: var e := InputEventScreenTouch.new(); e.position = get_viewport().get_final_transform() * p; e.index = i; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
func drag(p: Vector2, i := 0) -> void: var e := InputEventScreenDrag.new(); e.position = get_viewport().get_final_transform() * p; e.index = i; Input.parse_input_event(e); Input.flush_buffered_events()
func fr(n := 2) -> void: for i in n: await get_tree().process_frame
func press(root: Node, t: String) -> bool:
	for b: Button in root.find_children("*", "Button", true, false): if b.text.begins_with(t) and not b.disabled and b.is_visible_in_tree(): b.pressed.emit(); return true
	return false
func _ready() -> void:
	Game.save_path = "user://flow.save"; Game.new_game(); var m = load("res://core/main.tscn").instantiate(); add_child(m); await fr(4)
	ok(press(m, "Close"), "what's new shown on first launch"); await fr(); ok(press(m, "Take the road"), "start"); await fr(); ok(press(m, "Judge"), "pick class"); await fr(); ok(press(m, "Walk as the Judge"), "confirm"); await fr(4); ok(m.hub != null and Game.s.cls == "judge", "in town"); ok(press(m, "Enter Ashwick"), "intro"); await fr()
	for i in 6: TownSim.add_survivor()
	for i in 8: Game.give(Game.make_item(5, i % 5, "judge"))
	TownSim.go_rogue(TownSim.add_survivor()); Game.s.town.cult = {"on": true, "power": 30.0, "found": true}; TownSim.ppl()[0].cult = true; Game.s.town.siege = false; Game.unlock_lore("relic"); Game.hero().level = 13; for k in ["wood", "stone", "iron", "gold", "cloth", "herbs", "salt"]: Game.s.res[k] = 100
	for t in m.TABS: m.town_panel(t); await fr(); ok(m.body.get_child_count() > 0, "panel " + t)
	m.town_panel("build"); await fr(); ok(press(m.body, "Build"), "build"); await fr(); if TownSim.lvl("farm") == 0: TownSim.build("farm")
	TownSim.ppl()[-1].job = "idle"; m.enter("farm"); await fr(); ok(press(m.body, "Assign"), "assign"); await fr(); for k in m.pages("board") + m.PAGES.keys() + Db.t.buildings.keys(): if not m.TABS.has(k): m.enter(k); await fr(); ok(m.body.get_child_count() > 0 and m.panel.find_child("Close", true, false) != null, "door " + k)
	m.places(); await fr(); ok(press(m, "Town board"), "map button"); await fr(); ok(m.tab == "needs", "goes to the board"); for q in Lessons.ROLES: m.enter(q); await fr(); ok(m.body.find_children("*", "Button", true, false).filter(func(b): return b.text == "Learn").size() <= 2 * Lessons.tracks(q).size(), "short lessons " + q)
	await fr(); m.town_panel("gear"); m.sel = Game.s.inv[0]; m.again(); await fr(); ok(press(m.body, "Wear") or Game.s.inv[0].slot == "weapon", "wear"); m.town_panel("craft"); await fr(); m.enter("arms"); await fr()
	ok(press(m.body, "Learn"), "learn node"); await fr(); ok(Game.hero().nodes.size() == 1, "node learned"); m.enter("calling"); await fr(); ok(press(m.body, "Path: Executioner"), "path popup"); await fr(); ok(press(m, "Walk this Path"), "path chosen"); await fr(); ok(Game.hero().path == 0, "path set")
	TownSim.build("smithy"); m.town_panel("craft"); await fr(); ok(press(m.body, "Forge a weapon"), "forge"); await fr(); m.close_panel(); await fr(); ok(press(m, "Take a road out"), "roads"); await fr(); ok(press(m, "Walk"), "walk"); await fr(5); var r: Run = m.world as Run; ok(r != null, "run started"); await fr(3)
	r.paused = false; var s: Vector2 = r.hud.size; touch(Vector2(200, s.y - 160), 0); drag(Vector2(290, s.y - 160), 0); ok(r.hero.in_move.x > 0.8, "joystick"); touch(r.hud.btn.atk[0], 1); ok(r.hero.in_atk, "attack while moving"); await fr(4); touch(r.hud.btn.atk[0], 1, false); ok(not r.hero.in_atk, "attack released"); touch(r.hud.btn.s0[0], 2); ok(r.hero.cds[0] > 0, "skill button"); touch(r.hud.btn.s0[0], 2, false); touch(r.hud.btn.dodge[0], 3); ok(r.hero.dodge_cd > 0, "dodge button"); touch(r.hud.btn.dodge[0], 3, false); touch(Vector2.ZERO, 0, false); ok(r.hero.in_move == Vector2.ZERO, "joystick released")
	touch(r.hud.btn.pause[0], 4); await fr(); ok(r.paused and press(r.hud, "Resume"), "pause"); touch(r.hud.btn.pause[0], 4, false); r.paused = true; var x0 := r.hero.pos; r.hero.pos.x = Forest.HALF + 1; r.bound(r.hero); ok(r.hero.pos.x < -100, "the road returns"); r.hero.pos = x0
	r.kills = 210; r.elites = 3; r._meter(); ok(r.phase == Run.P.LOOT, "3 elites + 200 kills clears"); r.got("wood", 11); r.loot.surv.append(TownSim.make()); var day: int = Game.s.town.day; r.hero.iframe = 0; r.hero.pd = 0; r.hero.dodge_t = 0; r.hero.hurt(1e9, Vector3.ZERO); for i in 400: if not r.over: r.step(0.016, 0.016)
	ok(r.over and Game.last_run.loot.res.get("wood", 0) == 5 and Game.last_run.loot.surv.is_empty(), "death: half resources, survivors lost"); await fr(4); ok(press(m, "Into town"), "results"); await fr(4); ok(Game.s.town.day == day + 1, "a day passed"); ok(press(m, "Continue"), "day report"); await fr(3)
	Game.s.settings.left = true; m.go({"biome": "marsh"}); await fr(6); r = m.world as Run; ok(r.hud.btn.atk[0].x < r.hud.size.x / 2, "left-handed layout"); r.paused = true; r.phase = Run.P.LOOT; r.ring_bell(); r.boss.intro = 0; r.boss.hurt(1e9); ok(r.phase == Run.P.DONE, "boss dead"); var it := r.drops.filter(func(o): return o.has("item") and not o.item.has("unique")); ok(it.size() >= 5 and it.size() <= 8 and it.any(func(o): return o.item.rar >= 3), "boss loot 5-8 with an epic"); ok(r.drops.any(func(o): return o.get("k", "") == "mire_heart"), "unique resource"); r._end({"win": true}); await fr(4); ok(press(m, "Into town"), "results 2")
	await siege(m); await reload(m)
	await fr(4); print("FLOW failed: ", bad); get_tree().quit(bad)

func siege(m: Node) -> void: ## notice -> defenses -> warning -> wall -> square -> the end, through the real screens
	Game.new_game(); Game.pick_class("judge"); TownSim.start(); for i in 6: TownSim.add_survivor()
	for k in ["wood", "stone", "iron", "cloth", "bone", "salt"]: Game.s.res[k] = 200
	Game.s.town.pending = {}; m.town(true); await fr(4); m.town_panel("needs"); await fr(); var h: int = Game.s.town.hours; ok(press(m.body, "Do it"), "a duty can be done"); await fr(); ok(Game.s.town.hours == h - 1, "it costs an hour"); ok(press(m, "Continue"), "duty result"); await fr(); TownSim.build("bunkhouse"); m.enter("bunkhouse"); await fr(); ok(press(m.body, "Long"), "orders"); await fr(); ok(int(Game.s.town.pace) == 2, "long days set")
	m.town_panel("defend"); await fr(); var slot: Button = m.body.find_child("D_4_1", true, false); ok(slot != null, "field drawn"); slot.pressed.emit(); await fr(); ok(press(m.body, "Build"), "build a defense"); await fr(); ok(Game.s.town.defs.has("4,1"), "it stands"); ok(press(m.body, "Strengthen"), "strengthen"); await fr(); ok(int(Game.s.town.defs["4,1"].lv) == 2, "level 2"); ok(press(m.body, "Choose someone"), "choose"); await fr(); var who: Dictionary = TownSim.ppl()[0]; ok(press(m, who.name), "post somebody"); await fr(3); ok(who.post == "4,1", "posted")
	m.town_panel("people"); await fr(); ok(press(m.body, "Their work"), "work page"); await fr(); ok(press(m.body, "Nights"), "shift"); await fr(); m.close_panel(); await fr(3)
	TownSim.call_siege("", 1); m.drums(); await fr(); ok(press(m, "See the defenses"), "drums"); await fr(); m.close_panel(); Game.s.town.siege = true; m.hub_bar(); await fr(3); ok(press(m, "To the wall"), "roads are shut"); await fr(); var wb: Array = m.find_children("*", "Button", true, false).filter(func(b): return b.text == "To the wall"); ok(wb.size() > 1, "the warning"); wb[-1].pressed.emit(); await fr(8); var r: Run = m.world as Run; ok(r != null and r.sg != null, "siege started")
	if r == null: return
	r.paused = true; r.sg.breach(false); await fr(3); ok(r.sg.stage == 1, "square"); Game.unlock_lore("relic"); var cx: int = Game.s.codex.size(); r.wall = 0; for i in 40: if not r.over: r.step(0.016, 0.016)
	await fr(6); ok(press(m, "Walk back"), "fall screen"); await fr(4); ok(Game.s.codex.size() >= cx and Game.s.cls == "", "a new road, the old Codex"); ok(press(m, "Judge"), "choose again"); await fr(); ok(press(m, "Walk as the Judge"), "start again"); await fr(4); ok(m.hub != null and Game.s.town.day == 1 and TownSim.ppl().size() == 3, "a new Ashwick")

func reload(m: Node) -> void: ## a saved game read back from disk, then every screen and a run
	for i in 9: TownSim.add_survivor()
	for k in ["wood", "stone", "iron", "cloth", "bone", "salt", "gold"]: Game.s.res[k] = 90
	TownSim.def_build("4,1", "barricade"); TownSim.station(TownSim.ppl()[1], "4,1"); for i in 6: Game.give(Game.make_item(8, i % 5, "judge"))
	Game.hero().level = 13; TownSim.go_rogue(TownSim.add_survivor()); var id = TownSim.ppl()[0].id; Game.save(); Game.new_game(); ok(Game.load_game(), "loaded"); ok(typeof(TownSim.ppl()[0].id) == typeof(id) and Game.s.town.day is int, "whole numbers come back whole")
	for i in 3: TownSim.end_day()
	Game.s.town.pending = {}; Game.s.town.siege = false; m.town(true); await fr(6); ok(m.hub != null and m.hub.hero != null and m.hub.folk.size() > 0, "the town is alive after a restart")
	for t in m.TABS: m.town_panel(t); await fr(); ok(m.body.get_child_count() > 0, "after restart: " + t)
	m.close_panel(); Game.s.town.siege = true; m.go({"biome": "pines", "mode": "siege"}); await fr(6); var r: Run = m.world as Run; ok(r != null and r.sg.defs.size() == 1, "defenses after a restart"); r.paused = true; for i in 120: r.step(0.016, 0.016)
	m.go({"biome": "marsh"}); await fr(6); r = m.world as Run; r.paused = true; for i in 120: r.step(0.016, 0.016)
	ok(r.crowd.alive > 0, "a run after a restart")
