extends Node
# end-to-end journeys through the real UI with synthetic touches. godot tests/play.tscn -- <journey> <outprefix>
var main: Node; var out := ""; var shots := 0; var fails := 0
func ok(c: bool, m: String) -> void: print("  %s %s" % ["PASS" if c else "FAIL", m]); if not c: fails += 1
func wait(s: float) -> void: await get_tree().create_timer(s, true).timeout
func shot(n: String) -> void:   # 3D is only drawn for shots: a software rasteriser takes half a second a frame, the game itself 26 ms
	var v := get_viewport(); await wait(.35); v.disable_3d = false; v.scaling_3d_scale = 1.0; for i in 2: await RenderingServer.frame_post_draw
	v.get_texture().get_image().save_png("%s%s.png" % [out, n]); shots += 1; v.disable_3d = true
func touch(p: Vector2, down: bool, i := 0) -> void: var e := InputEventScreenTouch.new(); e.index = i; e.position = get_viewport().get_screen_transform() * get_viewport().get_canvas_transform() * p; e.pressed = down; Input.parse_input_event(e)
func tap(p: Vector2) -> void: touch(p, true); await get_tree().process_frame; await get_tree().process_frame; touch(p, false); await get_tree().process_frame; await get_tree().process_frame
func find(t: String, n: Node = null) -> Button:
	n = n if n else get_tree().root; var r: Button = null
	for c in n.find_children("*", "Button", true, false): if c.is_visible_in_tree() and not c.disabled and c.text.begins_with(t) and not c.is_queued_for_deletion() and (main.modal == null or main.modal.is_ancestor_of(c)): r = c; break
	return r
func press(t: String) -> bool:
	await get_tree().process_frame; await get_tree().process_frame
	for i in 60:
		if find(t): break
		await get_tree().process_frame
	var b := find(t); if b == null: ok(false, "button '%s' on screen %s" % [t, main.screen]); return false
	var r := b.get_global_rect(); ok(get_viewport().get_visible_rect().encloses(r.grow(-2)), "'%s' fits on screen" % t); await tap(r.get_center()); return true
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); out = a[1]; Game.path = "user://test_%s.save" % a[0]; DirAccess.remove_absolute(Game.path); DirAccess.remove_absolute(Game.path + ".bak"); Game.load_game(); Game.rng.seed = 5
	if a[0] != "new": seed_profile()
	if a[0] in ["lan_host", "lan_guest"]: Game.rng.randomize()
	main = load("res://scenes/main.tscn").instantiate(); add_child(main); main.gov.frozen = true; get_viewport().disable_3d = true; await wait(.5); await call(a[0]); print("%s: %d failures, %d shots" % [a[0], fails, shots])
	get_viewport().disable_3d = false; for i in 3: await RenderingServer.frame_post_draw   # quitting with 3D off can hang the engine
	get_tree().quit(mini(fails, 1))
func seed_profile() -> void:
	for s in [["goliarch", 9], ["manthrax", 7], ["lunath", 6], ["stagmaw", 5], ["vespyr", 4]]: Game.add_bug(Game.new_bug(s[0], s[1]))
	Game.p.hunts = 3; Game.p.wins = 4; Game.p.bouts = 6; Game.p.amber = 640; Game.p.beaten = ["moss", "pell", "brakka", "root", "saff"]; for k in [["mandible_greatblade", 2], ["bronze_helm", 1], ["bronze_plate", 1], ["bronze_greave", 1], ["wing_katana", 3], ["thorn_axe", 0], ["geode_back", 2], ["scythe_tail", 1]]: Game.p.stash.append(Game.item(k[0], k[1]))
	var b := Game.active(); for i in 4: Game.equip(b, Game.p.stash[0])
	Game.p.taken = {"pell": [Game.new_bug("skorvane", 6)]}; Game.p.graves = [{"name": "Husk", "species": "formaul", "level": 5, "wins": 3, "by": "Brakka"}]; Game.save()

func lane_shot(n: int) -> void: if n < 3: await shot("lane%d" % n)
func new() -> void:
	await shot("title"); await press("Begin"); await shot("intro"); await press("Into the Rotwood"); await wait(1.5); var h: Hunt = main.stage; h.auto = true; ok(h.sim.units.size() == 4, "one loaner against three wild bugs"); await shot("field"); var w0: Dictionary = h.sim.units[1]; await tap(h.cam.unproject_position(h.world(w0.pos))); ok(h.peek.get("id", -1) == w0.id, "tapping a wild bug shows its card"); await shot("peek"); await tap(h.cam.unproject_position(h.world(w0.pos))); ok(h.peek.is_empty(), "tapping it again closes the card")
	var p1: Vector2i = h.sel.pos; var to: Vector2i = h.sim.reach(h.sel).keys()[-1]; await tap(h.cam.unproject_position(h.world(to))); await wait(.1); await until(func(): return not h.busy); ok(h.sel.pos == to, "moves"); await press("Step back"); ok(h.sel.pos == p1 and not h.sel.moved, "a step can be taken back")
	for turn in 14:
		if not is_instance_valid(h) or h.finished_: break
		while is_instance_valid(h) and h.busy and h.lane == null and not h.finished_: await get_tree().process_frame
		if not is_instance_valid(h) or h.finished_ or h.sel.is_empty(): break
		if find("Link with") == null:   # walk toward the nearest wild bug by tapping a tile
			var u: Dictionary = h.sel; var best: Vector2i = u.pos; var bd := 99
			for c in h.sim.reach(u): for o in h.sim.units: if o.side == 1 and not o.out and h.sim.dist(c, o.pos) < bd: bd = h.sim.dist(c, o.pos); best = c
			if best != u.pos: await tap(h.cam.unproject_position(h.world(best))); await wait(.1)
			while is_instance_valid(h) and h.busy: await get_tree().process_frame
		if find("Link with"): await press("Link with"); await wait(1.2); await lane_shot(turn)
		elif find("Wait"): await press("Wait")
		await wait(.2); while is_instance_valid(h) and h.busy and not h.finished_: await get_tree().process_frame
		if is_instance_valid(h) and h.sim.caught.size() >= 1:
			if find("Leave"): await press("Leave")
			break
	await wait(1.2); ok(Game.p.roster.size() >= 1, "caught %d in the first hunt" % Game.p.roster.size()); await shot("caught"); await press("Bring them home"); await shot("den"); ok(main.screen == "den", "reached the den"); ok(FileAccess.file_exists(Game.path), "progress saved")

func menus() -> void:
	await press("Continue"); await shot("den"); await press("Outfit"); await shot("outfit"); var n: int = Game.active().gear.size(); main.sel_slot = "dorsal"; main.outfit(); await press("Equip"); ok(Game.active().gear.size() == n + 1, "equipped a graft"); await shot("outfit2"); var am: int = Game.p.amber; await press("Temper"); ok(Game.p.amber < am, "tempering costs amber"); var it0: Dictionary = Game.active().gear.weapon; var e0: String = it0.get("etch", ""); main.sel_slot = "weapon"; main.outfit(); await press("Re-etch"); ok(it0.etch != e0, "re-etching changes the trait (%s to %s)" % [e0, it0.etch]); await shot("etch"); await press("Back"); await press("Hunt"); await shot("hunts"); await press("Back"); await press("Enter the pit"); await shot("circuit"); main.rivals(1); await shot("rivals"); await press("Challenge"); await shot("stakes"); await press("Not yet"); main.rivals(0); await shot("rivals0"); await press("Back"); await press("Back"); await press("Ledger"); await shot("ledger"); await press("Memorial"); await shot("memorial"); await press("Back"); await press("Back"); await press("Wi-Fi"); await shot("lan"); await press("Back"); await press("Settings"); await shot("settings"); await press("Done")

func field() -> void:   # grass, bait, team choice and a morph, through the real board
	await press("Continue"); await press("Hunt"); await shot("team"); var before: Array = main.hunt_team().map(func(b): return b.id); var spare: Dictionary = Game.p.roster.filter(func(b): return b.id not in before)[0]; var bt: Button = null
	for b in main.ui.find_children("*", "Button", true, false): if b.custom_minimum_size == Vector2(104, 104) and b.get_index() == Game.p.roster.find(spare): bt = b
	ok(get_viewport().get_visible_rect().encloses(bt.get_global_rect()), "team strip fits on screen"); await tap(bt.get_global_rect().get_center()); await wait(.2); ok(spare.id in main.hunt_team().map(func(b): return b.id) and main.hunt_team().size() == 3, "a tap puts %s on the team" % spare.name)
	Game.p.dry = 9; Game.rng.seed = 11; main.begin_hunt(0); var h: Hunt = main.stage; h.auto = true; await wait(1.0); ok(h.sim.units[2].bug.has("id") and h.sim.units.any(func(u): return u.side == 0 and u.bug.id == spare.id), "it took the field"); await shot("board"); await press("Bait"); await shot("bait"); var c := Vector2i(-1, -1)
	for x in HuntSim.W: for y in HuntSim.H: if c.x < 0 and x > 2 and h.sim.can_bait(h.sel, Vector2i(x, y)): c = Vector2i(x, y)
	await tap(h.cam.unproject_position(h.world(c))); await wait(.2); ok(h.sim.bait == c and h.sim.baits == 1, "bait lies where you tapped"); await press("End turn"); await until(func(): return not h.busy, 15); ok(h.sim.bait.x < 0 and h.lure == null, "and is gone after the wild turn"); await shot("after")
	for u in h.sim.units: if u.side == 1: u.bug.morph = "void"; h.sel.pos = Vector2i(4, 3); u.pos = Vector2i(5, 3); h.rigs[u.id].position = h.world(u.pos); u.link = 95.0; h.sel.moved = true; h.rigs[h.sel.id].position = h.world(h.sel.pos); break
	h._refresh(); await press("Link with"); await until(func(): return h.sim.caught.size() == 1, 60); ok(h.busy, "still celebrating"); await press("Leave")   # tapped early on purpose: it must be remembered
	await until(func(): return main.screen == "caught", 30); ok(Game.p.roster.any(func(b): return b.get("morph", "") == "void"), "the morph came home as a morph"); await shot("caught")

func works() -> void:
	Game.p.amber = 1300; await press("Continue"); await press("Works"); await shot("works0"); await press("Build for 250"); ok(Game.p.works.size() == 1 and Game.p.amber <= 1150, "built the first"); await press("Improve for 700"); await shot("works1"); await press("Back"); await press("Outfit"); main.sel_slot = "weapon"; main.outfit(); await get_tree().process_frame; await shot("compare")
	var lines: Array = main.ui.find_children("*", "Label", true, false).filter(func(l): return l.text.begins_with("Power +") or l.text.begins_with("Power -")); ok(lines.size() == Game.p.stash.filter(func(i): return Data.GEAR[i.key].slot == "weapon").size(), "every weapon says what it would change (%d)" % lines.size())

func pit() -> void:
	await press("Continue"); main.rivals(1); var ch: Button = null; await get_tree().process_frame; for b in main.ui.find_children("*", "Button", true, false): if b.text == "Challenge" and not b.disabled: ch = b
	await tap(ch.get_global_rect().get_center()); await press("Fight"); ok(Game.p.pending.size() > 0, "stakes are saved before the first blow"); var f: Fight = main.fight; while f.phase == "intro": await get_tree().process_frame
	# drive with real touches: stick, swipe-attack, button taps
	var hud := f.hud; var p0 := Vector2(180, 560); touch(p0, true, 1); for i in 10: var e := InputEventScreenDrag.new(); e.index = 1; e.position = get_viewport().get_screen_transform() * (p0 + Vector2(0, -8 * i)); Input.parse_input_event(e); await get_tree().process_frame
	ok(hud.stick.y < -.7, "stick reads up: %s" % hud.stick); var y0: float = f.sim.f[0].pos.y; await wait(.8); ok(f.sim.f[0].pos.distance_to(Vector2(0, 7.5)) > .5, "stick moves the bug"); touch(p0, false, 1); await shot("fight0")
	var b := hud._bpos("light"); f.sim.f[0].set_st(0, 0); touch(b, true, 2); var e := InputEventScreenDrag.new(); e.index = 2; e.position = get_viewport().get_screen_transform() * (b + Vector2(-60, 0)); Input.parse_input_event(e); for i in 6: await get_tree().process_frame
	touch(b, false, 2); ok(f.sim.f[0].stance == 1 and f.sim.f[0].serial > 0, "swipe left on LIGHT strikes from the left (stance %d, swings %d)" % [f.sim.f[0].stance, f.sim.f[0].serial]); await tap(Vector2(800, 90)); await wait(.2); ok(get_tree().paused, "pause pauses"); await shot("pause"); await press("Resume"); ok(not get_tree().paused, "resume resumes")
	f.brains[0] = AiBrain.new(0, .95, 3); f.sim.f[1].hp *= .12; f.hud.show_controls = true; var t := 0; while f.phase == "fight" and t < 900: await get_tree().process_frame; t += 1; if t == 40: await shot("fight1")
	ok(f.phase != "fight", "bout ends")
	if f.sim.winner == 0:
		while main.screen != "verdict": await get_tree().process_frame
		await shot("verdict"); var r: int = Game.p.roster.size(); await press("Take it"); await wait(1.7); await shot("claim"); while main.screen != "spoils": await get_tree().process_frame
		ok(Game.p.roster.size() == r + 1, "claimed bug joined the roster"); await shot("spoils"); var st: int = Game.p.stash.size(); await press("Take"); ok(Game.p.stash.size() == st + 1, "spoil went to the stash"); ok(Game.p.pending.is_empty(), "bout closed")

func until(c: Callable, sec := 80.0) -> bool:
	var t := Time.get_ticks_msec()
	while not c.call():
		if Time.get_ticks_msec() - t > sec * 1000: return false
		await get_tree().process_frame
	return true
## left-handed, big buttons, colour-safe: the same touches must land on the mirrored controls
func comfort() -> void:
	await press("Continue"); await press("Settings"); await shot("settings"); for t in ["Left-handed", "Colour-safe", "Slower rival"]: await press(t)
	Game.cfg.hud = 1.25; await press("Done"); ok(Game.cfg.lefty and Game.cfg.safe and Game.cfg.ease, "options stick"); Game.begin_bout("moss"); main.bout({}); var f: Fight = main.fight; await until(func(): return f.phase == "fight"); ok(f.sim.slow_foe > 1, "rival slowed"); var hud := f.hud
	for k in FightHud.BTN: var p := hud._bpos(k); var r: float = FightHud.BTN[k][1] * 1.25; ok(hud._hit(p) == k and p.x - r > 0 and p.x < 800 and p.y + r < hud.size.y, "%s reachable on the left" % k)
	var ks: Array = FightHud.BTN.keys(); for i in ks.size(): for j in range(i + 1, ks.size()): var d: float = hud._bpos(ks[i]).distance_to(hud._bpos(ks[j])) - (FightHud.BTN[ks[i]][1] + FightHud.BTN[ks[j]][1]) * 1.25; if d < 0: ok(false, "%s overlaps %s by %d" % [ks[i], ks[j], -d])
	var s0: int = f.sim.f[0].serial; await tap(hud._bpos("heavy")); await wait(.4); ok(f.sim.f[0].serial > s0, "HEAVY works on the left"); touch(Vector2(1400, 560), true, 1); ok(true, "stick side"); await get_tree().process_frame; ok(hud.stick_id == 1, "stick lives on the right"); touch(Vector2(1400, 560), false, 1); await shot("fight")
func ledger() -> void:
	await press("Continue"); await press("Ledger"); var d: Array = Game.daily(); ok(d.size() == 3 and d[0].k != d[1].k and d[1].k != d[2].k, "three different bounties"); await shot("board"); for b in d: Game.bump(b.k, b.n)
	var am: int = Game.p.amber; await press("Back"); await wait(.2); ok(Game.p.amber == am + d[0].pay + d[1].pay + d[2].pay, "all three paid once"); await shot("paid"); main.den(); ok(Game.p.amber == am + d[0].pay + d[1].pay + d[2].pay, "and never twice")
	var t: String = Game.p.daily.day; Game.daily("2000-01-01"); ok(Game.p.daily.day == t, "turning the clock back does not reroll"); Game.daily("2999-01-01"); ok(Game.p.daily.day == "2999-01-01" and not Game.p.daily.list[0].paid, "a new day brings a new board")
func feed() -> void:
	await press("Continue"); var top := Game.active(); main.outfit(); ok(find("Feed") == null, "the strongest bug cannot be fed"); Game.p.active = Game.p.roster[4].id; var b := Game.active(); var l: int = b.level; var am: int = Game.p.amber; main.outfit(); await press("Feed"); ok(b.level == l + 1 and Game.p.amber == am - 60 - l * 20, "fed one level"); await shot("fed"); Game.p.amber = 99999; while Game.feed(b): pass
	ok(b.level == top.level, "never past your strongest (%d)" % b.level)
func books() -> void:   # feats, codex, records, and a den saved before any of them existed
	await press("Continue"); ok("set" in Game.p.feats, "a full set pays its feat on arrival"); await wait(3.2); await press("Ledger"); await press("Feats"); await shot("feats"); await press("Back"); await press("Bugs"); await shot("bugs"); main.codex("cicadon"); await shot("unknown"); await press("Back"); Game.begin_bout("moss"); main.bout({}); await until(func(): return main.fight.phase == "fight"); main.fight.sim.yield_bout(1)
	ok(await until(func(): return main.screen == "verdict", 12), "won"); ok(Game.p.best.streak == 1 and Game.p.best.has("fast") and Game.p.codex.phasmora.beaten >= 1, "bests recorded"); await press("Spare it"); await until(func(): return main.screen == "spoils", 8); main.records(); await shot("records"); ok(Game.count("spare") == 1 and Game.count("wins") >= 1, "tallied")
	Game.save(); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.path)); for k in ["codex", "tally", "daily", "feats", "best", "night"]: d.erase(k)
	var f := FileAccess.open(Game.path, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close(); Game.load_game(); ok(Game.count("wins") == Game.p.wins and Game.p.codex.has("goliarch"), "an older save is credited"); main.den(); ok(main.screen == "den", "and opens")
func second() -> void:
	for r in Data.RIVALS: if r.id not in Game.p.beaten: Game.p.beaten.append(r.id)
	await press("Continue"); await press("Enter the pit"); await shot("offer"); await press("Open the Second"); await press("Open it"); ok(Game.p.circuit == 1 and Game.p.beaten.is_empty() and main.screen == "circuit", "second circuit open"); await wait(3.2); await shot("open"); main.rivals(0); await shot("rivals"); var l: Array = Game.region(0).levels; main.begin_hunt(0); await wait(1.0); ok(main.stage.sim.units.filter(func(u): return u.side == 1).all(func(u): return u.bug.level >= l[0]), "wild bugs grew too")
func night() -> void:
	await press("Continue"); await press("Long Night"); await shot("gate"); await press("Open the gate"); ok(Game.p.pending.has("night"), "stakes written first"); var b := Game.active(); var am: int = Game.p.amber; var f: Fight
	for w in 3:
		await until(func(): return main.fight != null and main.fight.phase == "fight"); f = main.fight; if w == 0: f.sim._hurt(0, f.sim.f[0].hpmax * .3)
		f.sim.yield_bout(1); ok(await until(func(): return main.screen == "night", 12), "watch %d won" % (w + 1)); if w == 0: ok(absf(Game.p.night.hp - .94) < .05, "wounds carry over with a little healing (%.2f)" % Game.p.night.hp)
		if w == 1: await shot("choose"); Game.load_game(); main.title(); await press("Return to the night"); ok(main.screen == "night" and Game.p.night.wave == 3, "relaunch between bouts returns here")
		if w < 2: await press("Take it and fight")
	ok(Game.p.night.boons.size() + int(Game.p.night.hp > 0) >= 2, "boons: %s" % [Game.p.night.boons]); await press("Walk out"); await shot("dawn"); ok(Game.p.amber > am and Game.p.night.is_empty() and not Game.bug(b.id).is_empty(), "dawn pays %d" % (Game.p.amber - am)); await press("Back to the den")
	await press("Long Night"); await press("Open the gate"); await until(func(): return main.fight != null and main.fight.phase == "fight"); main.fight.sim.yield_bout(0); ok(await until(func(): return main.screen == "loss", 12), "loss screen"); ok(Game.bug(b.id).is_empty() and Game.p.graves[-1].by == "the Long Night", "the night keeps what falls"); await shot("loss")
func molt() -> void:
	await press("Continue"); var b := Game.active(); b.level = 10; main.den(); await shot("den"); for i in 2: await press("%s is ready" % b.name); await shot("choice%d" % i); await press("Grow this"); await until(func(): return main.screen == "den"); await wait(.3)
	ok(b.molts.size() == 2 and Data.molts_due(b) == 0, "two molts at level ten: %s" % [b.molts]); await shot("after"); var had: Array = b.molts.duplicate(); Game.load_game(); ok(Game.active().molts == had, "molts are saved")
## every drill, through the real sim, with the player's side driven the way the drill asks
func yard() -> void:
	await press("Continue"); await press("Train"); var f: Fight = main.fight; var n: int = Game.p.roster.size(); await until(func(): return f.phase == "fight"); var st := [0]
	f.brains[0] = YardBot.new(f); await until(func(): return f.drill >= 3, 40); await shot("block"); ok(await until(func(): return f.drill >= 6, 45), "strike, block, parry, break drills pass (at %d)" % f.drill); await shot("grab"); ok(await until(func(): return f.drill >= Fight.DRILLS.size(), 50), "all drills pass (at %d)" % f.drill); ok(await until(func(): return main.screen == "den"), "back in the den"); ok(Game.p.roster.size() == n and Game.p.pending.is_empty() and Game.p.seen.get("trained", false), "nothing was staked")
class YardBot:
	var f: Fight
	func _init(x: Fight) -> void: f = x
	func think(s: FightSim) -> FightSim.Cmd:
		var c := FightSim.Cmd.new(); var q := s.f[0]; var o := s.f[1]; var to := o.pos - q.pos; var inc := s.threat(0); var free := q.st == FightSim.St.FREE
		if f.drill < 8 and to.length() > 2.4: c.move = to.normalized()
		match f.drill:
			1, 2: if free and s.tick % 50 == 0: c.stance = (FightSim.mirror(o.stance) + 1) % 3; c.press = FightSim.LIGHT if f.drill == 1 else FightSim.HEAVY
			3: if inc.on: c.stance = inc.dir
			4: if inc.on: c.stance = inc.dir; if inc.left <= 8: c.press = FightSim.HEAVY
			5: if free and s.tick % 70 == 0: c.press = FightSim.BREAK
			6: if q.st == FightSim.St.HELD and q.t == 6: c.press = FightSim.BREAK
			7: if inc.on and inc.left == 5: c.press = FightSim.DODGE; c.move = to.orthogonal().normalized()
			8:
				if q.want_lock and s.tick % 20 == 0: c.press = FightSim.LOCK
				elif not q.want_lock:
					var b := Vector2.INF
					for g in s.gp.size(): if g >= FightSim.PER_SIDE and s.gs[g] < 3 and s.gp[g].distance_to(q.pos) < b.distance_to(q.pos): b = s.gp[g]
					c.move = (b - q.pos).normalized() if b != Vector2.INF else Vector2.ZERO; if free and b.distance_to(q.pos) < 1.8: c.press = FightSim.LIGHT
			9: if free and s.tick % 30 == 0: c.press = FightSim.FRENZY
			10: if s.can_call(0) and s.tick % 20 == 0: c.press = FightSim.CALL
		return c
## losing for real: one bug killed, one taken, one bout quit after the final blow
func loss() -> void:
	await press("Continue")
	for want in ["kill", "claim"]:
		var b := Game.active(); var n: int = Game.p.roster.size(); var worn: int = b.gear.size(); var st: int = Game.p.stash.size(); Game.begin_bout("pell"); Game.p.taken.erase("pell"); Game.p.pending.fate = want; main.bout({}); await until(func(): return main.fight.phase == "fight"); main.fight.sim.yield_bout(0); ok(await until(func(): return main.screen == "loss"), "%s: loss screen" % want); ok(Game.p.roster.size() == n - 1 and Game.bug(b.id).is_empty(), "%s: bug left the roster" % want)
		if want == "kill": ok(Game.p.graves[-1].name == b.name and Game.p.stash.size() == st + worn, "killed: grave dug, %d pieces salvaged" % worn)
		else: ok(Game.p.taken.pell[-1].id == b.id, "taken: Pell holds it"); ok(Game.rival_bug("pell").get("stolen", false) and Game.rival_bug("pell").name == b.name, "Pell fields it next time"); ok(Game.wear("pell") >= 1, "Pell is worn")
		await shot("loss_" + want); await press("Back to the den")
	var c := Game.active(); Game.begin_bout("moss"); main.bout({}); await until(func(): return main.fight.phase == "fight"); main.fight.sim.yield_bout(0); await until(func(): return main.fight.phase == "end"); Game.load_game()   # app killed in the death animation
	ok(Game.p.pending.size() > 0 and Game.p.pending.hp[0] <= 0, "loss already on disk"); main.resume_bout(); await get_tree().process_frame; ok(main.screen == "loss" and Game.bug(c.id).is_empty(), "relaunch cannot undo it")
## wake a titan, pick three, fight it by touch and bot, tag, be killed mid-fight and come back, win; then lose one
func titan() -> void:
	Game.p.beaten = ["moss", "pell", "brakka"]; await press("Continue"); await press("Enter the pit"); await tap(find("Go").get_global_rect().get_center()); await wait(.1); await shot("asleep"); ok(find("Go down") == null, "asleep until the champion falls"); Game.p.beaten.append("root"); main.circuit(); await shot("circuit"); await press("Go"); await wait(.1); await shot("row")
	await press("Go down"); await wait(.1); await shot("gate"); var t0: Array = Game.trio().map(func(b): return b.id); ok(t0.size() == 3, "three picked"); await press("Go down"); ok(Game.p.pending.has("titan"), "stakes are saved before the first blow"); var f: TitanFight = main.fight; await wait(1.4); await shot("intro"); ok(await until(func(): return f.phase == "fight", 12), "the bout starts")
	var s := f.ts; var p0 := s.f[0].pos; var b0 := Vector2(180, 560); touch(b0, true, 1); await get_tree().process_frame; var e := InputEventScreenDrag.new(); e.index = 1; e.position = get_viewport().get_screen_transform() * (b0 + Vector2(0, -80)); Input.parse_input_event(e); await wait(.6); touch(b0, false, 1); ok(s.f[0].pos.distance_to(p0) > .5, "the stick walks it in"); s.f[0].horn = 100; s.cd = 200; await wait(.1); await tap(f.hud._bpos("call"))
	await wait(.2); ok(s.on == 1, "the next one swaps in"); await shot("swap"); f.brains[0] = TitanBrain.new(0, .8, 3); ok(await until(func(): return s.falls > 0, 60), "it topples"); await wait(.6); await shot("toppled"); Game.titan_check(s.state()); var left: float = s.f[1].hp / s.f[1].hpmax; var legs := s.broken(); var on := s.on
	Game.load_game(); main.clear_stage(); main.title(); await wait(.3); await shot("title"); await press("Return"); await wait(.3); f = main.fight; s = f.ts; ok(absf(s.f[1].hp / s.f[1].hpmax - left) < .03 and s.broken() == legs and s.on == on, "back in the lair as it was (%.2f)" % left); await until(func(): return f.phase == "fight", 12); main.pause(); await wait(.1); await shot("pause"); await press("Resume"); f.brains[0] = TitanBrain.new(0, .8, 3); s.f[1].hp = minf(s.f[1].hp, s.f[1].hpmax * .06)
	ok(await until(func(): return s.over, 60) and s.winner == 0, "it falls"); await wait(1.6); await shot("fallen"); ok(await until(func(): return main.screen == "titan_end", 12), "reward screen"); ok(Game.has_gear("stump_ram") and Game.p.roster.size() == 5, "relic in the stash, nobody lost"); await shot("won"); await press("Take it home"); ok(main.screen == "den", "home")
func titan_loss() -> void:
	Game.p.beaten.append("root"); await press("Continue"); Game.begin_titan(0); main.titan_bout(); var f: TitanFight = main.fight; await until(func(): return f.phase == "fight", 12); var ids: Array = Game.p.pending.squad.duplicate(); f.ts.f[0].horn = 100; f.ts._call(0); await wait(.1); f.ts.f[0].roar = 0; f.ts.f[0].hp = 1; f.ts._hurt(0, 9999); ok(await until(func(): return f.ts.down.size() == 1 and f.ts.on != 1, 5), "one falls, the next steps in"); await shot("next"); main.pause(); await press("Yield"); await wait(.1); await shot("yield"); await press("Yield"); await until(func(): return f.phase == "end", 5); Game.load_game(); ok(Game.p.pending.has("sealed"), "loss on disk before the animation ends"); main.resume_bout(); await wait(.2); ok(main.screen == "titan_end" and Game.bug(ids[1]).is_empty() and Game.bug(ids[0]).size() > 0, "it kept the one that fell, not the one that yielded"); await shot("lost"); await press("Back to the den"); ok(main.screen == "den", "home")
## app killed mid-bout: the title offers the bout back at the same health
func resume() -> void:
	await press("Continue"); Game.begin_bout("pell"); main.bout({}); await until(func(): return main.fight.phase == "fight"); main.fight.sim._hurt(0, main.fight.sim.f[0].hpmax * .4); await wait(.3); Game.checkpoint(main.fight.sim); var h: float = Game.p.pending.hp[0]
	Game.load_game(); main.clear_stage(); main.title(); await wait(.3); await shot("title"); var b: Button = find("Return"); ok(b != null, "title offers the bout"); if b == null: return
	await tap(b.get_global_rect().get_center()); await wait(.3); ok(main.fight != null and absf(main.fight.sim.f[0].hp / main.fight.sim.f[0].hpmax - h) < .02, "same health after relaunch (%.2f)" % h)
## two processes, one gate. Bots drive both keepers; the host's bot is much better.
func lan_host() -> void:
	await press("Continue"); var n: int = Game.p.roster.size(); main.lan_menu(); main.lan_host(); ok(main.lan.peer != null, "gate open"); await _duel(.95); ok(main.fight.sim.winner == 0, "host won"); ok(await until(func(): return main.screen == "verdict"), "host judges"); await shot("verdict"); await press("Take it"); ok(await until(func(): return main.screen == "den"), "back in the den"); ok(Game.p.roster.size() == n + 1, "host took the bug (%d)" % Game.p.roster.size())
func lan_guest() -> void:
	await press("Continue"); var n: int = Game.p.roster.size(); var b := Game.active(); await wait(2); main.lan_menu(); ok(await until(func(): return find("Loam") != null or main.ui.find_children("*", "Button", true, false).any(func(x): return x.text.contains("(")), 6), "beacon found the gate"); main.lan_join("127.0.0.1"); await _duel(.0); ok(await until(func(): return main.screen == "wait", 40), "verdict arrived"); ok(await until(func(): return main.screen == "den"), "back in the den"); ok(Game.p.roster.size() == n - 1 and Game.bug(b.id).is_empty(), "guest lost the bug (%d)" % Game.p.roster.size())
func _duel(skill: float) -> void:
	ok(await until(func(): return find("Stake") != null), "keepers met"); await press("Stake"); ok(await until(func(): return main.fight != null), "duel starts"); if main.fight == null: return
	var f: Fight = main.fight; await until(func(): return f.phase == "fight"); var me := f.me
	if f.mode == "host": f.brains[0] = AiBrain.new(0, skill, 3); f.sim.f[1].hp *= .35
	else: var b0 := Vector2(180, 560); touch(b0, true, 1); await get_tree().process_frame; var e := InputEventScreenDrag.new(); e.index = 1; e.position = get_viewport().get_screen_transform() * (b0 + Vector2(0, -80)); Input.parse_input_event(e); var p0: Vector2 = f.sim.f[1].pos; await wait(1.0); ok(f.sim.f[1].pos.distance_to(p0) > .4, "guest's stick moves its bug through the host")
	if me == 1: await shot("fight")
	ok(await until(func(): return f.sim.over, 60), "duel ends")


func habitat() -> void:   # move in, train, upgrade, drill, spar, come home
	await press("Continue"); await press("Habitats"); ok(main.screen == "habitat", "habitats open"); await wait(.4); await shot("empty"); ok(find("Gloamcap Deep, locked") == null, "a shut region cannot be entered")
	for k in 3: await press("+"); await wait(.1); var faces: Array = main.modal.find_children("*", "Button", true, false); await tap(faces[1].get_global_rect().get_center()); await wait(.1)
	var h: Dictionary = Game.hab(0); ok(h.bugs.size() == 3 and Game.p.roster.size() == 2 and main.stage.pets.size() == 3, "three bugs moved in"); await wait(2.0); await shot("three"); var b: Dictionary = h.bugs[-1]; ok(main.hab_sel == b.id, "the newest is selected")
	await tap((main.ui.find_child("train_swift", true, false) as Button).get_global_rect().get_center()); await wait(.1); ok(b.task == "swift", "told to train swift"); var hs: Habitat = main.stage; ok(hs == main.stage, "the scene is not rebuilt for a tap"); await wait(1.0)
	var o: Dictionary = h.bugs[0]; for p in hs.pets: if p.b.id == o.id: await tap(hs.cam.unproject_position(p.rig.bone_pos("chest")))
	await wait(.2); ok(main.hab_sel in h.bugs.map(func(x): return x.id), "tapping a bug in the habitat selects one")
	main.hab_sel = -1; main.habitats(0); await wait(.1); var am: int = Game.p.amber; await press("Build up for 200"); ok(h.level == 1 and Game.p.amber == am - 200 and Game.hab_room(0) == 4, "station built"); await wait(4.0); await shot("station")
	await press("Hold a session"); await wait(.1); await shot("session"); await press("Lead a drill"); await wait(.2); var lane: LinkLane = main.ui.find_children("*", "Control", true, false).filter(func(c): return c is LinkLane)[0]; lane.auto = true; await wait(3.0); await shot("drill")
	ok(await until(func(): return main.screen == "habitat" and main.modal != null, 40), "drill ends"); await shot("drilled"); await press("Done"); ok(not Game.session_ready(0) and h.bugs.all(func(x): return float(x.prog) > .4 or Game.points(x) > 0), "everyone learned something"); ok(find("Hold a session") == null, "one session a day")
	main.hab_sel = h.bugs[0].id; main.habitats(0); await wait(.1); await shot("one"); await press("Bring home"); ok(Game.p.roster.size() == 3 and h.bugs.size() == 2, "one came home"); await press("Dune Burrow"); await wait(.5); ok(main.stage.index == 1, "the second habitat opens"); await press("Back"); ok(main.screen == "den", "back in the den"); await wait(.3); await shot("den")
func spar() -> void:   # two residents, no stakes
	for k in 2: Game.settle_in(Game.p.roster[1], 0)
	Game.p.seen.hab_tip = true; var h: Dictionary = Game.hab(0); await press("Continue"); main.habitats(0); await press("Hold a session"); await press("Hold a spar"); await wait(.1); var f2: Array = main.modal.find_children("*", "Button", true, false); await tap(f2[0].get_global_rect().get_center()); await wait(.3); ok(main.fight != null and main.fight.mode == "spar", "spar begins"); var n: int = Game.p.graves.size() + Game.p.bouts; await until(func(): return main.fight.phase == "fight"); await shot("spar")
	main.pause(); await wait(.1); await press("Call it off"); ok(main.screen == "habitat" and Game.session_ready(0), "calling it off costs nothing"); await press("Hold a session"); await press("Hold a spar"); await wait(.1); f2 = main.modal.find_children("*", "Button", true, false); await tap(f2[0].get_global_rect().get_center()); await wait(.2)
	main.fight.brains[0] = AiBrain.new(0, .9, 4); ok(await until(func(): return main.screen == "habitat" and main.modal != null, 95), "spar ends"); await shot("sparred"); await press("Done"); ok(h.bugs.size() == 2 and Game.p.graves.size() + Game.p.bouts == n and Game.p.pending.is_empty(), "nobody was hurt")
func brood() -> void:   # two residents, an egg, five days, a young one
	for k in 2: Game.settle_in(Game.p.roster[1], 0)
	Game.p.seen.hab_tip = true; Game.p.amber = 900; var h: Dictionary = Game.hab(0); for b in h.bugs: b.level = 8; b.trained = {"might": 4, "swift": 3}
	await press("Continue"); main.habitats(0); await wait(.2); await press("Brood"); await wait(.1)
	for k in 2: var f: Array = main.modal.find_children("*", "Button", true, false); await tap(f[k].get_global_rect().get_center()); await wait(.15)
	await shot("pick"); await press("Lay the egg for 60"); await wait(.3); ok(h.has("egg") and Game.hab_used(0) == 3 and main.stage.egg != null, "an egg in the nest"); await wait(2.0); await shot("egg"); var kid: Dictionary = h.egg.kid
	for k in Data.EGG_DAYS: Game.pass_day()
	main.habitats(0); await wait(1.0); await press("Hatch"); await wait(.4); await shot("hatching"); ok(await until(func(): return main.modal != null, 8), "it hatches"); await wait(.2); await shot("hatched"); await press("Welcome"); ok(h.bugs.size() == 3 and h.bugs[-1].id == kid.id and main.stage.pets.size() == 3 and main.stage.egg == null, "and moves in"); await press("Bring home"); ok(Game.bug(kid.id).size() > 0, "home it comes"); Game.p.active = kid.id; Game.bug(kid.id).morph = Data.MORPHS.keys()[0]; Game.bug(kid.id).blood = "phasmora"; Game.bug(kid.id).trained = {"might": 5}; Game.bug(kid.id).level = 24; Game.bug(kid.id).molts = Data.MOLTS.keys().slice(0, 4); main.den(); await wait(.4); await shot("den"); var strip: Button = find("Enter the pit"); ok(strip != null and get_viewport().get_visible_rect().encloses(strip.get_global_rect()), "the fullest card still fits"); var cards: Array = main.ui.find_children("*", "Control", true, false).filter(func(c): return c.is_visible_in_tree() and c.get_global_rect().end.y > get_viewport().get_visible_rect().end.y + 1); ok(cards.is_empty(), "nothing hangs off the bottom (%d)" % cards.size())
func mate() -> void:   # choose who waits at the rail, call them in, get called on
	var id: String = Data.RIVALS.filter(func(r): return r.region == 1)[0].id; await press("Continue"); main.stakes(id); await wait(.2); ok(Game.rival_mate(id).size() > 0, "the rival brings one"); await shot("stakes"); await press("Change"); await wait(.2); await shot("rail")
	var f: Array = main.modal.find_children("*", "Button", true, false); await tap(f[1].get_global_rect().get_center()); await wait(.2); var pal: Dictionary = Game.partner(); ok(pal.id == int(Game.p.get("partner", 0)), "picked %s" % pal.species)
	await press("Fight"); await wait(.2); var fi: Fight = main.fight; ok(fi.mates[0].id == pal.id and fi.hud.face != null, "waiting at the rail"); await until(func(): return fi.phase == "fight"); fi.brains[1] = YardBrain.new(); fi.sim.f[0].horn = 100; await tap(fi.hud._bpos("call")); await wait(.15); ok(fi.sim.f[0].mt >= 0 and fi.mrigs[0].visible, "one tap and it leaps")
	await until(func(): return fi.sim.f[0].mt > 30, 5); await shot("leap"); ok(await until(func(): return fi.sim.f[0].mt < 0 and not fi.mrigs[0].visible, 12), "and leaves again")
	fi.sim.f[0].pos = Vector2(0, 1.6); fi.sim.f[1].pos = Vector2(0, -1.6); fi.sim.f[1].horn = 100; fi.sim._call(1); ok(fi.sim.f[1].mt == 0, "theirs comes too"); await until(func(): return fi.sim.f[1].mt > 14, 5); await shot("warning")
	fi.brains = [AiBrain.new(0, .95, 3), AiBrain.new(1, .1, 4)]; fi.sim.f[1].hp *= .3; ok(await until(func(): return fi.phase == "hold", 60), "bout ends")
func keepers() -> void:   # every tab of the four habitats, full of the new species
	for k in ["root", "saff", "twins", "marrow", "khepra", "wick", "hush", "ulm", "nyx"]: if k not in Game.p.beaten: Game.p.beaten.append(k)
	Game.p.days = 12; Game.p.seen.hab_tip = true; var ks := ["phasmora", "goliarch", "akridon", "scarabast", "skorvane", "scolopex", "lampyra", "lunath", "odonax", "cicadon", "vespyr"]; var at := [0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3]
	for i in ks.size(): var b := Game.new_bug(ks[i], 9 + i % 4); b.trained = {"might": i % 4, "swift": 1}; b.gear = {"weapon": {"id": 900 + i, "key": Data.GEAR.keys()[1 + i % 8], "rarity": i % 3}}; Game._house(b, at[i]); b.prog = .35
	Game.hab(2).level = 2; Game.hab(3).level = 3; Game.hab(1).level = 1; Game.save(); await press("Continue")
	for i in 4: main.hab_sel = Game.hab(i).bugs[0].id if i % 2 else -1; main.habitats(i); await wait(3.0); ok(main.stage.pets.size() == Game.hab(i).bugs.size(), "%s holds %d" % [Data.HABITATS[i].name, Game.hab(i).bugs.size()]); await shot("hab%d" % i)
	await press("Back"); await press("Ledger"); await press("Bugs"); for k in ["akridon", "odonax"]: Game.note(k, "linked")
	main.codex("odonax"); await wait(.2); await shot("codex"); main.hunts(); await wait(.1); await shot("hunts"); main.rivals(1); await wait(.1); await shot("rivals")
