class_name Leaders
## Five seats, filled by the player and run by whoever sits in them (data/seats.json). How a seat is run comes from the
## holder's flaw; how well, from their trade; what they hide from you, from their secret. Also the arguments between them (data/council.json).
const TURF := {"storehouse": "steward", "farm": "steward", "well": "steward", "kitchen": "steward", "gate": "steward", "walls": "sheriff", "watchtower": "sheriff", "workshop": "foreman", "smithy": "foreman", "bunkhouse": "foreman", "infirmary": "physician", "graveyard": "physician", "chapel": "spirits", "tavern": "spirits", "stage": "spirits"}
const LOYAL := 60.0; const REST := 12 # days before anybody repeats themselves
static func t() -> Dictionary: return Game.s.town
static func all() -> Dictionary:
	if not t().has("leaders"): t().leaders = {}
	return t().leaders
static func def(k: String) -> Dictionary: return Db.t.seats.get(k, {})
static func is_open(k: String) -> bool: return TownSim.ppl().size() >= int(def(k).pop) or all().has(k)
static func open_seats() -> Array: return Db.t.seats.keys().filter(is_open)
static func who(k: String) -> Dictionary: return TownEvents.who(all()[k].id) if all().has(k) else {}
static func acting(k: String) -> bool: var v := who(k); return not v.is_empty() and not v.has("away") and not v.has("hurt")
static func seat_of(v: Dictionary) -> String:
	for k in all(): if int(all()[k].id) == int(v.get("id", -1)): return k
	return ""
static func temper(v: Dictionary) -> String: return Db.t.tempers.get(v.flaw, "loose")
static func way(k: String, v := {}) -> Dictionary:
	if v.is_empty(): v = who(k)
	return def(k).ways[temper(v)] if not v.is_empty() else {}
static func reply(v: Dictionary, k: String) -> String: return String(Db.t.replies[temper(v)][k]).replace("{a}", v.name.split(" ")[0])
static func fit(v: Dictionary, k: String) -> float: ## 0.6 is out of their depth, 1.6 was born to it
	var sk: Dictionary = Db.t.survivor_skills.get(v.skill, {}); var o: float = 0.7; if sk.get("job", "") in def(k).jobs: o = maxf(1.05, sk.get("mult", 1.0))
	var best := 0; for j in def(k).jobs: best = maxi(best, TownSim.rank(v, j))
	return clampf(o + 0.1 * best, 0.6, 1.6)
static func fit_word(v: Dictionary, k: String) -> String: var f := fit(v, k); return "Born to it" if f >= 1.4 else ("Knows the work" if f >= 1.0 else "Has never done it")
static func hushed(k: String) -> bool: return int(all()[k].get("hush", 0)) > int(t().day)
static func n(key: String) -> float: ## everything the seats add up to, for one effect
	var o := 0.0
	for k in all():
		if not acting(k): continue
		var v := who(k); var tr: float = all()[k].trust
		o += def(k).base.get(key, 0.0) * fit(v, k) * (1.35 if tr >= LOYAL else (0.5 if tr < 25 else 1.0)) + way(k, v).eff.get(key, 0.0) * (0.35 if hushed(k) else 1.0)
		if not v.known or v.secret != "cultist": o += Db.t.twists.get(v.secret, {}).get("eff", {}).get(key, 0.0)
	return o
static func bonus() -> Array: ## what a leader who trusts you does for you personally
	var o := []; for k in all(): if acting(k) and all()[k].trust >= LOYAL: o.append(def(k).perk)
	return o
static func trust(k: String, d: float) -> void: if all().has(k): all()[k].trust = clampf(all()[k].trust + d, 0, 100)
static func trust_word(k: String) -> String: var x: float = all()[k].trust; return "Would follow you anywhere" if x >= 80 else ("Trusts you" if x >= LOYAL else ("Does the job" if x >= 40 else ("Has stopped listening" if x >= 20 else "Is about to walk out")))
# --- what the player can do: appoint, praise, warn, dismiss. Nothing else.
static func why_not(v: Dictionary) -> String:
	if int(v.get("sore", 0)) > int(t().day): return "Still sore about last time"
	return "Not well enough" if v.has("hurt") or v.has("away") else ""
static func appoint(k: String, v: Dictionary) -> String:
	if not is_open(k) or why_not(v) != "" or seat_of(v) == k: return ""
	if all().has(k): dismiss(k)
	var old := seat_of(v); if old != "": all().erase(old)
	if not v in TownSim.ppl(): Game.save(); return ""
	all()[k] = {"id": int(v.id), "trust": 50.0, "since": int(t().day), "known": false, "word": 0, "hush": 0, "last": ""}
	var J: Array = def(k).jobs; var own: String = Db.t.survivor_skills[v.skill].job; v.job = own if own in J else J[0]; v.erase("by"); v.shift = "day"; v.erase("was")
	v.sanity = minf(100, v.sanity + 8); orders(k); TownSim.log_("%s is %s now." % [v.name, _title(k)]); Game.save(); return reply(v, "take")
static func _title(k: String) -> String: return "the " + String(def(k).name) if k != "spirits" else "Keeper of Spirits"
static func can_speak(k: String) -> bool: return int(all()[k].word) != int(t().day)
static func praise(k: String) -> String: ## more of whatever they are doing
	if not can_speak(k): return ""
	var v := who(k); all()[k].word = int(t().day); all()[k].hush = 0; all()[k].keen = int(t().day) + 3; trust(k, 9); v.sanity = minf(100, v.sanity + 5); Game.save(); return reply(v, "yes")
static func warn(k: String) -> String: ## three quiet days, and they will remember them
	if not can_speak(k): return ""
	var v := who(k); all()[k].word = int(t().day); all()[k].keen = 0; all()[k].hush = int(t().day) + 3; trust(k, -14 if temper(v) in ["hard", "watchful", "zealous"] else -9); Game.save(); return reply(v, "no")
static func dismiss(k: String) -> String:
	var v := who(k); if v.is_empty(): all().erase(k); return ""
	var r: Dictionary = all()[k]; var held := int(t().day) - int(r.since); all().erase(k); v.sanity = maxf(0, v.sanity - 16); v.sore = int(t().day) + 8; TownSim.log_("%s is no longer %s." % [v.name, _title(k)], true)
	for o in TownSim.ppl(): if o.bond.get(str(int(v.id)), 0) > 2: o.sanity = maxf(0, o.sanity - 6)
	var line := reply(v, "fire")
	if TownSim.ppl().size() > 3 and Game.rng.randf() < (0.12 if held < 3 else 0.2) + (0.2 if temper(v) in ["hard", "watchful"] else 0.0) - (0.15 if r.trust >= LOYAL else 0.0): TownSim.go_rogue(v, 65, true); line += " By nightfall they had gone over the wall."
	Game.save(); return line
# --- how they run it
static func orders(k: String) -> void: ## rations, hours and who works where. They only move people nobody has given a job, or people they placed themselves
	if not acting(k): return
	var v := who(k); var w := way(k, v); var P := TownSim.ppl(); if w.has("ration"): t().ration = int(w.ration)
	if w.get("ration", 1) == 0: # even the strict ones feed people before they drop
		var lean: float = P.reduce(func(q, x): return minf(q, x.hunger), 100.0); all()[k].ease = lean < 50 or bool(all()[k].get("ease", false)) and lean < 88; if all()[k].ease: t().ration = 1
	if w.has("pace"): t().pace = int(w.pace)
	var tm := temper(v); var free: Array = P.filter(func(q): return seat_of(q) == "" and not q.has("away") and not q.has("hurt") and q.job == "idle"); var want := []
	var mine := func(j: String) -> int: return P.filter(func(q): return q.job == j).size()
	match k:
		"steward":
			if TownSim.water_make() < TownSim.water_need(): want.append("water")
			if TownSim.food_make() < TownSim.food_need(): want.append("farmer" if Game.res("seeds") > 0 and mine.call("farmer") <= mine.call("hunter") else "hunter")
			if P.size() > 9 and TownSim.lvl("kitchen") > 0 and mine.call("cook") == 0: want.append("cook")
		"sheriff": if mine.call("guard") < ceili(P.size() / {"watchful": 5.0, "hard": 6.0, "soft": 11.0, "loose": 11.0}.get(tm, 8.0)): want.append("guard")
		"physician":
			if t().bodies > 1 and TownSim.lvl("graveyard") > 0 and mine.call("gravedigger") == 0: want.append("gravedigger")
			if TownSim.lvl("infirmary") > 0 and mine.call("healer") < 1 + P.size() / 14: want.append("healer")
		"spirits": for q in [["chapel", "preacher"], ["tavern", "brewer"], ["stage", "musician"]]: if TownSim.lvl(q[0]) > 0 and mine.call(q[1]) == 0: want.append(q[1])
		"foreman":
			for q in P: if q.tired > 72 and q.shift == "day" and tm != "hard" and seat_of(q) == "": q.was = q.shift; q.shift = "rest"
			for q in free.slice(1): _put(q, _trade(q), k)
			return
	for j in want:
		if free.is_empty(): free = P.filter(func(q): return q.get("by", "") == "foreman" and seat_of(q) == "" and not q.has("away") and not q.has("hurt"))
		if free.is_empty(): return
		free.sort_custom(func(a, b): return int(Db.t.survivor_skills[a.skill].job == j) > int(Db.t.survivor_skills[b.skill].job == j)); _put(free.pop_front(), j, k)
static func _put(v: Dictionary, j: String, k: String) -> void: v.job = j; v.by = k
static func _trade(v: Dictionary) -> String: ## their own trade if there is somewhere to do it
	var j: String = Db.t.survivor_skills[v.skill].job
	for b in Db.t.buildings: if Db.t.buildings[b].job == j: return j if TownSim.lvl(b) > 0 else "scout"
	return j if j != "idle" else "scout"
static func covers(c: Dictionary) -> String: var k: String = TURF.get(TownWork.def(c).get("where", ""), ""); return k if k != "" and acting(k) and not hushed(k) else ""
static func see_to(c: Dictionary) -> bool: ## a duty the player left: whose job it is, and whether they managed
	var k := covers(c); if k == "" or not Game.can(TownWork.def(c).need): return false
	if Game.rng.randf() > 0.3 + 0.4 * fit(who(k), k): return false
	Game.pay(TownWork.def(c).need); var f: Dictionary = TownWork.def(c).done.duplicate(true); f.erase("log"); TownEvents._fx(f, c); TownSim.log_("%s saw to it: %s." % [who(k).name, _lower(TownWork.title(c))]); return true
static func _lower(s: String) -> String: return s.left(1).to_lower() + s.substr(1)
static func other(k: String) -> Dictionary: ## somebody to do it to
	var P := TownSim.ppl().filter(func(q): return int(q.id) != int(all()[k].id) and not q.has("away")); return TownSim.pick(P) if not P.is_empty() else {}
static func act(k: String) -> bool: ## something they did today without asking
	var v := who(k); var w := way(k, v); var b := other(k); if b.is_empty(): return false
	var tw: Dictionary = Db.t.twists.get(v.secret, {}); var used: Dictionary = all()[k].get_or_add("used", {}); var D := int(t().day); var cold := func(x: String) -> bool: return D - int(used.get(x, -99)) >= REST
	var can := ["0", "1"].filter(cold); if can.is_empty(): return false
	var x: String = TownSim.pick(can); var f: Dictionary = w.acts[int(x)]
	if not tw.is_empty() and all()[k].last != "" and cold.call("t") and Game.rng.randf() < 0.28 and not (v.secret == "cultist" and v.known and not v.cult):
		x = "t"; f = tw.act
		if v.secret == "cultist" and not t().cult.on: TownSim._seed_cult(v)
	else:
		all()[k].last = x; all()[k].known = true
	used[x] = D
	var line := TownEvents._fx(f, {"a": v.id, "b": b.id}); t().acts.append({"a": v.id, "log": line}); return true
static func raise(k: String) -> void: ## the Foreman builds what the Foreman likes
	if k != "foreman" or not acting(k) or hushed(k) or int(t().day) - int(all()[k].get("built", all()[k].since)) < 4: return
	var L: Array = way(k).likes if not way(k).likes.is_empty() else Db.t.buildings.keys()
	for b in L:
		if TownSim.can_build(b) != "": continue
		var c := TownSim.cost(b); if c.keys().any(func(q): return Game.res(q) < c[q] * 1.5): continue
		var f := who(k); all()[k].built = int(t().day); TownSim.build(b); TownSim.log_("%s did not ask. It was simply there when people woke up." % f.name); return
static func day() -> void:
	t().acts = []; var D := int(t().day)
	for k in all().keys():
		if who(k).is_empty(): all().erase(k); TownSim.log_("Nobody is %s any more. Things are being let slide." % _title(k), true); TownSim.mood(-2)
	for k in all().keys():
		if not acting(k) or not all().has(k): continue
		var v := who(k); orders(k); raise(k); trust(k, clampf((52.0 + 6.0 * (fit(v, k) - 1.0) - all()[k].trust) * 0.04, -1.0, 1.0))
		if all()[k].trust < 10 or v.sanity < 12: _walk(k); continue
	var K: Array = all().keys().filter(func(k): return acting(k) and not hushed(k)); K.shuffle(); var done := 0
	for k in K:
		if done >= (2 if D % 4 == 0 else 1) or not all().has(k) or not acting(k): continue
		var fresh: bool = all()[k].last == "" and D - int(all()[k].since) >= 1; var keen: bool = int(all()[k].get("keen", 0)) >= D
		if fresh or Game.rng.randf() < (0.5 if keen else 0.22): if act(k): done += 1
	var skim := n("skim"); if skim > 0: Game.add("food", -mini(int(skim), Game.res("food") / 6))
	Game.add("gold", int(n("gold"))); if Game.rng.randf() < n("med"): Game.add("medicine", 1)
	if n("fear") != 0: TownSim.scare(n("fear"))
	if n("tired") != 0: for v in TownSim.ppl(): v.tired = clampf(v.tired + n("tired"), 0, 100)
	var cu := n("cult"); if t().cult.on: t().cult.power = clampf(t().cult.power + cu, 0, 100)
	elif cu > 0 and TownSim.ppl().size() >= 5 and Game.rng.randf() < cu * 0.03: for k in all(): if who(k).secret == "cultist" and not t().cult.on: TownSim._seed_cult(who(k))
	_after(); _argue()
static func _walk(k: String) -> void:
	var v := who(k); all().erase(k); v.sore = int(t().day) + 12; TownSim.log_("%s left the keys on your step in the night, and a note. You would not call it a long note." % v.name, true); TownSim.mood(-3)
	if TownSim.ppl().size() > 3 and Game.rng.randf() < 0.35: TownSim.go_rogue(v, 75, true)
# --- arguments: two of them, one question, one tap
static func quarrel() -> Dictionary: var q: Dictionary = t().get("quarrel", {}); return q if good(q) else {}
static func good(q: Dictionary) -> bool: return Db.t.council.has(q.get("id", "")) and not TownEvents.who(q.get("a")).is_empty() and not TownEvents.who(q.get("b")).is_empty() and (not q.has("r") or not TownEvents.rival(q).is_empty())
static func _argue() -> void:
	var last := int(t().get("argued", 0)); if int(t().day) - last < 3 or Game.rng.randf() > 0.3 + 0.2 * (int(t().day) - last - 3): return
	var seen: Array = t().get("seen_ar", []); var ks: Array = Db.t.council.keys().filter(func(x): return not x in seen and fits(x)); if ks.is_empty(): ks = seen.slice(0, seen.size() / 2).filter(fits)
	if ks.is_empty(): return
	var x: String = TownSim.pick(ks); var d: Dictionary = Db.t.council[x]; var q := {"id": x, "a": int(all()[d.a].id), "b": int(all()[d.b].id)}; if d.when.has("rival"): q.r = TownSim.pick(t().rivals).name
	seen.erase(x); seen.append(x); t().seen_ar = seen; t().argued = int(t().day); t().quarrel = q
static func fits(x: String) -> bool:
	if not Db.t.council.has(x): return false
	var d: Dictionary = Db.t.council[x]; return acting(d.a) and acting(d.b) and t().bodies >= d.when.get("bodies", 0) and Game.res("medicine") >= d.when.get("med", 0) and (not d.when.has("rival") or not t().rivals.is_empty())
static func can_back(q: Dictionary, i: int) -> bool: ## is there enough in the stores for it
	var r: Dictionary = Db.t.council[q.id][["opt_a", "opt_b"][i]].fx.get("res", {}); return not r.keys().any(func(k): return r[k] < 0 and Game.res(k) < -r[k])
static func settle(q: Dictionary, i: int, yours := true) -> String: ## back one of them. 0 is the first voice
	var o: Dictionary = Db.t.council[q.id][["opt_a", "opt_b"][i]]; t().erase("quarrel"); var ids: Array = [q.a, q.b]; var won := seat_of(TownEvents.who(ids[i])); var lost := seat_of(TownEvents.who(ids[1 - i])); var A := TownEvents.who(ids[i]); var B := TownEvents.who(ids[1 - i])
	if yours: trust(won, 9); trust(lost, -10)
	else: trust(won, -3); trust(lost, -8)
	var k := str(int(A.id)); B.bond[k] = clampi(int(B.bond.get(k, 0)) - 1, -5, 5)
	if not t().has("later"): t().later = []
	if o.has("later"): t().later.append({"day": int(t().day) + int(o.later.days), "id": q.id, "opt": i, "c": q, "f": fit(A, won) if won != "" else 1.0})
	var f: Dictionary = o.fx; if not yours: f = f.duplicate(true); f.log = "Nobody settled it, so %s settled it by being louder. " % A.name.split(" ")[0] + String(f.log)
	var line := TownEvents._fx(f, q); Game.save(); return line
static func _after() -> void: ## how it turned out
	for l in t().get("later", []).duplicate():
		if int(l.day) > int(t().day): continue
		t().later.erase(l); if not good(l.c): continue
		var o: Dictionary = Db.t.council[l.id][["opt_a", "opt_b"][int(l.opt)]].later; var ok: bool = Game.rng.randf() < float(o.p) + (float(l.f) - 1.0) * 0.25; var line := TownEvents._fx(o.win if ok else o.lose, l.c); var w: Variant = l.c.b if int(l.opt) == 1 else l.c.a; t().acts.append({"a": w, "log": line, "title": "%s, a few days on" % Db.t.council[l.id].title})
		if ok: trust(seat_of(TownEvents.who(w)), 4)
		else: trust(seat_of(TownEvents.who(l.c.a if int(l.opt) == 1 else l.c.b)), 3)
static func leave() -> void: ## the day ended and nobody chose
	var q := quarrel(); if q.is_empty(): t().erase("quarrel"); return
	settle(q, 0 if Game.rng.randf() * (fit(TownEvents.who(q.a), Db.t.council[q.id].a) + fit(TownEvents.who(q.b), Db.t.council[q.id].b)) < fit(TownEvents.who(q.a), Db.t.council[q.id].a) else 1, false)
