class_name TownEvents
## Daily events with choices (data/town_events.json), what people say (barks.json) and their effects on the town.
static func t() -> Dictionary: return Game.s.town
static func who(id: Variant) -> Dictionary:
	for v in TownSim.ppl(): if id != null and int(v.id) == int(id): return v
	return {}
static func fits(e: Dictionary) -> Dictionary: ## the cast for this event, or {} when it cannot happen today
	var w: Dictionary = e.when; var P := TownSim.ppl(); var S: float = t().sanity
	if P.size() < int(w.get("pop", 2)) or S >= w.get("mood_lt", 999) or S <= w.get("mood_gt", -1) or t().day < w.get("day", 0) or t().bodies < w.get("bodies", 0) or Game.res("iron") < w.get("iron", 0) or Game.res("food") >= w.get("food_lt", 1e9) or Game.res("water") >= w.get("water_lt", 1e9): return {}
	if w.has("drums") and TownSim.nights() < 0 or w.has("worn") and not t().defs.values().any(func(d): return d.hp < 0.8) or w.has("scared") and P.reduce(func(q, v): return q + v.fear, 0.0) < 42 * P.size(): return {}
	if w.has("cult") and not t().cult.on or w.has("build") and TownSim.lvl(w.build) == 0: return {}
	var c := {}
	if w.has("rival"):
		var R: Array = t().rivals.filter(func(r): return r.grudge >= w.get("grudge_gt", -1) and r.grudge < w.get("grudge_lt", 999)); if R.is_empty(): return {}
		c.r = TownSim.pick(R).name
	var A: Array = P.filter(func(v): return (not w.has("flaw") or v.flaw == w.flaw) and (not w.has("sick") or v.sick) and (not w.has("low") or v.sanity < 32) and (not w.has("tired") or v.tired > 66) and (not w.has("cult") or v.cult))
	if w.has("bond"): A = A.filter(func(v): return P.any(func(o): return o.id != v.id and v.bond.get(str(int(o.id)), 0) >= w.bond))
	if A.is_empty(): return {}
	var a: Dictionary = TownSim.pick(A); var B: Array = P.filter(func(v): return v.id != a.id and (not w.has("bond") or a.bond.get(str(int(v.id)), 0) >= w.bond)); if B.is_empty(): return {}
	c.a = a.id; c.b = TownSim.pick(B).id; return c
static func roll() -> void: ## at most one a day, and never one of the last eight
	var seen: Array = t().get("seen_ev", []); t().erase("pending"); if Game.rng.randf() > 0.8: return
	var ks: Array = Db.t.town_events.keys().filter(func(k): return not k in seen); ks.shuffle()
	for k in ks:
		var c := fits(Db.t.town_events[k]); if c.is_empty(): continue
		c.id = k; t().pending = c; seen.append(k); if seen.size() > 8: seen.pop_front()
		t().seen_ev = seen; return
static func rival(c: Dictionary) -> Dictionary:
	for r in t().rivals: if r.name == c.get("r", ""): return r
	return {}
static func valid(c: Dictionary) -> bool: return Db.t.town_events.has(c.get("id", "")) and not who(c.get("a")).is_empty() and not who(c.get("b")).is_empty() and (not c.has("r") or not rival(c).is_empty())
static func fill(s: String, c: Dictionary) -> String:
	var r := rival(c); return s.format({"a": who(c.a).get("name", "Someone"), "b": who(c.b).get("name", "someone"), "r": r.get("name", ""), "l": r.leader.name if r.has("leader") else ""})
static func choose(c: Dictionary, i: int) -> String: ## applies an option and returns the line for the log
	var o: Dictionary = Db.t.town_events[c.id].opts[i]; t().erase("pending"); if not Game.can(o.need): return ""
	var msg := _fx(o.fx, c); Game.save(); return msg
static func _fx(f: Dictionary, c: Dictionary) -> String:
	var a := who(c.a); var b := who(c.b); var r := rival(c); var line: String = fill(f.get("log", ""), c)
	for k in f.get("res", {}): Game.add(k, int(f.res[k]))
	TownSim.mood(f.get("mood", 0.0))
	for p in [["a", a], ["b", b]]:
		var d: Dictionary = f.get(p[0], {}); var v: Dictionary = p[1]; if d.is_empty() or v.is_empty(): continue
		v.sanity = clampf(v.sanity + d.get("sanity", 0), 0, 100); v.health = minf(100, v.health + d.get("health", 0)); if d.has("cure"): v.sick = false
		v.tired = clampf(v.tired + d.get("tired", 0), 0, 100); if d.has("guard"): TownSim.learn(v, "guard", d.guard)
	if f.has("bond"): for q in [[a, b], [b, a]]: var k := str(int(q[1].id)); q[0].bond[k] = clampi(int(q[0].bond.get(k, 0)) + int(f.bond), -5, 5)
	if f.has("job"): a.job = f.job
	if f.has("bodies"): t().bodies = maxi(0, int(t().bodies) + int(f.bodies))
	if f.has("safe"): t().safe_bonus = t().get("safe_bonus", 0) + f.safe
	if f.has("fear"): TownSim.scare(f.fear)
	if f.has("rest"): for v in TownSim.ppl(): v.tired = maxf(0, v.tired - f.rest)
	if f.has("mend"): for k in t().defs: t().defs[k].hp = minf(1.0, t().defs[k].hp + f.mend)
	if f.has("siege"): TownSim.call_siege("", 1)
	if f.has("nosiege"): t().siege = false; t().siege_day = 0; t().quiet = int(t().day) + 6
	if f.has("grudge") and not r.is_empty(): r.grudge = clampf(r.grudge + f.grudge, 0, 100)
	if f.has("cult") and not t().cult.on and Game.rng.randf() < f.cult: TownSim._seed_cult(a)
	if f.has("cultp"): t().cult.power = clampf(t().cult.power + f.cultp, 0, 100)
	if f.has("found"): t().cult.found = true
	if f.has("lore"): var l := Game.unlock_lore(f.lore); if l != "": line += " (Codex: %s)" % Db.t.lore[l].name
	if f.has("item"): var it := Game.make_item(int(Game.hero().level), Game.roll_rarity(0.4, int(f.item)), Game.s.cls); Game.give(it); line += " (%s)" % it.name
	for i in int(f.get("recruit", 0)): var v := TownSim.make(); TownSim.ppl().append(v); line += " %s, %s." % [v.name, Db.t.survivor_skills[v.skill].name.to_lower()]
	if line != "": TownSim.log_(line, f.get("mood", 0) < 0 and not f.has("chance"))
	if f.has("reveal") and not a.known: TownSim.reveal(a)
	if f.has("rogue") and not a.has("soul"): TownSim.go_rogue(a, 35, true)
	if f.has("leave") and not a.has("soul"): TownSim.ppl().erase(a)
	if f.has("kill") and not a.has("soul"): TownSim.kill(a, "was dragged out by the neighbours.")
	for v in [a, b]: if v in TownSim.ppl() and v.health <= 0: TownSim.kill(v, "did not last the night.")
	if f.has("chance"): line = (line + " " + _fx(f.win if Game.rng.randf() < f.chance else f.lose, c)).strip_edges()
	if f.has("rogue") and line == "": line = "They were gone before the lamps were lit."
	TownSim.level(); return line
# --- talking
static func bark(v: Dictionary) -> String:
	var own := Souls.gossip(); if own == "" and v.has("soul"): own = Souls.bark(v)
	if own != "": return own
	var B: Dictionary = Db.t.barks; var ks := []; var st := Leaders.seat_of(v); if st != "" and Game.rng.randf() < 0.45: return Leaders.way(st, v).say
	if v.cult: ks.append("cult")
	if v.sick: ks.append("sick")
	if v.hunger < 45: ks.append("hungry")
	if v.tired > 70: ks.append("tired")
	if v.fear > 60: ks.append("scared")
	if v.job == "idle": ks.append("idle")
	if t().bodies > 0: ks.append("grief")
	if B.has(v.flaw): ks.append(v.flaw)
	var m: float = minf(v.sanity, t().sanity + 12); ks.append("high" if m > 66 else ("mid" if m > 35 else "low")); ks.append(ks.back())
	var L: Array = B[ks.pick_random()]; return L.pick_random()
static func talk(v: Dictionary) -> String: ## a word from you steadies someone, once a day
	var s := bark(v); if int(v.get("spoke", 0)) != int(t().day): v.spoke = int(t().day); House.warm(v, 3); v.sanity = minf(100, v.sanity + 5); TownSim.mood(0.4); if v.sanity > 60 and not v.known and Game.rng.randf() < 0.06: TownSim.reveal(v)
	return s
