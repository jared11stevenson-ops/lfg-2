extends SceneTree
# Playtest by bots: whole careers through the real rules, permadeath included.
# godot --headless -s tests/career.gd -- <seed> <persona skill> <label> [max play minutes]
var g: Node; var rng := RandomNumberGenerator.new(); var secs := 0.0; var log_ := []; var sk := .5; var S := {"bouts": 0, "loss": 0, "dead": 0, "taken": 0, "home": 0, "hunts": 0, "caught": 0, "empty": 0, "wall": 0, "wallat": "", "tight": 0, "rout": 0}
func _init() -> void: _go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]); sk = float(a[1]); var cap: float = float(a[3]) if a.size() > 3 else 360.0; rng.seed = sd; g = load("res://src/core/game.gd").new(); g.path = "user://test_career_%s_%d.save" % [a[2], sd]; g.p = g.fresh(); g.rng.seed = sd; var t0 := Time.get_ticks_msec()
	var streak := {}; var region_at := {0: 0.0}; hunt(0, true)
	if a.size() > 4: circuits = int(a[4])
	while secs < cap * 60 and not done_() and Time.get_ticks_msec() - t0 < 100000:
		if g.p.roster.is_empty(): S.empty += 1; hunt(best_region(), false); continue
		if g.p.roster.size() < 3 and rng.randf() < .7: hunt(best_region(), false); continue
		titans()
		var id: String = next_rival(); var r := Data.rival(id); outfit(id); var mine := Data.power(g.active()); var foe := Data.power(g.rival_bug(id))
		# a sane player does not walk a weak bug into a killer: train on old rivals or hunt first
		if foe > mine * 1.18 and g.p.beaten.size() and rng.randf() < .75:
			if rng.randf() < .35: hunt(best_region(), false); continue
			id = g.p.beaten[maxi(0, g.p.beaten.size() - 1 - rng.randi() % 3)]; r = Data.rival(id); outfit(id)
		var won := bout(id, r); streak[id] = 0 if won else streak.get(id, 0) + 1
		if streak[id] > S.wall: S.wall = streak[id]; S.wallat = id
		for k in 4: if g.unlocked_region(k) and not region_at.has(k): region_at[k] = secs / 60
	var by := []; for k in region_at: by.append("%d" % region_at[k])
	print("CAREER %s circuit=%d first=%d seed=%d done=%s beaten=%d min=%d regions@%s bouts=%d loss=%d dead=%d taken=%d home=%d hunts=%d caught=%d empties=%d wall=%dx%s tight=%d rout=%d amber=%d lv=%d roster=%d gear=%d works=%d trained=%d/%d back=%d drills=%d hatched=%d titans=%d-%d %s" % [a[2], g.p.circuit + 1, first_at, sd, "emperor" in g.p.beaten, g.p.beaten.size(), secs / 60, "/".join(by), S.bouts, S.loss, S.dead, S.taken, S.home, S.hunts, S.caught, S.empty, S.wall, S.wallat, S.tight, S.rout, g.p.amber, g.active().get("level", 0), g.p.roster.size(), g.active().get("gear", {}).size(), g.p.get("works", {}).values().reduce(func(a, b): return int(a) + int(b), 0), g.points(g.active()), S.get("pts", 0), S.get("back", 0), S.get("drills", 0), S.get("hatched", 0), S.get("tw", 0), S.get("tl", 0), ",".join(tlog)]); quit()
var habs := OS.get_environment("NOHAB") == ""; var circuits := 1; var first_at := 0.0
func done_() -> bool:
	if "emperor" not in g.p.beaten: return false
	titans()
	if g.p.circuit + 1 >= circuits: return true
	first_at = secs / 60; g.next_circuit(); return false
func best_region() -> int:
	var b := 0; for i in 4: if g.unlocked_region(i): b = i
	return b
func next_rival() -> String:
	for r in Data.RIVALS:
		if r.id in g.p.beaten: continue
		while g.needs_links(r.id) > 0: hunt(r.region, false)
		if g.rival_open(r.id): return r.id
	return "emperor"
func hunt(i: int, first: bool) -> void:
	S.hunts += 1; g.p.hunts += 1; g.pass_day(); var t: Array = g.p.roster.duplicate(); t.sort_custom(func(x, y): return x.level > y.level); t = t.slice(0, 3) if t.size() else [{"id": -5, "species": "formaul", "name": "Loaner", "level": 2, "gear": {}}]
	var h := HuntSim.new(); h.setup(g.region(i), t, rng.randi(), first)
	while not h.over():
		for u in h.units:
			if u.side == 1 or u.out or u.done: continue
			var foes: Array = h.units.filter(func(o): return o.side == 1 and not o.out); if foes.is_empty(): break
			foes.sort_custom(func(x, y): return h.dist(x.pos, u.pos) < h.dist(y.pos, u.pos)); var bp: Vector2i = u.pos; for c in h.reach(u): if h.dist(c, foes[0].pos) == 1 or h.dist(c, foes[0].pos) < h.dist(bp, foes[0].pos) and h.dist(bp, foes[0].pos) > 1: bp = c
			h.move(u, bp); secs += 5; var ad := h.adjacent(u); if ad.is_empty(): continue
			secs += 11; h.link(u, ad[0], clampf(rng.randfn(.45 + sk * .5, .15), 0, 1))
		h.wild_turn(); secs += 4
	secs += 12
	for u in h.caught: g.linked(i, u.grade); var b: Dictionary = g.new_bug(u.bug.species, g.arrival(u.bug.level), u.grade); if g.capture(b): S.caught += 1
	keep()
	if g.p.roster.size() >= g.MAX_ROSTER - 1: var w: Array = g.p.roster.duplicate(); w.sort_custom(func(x, y): return Data.power(x) < Data.power(y)); for k in 3: g.release(w[k].id)
func _bare(b: Dictionary) -> float: var c := b.duplicate(); c.gear = {}; return Data.power(c)
var broods := OS.get_environment("NOBROOD") == ""
func keep() -> void:   # bench the den's weaker bugs in habitats, drill now and then, fetch home whoever has outgrown the bench
	if not habs: return
	for i in 4:
		if not g.hab_open(i): continue
		for b in g.hab(i).bugs.duplicate():
			var top: float = _bare(g.active()) if g.p.roster.size() else 0.0
			if g.p.roster.size() < g.MAX_ROSTER and (g.points(b) >= Data.TRAIN_ALL or g.p.roster.size() < 2 or _bare(b) > top * 1.03):
				if _bare(b) > top and g.p.roster.size(): for sl in g.active().gear.keys(): g.unequip(g.active(), sl)   # the new main bug gets the good gear
				g.call_home(b, i); S.back = S.get("back", 0) + 1; secs += 6
		while g.p.roster.size() > 4 and g.hab_used(i) < g.hab_room(i):
			var ws: Array = g.p.roster.filter(func(b): return g.points(b) < Data.TRAIN_ALL and b.id != g.p.active); if ws.is_empty(): break
			ws.sort_custom(func(x, y): return Data.power(x) < Data.power(y)); if not g.settle_in(ws[0], i): break
			secs += 6
		if g.hab_cost(i) > 0 and g.p.amber > g.hab_cost(i) + 900 and g.hab(i).bugs.size(): g.hab_build(i); secs += 5
		if g.egg_ready(i): g.hatch(i); S.hatched = S.get("hatched", 0) + 1; secs += 8
		if broods and g.p.amber > 300 and g.can_brood(i) == "": var par: Array = g.hab(i).bugs.filter(func(b): return b.level >= Data.EGG_LEVEL); par.sort_custom(func(x, y): return Data.power(x) > Data.power(y)); g.brood(i, par[0].id, par[1].id); secs += 10
		if g.session_ready(i) and rng.randf() < .35: var sh := {}; g.hab(i).bugs.map(func(b): sh[b.id] = .15 + .45 * clampf(.45 + sk * .5, 0, 1)); g.session(i, sh); secs += 30; S.drills = S.get("drills", 0) + 1
	S.pts = 0; for b in g.residents() + g.p.roster: S.pts += g.points(b)
func outfit(id: String) -> void:   # strongest bug, best gear by power, temper with spare amber
	for z in g.p.roster: while Data.molts_due(z) > 0: g.molt(z, Data.molt_choice(z)[rng.randi() % 2]); secs += 15
	secs += 20; var fate: String = Data.rival(id).fate; var bs: Array = g.p.roster.duplicate(); bs.sort_custom(func(x, y): return Data.power(x) > Data.power(y)); var b: Dictionary = bs[0]
	g.p.active = b.id
	for it in g.p.stash.duplicate():
		var sl: String = Data.GEAR[it.key].slot; var alt: Dictionary = b.duplicate(true); alt.gear[sl] = it; if Data.power(alt) > Data.power(b) and it in g.p.stash: g.equip(b, it)
	while g.p.amber > 900 and g.feed(b): secs += 3
	for k in ["trophies", "forge", "nursery", "drums", "larder", "infirmary"]:   # works come after the bug itself is looked after
		if g.work_cost(k) > 0 and g.p.amber > g.work_cost(k) + 300: g.build(k); secs += 6
	for sl in b.gear.keys(): if g.p.amber > 120: g.temper(b.gear[sl])
var tlog := []; var tried := {}
func titans() -> void:   # goes down once a trio stands an even chance, and once more after a loss when it has grown
	if OS.get_environment("NOTITAN") != "": return
	for i in 4:
		if not g.titan_awake(i) or g.titan_rest(i) > 0 or (g.titan_log(i).size() and int(g.titan_log(i).circuit) == int(g.p.circuit)) or g.p.roster.size() < 4: continue
		var way: String = g.titan_odds(i); if way in ["Close to hopeless", "They are outmatched"] or int(tried.get(i, -99)) + 4 > int(g.p.get("days", 0)): continue
		keep(); g.begin_titan(i); var pd: Dictionary = g.p.pending; var s := TitanSim.new(); s.setup_titan(Titans.at(i), Titans.stats(i, g.p.circuit), pd.squad.map(func(n): return {"stats": Data.stats(g.bug(n)), "gauge": 5.0 * g.work("drums")}), pd.seed); var x := TitanBrain.new(0, clampf(sk + minf(.12, S.bouts * .004), 0, 1), rng.randi())
		while not s.over: s.step([x.think(s), FightSim.Cmd.new()]); s.events.clear()
		secs += s.tick / 60.0 * 1.1 + 25; g.titan_seal(s.winner == 0, s.state()); var o: Dictionary = g.end_titan(); tried[i] = int(g.p.get("days", 0)); tlog.append("%s%s@%d" % ["W" if o.won else "L", Titans.at(i).key[0], secs / 60]); S["tw" if o.won else "tl"] = S.get("tw" if o.won else "tl", 0) + 1
		if o.has("spoils"): g.take_spoil(o.spoils[0])
		if not o.won: S.dead += 1
func bout(id: String, r: Dictionary) -> bool:
	keep(); S.bouts += 1; g.begin_bout(id); var foe: Dictionary = g.rival_bug(id); var s := FightSim.new(); s.setup(Data.stats(g.active()), Data.stats(foe), rng.randi() % 99999); s.set_mate(0, Data.mate(g.partner())); s.set_mate(1, Data.mate(g.rival_mate(id))); s.arena = Data.REGIONS[r.region].key; s.f[0].gauge = g.p.pending.gauge[0]; var learn := minf(.12, S.bouts * .004); var x := AiBrain.new(0, clampf(sk + learn, 0, 1), rng.randi()); var y := AiBrain.new(1, g.rival_skill(id), rng.randi()); y.h = Data.HABITS[r.habit]; s.f[1].champ = id if Data.SECOND_WIND.has(id) else ""
	while not s.over: s.step([x.think(s), y.think(s)]); s.events.clear()
	secs += s.tick / 60.0 * 1.15 + 16; var left: float = s.f[s.winner].hp / s.f[s.winner].hpmax; if left < .25: S.tight += 1
	if left > .75: S.rout += 1
	if s.winner == 0:
		if foe.get("stolen", false): S.home += 1
		var o: Dictionary = g.win_bout(id, "claim" if g.p.roster.size() < 6 else ["kill", "spare"][rng.randi() % 2], s.f[0].kos, left > .8); var best: Dictionary = o.spoils[0]; for it in o.spoils: if not g.active().gear.has(Data.GEAR[it.key].slot) or it.rarity > best.rarity: best = it
		g.take_spoil(best); return true
	S.loss += 1; var out: Dictionary = g.lose_bout(id); S["dead" if out.fate == "kill" else "taken"] += 1; return false
