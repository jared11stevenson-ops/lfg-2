class_name Scenario
extends RefCounted
## Game modes. Applied once to the pre-historied world just before play begins.
##  origins    - nothing special: minds awaken on their own, as the world evolves.
##  head_start - the player's species wakes at once (its neighbours join) while the others must wait for their own dawn.
##  seven      - seven different species, the player's among them, wake together on equal terms; nobody else ever does (a fallen people of the seven may wake again).
const MODES := [["origins", "Origins", "Minds awaken as the world evolves"], ["head_start", "Head Start", "Your species wakes first"], ["seven", "Seven Peoples", "Seven species race on equal terms"]]

## The deme the player's bloodline starts in (the most abundant of that kind of animal near habitable land, or any living species if it was lost) -
## modes found the player's people from THIS deme so the player's species and its people are the same lineage.
static func player_deme(sim: EcoSim, arch: String) -> Dictionary:
	var best_r := -1; var best_sp := -1; var best_n := 0.0
	for r in EcoSim.RW * EcoSim.RH:
		for d in sim.pops[r]:
			if sim.species[d["sp"]]["arch"] == arch and d["n"] > best_n and sim.water[r] < 0.5 + (0.5 if arch in ["minnow", "pike"] else 0.0):
				best_n = d["n"]; best_r = r; best_sp = d["sp"]
	var lost := false
	if best_r < 0:
		lost = true
		for r in EcoSim.RW * EcoSim.RH:
			for d in sim.pops[r]:
				if d["n"] > best_n and sim.water[r] < 0.6: best_n = d["n"]; best_r = r; best_sp = d["sp"]
	var d0: Dictionary = {}
	for d in sim.pops[best_r]:
		if d["sp"] == best_sp: d0 = d
	return {"d": d0, "r": best_r, "sp": best_sp, "lost": lost}

static func best_deme(sim: EcoSim, arch: String) -> Dictionary:
	var best: Dictionary = {}; var br := -1; var bn := -1.0
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if sim.species[d["sp"]]["arch"] == arch and d["n"] > bn: bn = d["n"]; best = d; br = r
	if best.is_empty(): return {}
	return {"d": best, "r": br}

static func _found(sim: EcoSim, arch: String, is_player: bool = false) -> Dictionary:
	var b := player_deme(sim, arch) if is_player else best_deme(sim, arch)
	if b.is_empty(): return {}
	var civ := Civ.found(sim, b["d"], b["r"])
	civ["grace_until"] = sim.tick + 150          # every founding people gets the same grace before attrition can end it
	var br: int = b["r"]; var sp: int = civ["sp"]
	for r in sim.pops.size():
		if absi(r % EcoSim.RW - br % EcoSim.RW) <= 2 and absi(r / EcoSim.RW - br / EcoSim.RW) <= 2:
			for d in sim.pops[r]:
				if d["sp"] == sp and d["civ"] < 0 and not civ["regions"].has(r): civ["regions"].append(r)      # neighbouring kin join the culture
	return civ

## Returns the archetype ids that were awakened (empty for origins).
static func apply(sim: EcoSim, mode: String, arch: String) -> Array:
	match mode:
		"head_start":
			var c := _found(sim, arch, true)
			return [arch] if not c.is_empty() else []
		"seven":
			var totals := {}
			for r in sim.pops.size():
				for d in sim.pops[r]:
					var a: String = sim.species[d["sp"]]["arch"]
					totals[a] = float(totals.get(a, 0.0)) + d["n"]
			var ranked: Array = totals.keys().filter(func(a): return a != arch)
			ranked.sort_custom(func(x, y): return totals[x] > totals[y])
			ranked = ranked.slice(0, 16)          # only lineages numerous enough to found a viable people
			var rng := RandomNumberGenerator.new(); rng.seed = int(sim.tick) * 7919 + hash(arch)
			for i in range(ranked.size() - 1, 0, -1):
				var j := rng.randi() % (i + 1); var t = ranked[i]; ranked[i] = ranked[j]; ranked[j] = t
			var chosen: Array = [arch]
			for a in ranked:
				if chosen.size() >= 7: break
				chosen.append(a)
			var sps: Array = []
			for a in chosen:
				var c2 := _found(sim, a, a == arch)
				if not c2.is_empty(): sps.append(c2["sp"])
			sim.no_dawns = true; sim.dawn_only = sps
			return chosen
	return []
