class_name Promises
## What survivors ask of you (data/quests.json). A promise is a place in a forest, a fight and a choice; the choice leaves its asker with a gift for good. See world/quest.gd for the forest half.
const DAYS := 6; const MOST := 2
static func t() -> Dictionary: return Game.s.town
static func L() -> Array: return t().quests
static func d(q: Dictionary) -> Dictionary: return Db.t.quests[q.id]
static func who(q: Dictionary) -> Dictionary:
	for v in TownSim.ppl(): if int(v.id) == int(q.who): return v
	return {}
static func of(v: Dictionary) -> Dictionary: ## what this person is waiting on
	for q in L(): if int(q.who) == int(v.id): return q
	return {}
static func on() -> Array: return L().filter(func(q): return q.on)
static func left(q: Dictionary) -> int: return int(q.due) - int(t().day)
static func fill(s: String, q: Dictionary) -> String: var v := who(q); return s.format({"a": v.name.split(" ")[0] if not v.is_empty() else q.get("an", "They"), "o": q.o})
# --- gifts
static func gift(v: Dictionary) -> Dictionary:
	if not v.has("gift"): return {}
	var q: Dictionary = Db.t.quests.get(v.gift[0], {}); return q.ends[int(v.gift[1])].gift if not q.is_empty() else {}
static func gift_text(v: Dictionary) -> String: var g := gift(v); return "%s. %s" % [g.name, g.desc.format({"a": v.name.split(" ")[0]})]
static func blend(a: Dictionary, v: Dictionary) -> Dictionary: ## a companion's own help, and what they were given on top
	var r: Dictionary = gift(v).get("road", {}); if r.is_empty(): return a
	var o := a.duplicate()
	for k in r:
		if k in ["m", "hp", "time"]: o[k] = o.get(k, 0.0) + r[k]
		elif k == "every": o[k] = minf(o.get(k, 99.0), r[k])
		else: o[k] = maxf(o.get(k, 0.0), r[k])
	return o
static func bonus() -> Array: ## the hero's share, while the giver lives
	var o := []; for v in TownSim.ppl(): if v.has("gift") and gift(v).has("hero"): o.append(gift(v).hero)
	return o
static func safety() -> float:
	var o := 0.0; for v in TownSim.ppl(): if v.has("gift"): o += gift(v).get("safety", 0.0)
	return o
# --- asking
static func can_ask(v: Dictionary) -> bool: return not v.has("gift") and not v.has("asked") and not v.cult and of(v).is_empty() and int(t().day) - int(v.get("since", 1)) >= 2 and (House.close(v) >= 20 or int(t().day) - int(v.get("since", 1)) >= 5)
static func roll(force := false) -> Dictionary: ## somebody works up the nerve
	if L().size() >= MOST or not force and (int(t().day) < 3 or Game.rng.randf() > 0.4): return {}
	var ids: Array = Db.t.quests.keys().filter(func(k): return not k in t().quested); var P := TownSim.ppl().filter(can_ask); if ids.is_empty() or P.is_empty(): return {}
	P.sort_custom(func(a, b): return House.close(a) > House.close(b)); var v: Dictionary = P[Game.rng.randi() % mini(3, P.size())]; var id: String = TownSim.pick(ids); var B: Array = Db.t.biomes.keys().filter(func(k): return t().level >= Db.t.biomes[k].town); var n: Dictionary = Db.t.names
	var first: String = TownSim.pick(n.first); while v.name.begins_with(first): first = TownSim.pick(n.first)
	var q := {"id": id, "who": v.id, "an": v.name.split(" ")[0], "o": first, "biome": TownSim.pick(B), "due": int(t().day) + 3, "on": false}; L().append(q); t().quested.append(id); v.asked = true; TownSim.log_("%s has something to ask you, and has been standing in the square working up to it." % v.name); return q
static func accept(q: Dictionary) -> void: q.on = true; q.due = int(t().day) + DAYS; var v := who(q); House.warm(v, 6); v.sanity = minf(100, v.sanity + 8); Game.save()
static func refuse(q: Dictionary) -> String: ## no is an answer too. It is remembered
	var v := who(q); L().erase(q); if v.is_empty(): return ""
	v.close = maxf(0, House.close(v) - 15); v.sanity = maxf(0, v.sanity - 12); var m := "%s nods for too long, and goes back to work." % v.name
	if Game.rng.randf() < 0.35: return _alone(v, q)
	Game.save(); return m
static func fail(q: Dictionary, why: String) -> String: ## a promise broken
	L().erase(q); var v := who(q); if v.is_empty(): return ""
	v.close = maxf(0, House.close(v) - 30); v.sanity = maxf(0, v.sanity - 22); TownSim.mood(-2)
	if why == "late" and Game.rng.randf() < 0.55: return _alone(v, q)
	v.flaw = "bitter" if Db.t.flaws.has("bitter") else v.flaw; var m: String = "%s %s, and has not forgiven you. Something in them has set hard: they are bitter now." % [v.name, "waited for you to keep your promise" if why == "late" else "saw it go wrong out there"]; TownSim.log_(m, true); Game.save(); return m
static func _alone(v: Dictionary, q: Dictionary) -> String: ## they go by themselves
	var x := Game.rng.randf(); var m := ""; q.an = v.name.split(" ")[0]
	if x < 0.3 and TownSim.ppl().size() > 4: m = "%s went out alone to do what they asked you to do." % v.name; TownSim.kill(v, "went out alone to do what they had asked of you. The gate brought back a coat.")
	elif x < 0.75: v.hurt = 3; v.health = minf(v.health, 40); v.fear = minf(100, v.fear + 30); m = "%s went alone, and came back hurt with nothing to show for it." % v.name; TownSim.log_(m, true)
	else: v.flaw = "coward" if Db.t.flaws.has("coward") else v.flaw; m = "%s went alone, got as far as the first trees, and will not talk about it. They are not brave any more." % v.name; TownSim.log_(m, true)
	Game.save(); return m
static func keep(q: Dictionary, i: int) -> void: ## a promise kept, and which way it ended
	L().erase(q); var v := who(q); if v.is_empty(): return
	v.gift = [q.id, i]; House.warm(v, 25); v.sanity = minf(100, v.sanity + 20); v.fear = maxf(0, v.fear - 30); var g := gift(v); if g.has("grudge"): for r in t().rivals: r.grudge = clampf(r.grudge + g.grudge, 0, 100)
	Game.s.stats.kept = Game.s.stats.get("kept", 0) + 1; TownSim.log_("You kept your promise to %s. %s" % [v.name, gift_text(v)]); Game.save()
static func day() -> void:
	for q in L().duplicate():
		if who(q).is_empty(): L().erase(q)
		elif left(q) < 0 and q.on: fail(q, "late")
		elif left(q) < 0: L().erase(q); TownSim.log_("%s stopped waiting for you to ask what was wrong." % q.an, true); var v := who(q); v.close = maxf(0, House.close(v) - 8)
	for v in TownSim.ppl():
		if not v.has("gift"): continue
		var g := gift(v); for k in g.get("day", {}): Game.add(k, int(g.day[k]))
		if g.has("mood"): TownSim.mood(g.mood)
	roll()
