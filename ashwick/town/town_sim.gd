class_name TownSim
## Pure town simulation on Game.s.town. One call to end_day() per forest run.
static func fresh() -> Dictionary: return {"day": 1, "level": 1, "sanity": 70.0, "bodies": 0, "survivors": [], "buildings": {"well": 1, "farm": 1}, "cult": {"on": false, "power": 0.0, "found": false}, "rivals": [], "log": [], "siege": false, "mourn": 0, "seeded": false, "won": 0, "siege_day": 0, "last_siege": 0, "by": "", "defs": {}, "duties": [], "hours": 3, "ration": 1, "pace": 1, "teach": {}, "mate": 0, "beast": 0, "beasts": [], "quests": [], "quested": [], "wagon": 0, "leaders": {}, "acts": [], "later": [], "met": [], "graves": [], "queue": [], "thing": {}, "toll": 0.0, "night_day": 4, "flags": {}, "way": {}, "house": {"lv": 0, "items": {}, "owned": [], "trophies": [], "stand": {}, "spouse": 0, "guest": 0}}
static func t() -> Dictionary: return Game.s.town
static func lvl(b: String) -> int: return int(Game.s.town.buildings.get(b, 0)) if Game.s.has("town") else 0
static func ppl() -> Array: return t().survivors
static func start() -> void:
	if t().seeded: return
	t().seeded = true
	for k in ["farmer", "hunter", "carpenter"]: ppl().append(make(k))
	ppl()[0].job = "farmer"; ppl()[1].job = "hunter"; ppl()[2].job = "water"; TownWork.roll()
static func pick(a: Array) -> Variant: return a[Game.rng.randi() % a.size()]
static func make(skill := "") -> Dictionary:
	var n: Dictionary = Db.t.names; if skill == "": skill = pick(Db.t.survivor_skills.keys())
	return {"id": Game._uid(), "name": "%s %s" % [pick(n.first), pick(n.last)], "skill": skill, "flaw": pick(Db.t.flaws.keys()), "secret": pick(Db.t.secrets.keys()), "known": false, "job": "idle", "hunger": 100.0, "thirst": 100.0, "health": 100.0, "sanity": 65.0 + Game.rng.randf() * 20.0, "sick": false, "cult": false, "bond": {}, "look": Game.rng.randi() % 4, "tint": Game.rng.randf(), "since": int(t().day) if Game.s.has("town") else 1, "tired": 20.0, "fear": 10.0, "craft": {}, "shift": "day", "post": ""}
static func add_survivor(v := {}) -> Dictionary:
	if v.is_empty(): v = make()
	ppl().append(v); log_("%s came in from the forest. %s, %s." % [v.name, Db.t.survivor_skills[v.skill].name, Db.t.flaws[v.flaw].name.to_lower()]); level(); return v
static func log_(m: String, bad := false) -> void: t().log.push_front([int(t().day), m, bad]); if t().log.size() > 60: t().log.resize(60)
static func flaw(v: Dictionary, k: String) -> float: return Db.t.flaws.get(v.flaw, {}).get(k, 0.0)
static func work(v: Dictionary, job: String) -> float: ## output of one worker
	if v.job != job or v.shift == "rest" or v.has("away") or v.has("hurt"): return 0.0
	var sk: Dictionary = Db.t.survivor_skills.get(v.skill, {}); var m: float = sk.get("mult", 1.0) if sk.get("job", "") == job else 0.7
	m *= 1.0 + flaw(v, "work"); m *= 0.5 if v.sick else 1.0; m *= clampf(v.sanity / 60.0, 0.4, 1.1); if t().sanity < 50: m *= 0.8
	m *= (1.0 + 0.12 * rank(v, job)) * [0.7, 1.0, 1.25][int(t().pace)] * (0.75 if v.shift == "night" else 1.0) * (0.65 if v.tired > 70 else 1.0) * (0.8 if v.fear > 70 else 1.0)
	return maxf(m, 0.1)
const RANKS := ["Novice", "Able", "Skilled", "Master"]; const RANK_DAYS := [0, 5, 13, 26]
static func rank(v: Dictionary, job: String) -> int: var d: float = v.craft.get(job, 0.0); return 3 if d >= 26 else (2 if d >= 13 else (1 if d >= 5 else 0))
static func learn(v: Dictionary, job: String, n: float) -> void: ## days of practice
	if job == "idle": return
	var r := rank(v, job); v.craft[job] = v.craft.get(job, 0.0) + n; if rank(v, job) > r: log_("%s is %s %s %s now." % [v.name, "an" if rank(v, job) == 1 else "a", RANKS[rank(v, job)].to_lower(), Db.t.jobs[job].name.to_lower()])
static func crew(job: String) -> float:
	var o := 0.0
	for v in ppl(): o += work(v, job)
	return o
static func beds() -> int: return [4, 10, 16, 24][lvl("bunkhouse")]
static func safety() -> float:
	var o: float = 10 + [0, 15, 30, 50][lvl("walls")] + [0, 8, 14, 22][lvl("watchtower")] + crew("guard") * 7 + t().get("safe_bonus", 0) + Promises.safety() + Leaders.n("safe")
	for v in ppl(): o += flaw(v, "safety") + (2.5 if v.shift == "night" else 0.0)
	return clampf(o, 0, 100)
static func food_need() -> float:
	var o := 0.0; for v in ppl(): o += 2.0 + flaw(v, "food")
	return o * [0.65, 1.0, 1.35][int(t().ration)] * (1.0 - 0.1 * lvl("kitchen")) * (1.0 - minf(0.2, crew("cook") * 0.08)) * maxf(0.6, 1.0 + Leaders.n("need"))
static func water_need() -> float: return ppl().size() * 2.0
static func food_make() -> float: return (crew("farmer") * [2.0, 6.0, 9.0, 13.0][lvl("farm")] + crew("hunter") * 5.0) * (1.0 + Leaders.n("food"))
static func water_make() -> float: var i := lvl("well"); return ([0.0, 8.0, 14.0, 22.0][i] + crew("water") * [4.0, 8.0, 11.0, 14.0][i]) * (1.0 + Leaders.n("water"))
static func cost(b: String) -> Dictionary:
	var d: Dictionary = Db.t.buildings[b]
	var m := pow(1.9, lvl(b))
	var o := {}
	for k in d.cost: o[k] = ceili(d.cost[k] * m * (1.0 - minf(0.3, crew("crafter") * 0.06)) * maxf(0.7, 1.0 + Leaders.n("cost")))
	return o
static func can_build(b: String) -> String:
	var d: Dictionary = Db.t.buildings[b]
	if lvl(b) >= 3: return "Fully upgraded"
	if t().level < d.town: return "Needs town level %d" % d.town
	return "" if Game.can(cost(b)) else "Not enough resources"
static func build(b: String) -> bool:
	if can_build(b) != "": return false
	Game.pay(cost(b)); t().buildings[b] = lvl(b) + 1; log_("%s %s." % [Db.t.buildings[b].name, "raised" if lvl(b) == 1 else "improved to level %d" % lvl(b)]); Game.gain_xp(60 * lvl(b)); level(); Game.save(); return true
static func score() -> int:
	var o: int = ppl().size() * 2
	for b in t().buildings: o += int(t().buildings[b]) * 2
	return o
static func need(l: int) -> int: return [0, 0, 18, 32, 48, 66, 88, 112, 140, 175, 215][mini(l, 10)]
static func level() -> void:
	while t().level < 10 and score() >= need(int(t().level) + 1): t().level += 1; log_("Ashwick has grown. Town level %d." % t().level); Game.gain_xp(150 * t().level)
static func mood(d: float) -> void: t().sanity = clampf(t().sanity + d, 0, 100)
static func kill(v: Dictionary, why: String) -> void:
	if not v in ppl(): return
	if v.get("soul", "") == "osie": Souls.silence(v); return # nobody in this town will let a child die
	ppl().erase(v); Souls.lost(v, why); House.lost(v); scare(6); t().bodies += 1; t().mourn += 1; log_("%s %s" % [v.name, why], true); mood(-5)
	for o in ppl(): if o.bond.get(str(int(v.id)), 0) > 2: o.sanity -= 15
static func scare(n: float) -> void: for v in ppl(): v.fear = clampf(v.fear + n, 0, 100)
# --- the field before the wall. Slots are "column,row" (9 by 3, row 0 nearest the wall); wall posts are "w0" to "w4".
static func def_cap() -> int: return 4 + 3 * lvl("walls") + int(t().level) / 2
static func wall_posts() -> int: return 2 + lvl("walls")
static func def_at(k: String) -> Dictionary: return t().defs.get(k, {})
static func def_cost(kind: String, lv: int) -> Dictionary:
	var o := {}
	for k in Db.t.defenses[kind].cost: o[k] = ceili(Db.t.defenses[kind].cost[k] * [1.0, 1.4, 2.0][lv])
	return o
static func mend_cost(k: String) -> Dictionary:
	var d := def_at(k); var o := {}
	for q in Db.t.defenses[d.k].cost: o[q] = maxi(1, ceili(Db.t.defenses[d.k].cost[q] * 0.7 * (1.0 - d.hp)))
	return o
static func def_why(k: String, kind: String) -> String: ## why it cannot be built or raised here, or ""
	var d := def_at(k); var lv: int = int(d.lv) if not d.is_empty() else 0
	if d.is_empty() and t().defs.size() >= def_cap(): return "No more room. Better walls let you hold more ground"
	if lv >= 3: return "As good as it gets"
	if t().level < Db.t.defenses[kind].town: return "Needs town level %d" % Db.t.defenses[kind].town
	return "" if Game.can(def_cost(kind, lv)) else "Not enough resources"
static func def_build(k: String, kind: String) -> bool:
	if def_why(k, kind) != "": return false
	var d := def_at(k); Game.pay(def_cost(kind, int(d.lv) if not d.is_empty() else 0))
	if d.is_empty(): t().defs[k] = {"k": kind, "lv": 1, "hp": 1.0}
	else: d.lv += 1; d.hp = 1.0
	Game.save(); return true
static func def_mend(k: String) -> bool:
	var d := def_at(k); if d.is_empty() or d.hp >= 1 or not Game.pay(mend_cost(k)): return false
	d.hp = 1.0; Game.save(); return true
static func def_clear(k: String) -> void: ## take it down for half the material
	var d := def_at(k); if d.is_empty(): return
	for q in Db.t.defenses[d.k].cost: Game.add(q, int(Db.t.defenses[d.k].cost[q] * 0.5 * d.hp))
	t().defs.erase(k); var v := posted(k); if not v.is_empty(): v.post = ""
	Game.save()
static func posted(k: String) -> Dictionary: ## who stands there
	for v in ppl(): if v.post == k: return v
	return {}
static func station(v: Dictionary, k: String) -> void:
	var o := posted(k); if not o.is_empty() and k != "": o.post = ""
	v.post = k; Game.save()
static func grit(v: Dictionary) -> float: ## how well somebody holds a post
	var sk: Dictionary = Db.t.survivor_skills.get(v.skill, {}); return clampf((sk.get("mult", 1.0) if sk.get("job", "") in ["guard", "hunter"] else 0.8) * (1.0 + 0.15 * rank(v, "guard")) * (0.6 if v.sick else 1.0) * (0.75 if v.tired > 70 else 1.0) * (0.45 if v.fear > 70 else 1.0) * (0.6 if v.flaw == "coward" else 1.0), 0.2, 2.6)
static func siege_plan() -> Dictionary: ## grows with every siege held, so a young town is not asked to beat an old one's enemies
	var n := int(t().won); return {"want": mini(105 + 22 * n, 230), "time": 75.0 if n == 0 else (90.0 if n < 3 else 105.0), "rate": minf(10 + 4 * n, 46), "elite": maxi(150, 260 - 25 * n)}
static func nights() -> int: return int(t().siege_day) - int(t().day) if int(t().siege_day) > 0 else -1
static func call_siege(by: String, in_days: int) -> void:
	var d := int(t().day) + in_days; if t().siege or int(t().siege_day) > 0 and int(t().siege_day) <= d: return
	t().siege_day = d; t().by = by
# --- the day
static func end_day(run := {}) -> Array: ## returns the headlines
	var n0: int = t().log.size(); var first = t().log[0] if n0 > 0 else null; TownWork.close(); Leaders.leave(); t().day += 1; var P := ppl()
	if lvl("farm") > 0 and crew("farmer") > 0 and Game.res("seeds") > 0: Game.add("seeds", -mini(Game.res("seeds"), 1 + int(crew("farmer")))); Game.add("food", int(food_make()))
	else: Game.add("food", int(food_make() * 0.55)); if crew("farmer") > 0: log_("No seed left to sow. The farm is thin.", true)
	Game.add("water", int(water_make())); Game.add("medicine", int(crew("crafter") * 0.7) if lvl("workshop") > 0 else 0)
	if crew("scout") > 0: Game.add(pick(["wood", "cloth", "iron", "herbs"]), int(4 * crew("scout")))
	var fn := food_need(); var wn := water_need(); var ff := clampf(Game.res("food") / maxf(fn, 1), 0, 1); var wf := clampf(Game.res("water") / maxf(wn, 1), 0, 1)
	Game.add("food", -ceili(fn * ff)); Game.add("water", -ceili(wn * wf))
	if ff < 0.98: log_("Not enough food. Bowls came back clean and early.", true); mood(-16 * (1 - ff))
	if wf < 0.98: log_("Not enough water.", true); mood(-18 * (1 - wf))
	if crew("brewer") > 0: Game.add("food", -2)
	mood([-4.0, 0.0, 2.5][int(t().ration)] if ff >= 0.98 else 0.0); mood([1.5, 0.0, -2.5][int(t().pace)]); _labour()
	# town sanity
	var up: float = [0, 3, 5, 8][lvl("chapel")] * minf(1.5, 0.5 + crew("preacher") * 0.5) + [0, 3, 5, 8][lvl("tavern")] * minf(1.5, 0.5 + crew("brewer") * 0.5) + [0, 2, 4, 6][lvl("stage")] * minf(1.6, 0.4 + crew("musician") * 0.6) + (1.5 if ff >= 1 and lvl("kitchen") > 0 else 0.0)
	var bury := mini(int(t().bodies), [0, 2, 4, 8][lvl("graveyard")] + int(crew("gravedigger")) + int(Leaders.n("bury"))); t().bodies -= bury
	if bury > 0: log_("%d laid to rest. The bell was not rung." % bury); mood(bury * 1.5)
	var down: float = t().bodies * 2.0 + minf(7.0, maxf(0, P.size() - beds()) * 0.45) + 2.0 + P.size() * 0.12
	if t().bodies > 0: log_("%d unburied. People step around them." % t().bodies, true)
	if P.size() > beds(): log_("%d sleep in the street." % (P.size() - beds()), true)
	var fl := 0.0
	for v in P: fl -= flaw(v, "town")
	down += minf(fl, 5.0)
	if t().cult.on: t().cult.power = minf(100, t().cult.power + 4 + 3 * P.filter(func(v): return v.cult).size() - crew("preacher") * 3); down += 1.5 + t().cult.power * 0.05
	up *= clampf(1.45 - t().sanity / 100.0, 0.35, 1.2) # comfort fades, grief does not
	mood(up - down + Leaders.n("mood") + run.get("mood", 0.0)); t().mourn = 0
	# people
	var heal: int = [0, 2, 4, 7][lvl("infirmary")] + int(crew("healer") * 2) + int(Leaders.n("heal")); var sick := P.filter(func(v): return v.sick).size()
	for v in P.duplicate():
		v.hunger = clampf(v.hunger + ((25 if t().ration > 0 else -11) if ff >= 1 else -45 * (1 - ff)), 0, 100); v.thirst = clampf(v.thirst + (30 if wf >= 1 else -60 * (1 - wf)), 0, 100)
		v.sanity = clampf(lerpf(v.sanity, t().sanity, 0.25) + flaw(v, "sanity") * 1.5 - (8 if v.hunger < 40 else 0) - (8 if v.thirst < 40 else 0) - (4 if v.sick else 0) + Game.rng.randf_range(-3, 3), 0, 100)
		if v.sick:
			if heal > 0:
				heal -= 1; v.health += 25
				if v.health >= 80 or Game.res("medicine") > 0: v.sick = false; Game.add("medicine", -1)
			else: v.health -= 18
		elif Game.rng.randf() < 0.02 + sick * 0.03 + flaw(v, "sick") * 0.4 + (0.06 if v.hunger < 40 else 0.0): v.sick = true; log_("%s has the cough." % v.name, true)
		else: v.health = minf(100, v.health + 8)
		if v.hunger <= 0 or v.thirst <= 0: v.health -= 35
		if v.health <= 0: kill(v, "died in the night."); continue
		if flaw(v, "steal") > 0 and Game.rng.randf() < 0.3 * clampf(1.0 + Leaders.n("fight"), 0.3, 1.4): Game.add("food", -int(flaw(v, "steal"))); log_("Someone has been in the stores again.", true)
		if not v.known and t().day - v.since >= 3 and Game.rng.randf() < 0.16: reveal(v)
		if P.size() > 1: var o = pick(P); if o.id != v.id: var k := str(int(o.id)); v.bond[k] = clampi(int(v.bond.get(k, 0)) + (1 if Game.rng.randf() < 0.5 + t().sanity * 0.004 else -1), -5, 5)
	Company.day(); House.day(); Promises.day(); Leaders.day(); Souls.day(); _break(); _cult(); _rivals()
	while ppl().size() < 2: log_("A stranger is standing at the gate, as if they had always been there."); ppl().append(make())
	for v in ppl(): v.sanity = clampf(v.sanity, 0, 100); v.health = clampf(v.health, 1, 100)
	t().safe_bonus = 0; var gap := int(t().day) - int(t().last_siege)
	if t().siege_day == 0 and t().day >= 5 and gap >= 5 and t().get("quiet", 0) < t().day and Game.rng.randf() < 0.2 + 0.08 * (gap - 5): call_siege("", 2); log_("Drums, a long way off. The watch says two nights.", true)
	elif t().siege_day > 0 and t().day < t().siege_day: log_("The drums are closer. %s." % ("Tomorrow night" if nights() == 1 else "%d nights" % nights()), true)
	if t().siege_day > 0 and t().day >= t().siege_day: t().siege = true; log_("The drums have stopped. They are coming to the walls tonight.", true)
	TownWork.roll()
	level(); TownEvents.roll(); Game.save(); var out := []
	for l in t().log:
		if l == first and int(l[0]) < int(t().day): break
		if int(l[0]) == int(t().day): out.append(l)
	return out
static func _labour() -> void: ## practice, weariness and nerve
	var over := ppl().size() > beds(); var fix := crew("crafter") * 0.2
	for v in ppl():
		var off: bool = v.job == "idle" or v.shift == "rest"; v.tired = clampf(v.tired + (-34.0 if off else [4.0, 10.0, 19.0][int(t().pace)] + (6.0 if v.shift == "night" else 0.0) - 10.0) + (5.0 if over else 0.0), 0, 100); v.fear = clampf(v.fear - 5 - lvl("chapel") * 1.5, 0, 100)
		if not off: learn(v, v.job, 1.4 if Db.t.survivor_skills.get(v.skill, {}).get("job", "") == v.job else 1.0)
		if v.tired >= 90 and v.shift != "rest": v.was = v.shift; v.shift = "rest"; v.health -= 10; log_("%s fell asleep on their feet. They need a day or two." % v.name, true)
		elif v.shift == "rest" and v.has("was") and v.tired < 25: v.shift = v.was; v.erase("was")
	for k in t().defs: t().defs[k].hp = minf(1.0, t().defs[k].hp + fix)
static func _break() -> void: # 5.3 breakdown ladder
	var S: float = t().sanity; var P := ppl(); if P.size() < 2: return
	if S < 50 and Game.rng.randf() < 0.6:
		var v = pick(P)
		if Game.rng.randf() < 0.5: Game.add("food", -4); log_("%s was caught hoarding." % v.name, true)
		else: v.sanity -= 6; log_("%s and %s have stopped speaking." % [v.name, pick(P).name], true)
	if S < 30 and Game.rng.randf() < 0.65 * clampf(1.0 + Leaders.n("fight"), 0.5, 1.2):
		var a = pick(P); var b = pick(P)
		match Game.rng.randi() % 3:
			0: if a.id != b.id: b.health -= 40; a.bond[str(int(b.id))] = -5; log_("%s beat %s in the square." % [a.name, b.name], true); if b.health <= 0: kill(b, "died of the beating.")
			1: for k in ["food", "wood", "iron"]: Game.add(k, -int(Game.res(k) * 0.15))
			2: var bs: Array = t().buildings.keys().filter(func(k): return lvl(k) > 1); if bs.size() > 0: var x: String = pick(bs); t().buildings[x] -= 1; log_("The %s was sabotaged." % Db.t.buildings[x].name, true)
	if S < 15:
		if Game.rng.randf() < 0.6 and P.size() > 2: var a = pick(P); var b = pick(P); if a.id != b.id: kill(b, "was murdered. %s does not deny it." % a.name)
		if Game.rng.randf() < 0.7 and P.size() > 2: go_rogue(pick(P))
	for v in P.duplicate():
		if flaw(v, "fight") > 0 and Game.rng.randf() < clampf(1.0 + Leaders.n("fight"), 0.3, 1.6) * flaw(v, "fight") * (1.6 - S / 100.0): var b = pick(P); if b.id != v.id: b.health -= 15; b.sanity -= 5; log_("%s swung at %s." % [v.name, b.name], true)
		if v.sanity < 15 and P.size() > 3 and Game.rng.randf() < 0.12 + flaw(v, "rogue"): go_rogue(v)
static func go_rogue(v: Dictionary, grudge := 40, forced := false) -> void:
	if not v in ppl() or (not forced and (int(t().get("left", 0)) == int(t().day) or v.has("soul"))): return
	t().left = int(t().day)
	ppl().erase(v); var band := []; for o in ppl().duplicate(): if not o.has("soul") and (o.sanity < 25 or o.bond.get(str(int(v.id)), 0) > 3) and band.size() < 4 and ppl().size() > 3: ppl().erase(o); band.append(o.name)
	for r in t().rivals: if Game.rng.randf() < 0.35 and r.pop < 40: r.pop += 1 + band.size(); r.grudge = minf(100, r.grudge + 10); log_("%s left for %s." % [v.name, r.name], true); return
	var used: Array = t().rivals.map(func(r): return r.name); var free: Array = Db.t.names.town.filter(func(n): return not n in used); var nm: String = pick(free) if free.size() > 0 else "%s's Hold" % v.name.split(" ")[1]
	t().rivals.append({"name": nm, "leader": v, "grudge": float(grudge), "pop": 3 + band.size(), "strength": 1, "ang": Game.rng.randf() * TAU, "last": "", "ask": ""}); log_("%s went over the wall%s and founded %s." % [v.name, " with %d others" % band.size() if band.size() else "", nm], true); mood(-5); Game.unlock_lore("rival")
static func _cult() -> void:
	var c: Dictionary = t().cult; var P := ppl()
	if not c.on:
		var p := 0.0; for v in P: p += flaw(v, "cult")
		if P.size() >= 4 and Game.rng.randf() < p + (0.22 if t().sanity < 45 else 0.0) + (0.2 if t().sanity < 30 else 0.0): _seed_cult(pick(P))
	else:
		if P.filter(func(v): return v.cult).is_empty(): c.on = false; c.power = 0; c.found = false; log_("The whispering has stopped."); return
		if not c.found and Game.rng.randf() < 0.4: c.found = true; log_("Candles in the well-house. There is a cult inside the walls.", true); Game.unlock_lore("cult")
		if Game.rng.randf() < 0.25 + c.power * 0.004: var o: Array = P.filter(func(v): return not v.cult and v.sanity < 60); if o.size() > 0: pick(o).cult = true
		if c.power > 80 and Game.rng.randf() < 0.4: var v: Dictionary = P.filter(func(q): return q.cult)[0]; go_rogue(v, 70); c.power = 40
static func _seed_cult(v: Dictionary) -> void: v.cult = true; t().cult = {"on": true, "power": 10.0, "found": false}
static func deal(v: Dictionary, how: String) -> void: ## exile | convert | execute
	match how:
		"exile": log_("%s was put outside the gate." % v.name, true); Souls.toll(6 if not v.has("soul") else 16); mood(-3); go_rogue(v, 65 if v.cult else 80, true)
		"execute": kill(v, "was hanged by order of the gate."); mood(-8 if not v.cult else -4); for r in t().rivals: r.grudge = minf(100, r.grudge + 12)
		"convert":
			if not Game.pay({"herbs": 3, "gold": 15}): return
			if Game.rng.randf() < 0.45 + 0.12 * lvl("chapel") + 0.1 * crew("preacher"): v.cult = false; v.sanity = maxf(v.sanity, 55); log_("%s came back to themselves, weeping." % v.name); mood(2)
			else: v.sanity -= 8; log_("%s smiled through the whole rite." % v.name, true)
	t().cult.power = maxf(0, t().cult.power - 15); Game.save()
static func _rivals() -> void:
	for r in t().rivals.duplicate():
		r.pop += 1 if Game.rng.randf() < 0.4 else 0; r.strength = 1 + int(r.pop) / 5; r.grudge = clampf(r.grudge + Game.rng.randf_range(-3, 3), 0, 100); r.ask = ""; var x := Game.rng.randf()
		if r.grudge > 60 and x < 0.3: call_siege(r.name, 1); r.last = "raid"; var q := int(6 + r.strength * 4 * (1 - safety() / 130.0)); for k in ["food", "wood"]: Game.add(k, -q)
		if r.grudge > 60 and x < 0.3: log_("Raiders from %s, led by %s, hit the stores." % [r.name, r.leader.name], true)
		elif r.grudge < 45 and x < 0.4: r.ask = "trade"; log_("%s offers trade." % r.name)
		elif r.grudge < 20 and x < 0.6: r.ask = "rejoin"; log_("%s asks to come home." % r.leader.name)
static func rival_act(r: Dictionary, a: String) -> String:
	match a:
		"gift": if not Game.pay({"food": 15, "gold": 15}): return "You need 15 food and 15 gold."
		"trade":
			if not Game.pay({"gold": 25}): return "You need 25 gold."
			var k: String = pick(["iron", "cloth", "herbs", "salt", "seeds"]); Game.add(k, 10); r.grudge = maxf(0, r.grudge - 5); r.ask = ""; Game.save(); return "%s traded 10 %s." % [r.name, k]
		"rejoin": r.leader.cult = false; r.leader.sanity = 60.0; r.leader.job = "idle"; add_survivor(r.leader); t().rivals.erase(r); for i in mini(3, int(r.pop) / 3): add_survivor()
	if a == "gift": r.grudge = maxf(0, r.grudge - 18); r.last = "gift"
	Game.save(); return "%s remembers this." % r.leader.name if a == "gift" else "They are home."
static func reveal(v: Dictionary) -> void:
	v.known = true; var x: Dictionary = Db.t.secrets.get(v.secret, {}); if x.is_empty(): return
	log_(x.text.replace("%s", v.name), x.eff in ["werewolf", "cult", "spy"] or x.get("n", 0) < 0)
	match x.eff:
		"gold", "food": Game.add(x.eff, int(x.n))
		"town": mood(x.n)
		"sanity": v.sanity = minf(100, v.sanity + x.n)
		"safety": t().safe_bonus = x.n
		"lore": Game.unlock_lore("secret")
		"loot": for k in ["iron", "cloth", "salt"]: Game.add(k, 8)
		"heal": v.skill = "healer"; Game.add("medicine", 4)
		"recruit": var o := make(); o.name = v.name.split(" ")[0] + " " + pick(Db.t.names.last); o.look = v.look; ppl().append(o)
		"peace": for r in t().rivals: r.grudge = maxf(0, r.grudge - 20)
		"cult": if not t().cult.on: _seed_cult(v)
		"spy": for r in t().rivals: r.grudge = minf(100, r.grudge + 15)
		"werewolf": var o: Array = ppl().filter(func(q): return q.id != v.id); if o.size() > 0 and safety() < 60: kill(pick(o), "was found torn open."); v.health = 40; mood(-4)
static func siege_result(win: bool, breach := false, dead := []) -> void: ## a lost siege never comes back here: see Game.fall()
	t().siege = false; t().siege_day = 0; t().last_siege = int(t().day); t().by = ""
	for v in dead: if v in ppl(): kill(v, "died holding %s." % ("the square" if breach else "the wall"))
	if not win: return
	t().won += 1; Game.gain_xp(200 + 40 * t().level); Game.add("gold", 30 + 15 * int(t().won)); Game.unlock_lore("siege")
	for v in ppl(): if v.post != "": learn(v, "guard", 3.0); v.tired = minf(100, v.tired + 20)
	if breach:
		mood(-8); scare(22); log_("The wall broke, and the square did not. There is a great deal to mend.", true)
		var bs: Array = t().buildings.keys().filter(func(b): return lvl(b) > 1 or not b in ["well", "farm"]); bs.shuffle()
		for b in bs.slice(0, 2): t().buildings[b] = lvl(b) - 1; if lvl(b) <= 0: t().buildings.erase(b)
	else: mood(10); scare(-20); log_("The wall held. They sang until morning.")
	Game.save()
