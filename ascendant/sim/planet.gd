class_name Planet
extends RefCounted
## EXPERIMENTAL: planetary state. Industry feeds a greenhouse stock (sim.ghg) that slowly warms the whole world (sim.warming) on top of the
## local fouling EcoSim already models. A biosphere meter (0..1) summarises vegetation, fouling and warming; when it sinks, every people's
## food and population suffer. Peoples can sign clean-works accords (emissions halved for ACCORD_TICKS); signers resent heavy polluters who don't.
## Everything is attributable: civ["emit"] is each people's smoothed emissions, shown beside the meter.
static var enabled := true
const K_WARM := 0.007         # warming per unit of greenhouse stock (tuned by tools/planet_report.gd)
const MAX_WARM := 0.35
const GHG_DECAY := 0.9995      # per tick: oceans and forests take some back
const ACCORD_TICKS := 300
const ACCORD_COST := 40.0

static func accord_active(civ: Dictionary, tick: int) -> bool:
	return int(civ.get("accord_until", -1)) > tick

## biosphere health 0..1: 1.0 in a pristine world. Falls with lost plant capacity (wear and fouling, not grazing), local fouling and warming.
static func health(sim: EcoSim) -> float:
	var cap := 0.0; var base := 0.0; var pol := 0.0; var n := 0
	for r in sim.plant.size():
		if sim.water[r] > 0.9: continue
		cap += sim.plant_k[r] * (1.0 - minf(sim.pollution[r], 0.8)); base += sim.base_k[r]; pol += sim.pollution[r]; n += 1
	if base <= 0.0 or n == 0: return 1.0
	var cap_ratio := clampf(cap / base, 0.0, 1.0)
	return clampf(0.4 * cap_ratio + 0.2 * (1.0 - clampf(6.0 * pol / float(n), 0.0, 1.0)) + 0.4 * (1.0 - clampf(sim.warming / MAX_WARM, 0.0, 1.0)), 0.0, 1.0)

static func stress_of(h: float) -> float:
	return clampf((0.8 - h) / 0.4, 0.0, 1.0)

## the toll a failing biosphere takes on a people (added in Society.bonus)
static func bonus(civ: Dictionary, key: String) -> float:
	var s: float = float(civ.get("planet_stress", 0.0))
	if s <= 0.0: return 0.0
	if key == "food": return -0.25 * s
	if key == "pop": return -0.1 * s
	return 0.0

static func step(sim: EcoSim) -> void:
	if not enabled: return
	sim.ghg *= pow(GHG_DECAY, 12.0)
	sim.warming = minf(sim.ghg * K_WARM, MAX_WARM)
	var h := health(sim)
	sim.biosphere = h
	var s := stress_of(h)
	var tot := 0.0
	for c in sim.civs:
		if c["collapsed"] >= 0: continue
		c["planet_stress"] = s
		tot += float(c.get("emit", 0.0))
	# milestones are announced once
	if h < 0.65 and not sim.planet_flags.has("failing"):
		sim.planet_flags["failing"] = sim.tick
		sim.events.append({"tick": sim.tick, "type": "planet", "text": "The biosphere is failing: harvests shrink everywhere", "sp": -1, "region": 0})
	elif h > 0.8 and sim.planet_flags.has("failing") and not sim.planet_flags.has("recovered"):
		sim.planet_flags["recovered"] = sim.tick
		sim.events.append({"tick": sim.tick, "type": "planet", "text": "The biosphere is recovering", "sp": -1, "region": 0})
	# AI peoples: advanced states sign accords when the world is clearly suffering; signers resent polluters that do not
	for c in sim.civs:
		if c["collapsed"] >= 0 or int(c["era"]) < 3: continue
		if not accord_active(c, sim.tick) and h < 0.75 and sim.rng.randf() < 0.04 and float(c["wealth"]) > ACCORD_COST + 10.0 and c["id"] != sim.player_civ_hint:
			adopt_accord(sim, c)
	if tot > 0.0:
		for c in sim.civs:
			if c["collapsed"] >= 0 or not accord_active(c, sim.tick): continue
			for o in sim.civs:
				if o["collapsed"] >= 0 or o["id"] == c["id"] or accord_active(o, sim.tick): continue
				if float(o.get("emit", 0.0)) / tot > 0.25 and (c["rel"] as Dictionary).has(o["id"]) and h < 0.8:
					c["rel"][o["id"]] = clampf(float(c["rel"][o["id"]]) - 0.03, -2.0, 2.0)

static func adopt_accord(sim: EcoSim, civ: Dictionary) -> bool:
	if float(civ["wealth"]) < ACCORD_COST: return false
	civ["wealth"] = float(civ["wealth"]) - ACCORD_COST
	civ["accord_until"] = sim.tick + ACCORD_TICKS
	sim.events.append({"tick": sim.tick, "type": "planet", "text": "%s adopt clean-works rules (emissions halved for %d ticks)" % [civ["name"], ACCORD_TICKS], "sp": civ["sp"], "region": civ["home"]})
	return true

## top emitters as [[name, share, accord]] for the panel
static func emitters(sim: EcoSim, n: int = 5) -> Array:
	var rows: Array = []; var tot := 0.0
	for c in sim.civs:
		if c["collapsed"] >= 0: continue
		var e: float = float(c.get("emit", 0.0)); tot += e
		if e > 0.0: rows.append([c["name"], e, accord_active(c, sim.tick), c["id"]])
	rows.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	return rows.slice(0, n).map(func(r): return [r[0], r[1] / maxf(tot, 1e-9), r[2], r[3]])
