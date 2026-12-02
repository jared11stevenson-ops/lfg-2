class_name Diplomacy
extends RefCounted
## Player-facing diplomacy between peoples: trade pacts, alliances, gifts, embargoes and espionage. Every action costs something, can fail, and moves relations
## (civ["rel"]); the same relations drive AI wars and alliances, so what you do here changes the world's temper.
const ACTIONS := [
	["trade", "Trade pact", 15.0, "Both peoples earn more from trade for 300 ticks"],
	["alliance", "Alliance", 25.0, "Sworn allies defend each other (needs good relations)"],
	["gift", "Send a gift", 30.0, "Wealth for goodwill"],
	["embargo", "Embargo", 10.0, "Cut their trade income for 200 ticks; they will resent it"],
	["spy", "Spy on them", 30.0, "Steal a craft they know that you do not; a failure is an incident"],
	["study", "Study their speech", 15.0, "Learn their tongue; the limit depends on how much channel you share"],
	["accord", "Clean-works accord", 40.0, "Halve your emissions for 300 ticks; peoples who also hold one think better of you"],
	["culture", "Cultural exchange", 20.0, "Swap one norm each way (needs goodwill; your body must be able to carry it)"],
]
const PACT_TICKS := 300
const EMBARGO_TICKS := 200

static func _near(a: Dictionary, b: Dictionary) -> float:
	var best := 1e9
	for ra in a["regions"]:
		for rb in b["regions"]:
			var d := absf(ra % EcoSim.RW - rb % EcoSim.RW) + absf(ra / EcoSim.RW - rb / EcoSim.RW)
			if d < best: best = d
	return best

## Peoples this people has met: neighbours within 4 regions, or anyone it already has a relation with. Nearest first, at most 8.
static func contacts(sim: EcoSim, me: Dictionary) -> Array:
	var out: Array = []
	for c in sim.civs:
		if c["collapsed"] >= 0 or c["id"] == me["id"]: continue
		var d := _near(me, c)
		if d <= 4.0 or me["rel"].has(c["id"]): out.append([d, c])
	out.sort_custom(func(x, y): return x[0] < y[0])
	return out.slice(0, 8).map(func(e): return e[1])

static func relation(me: Dictionary, other: Dictionary) -> float:
	return float(me["rel"].get(other["id"], 0.5 if me["sp"] == other["sp"] else 0.0))

static func has_pact(a: Dictionary, b: Dictionary, tick: int) -> bool:
	return tick - int((a.get("pacts", {}) as Dictionary).get(b["id"], -9999)) < PACT_TICKS

static func embargoes_on(c: Dictionary, tick: int) -> int:
	var n := 0
	for k in (c.get("embargoed_by", {}) as Dictionary): if tick - int(c["embargoed_by"][k]) < EMBARGO_TICKS: n += 1
	return n

static func cost_of(id: String) -> float:
	for a in ACTIONS: if a[0] == id: return a[2]
	return 0.0

## Perform an action. Returns {"ok": bool, "text": String}. Charges the cost whether or not it works (a refused embassy still cost an embassy).
static func act(sim: EcoSim, me: Dictionary, other: Dictionary, id: String) -> Dictionary:
	var cost := cost_of(id)
	if float(me["wealth"]) < cost: return {"ok": false, "text": "Not enough wealth for that (%d needed)." % int(cost)}
	if other["collapsed"] >= 0: return {"ok": false, "text": "That people is gone."}
	me["wealth"] = float(me["wealth"]) - cost
	var rel := relation(me, other)
	var back := float(other["rel"].get(me["id"], rel))
	match id:
		"trade":
			if has_pact(me, other, sim.tick): me["wealth"] += cost; return {"ok": false, "text": "You already have a trade pact."}
			var p := clampf(0.4 + 0.45 * rel + 0.1 * (Society.bonus(me, "trade") - 1.0), 0.05, 0.95)
			if sim.rng.randf() < p:
				if not me.has("pacts"): me["pacts"] = {}
				if not other.has("pacts"): other["pacts"] = {}
				me["pacts"][other["id"]] = sim.tick; other["pacts"][me["id"]] = sim.tick
				_set_rel(me, other, rel + 0.2, back + 0.2)
				return {"ok": true, "text": "%s accept a trade pact." % other["name"]}
			_set_rel(me, other, rel - 0.05, back - 0.05)
			return {"ok": false, "text": "%s decline the pact." % other["name"]}
		"alliance":
			if (me["allies"] as Array).has(other["id"]): me["wealth"] += cost; return {"ok": false, "text": "Already allied."}
			if (me["allies"] as Array).size() >= 3 or (other["allies"] as Array).size() >= 3: me["wealth"] += cost; return {"ok": false, "text": "One of you already has three allies."}
			if rel < 0.4 or back < 0.2: _set_rel(me, other, rel - 0.1, back - 0.1); return {"ok": false, "text": "%s do not trust you enough." % other["name"]}
			(me["allies"] as Array).append(other["id"]); (other["allies"] as Array).append(me["id"])
			_set_rel(me, other, rel + 0.3, back + 0.3)
			return {"ok": true, "text": "You and %s swear an alliance." % other["name"]}
		"gift":
			other["wealth"] = float(other["wealth"]) + cost * 0.9
			_set_rel(me, other, rel + 0.3, back + 0.5)
			return {"ok": true, "text": "%s are grateful for your gift." % other["name"]}
		"embargo":
			if not other.has("embargoed_by"): other["embargoed_by"] = {}
			other["embargoed_by"][me["id"]] = sim.tick
			_set_rel(me, other, rel - 0.3, back - 0.7)
			(me["allies"] as Array).erase(other["id"]); (other["allies"] as Array).erase(me["id"])
			return {"ok": true, "text": "Your embargo bites %s." % other["name"]}
		"accord":
			me["wealth"] += cost      # refunded; Planet.sign takes its own cost
			if Planet.accord_active(me, sim.tick): return {"ok": false, "text": "Your accord is still in force."}
			if not Planet.adopt_accord(sim, me): return {"ok": false, "text": "Not enough wealth for that (%d needed)." % int(Planet.ACCORD_COST)}
			var warmed := 0
			for oc in Diplomacy.contacts(sim, me):
				if Planet.accord_active(oc, sim.tick): _set_rel(me, oc, relation(me, oc) + 0.15, float(oc["rel"].get(me["id"], 0.0)) + 0.15); warmed += 1
			return {"ok": true, "text": "Clean-works rules adopted; %d accord-holding neighbours think better of you." % warmed}
		"study":
			var rs: Dictionary = Tongue.study(sim, me, other)
			if not rs["ok"]: me["wealth"] += cost
			else: _set_rel(me, other, rel + 0.05, back + 0.05)
			return rs
		"culture":
			var rc: Dictionary = Memes.exchange_action(sim, me, other, rel)
			if rc["ok"]: _set_rel(me, other, rel + 0.15, back + 0.15)
			else: me["wealth"] += cost * 0.5
			return rc
		"spy":
			var gap := float(other["era"]) - float(me["era"])
			var p2 := clampf(0.4 + 0.3 * float(me["g"][Genome.I_C_PLAN]) - 0.08 * maxf(gap, 0.0), 0.1, 0.9)
			var steal: Array = []
			for fn in other["know"]:
				if not me["know"].has(fn) and Invention.era_of(fn) <= int(me["era"]) + 1 and Invention.prereqs_met(me["know"], fn) and Invention.evaluate(fn, other["know"][fn]["design"], me["g"])["ok"]: steal.append(fn)
			if steal.is_empty(): me["wealth"] += cost; return {"ok": false, "text": "They know nothing you can use yet."}
			if sim.rng.randf() < p2:
				var f: String = steal[sim.rng.randi() % steal.size()]
				me["know"][f] = other["know"][f].duplicate(); me["know"][f]["learned_from"] = other["name"] + " (stolen)"
				return {"ok": true, "text": "Your agents bring home the %s." % other["know"][f]["name"]}
			_set_rel(me, other, rel - 0.5, back - 0.8)
			return {"ok": false, "text": "Your spies are caught in %s: relations sour." % other["name"]}
	return {"ok": false, "text": "Unknown action."}

static func _set_rel(a: Dictionary, b: Dictionary, ra: float, rb: float) -> void:
	a["rel"][b["id"]] = clampf(ra, -2.0, 2.0); b["rel"][a["id"]] = clampf(rb, -2.0, 2.0)
