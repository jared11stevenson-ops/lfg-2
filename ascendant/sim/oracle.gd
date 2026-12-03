class_name Oracle
extends RefCounted
## EXPERIMENTAL: calibrated odds of who reaches orbit first. Not a rollout: a cheap model from each people's measured research pace,
## the space programme still to run, and the gates (power rank, unrest, vassalage, treasury). The model is checked against real
## simulated outcomes by tools/oracle_calib.gd; its constants come from that fit, not from taste.
const SAMPLE_EVERY := 30
static var TAU := 260.0        # softmax temperature in ticks: how fast odds fall as a people's ETA lags the leader
static var GATE_OUT := 0.5    # weight multiplier for a people outside the leading cohort

## keeps a smoothed per-people research rate (xp per tick), sampled every SAMPLE_EVERY ticks
static func sample(sim: EcoSim) -> void:
	for c in sim.civs:
		if c["collapsed"] >= 0: continue
		var o: Dictionary = c.get("orc", {})
		if o.is_empty(): c["orc"] = {"t": sim.tick, "x": float(c["xp"]), "rate": 0.0}; continue
		var dt: int = sim.tick - int(o["t"])
		if dt < SAMPLE_EVERY: continue
		var r: float = maxf((float(c["xp"]) - float(o["x"])) / float(dt), 0.0)
		o["rate"] = r if float(o["rate"]) <= 0.0 else 0.6 * float(o["rate"]) + 0.4 * r
		o["t"] = sim.tick; o["x"] = float(c["xp"])

static func eta(sim: EcoSim, c: Dictionary) -> float:
	var target: float = Civ.ERA_XP[5] * 1.05
	var rate: float = float((c.get("orc", {}) as Dictionary).get("rate", 0.0))
	var left: float = maxf(target - float(c["xp"]), 0.0)
	var t: float = 0.0 if left <= 0.0 else (left / rate if rate > 0.01 else 4000.0)
	t = minf(t, 4000.0)
	return t + (1.0 - float(c.get("space_prog", 0.0))) * Civ.SPACE_TICKS

static func gate(sim: EcoSim, c: Dictionary) -> float:
	var g := 1.0
	if int(c.get("power_rank", 999)) > sim.power_leaders: g *= GATE_OUT
	if float(c["unrest"]) >= 1.3: g *= 0.5
	if int(c["vassal_of"]) >= 0: g *= 0.2
	if float(c["wealth"]) < 10.0: g *= 0.7
	return g

## odds for every people still in the race, best first: [{id, name, sp, p, eta, gate}]. Empty once someone has reached orbit.
static func forecast(sim: EcoSim) -> Array:
	if sim.space_first >= 0: return []
	var rows: Array = []; var tot := 0.0; var best := 1e9
	for c in sim.civs:
		if c["collapsed"] >= 0 or int(c["era"]) < 2: continue
		var e := eta(sim, c)
		rows.append({"id": c["id"], "name": c["name"], "sp": c["sp"], "eta": e, "gate": gate(sim, c)})
		if e < best: best = e
	for r in rows:
		r["w"] = float(r["gate"]) * exp(-(float(r["eta"]) - best) / TAU)
		tot += float(r["w"])
	for r in rows: r["p"] = float(r["w"]) / maxf(tot, 1e-9)
	rows.sort_custom(func(a, b): return float(a["p"]) > float(b["p"]))
	return rows

## what is holding this people back, in plain words: the levers the player can pull
static func levers(sim: EcoSim, c: Dictionary) -> Array:
	var out: Array = []
	if int(c.get("power_rank", 999)) > sim.power_leaders: out.append("Rank %d of the race; the top %d may launch. Grow, trade and win the wonder race to climb." % [int(c.get("power_rank", 999)), sim.power_leaders])
	if float(c["unrest"]) >= 1.3: out.append("Unrest %.1f is too high for a programme (limit 1.3). Doctrines, wonders and peace lower it." % float(c["unrest"]))
	if int(c["vassal_of"]) >= 0: out.append("You are a vassal; a launch needs freedom.")
	if float(c["wealth"]) < 10.0: out.append("The treasury is empty; the programme costs wealth every tick.")
	var rate: float = float((c.get("orc", {}) as Dictionary).get("rate", 0.0))
	if rate < 0.2: out.append("Research is slow (%.2f per tick). Inventions, scholar doctrines, trade and kin raise it." % rate)
	if out.is_empty(): out.append("Nothing blocks you; only pace decides it.")
	return out

## one line for the end card from the log of [tick, odds] samples taken during the run
static func summary(log: Array) -> String:
	if log.is_empty(): return ""
	var last: Array = log[log.size() - 1]; var peak: Array = log[0]
	for e in log: if float(e[1]) > float(peak[1]): peak = e
	return "The Oracle gave your people %s at tick %d (peak %s at tick %d)." % [_pct(float(last[1])), int(last[0]), _pct(float(peak[1])), int(peak[0])]

static func _pct(p: float) -> String:
	return "under 1%" if p < 0.005 else "%d%%" % int(round(100.0 * p))
