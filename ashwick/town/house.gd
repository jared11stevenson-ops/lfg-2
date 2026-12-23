class_name House
## The player's own house: raised from a ruin, furnished, hung with trophies, visited, shared (data/house.json).
static func h() -> Dictionary: return Game.s.town.house
static func d() -> Dictionary: return Db.t.house
static func lv() -> int: return int(h().lv)
static func can_raise() -> bool: return lv() < 3 and Game.can(d().levels[lv() + 1].cost)
static func raise_() -> bool:
	if not can_raise(): return false
	Game.pay(d().levels[lv() + 1].cost); h().lv = lv() + 1; TownSim.log_("Your house: %s." % d().levels[lv()].name.to_lower()); TownSim.mood(2); Game.save(); return true
static func hooks() -> int: return int(d().levels[lv()].hooks)
static func place(k: String) -> bool: ## buy it the first time, swap it freely after
	var i: Dictionary = d().items[k]; if lv() < int(d().slots[i.slot]): return false
	if not k in h().owned:
		if not Game.can(i.cost): return false
		Game.pay(i.cost); h().owned.append(k)
	h().items[i.slot] = k; Game.save(); return true
static func hang(k: String) -> void:
	if k in h().trophies: h().trophies.erase(k)
	elif h().trophies.size() < hooks() and Game.s.stats.get("slain", {}).has(k): h().trophies.append(k)
	Game.save()
static func show(it: Dictionary) -> void: ## armor on the stand comes out of the pack, and goes back when it is taken down
	if not h().stand.is_empty(): Game.s.inv.append(h().stand); h().stand = {}
	if not it.is_empty() and it in Game.s.inv: Game.s.inv.erase(it); h().stand = it
	Game.save()
static func bonus() -> Array: ## a list of [stats, share]
	if not Game.s.has("town") or not Game.s.town.has("house") or lv() == 0: return []
	var o := []; for s in h().items: if d().items.has(h().items[s]): o.append([d().items[h().items[s]].stats, 1.0])
	for k in h().trophies: if d().trophies.has(k): o.append([d().trophies[k][0], 1.0])
	if lv() >= 2 and not h().stand.is_empty(): for k in h().stand.traits: if Db.t.traits.has(k): o.append([{Db.t.traits[k].stat: h().stand.traits[k]}, 0.5])
	if not spouse().is_empty(): o.append([{"hp": 0.05, "regen": 0.8}, 1.0])
	if int(h().get("grief", 0)) > 0: o.append([{"dmg": -0.06}, 1.0])
	return o
# --- people
static func spouse() -> Dictionary: ## empty if there is nobody, or nobody any more
	for v in TownSim.ppl(): if v.id is int and v.id == int(h().spouse): return v
	return {}
static func close(v: Dictionary) -> float: return v.get("close", 0.0)
static func warm(v: Dictionary, n: float) -> void: v.close = clampf(close(v) + n * (0.5 if v.flaw in ["bitter", "paranoid", "proud"] else 1.0), 0, 100)
static func word(v: Dictionary) -> String: var c := close(v); return "Married to you" if not spouse().is_empty() and spouse().id == v.id else ("Devoted to you" if c >= 80 else ("A close friend" if c >= 50 else ("Friendly" if c >= 20 else "Barely knows you")))
const GIFT := {"cloth": 3, "gold": 6}
static func gave() -> bool: return int(h().get("gift", 0)) == int(Game.s.town.day)
static func gift(v: Dictionary) -> bool:
	if gave() or not Game.can(GIFT): return false
	Game.pay(GIFT); h().gift = int(Game.s.town.day); warm(v, 12); v.sanity = minf(100, v.sanity + 6); Game.save(); return true
static func can_wed(v: Dictionary) -> String:
	if not spouse().is_empty(): return "You are married"
	if close(v) < 80: return "You are not close enough yet"
	return "" if lv() >= 2 else "You need a proper house first"
static func wed(v: Dictionary) -> bool:
	if can_wed(v) != "": return false
	h().spouse = v.id; h().grief = 0; v.sanity = 100.0; v.close = 100.0; for o in TownSim.ppl(): o.sanity = minf(100, o.sanity + 8); o.fear = maxf(0, o.fear - 15)
	TownSim.log_("You and %s were married. The bell was rung on purpose, for once." % v.name); TownSim.mood(8); Game.save(); return true
static func lost(v: Dictionary) -> void: if int(h().spouse) == int(v.id) and int(v.id) != 0: h().spouse = 0; h().grief = 4; TownSim.log_("You sat up all night in the house. Nobody came to the door.", true)
static func day() -> void:
	h().guest = 0; h().grief = maxi(0, int(h().get("grief", 0)) - 1); if int(h().spouse) != 0 and spouse().is_empty(): h().spouse = 0
	if lv() == 0: return
	var s := spouse(); if not s.is_empty(): s.sanity = minf(100, s.sanity + 4); warm(s, 1); if Game.rng.randf() < 0.3: TownSim.log_(TownSim.pick(d().spouse).format({"a": s.name}))
	var L: Array = TownSim.ppl().filter(func(v): return close(v) >= 30 and (s.is_empty() or v.id != s.id)); if L.is_empty() or Game.rng.randf() > 0.3 + 0.1 * lv(): return
	var g: Dictionary = TownSim.pick(L); var q: Array = TownSim.pick(d().visits); h().guest = g.id; for k in q[1]: Game.add(k, int(q[1][k]))
	TownSim.log_(q[0].format({"a": g.name})); warm(g, 4); g.sanity = minf(100, g.sanity + 6)
