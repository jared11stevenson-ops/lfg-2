class_name Innovations
extends RefCounted
## EXPERIMENTAL: key evolutionary innovations. A lineage does not grow a new organ overnight: its body plan sets hard limits (neuron budget, grip,
## manipulation), and those limits only rise when a lineage has lived for a long time under the right conditions, the way real lineages crossed them
## (cichlid and wrasse social brains, wrasse and tuskfish mouth-tool use, frogfish and handfish fin-walking, seahorse prehensile tails, decapod ganglion
## fusion, and the shelled-mollusc to cephalopod transition). Progress accrues while the lineage's average genome meets the conditions, decays when it
## does not, nudges the lineage a little toward the needed traits, and on completion lifts that species' caps (species["caps"], used by Genome.constrain).
## Jellyfish have no route: a nerve net cannot reach the awakening gate on its own.
static var enabled := true
const STEP := 12
const NUDGE := 0.0012
const MIN_POP := 80.0

## needs: [trait, ">=" or "<=", value] on the population-weighted mean genome. bonus: cap increases. relax: gradual loosening of the body plan's own limits while in progress.
const LIST := [
	{"id": "shoal_minds", "name": "Shoal brains", "bps": [6], "ticks": 1100.0, "needs": [["social", ">=", 0.6], ["c_comm", ">=", 0.35]],
		"nudge": {"c_comm": 1, "c_memory": 1, "social": 1}, "bonus": {"cog": 0.2}, "text": "Dense social lives (cichlids, cleaner wrasse) reward memory and signalling: bigger brains"},
	{"id": "mouth_tools", "name": "Mouth and lip tool-use", "bps": [6], "ticks": 1400.0, "needs": [["c_curio", ">=", 0.4], ["carniv", ">=", 0.3], ["vision", ">=", 0.45]],
		"nudge": {"c_curio": 1, "c_manip": 1, "grip": 1}, "bonus": {"manip": 0.3, "grip": 0.2, "cog": 0.05}, "text": "Wrasse and tuskfish crack shells on anvil stones: mouths and lips become hands"},
	{"id": "fin_grip", "name": "Fin-grip limbs", "bps": [6], "ticks": 1500.0, "needs": [["strength", ">=", 0.5], ["speed", "<=", 0.45], ["camo", ">=", 0.35]],
		"nudge": {"strength": 1, "grip": 1}, "bonus": {"manip": 0.25, "grip": 0.25}, "text": "Bottom-ambushers (frogfish, handfish) walk and grip with muscular pectoral fins"},
	{"id": "tail_grasp", "name": "Prehensile tail and pair-bond memory", "bps": [12], "ticks": 1300.0, "needs": [["social", ">=", 0.3], ["vision", ">=", 0.6], ["c_memory", ">=", 0.3]],
		"nudge": {"c_memory": 1, "c_curio": 1, "c_manip": 1}, "bonus": {"cog": 0.3, "manip": 0.35, "grip": 0.15}, "text": "Pair-bonded, sharp-eyed anchoring ambushers: the tail grasp becomes a tool and the brain follows"},
	{"id": "beak_forelimbs", "name": "Beak and dextrous forelimbs", "bps": [13], "ticks": 1500.0, "needs": [["carniv", ">=", 0.5], ["c_curio", ">=", 0.3], ["lifespan", ">=", 0.7]],
		"nudge": {"c_curio": 1, "c_learn": 1, "c_manip": 1}, "bonus": {"manip": 0.35, "cog": 0.25, "grip": 0.1}, "text": "Long-lived ambushers with beaks and flippers learn across decades"},
	{"id": "ganglion_fusion", "name": "Ganglion fusion", "bps": [9, 14], "ticks": 1300.0, "needs": [["c_spatial", ">=", 0.35], ["c_memory", ">=", 0.3], ["strength", ">=", 0.5]],
		"nudge": {"c_spatial": 1, "c_memory": 1, "c_plan": 1}, "bonus": {"cog": 0.2}, "text": "Crabs fuse their nerve ganglia into a compact brain: spatial memory for burrows, shores and prey"},
	{"id": "cephalopod_route", "name": "Shell loss and arms (cephalopod route)", "bps": [8], "ticks": 1800.0, "needs": [["carniv", ">=", 0.2], ["vision", ">=", 0.3]],
		"nudge": {"armor": -1, "speed": 1, "vision": 1, "carniv": 1, "c_curio": 1, "grip": 1}, "bonus": {"cog": 0.55, "manip": 0.8, "grip": 0.5},
		"relax": {"armor_floor": [0.45, 0.0], "speed_cap": [0.12, 0.6], "size_cap": [0.7, 0.9]},
		"text": "Predatory molluscs lose the heavy shell under pressure to hunt, then grow arms: the octopus road, slow and conditional"},
	{"id": "ganglion_centralisation", "name": "Ganglion centralisation (box-jelly eyes)", "bps": [7], "ticks": 1800.0, "needs": [["vision", ">=", 0.2], ["c_spatial", ">=", 0.1]],
		"nudge": {"vision": 1, "c_spatial": 1}, "bonus": {"cog": 0.15}, "text": "Box jellies evolve true eyes and ganglia, but a nerve net stays too small for a people"},
]

static func by_id(id: String) -> Dictionary:
	for e in LIST: if e["id"] == id: return e
	return {}

static func applicable(bp: int) -> Array:
	return LIST.filter(func(e): return (e["bps"] as Array).has(bp))

static func _meets(mean: PackedFloat32Array, needs: Array) -> bool:
	for n in needs:
		var v: float = mean[Genome.IDX[n[0]]]
		if n[1] == ">=" and v < float(n[2]): return false
		if n[1] == "<=" and v > float(n[2]): return false
	return true

static func progress_of(sp: Dictionary, id: String) -> float:
	var e := by_id(id)
	if e.is_empty(): return 0.0
	return clampf(float((sp.get("innov", {}) as Dictionary).get(id, 0.0)) / float(e["ticks"]), 0.0, 1.0)

static func unlocked(sp: Dictionary, id: String) -> bool:
	return (sp.get("unlocked", []) as Array).has(id)

## recompute species["caps"] from unlocked innovations and in-progress relaxations
static func recompute_caps(sp: Dictionary) -> void:
	var caps := {}
	for e in LIST:
		var p: float = 1.0 if unlocked(sp, e["id"]) else progress_of(sp, e["id"])
		if unlocked(sp, e["id"]):
			for k in e["bonus"]: caps[k] = float(caps.get(k, 0.0)) + float(e["bonus"][k])
		if p > 0.0 and e.has("relax"):
			for k in e["relax"]: caps[k] = lerpf(float(e["relax"][k][0]), float(e["relax"][k][1]), p)
	sp["caps"] = caps

static func step(sim: EcoSim) -> void:
	if not enabled or sim.tick % STEP != 0: return
	var want := {}
	for sp in sim.species:
		if sp["extinct"] < 0 and not applicable(int(sp["bp"])).is_empty(): want[sp["id"]] = true
	if want.is_empty(): return
	var acc := {}      # species -> {n, sum (PackedFloat32Array), region}
	for r in sim.pops.size():
		for d in sim.pops[r]:
			var s: int = d["sp"]
			if not want.has(s): continue
			if not acc.has(s): acc[s] = {"n": 0.0, "sum": PackedFloat32Array(), "region": r}; acc[s]["sum"].resize(Genome.N)
			var n: float = d["n"]; acc[s]["n"] += n
			var g: PackedFloat32Array = d["g"]
			for i in Genome.N: acc[s]["sum"][i] += n * g[i]
	for s in acc:
		var sp: Dictionary = sim.species[s]
		if float(acc[s]["n"]) < MIN_POP: continue
		var mean: PackedFloat32Array = acc[s]["sum"]
		for i in Genome.N: mean[i] /= float(acc[s]["n"])
		if not sp.has("innov"): sp["innov"] = {}
		var changed := false
		var nudge := {}
		for e in applicable(int(sp["bp"])):
			if unlocked(sp, e["id"]): continue
			var cur: float = float(sp["innov"].get(e["id"], 0.0))
			if _meets(mean, e["needs"]):
				cur += STEP; changed = true
				for t in e["nudge"]: nudge[t] = float(nudge.get(t, 0.0)) + float(e["nudge"][t])
			else: cur = maxf(cur - 4.0, 0.0)
			sp["innov"][e["id"]] = cur
			if cur >= float(e["ticks"]):
				if not sp.has("unlocked"): sp["unlocked"] = []
				sp["unlocked"].append(e["id"])
				sim.events.append({"tick": sim.tick, "type": "innovation", "text": "The %s lineage evolve %s: %s" % [sp["name"], str(e["name"]).to_lower(), e["text"]], "sp": s, "region": int(acc[s]["region"])})
		recompute_caps(sp)
		if not nudge.is_empty():      # adaptive pressure: the lineage drifts a little toward the traits its road needs
			var caps: Dictionary = sp.get("caps", {})
			for r in sim.pops.size():
				for d in sim.pops[r]:
					if d["sp"] != s: continue
					var g: PackedFloat32Array = d["g"]
					for t in nudge:
						var i: int = Genome.IDX[t]
						g[i] = clampf(g[i] + NUDGE * signf(float(nudge[t])), 0.0, 1.0)
					Genome.constrain(g, int(sp["bp"]), caps)

## status rows for a species: [[name, progress 0..1, done, text]] for the routes its body plan has
static func status(sim: EcoSim, sp_id: int) -> Array:
	var sp: Dictionary = sim.species[sp_id]
	var out := []
	for e in applicable(int(sp["bp"])): out.append([e["name"], 1.0 if unlocked(sp, e["id"]) else progress_of(sp, e["id"]), unlocked(sp, e["id"]), e["text"], needs_text(e)])
	return out

## the conditions in plain words, e.g. "needs sociability 60%+, communication 35%+"
static func needs_text(e: Dictionary) -> String:
	var parts := []
	for n in e["needs"]: parts.append("%s %d%%%s" % [Memes.word_of(str(n[0])), int(round(100.0 * float(n[2]))), "+" if n[1] == ">=" else " or less"])
	return "needs " + ", ".join(parts)
