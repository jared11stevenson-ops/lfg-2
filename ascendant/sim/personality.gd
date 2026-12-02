class_name Personality
extends RefCounted
## EXPERIMENTAL: rival personalities learned from outcomes. A people's ambition (economic / military / technological) used to be fixed at founding.
## Now every WINDOW ticks each living people compares its power growth with the world's, credits or blames its current ambition (propensities
## in civ["pers"]), and changes character when another path looks clearly better. The lesson it drew is kept (civ["lesson"]) and shown in the V panel.
static var enabled := true
const WINDOW := 150
const LR := 0.35               # learning from your own result
const SOCIAL_LR := 0.25        # learning from how each ambition fared across the whole world
static var CROWD := 2.0             # negative frequency dependence: the more peoples follow an ambition, the less each gains (rivals compete for the same prizes)
const PULL := 0.05             # slow reversion toward the neutral 0.6 so no path is final
const SWITCH_MARGIN := 0.35
const SWITCH_COOLDOWN := 300
const WORDS := {"economic": "trade and tribute", "military": "conquest", "technological": "research"}

static func _init_pers(c: Dictionary) -> void:
	if c.has("pers"): return
	var cur: String = c["ambition"]
	c["pers"] = {"economic": 0.6, "military": 0.6, "technological": 0.6}
	c["pers"][cur] = 1.0
	c["pers_snap"] = {"t": 0, "power": float(c.get("power", 0.0))}
	c["amb0"] = cur

## called every few ticks; does real work once per WINDOW
static func step(sim: EcoSim) -> void:
	if not enabled or sim.tick % WINDOW != 0 or sim.tick == 0: return
	var rows: Array = []
	for c in sim.civs:
		if c["collapsed"] >= 0 or int(c["era"]) < 1: continue
		_init_pers(c)
		var snap: Dictionary = c["pers_snap"]
		if sim.tick - int(snap["t"]) < WINDOW and int(snap["t"]) != 0: continue
		rows.append([c, float(c.get("power", 0.0)) - float(snap["power"])])
	if rows.size() >= 3:
		var mu := 0.0
		for r in rows: mu += float(r[1])
		mu /= rows.size()
		var var_ := 0.0
		for r in rows: var_ += (float(r[1]) - mu) * (float(r[1]) - mu)
		var sd := maxf(sqrt(var_ / rows.size()), 1.0)
		var zs := {}; var sums := {"economic": 0.0, "military": 0.0, "technological": 0.0}; var ns := {"economic": 0, "military": 0, "technological": 0}
		for r in rows:
			var z: float = clampf((float(r[1]) - mu) / sd, -2.0, 2.0)
			zs[r[0]["id"]] = z; sums[r[0]["ambition"]] += z; ns[r[0]["ambition"]] += 1
		var world := {}      # what the world's evidence says each ambition is worth, net of crowding
		var tot_n := 0
		for k in ns: tot_n += int(ns[k])
		for k in sums:
			var share: float = float(ns[k]) / maxf(float(tot_n), 1.0)
			var mz: float = float(sums[k]) / float(ns[k]) if int(ns[k]) >= 2 else 0.0
			world[k] = mz + CROWD * (1.0 / 3.0 - share)
		for r in rows: _learn(sim, r[0], float(zs[r[0]["id"]]), world)
	for c in sim.civs:
		if c["collapsed"] < 0 and c.has("pers"): c["pers_snap"] = {"t": sim.tick, "power": float(c.get("power", 0.0))}

static func _learn(sim: EcoSim, c: Dictionary, z: float, world: Dictionary = {}) -> void:
	var cur: String = c["ambition"]
	var p: Dictionary = c["pers"]
	for k in p:
		p[k] = clampf(float(p[k]) + PULL * (0.6 - float(p[k])) + (SOCIAL_LR * float(world[k]) if world.has(k) else 0.0), 0.2, 3.0)
	p[cur] = clampf(float(p[cur]) + LR * z, 0.2, 3.0)
	if absf(z) > 0.5:
		c["lesson"] = {"text": "%s %s" % [WORDS[cur], "paid off" if z > 0.0 else "did not pay"], "tick": sim.tick, "z": z}
	var best := cur; var bv := float(p[cur]) + SWITCH_MARGIN
	for k in p:
		if k != cur and float(p[k]) > bv: bv = float(p[k]); best = k
	if best != cur and sim.tick - int(c.get("pers_switch_t", -9999)) >= SWITCH_COOLDOWN:
		c["ambition"] = best; c["pers_switch_t"] = sim.tick; c["pers_switches"] = int(c.get("pers_switches", 0)) + 1
		sim.events.append({"tick": sim.tick, "type": "civ", "text": "%s turn from %s to %s: %s" % [c["name"], WORDS[cur], WORDS[best], c.get("lesson", {}).get("text", "a new outlook")], "sp": c["sp"], "region": c["home"]})

## one sentence for the V panel
static func describe(c: Dictionary) -> String:
	var amb: String = c.get("ambition", "economic")
	var s := "Seeks %s." % WORDS.get(amb, amb)
	var sw: int = int(c.get("pers_switches", 0))
	if sw > 0: s += " Has changed course %d time%s." % [sw, "" if sw == 1 else "s"]
	var l: Dictionary = c.get("lesson", {})
	if not l.is_empty(): s += " Lately: %s." % l["text"]
	return s
