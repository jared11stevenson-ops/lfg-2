class_name Civ
extends RefCounted
## Civilizations emerge from sapient demes. What they BUILD follows from anatomy:
## environmental operations (excavate, deposit, bind, weave, cultivate, redirect water ...) are scored
## from the species' genes; settlement forms and layers (surface / underground / aquatic / elevated)
## fall out of those scores and the terrain. No two species share a build menu.

const SHELTER_CAP := 70.0   # individuals housed per shelter (pop units are demographic, not heads)
const MAX_PER_REGION := 22

static func capabilities(g: PackedFloat32Array, bp: int) -> Dictionary:
	var T := func(n: String) -> float: return g[Genome.IDX[n]]
	var manip: float = T.call("c_manip"); var str_: float = T.call("strength")
	var caps := {
		"excavate": T.call("burrow") * (0.55 + 0.45 * str_),
		"deposit": (0.4 * str_ + 0.6 * manip) * (1.0 if bp != Genome.BP.FISH else 0.2),
		"bind": T.call("secrete") * 0.7 + manip * 0.3,
		"weave": T.call("secrete") * 0.5 + manip * 0.4 + T.call("limb") * 0.1,
		"cultivate": T.call("c_plan") * T.call("c_coop") * (1.2 - T.call("carniv")) + (0.25 if bp == Genome.BP.INSECT else 0.0),
		"water": T.call("aqua") * (0.5 * str_ + 0.5 * manip),
		"transport": T.call("speed") * 0.4 + T.call("c_coop") * 0.4 + (0.3 if bp == Genome.BP.AVIAN else 0.0),
		"reinforce": manip * T.call("c_plan"),
	}
	# layers: where this species prefers to live
	var lay := {"underground": T.call("burrow"), "aquatic": T.call("aqua") * (1.0 if bp != Genome.BP.AMPHIB else 0.7), "elevated": T.call("climb") * 0.8 + (0.6 if bp == Genome.BP.AVIAN else 0.0) + (0.3 if (bp == Genome.BP.ARACH) else 0.0), "surface": 0.45}
	caps["layers"] = lay
	var best := "surface"; var bv := -1.0
	for k in lay:
		if lay[k] > bv: bv = lay[k]; best = k
	caps["home_layer"] = best
	return caps

static func shelter_style(caps: Dictionary, bp: int) -> String:
	if bp == Genome.BP.FISH: return "reed_raft_town"
	if bp == Genome.BP.INSECT and caps["excavate"] > 0.35 and caps["deposit"] > 0.25: return "hive_mound"
	if bp == Genome.BP.ARACH or (caps["bind"] > 0.55 and caps["home_layer"] == "elevated"): return "web_hall"
	if bp == Genome.BP.AVIAN: return "nest_cluster"
	if caps["water"] > 0.4 and caps["deposit"] > 0.3: return "lodge"
	if caps["excavate"] > 0.45: return "warren"
	if caps["deposit"] > 0.4: return "mound_hut"
	if caps["weave"] > 0.4: return "woven_hut"
	return "burrow_nook"

## Per-tick pollution emitted by each kind of working structure (before cleaner technology).
const POLLUTION := {"forge": 0.0004, "factory": 0.0012, "grid": 0.0003, "port": 0.0006, "core": 0.0002, "workshop": 0.0001}
const COSTS := {"shelter": 8.0, "store": 6.0, "farm": 9.0, "water_work": 18.0, "road": 5.0, "defense": 12.0, "workshop": 14.0, "monument": 30.0,
	"forge": 22.0, "factory": 40.0, "grid": 60.0, "port": 90.0, "core": 150.0}


## ------------------------------------------------------------------ eras: primitive -> advanced
const ERA_NAMES := ["Primitive", "Settled", "Engineered", "Industrial", "Electric", "Orbital", "Ascendant"]
const RESEARCH_PACE := 0.48    # calibration: first orbit came at ~tick 900-1000 vs the 1300-1500 design target
const ERA_XP := [0.0, 25.0, 90.0, 220.0, 450.0, 800.0, 1300.0]     # ~1300-1500 ticks for an average civ to reach the top
const AMBITIONS := ["economic", "military", "technological"]
## structures a civ can raise, and the era that unlocks each (a primitive people has shelters, stores and little else)
const STRUCT_ERA := {"shelter": 0, "store": 0, "farm": 1, "road": 1, "defense": 1, "water_work": 1, "workshop": 1, "monument": 2,
	"forge": 2, "factory": 3, "grid": 4, "port": 5, "core": 6}
## function preferences per ambition (what a people that seeks that kind of dominion tries to invent first)
const FN_BIAS := {
	"military": ["pierce", "cut", "pound", "armor", "trap", "launcher", "engine"],
	"economic": ["carry", "contain", "float", "preserve", "wheel", "loom", "irrigate", "sense"],
	"technological": ["lever", "kiln", "engine", "circuit", "lens", "cell", "mind_core", "launcher"],
}

## The technological route a body naturally takes (branching, not one shared ladder): what it can physically transform.
static func tech_path(g: PackedFloat32Array, bp: int) -> String:
	var T := func(n: String) -> float: return g[Genome.IDX[n]]
	var aquatic := Genome.aquatic_bp(bp)
	var sc := {
		"thermal": (0.5 * T.call("c_manip") + 0.3 * T.call("c_plan") + 0.2 * T.call("strength")) * (0.15 if aquatic else 1.0) * (0.5 if bp == Genome.BP.INSECT or bp == Genome.BP.ARACH else 1.0),
		"biological": T.call("secrete") * 0.8 + (0.3 if (bp == Genome.BP.INSECT or bp == Genome.BP.ARACH or bp == Genome.BP.MOLLUSC) else 0.0) + 0.1 * T.call("c_coop"),
		"hydraulic": T.call("aqua") * 0.85 + (0.35 if aquatic else 0.0),
		"subterranean": T.call("burrow") * 0.95,
		"aerial": (0.75 if (bp == Genome.BP.AVIAN or bp == Genome.BP.BAT) else 0.0) + T.call("wing") * 0.3 + T.call("climb") * 0.15,
	}
	var best := "thermal"; var bv := -1.0
	for k in sc:
		if sc[k] > bv: bv = sc[k]; best = k
	return best

## What this people seeks: economic, military or technological dominion, from body, mind and surroundings.
static func choose_ambition(sim: EcoSim, g: PackedFloat32Array, bp: int, caps: Dictionary, r: int, soc: String = "") -> String:
	var T := func(n: String) -> float: return g[Genome.IDX[n]]
	var mil: float = 0.5 * T.call("aggr") + 0.3 * T.call("strength") + 0.2 * T.call("armor") + 0.15 * T.call("toxin") + (0.2 if T.call("carniv") > 0.6 else 0.0) + 0.3 * (1.0 - sim.fert[r])
	var eco: float = 0.4 * T.call("c_comm") + 0.35 * T.call("c_coop") + 0.3 * T.call("social") + 0.3 * float(caps["transport"]) + 0.25 * float(caps["cultivate"]) + 0.3 * sim.fert[r]
	var tec: float = 0.45 * T.call("c_curio") + 0.35 * T.call("c_manip") + 0.3 * T.call("c_plan") + 0.2 * T.call("c_learn") + 0.15 * absf(sim.elev[r] - 0.5)
	var pri: Array = Society.AMB.get(soc, [0.0, 0.0, 0.0])
	var scores := {"military": mil / 1.35 + pri[1], "economic": eco / 2.3 + pri[0], "technological": tec / 1.2 + pri[2]}
	var best := "economic"; var bv := -1.0
	for k in scores:
		var v: float = scores[k] + sim.rng.randf() * 0.12
		if v > bv: bv = v; best = k
	return best

static func era_name(civ: Dictionary) -> String:
	return ERA_NAMES[int(civ.get("era", 0))]

## Era gates need knowledge, not only time: you cannot industrialise without having invented the machines.
static func _keystone(civ: Dictionary, k: int) -> bool:
	var know: Dictionary = civ["know"]
	if know.size() < 2 + k: return false
	if k >= 2:
		for fn in know:
			if Invention.era_of(fn) >= k - 1: return true
		return false
	return true

## A civilisation is its people: its working genome (and so its tools and building abilities) tracks what natural selection does to the
## demes that belong to it, weighted by numbers.
static func _refresh_genome(sim: EcoSim, civ: Dictionary) -> void:
	var acc := Genome.blank(); acc.fill(0.0)
	var tot := 0.0
	for r in civ["regions"]:
		for d in sim.pops[r]:
			if d["sp"] == civ["sp"] and d["civ"] == civ["id"]:
				var g: PackedFloat32Array = d["g"]; var w: float = d["n"]
				for i in Genome.N: acc[i] += g[i] * w
				tot += w
	if tot <= 0.0: return
	for i in Genome.N: acc[i] /= tot
	civ["g"] = acc
	civ["caps"] = capabilities(acc, civ["bp"])

## Every step up the ladder is a crisis to be survived (famine, unrest, rivals at the gate, a bankrupt treasury). A people that fails loses some of its progress
## and must try again after a pause; the strong, fed, orderly and solvent pass most easily.
const CRISIS_KINDS := ["famine", "revolt", "invasion", "bankruptcy"]
static func _era_crisis(sim: EcoSim, civ: Dictionary, nxt: int, fedm: float) -> bool:
	if sim.tick - int(civ.get("crisis_t", -999)) < 60: return false
	if civ.get("crisis_ok", -1) == nxt: return true
	var kind: String = CRISIS_KINDS[sim.rng.randi() % CRISIS_KINDS.size()]
	var strength := 0.0
	match kind:
		"famine": strength = clampf(fedm, 0.0, 1.0)
		"revolt": strength = clampf(1.2 - float(civ.get("unrest", 0.0)), 0.0, 1.0)
		"invasion":
			var hostile := 0
			for k in civ.get("rel", {}): if float(civ.get("rel", {})[k]) < -0.5: hostile += 1
			strength = clampf(0.9 - 0.15 * hostile + 0.1 * float((civ.get("structures", []) as Array).size()) / 40.0, 0.1, 1.0)
		"bankruptcy": strength = 1.0 if float(civ.get("wealth", 0.0)) >= 0.0 else 0.25
	if sim.rng.randf() < 0.35 + 0.6 * strength:
		civ["crisis_ok"] = nxt
		return true
	civ["crisis_t"] = sim.tick
	civ["xp"] = float(civ["xp"]) - 0.12 * (ERA_XP[nxt] - ERA_XP[nxt - 1])
	civ["unrest"] = clampf(float(civ.get("unrest", 0.0)) + 0.15, 0.0, 2.0)
	sim.events.append({"tick": sim.tick, "type": "crisis", "text": "%s stumble at the threshold of the %s age: %s" % [civ.get("name", "?"), ERA_NAMES[nxt], kind], "sp": civ.get("sp", 0), "region": civ.get("home", 0)})
	return false

static func _era_step(sim: EcoSim, civ: Dictionary, pop: float, fedm: float) -> void:
	var era: int = civ["era"]
	if era >= ERA_NAMES.size() - 1: return
	var g: PackedFloat32Array = civ["g"]
	var ci := sim.cog_index(g)
	var know_pts := 0.0
	for fn in civ["know"]: know_pts += float(civ["know"][fn]["score"]) * (1.0 + 0.25 * Invention.era_of(fn))
	var gain := 0.22 * clampf(sqrt(pop / 60.0), 0.55, 1.6) * clampf(ci / 0.4, 0.6, 1.4) * (1.0 if fedm > 0.55 else 0.25) + know_pts * 0.01
	gain *= RESEARCH_PACE * Society.bonus(civ, "research") * (space_race_boost(sim) if civ.get("orbit_t", -1) < 0 else 1.0)
	match civ["ambition"]:
		"technological": gain *= 1.5
		"military": gain *= 0.85
	if civ.get("vassal_of", -1) >= 0: gain *= 0.7
	# catching up: ideas, tools and examples spread, so a people behind the world's leaders learns faster (never past 1.6x) - nobody is left primitive for ever
	if sim.top_era > era: gain *= minf(1.0 + 0.18 * float(sim.top_era - era), 2.2)
	# leaderless peoples (loose confederations of kin cultures: voles, hares) cannot hold big realms, but their many small cultures share ideas: each living kin culture adds 5% (up to +60%)
	if Society.profile(civ)["gov"] == "none":
		gain *= 1.0 + 0.05 * float(mini(maxi(int(sim.kin_count.get(String(civ.get("society", "")), 1)) - 1, 0), 12))
	if float(civ.get("wealth", 0.0)) < 0.0: gain *= 0.8      # a bankrupt state cannot fund its scholars
	civ["xp"] += gain
	var nxt := era + 1
	if civ["xp"] >= ERA_XP[nxt] and _keystone(civ, nxt):
		if nxt >= 2 and not _era_crisis(sim, civ, nxt, fedm): return
		civ["era"] = nxt
		Doctrine.on_new_era(sim, civ, nxt)
		sim.events.append({"tick": sim.tick, "type": "era", "text": ("%s enter the %s age: %s" % [civ["name"], ERA_NAMES[nxt], Society.innovation_for_era(civ, nxt)]) + (". " + EraFlavor.line(str(civ.get("society", "")), nxt) if EraFlavor.line(str(civ.get("society", "")), nxt) != "" else ""), "sp": civ["sp"], "region": civ["home"]})

const RUIN_LIFE := 400

static func found(sim: EcoSim, deme: Dictionary, r: int) -> Dictionary:
	var sp: int = deme["sp"]
	# a deme near a living civ of its own species joins it (one culture spreads; it does not re-found itself)
	for c in sim.civs:
		if c["collapsed"] < 0 and c["sp"] == sp:
			for cr in c["regions"]:
				if absi(cr % EcoSim.RW - r % EcoSim.RW) <= 3 and absi(cr / EcoSim.RW - r / EcoSim.RW) <= 3:
					if not c["regions"].has(r): c["regions"].append(r)
					deme["civ"] = c["id"]
					return c
	var bp: int = sim.species[sp]["bp"]
	var caps := capabilities(deme["g"], bp)
	var civ := {
		"id": sim.civs.size(), "sp": sp, "bp": bp, "name": _civ_name(sim, sp), "home": r, "regions": [r], "founded": sim.tick, "collapsed": -1, "grace_until": sim.tick + 60,
		"caps": caps, "g": deme["g"].duplicate(), "know": {}, "structures": [], "bp_pts": 6.0, "pop": deme["n"],
		"culture": {"raided": 0, "flooded": 0, "famine": 0, "victory": 0, "traded": 0, "sky_raids": 0, "inventions": 0},
		"rel": {}, "famine_t": 0, "leader": _leader_name(sim), "leader_born": sim.tick, "law": "", "heirlooms": [], "state": "tribe",
		"society": Society.id_for(sim.species[sp]["arch"], bp), "era": 0, "xp": 0.0, "path": tech_path(deme["g"], bp), "ambition": choose_ambition(sim, deme["g"], bp, caps, r, Society.id_for(sim.species[sp]["arch"], bp)), "wealth": 0.0, "vassal_of": -1, "dominion": 0.0, "unrest": 0.0, "allies": [], "domestic": {},
	}
	var prof: Dictionary = Society.PROFILES[civ["society"]]
	if prof["gov"] == "none": civ["leader"] = ""                       # solitary territories and leaderless swarms: nobody rules
	civ["leader_title"] = prof["title"]
	if sim.heritage.has(sp):
		var h: Dictionary = sim.heritage[sp]
		civ["era"] = int(h["era"]); civ["xp"] = ERA_XP[int(h["era"])]
		for fn in h["know"]: civ["know"][fn] = h["know"][fn].duplicate(true)
		civ["reborn"] = true
		sim.heritage.erase(sp)
	deme["civ"] = civ["id"]
	sim.civs.append(civ)
	sim.events.append({"tick": sim.tick, "type": "civ", "text": "The %s found %s (%s dwellers, %s society) and seek %s dominion by the %s way. " % [sim.species[sp]["name"], civ["name"], caps["home_layer"], Society.PROFILES[civ["society"]]["growth"], civ["ambition"], civ["path"]] + KindLines.dawn(str(civ["society"])), "sp": sp, "region": r})
	return civ

static func _civ_name(sim: EcoSim, sp: int) -> String:
	var used := {}
	for c in sim.civs: if c["collapsed"] < 0: used[c["name"]] = true
	var soc := Society.id_for(sim.species[sp]["arch"], sim.species[sp]["bp"])
	var nm := Naming.pick(soc, sim.rng, used)
	if nm != "": return nm
	nm = "%s %s" % [(Naming.SETS.get(soc, Naming.GENERIC)[0] as Array)[0], (Naming.SETS.get(soc, Naming.GENERIC)[1] as Array)[0]]
	var n := 2
	while used.has("%s %s" % [nm, _roman(n)]): n += 1
	return "%s %s" % [nm, _roman(n)]

static func _roman(n: int) -> String:
	var out := ""
	for pair in [[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]:
		while n >= pair[0]: out += pair[1]; n -= pair[0]
	return out

static func _leader_name(sim: EcoSim) -> String:
	var a := ["Ka", "Ti", "Mo", "Ra", "Su", "Vi", "Ne", "Lo", "Ba", "Ze"]
	return a[sim.rng.randi() % a.size()] + a[sim.rng.randi() % a.size()].to_lower() + ["n", "r", "s", "x", "l"][sim.rng.randi() % 5]

# ------------------------------------------------------------------ per-season step
static var profiling := false
static var prof := {}
static func _tm(key: String, t0: int) -> void:
	prof[key] = int(prof.get(key, 0)) + Time.get_ticks_usec() - t0

static func step(sim: EcoSim, civ: Dictionary) -> void:
	if civ["collapsed"] >= 0: return
	Doctrine.step(sim, civ)
	Wonders.step(sim, civ)
	# population & hunger from the living demes
	var pop := 0.0; var fed := 0.0; var cnt := 0
	for r in civ["regions"]:
		for d in sim.pops[r]:
			if d["sp"] == civ["sp"]:
				pop += d["n"]; fed += d["fed"]; cnt += 1
				d["civ"] = civ["id"]
	civ["pop"] = pop
	_recount(civ)
	var fedm := minf(fed / maxf(cnt, 1) * (1.0 + 0.4 * (Society.bonus(civ, "food") - 1.0)) + 0.05 * civ.get("domestic", {}).size(), 1.0)
	if fedm < 0.45: civ["famine_t"] += 1
	else: civ["famine_t"] = maxi(civ["famine_t"] - 1, 0)
	if civ["famine_t"] == 6:
		civ["culture"]["famine"] += 1
		sim.events.append({"tick": sim.tick, "type": "famine", "text": (FlavorText.disaster("famine", sim.tick, civ["name"]) + ". " + FamineLines.line(str(sim.species[civ["sp"]]["arch"]))).strip_edges(), "sp": civ["sp"], "region": civ["home"]})
	# how few a people can be before it dies out depends on its trophic place: predators (pike, snappers, crabs, stoats) are rare by nature,
	# so a fixed floor of 12 made every predator culture "collapse by attrition" however well it lived (seen in the year-312 report)
	var min_pop: float = 12.0 * (1.0 - 0.6 * clampf(float(civ["g"][Genome.I_CARNIV]), 0.0, 1.0))
	# a rare kind of animal is not a dying one: judge attrition against what this people has itself been (its peak numbers), not an absolute headcount
	civ["peak_pop"] = maxf(pop, float(civ.get("peak_pop", 0.0)) * 0.998)          # old spikes fade: a boom 700 ticks ago is not the standard to be judged by
	min_pop = minf(min_pop, maxf(3.0, (0.4 - 0.2 * clampf(float(civ["g"][Genome.I_CARNIV]), 0.0, 1.0)) * float(civ["peak_pop"])))      # hunters swing harder with their prey: a fall to a fifth of peak, not two fifths
	# attrition needs a SUSTAINED shortfall (25 ticks), not one bad season: small-bodied peoples swing with predators and weather
	if pop < min_pop: civ["low_t"] = int(civ.get("low_t", 0)) + 1
	else: civ["low_t"] = maxi(int(civ.get("low_t", 0)) - 2, 0)
	if (int(civ.get("low_t", 0)) >= 25 or civ["famine_t"] > 30) and sim.tick >= int(civ.get("grace_until", 0)):      # experiments may grant a founding grace period
		_collapse(sim, civ, "starvation" if civ["famine_t"] > 30 else "attrition")
		return
	# leader succession: only peoples that actually have leaders (ant workers decide by pheromone feedback, spiders live alone)
	var prof: Dictionary = Society.profile(civ)
	if prof["gov"] != "none" and sim.tick - civ["leader_born"] > (200 if prof["gov"] == "queen" else 80) + sim.rng.randi() % 40:
		var old: String = civ["leader"]
		civ["leader"] = _leader_name(sim); civ["leader_born"] = sim.tick
		var ttl: String = String(prof["title"])
		var verb := FlavorText.succession(str(prof["gov"]))
		sim.events.append({"tick": sim.tick, "type": "succession", "text": "%s %s %s as %s of %s" % [civ["leader"], verb, old, ttl if ttl != "" else "head", civ["name"]], "sp": civ["sp"], "region": civ["home"]})
	if profiling:
		var _t := Time.get_ticks_usec(); if sim.tick % 5 == civ["id"] % 5: _refresh_genome(sim, civ); _tm("refresh", _t)
	else: if sim.tick % 5 == civ["id"] % 5: _refresh_genome(sim, civ)
	if profiling:
		var _t := Time.get_ticks_usec(); _era_step(sim, civ, pop, fedm); _tm("era", _t)
	else: _era_step(sim, civ, pop, fedm)
	if profiling:
		var _t := Time.get_ticks_usec(); _space_step(sim, civ); _tm("space", _t)
	else: _space_step(sim, civ)
	if profiling:
		var _t := Time.get_ticks_usec(); _ambition_step(sim, civ, pop, fedm); _tm("ambition", _t)
	else: _ambition_step(sim, civ, pop, fedm)
	if profiling:
		var _t := Time.get_ticks_usec(); _unrest_step(sim, civ, fedm); _tm("unrest", _t)
	else: _unrest_step(sim, civ, fedm)
	if profiling:
		var _t := Time.get_ticks_usec(); _domestication_step(sim, civ); _tm("domest", _t)
	else: _domestication_step(sim, civ)
	if profiling:
		var _t := Time.get_ticks_usec(); _discover(sim, civ); _tm("discover", _t)
	else: _discover(sim, civ)
	var caps: Dictionary = civ["caps"]
	var ops: float = (caps["excavate"] + caps["deposit"] + caps["bind"] + caps["weave"] + caps["reinforce"]) / 5.0
	var _inc: float = pop * 0.03 * (0.5 + ops * 1.5) * (1.0 if fedm > 0.6 else 0.4) * (1.0 + 0.3 * civ["era"])
	if civ.get("wonder_goal", "") != "":      # a people with a wonder in mind sets a share of its labour aside for it
		civ["wp"] = float(civ.get("wp", 0.0)) + 0.3 * _inc; civ["bp_pts"] += 0.7 * _inc
	else: civ["bp_pts"] += _inc
	if profiling:
		var _t := Time.get_ticks_usec(); _build(sim, civ, fedm); _tm("build", _t)
	else: _build(sim, civ, fedm)
	if profiling:
		var _t := Time.get_ticks_usec(); _decay(sim, civ); _tm("decay", _t)
	else: _decay(sim, civ)
	if profiling:
		var _t := Time.get_ticks_usec(); _effects(sim, civ); _tm("effects", _t)
	else: _effects(sim, civ)
	var _t := Time.get_ticks_usec(); _expand(sim, civ, fedm); if profiling: _tm("expand", _t)

## Resource tags a region offers (see Materials.ROUTE_NEEDS). Seabed counts as ore/deep rock/minerals for peoples that live under water.
static func region_resources(sim: EcoSim, r: int, have: Dictionary) -> void:
	if sim.trees[r] > 0.25: have["fuel"] = true; have["fiber"] = true
	if sim.elev[r] > 0.5: have["ore"] = true
	if sim.elev[r] > 0.65: have["deep"] = true
	if sim.water[r] > 0.2 and sim.water[r] < 0.98: have["water"] = true; have["clay"] = true
	if sim.water[r] > 0.6: have["ore"] = true; have["deep"] = true; have["lime"] = true       # seabed nodules, shell limestone
	if sim.elev[r] > 0.5: have["lime"] = true
	if sim.fert[r] > 0.4: have["soil"] = true
	if sim.water[r] > 0.2 or sim.moist[r] < 0.35: have["sand"] = true
	if sim.moist[r] > 0.3 and sim.trees[r] > 0.1: have["fiber"] = true

static func civ_resources(sim: EcoSim, civ: Dictionary) -> Dictionary:
	var have := {}
	for r in civ["regions"]: region_resources(sim, r, have)
	return have

static func _discover(sim: EcoSim, civ: Dictionary) -> void:
	var g: PackedFloat32Array = civ["g"]
	var era: int = civ["era"]
	var rate := sqrt(civ["pop"]) * 0.012 * g[Genome.I_C_CURIO] * (0.3 + g[Genome.I_C_MANIP]) * (0.3 + g[Genome.I_C_PLAN]) * (1.0 + 0.25 * era)
	if civ["ambition"] == "technological": rate *= 1.5
	rate *= Society.bonus(civ, "research")
	if sim.rng.randf() > rate: return
	var r: int = civ["regions"][sim.rng.randi() % civ["regions"].size()]
	var pool := Materials.available(sim.water[r], sim.trees[r], sim.elev[r], sim.soil[r], g[Genome.I_SECRETE], sim.temp[r] > 0.65 and sim.moist[r] < 0.3)
	for pth in civ.get("paths", [civ["path"]]):
		for m in Materials.processed_for(era, pth, civ_resources(sim, civ)): if not pool.has(m): pool.append(m)
	# which problem to attack: only functions of the reached era or earlier, leaning to the newest and to the people's ambition
	var allowed: Array = []
	for f in Invention.FUNCS:
		if Invention.era_of(f) <= era and Invention.prereqs_met(civ["know"], f): allowed.append(f)
	if allowed.is_empty(): return
	var fn: String = allowed[sim.rng.randi() % allowed.size()]
	var roll := sim.rng.randf()
	if roll < 0.4:
		var frontier: Array = allowed.filter(func(f): return Invention.era_of(f) >= era - 1 and not civ["know"].has(f))
		if not frontier.is_empty(): fn = frontier[sim.rng.randi() % frontier.size()]
	elif roll < 0.5 and era >= 3:
		var sky: Array = ["engine", "circuit", "lens", "cell", "launcher", "mind_core"].filter(func(f): return allowed.has(f) and not civ["know"].has(f))
		if not sky.is_empty(): fn = sky[sim.rng.randi() % sky.size()]
	elif roll < 0.6 and not Doctrine.fn_lean(civ).is_empty() and sim.rng.randf() < 0.5:
		var lean: Array = Doctrine.fn_lean(civ).filter(func(f): return allowed.has(f))
		if not lean.is_empty(): fn = lean[sim.rng.randi() % lean.size()]
	elif roll < 0.6:
		var pref: Array = (Society.profile(civ)["fn"] as Array).filter(func(f): return allowed.has(f))     # what this kind of animal habitually works on
		if not pref.is_empty(): fn = pref[sim.rng.randi() % pref.size()]
	elif roll < 0.7:
		var pref: Array = (FN_BIAS[civ["ambition"]] as Array).filter(func(f): return allowed.has(f))
		if not pref.is_empty(): fn = pref[sim.rng.randi() % pref.size()]
	# learning from example: a people behind the world's leaders can copy what others have shown is possible, building it its own way from its own materials and body
	var assist := 0.0
	if sim.top_era > era and sim.rng.randf() < 0.3:
		var seen: Array = []
		for o in sim.civs:
			if o["collapsed"] >= 0 or o["id"] == civ["id"] or int(o["era"]) <= era: continue
			for f in o["know"]:
				if allowed.has(f) and not civ["know"].has(f) and not seen.has(f): seen.append(f)
		if not seen.is_empty(): fn = seen[sim.rng.randi() % seen.size()]; assist = 1.0
	var design := Invention.best_design(fn, pool, g)
	if design.is_empty(): return
	# explorers sometimes try odd substitutions
	if sim.rng.randf() < 0.35:
		var roles: Array = design.keys()
		design[roles[sim.rng.randi() % roles.size()]] = pool[sim.rng.randi() % pool.size()]
	var inst: float = clampf((float((civ["know"] as Dictionary).size()) - 8.0) / 16.0, 0.0, 1.0) if era >= 3 else 0.0
	var res := Invention.evaluate(fn, design, g, assist, inst)
	if not res["ok"]: return
	var cur: Dictionary = civ["know"].get(fn, {})
	if cur.is_empty() or res["score"] > cur["score"] + 0.05:
		civ["know"][fn] = {"score": res["score"], "design": design, "tick": sim.tick, "name": Invention.design_name(fn, design)}
		civ["culture"]["inventions"] += 1
		sim.events.append({"tick": sim.tick, "type": "invention", "text": "%s devise the %s. %s" % [civ["name"], Invention.design_name(fn, design), CraftGlossary.what(fn)], "sp": civ["sp"], "region": r})

## Alive structures of a kind. Counted once per tick per civ into a cache (rebuilt by _recount), because every build/ambition/space decision asks several times.
static func _count(civ: Dictionary, kind: String) -> int:
	if civ.has("_cnt"): return int(civ["_cnt"].get(kind, 0))
	var n := 0
	for s in civ["structures"]:
		if s["kind"] == kind and s["state"] == "alive": n += 1
	return n

static func _recount(civ: Dictionary) -> void:
	var c := {}
	for s in civ["structures"]:
		if s["state"] == "alive": c[s["kind"]] = int(c.get(s["kind"], 0)) + 1
	civ["_cnt"] = c

static func _build(sim: EcoSim, civ: Dictionary, fedm: float) -> void:
	if Wonders.try_build(sim, civ): return
	var caps: Dictionary = civ["caps"]
	var pop: float = civ["pop"]
	var shelters := _count(civ, "shelter")
	var need := ""
	var per_region := float(civ["structures"].size()) / maxf(civ["regions"].size(), 1)
	var force_port: bool = int(civ["era"]) >= 5 and civ["know"].has("launcher") and _count(civ, "port") < 1      # a people that can launch builds its spaceport whatever else is crowded
	if not force_port and (per_region >= MAX_PER_REGION + 4 * civ["era"] or civ["structures"].size() >= 160 + 40 * civ["era"]): return          # settlements fill their land; growth must come from expansion or tech
	if force_port: need = "port"
	elif shelters * SHELTER_CAP * (1.0 + 0.12 * civ["know"].size()) * (1.0 + 0.4 * civ["era"]) < pop: need = "shelter"
	elif _count(civ, "store") < maxi(1, shelters / 3): need = "store"
	elif (fedm < 0.8 or _count(civ, "farm") < shelters / 4) and caps["cultivate"] > 0.28: need = "farm"
	elif caps["water"] > 0.4 and _count(civ, "water_work") < 1 and shelters >= 3: need = "water_work"
	elif civ["culture"]["raided"] + civ["culture"]["sky_raids"] > _count(civ, "defense") * 2 and shelters >= 2: need = "defense"
	elif civ["know"].size() > 2 and _count(civ, "workshop") < 1: need = "workshop"
	elif shelters > 3 and _count(civ, "road") < shelters / 2: need = "road"
	elif shelters > 8 and _count(civ, "monument") < 1: need = "monument"
	elif civ["era"] >= 6 and _count(civ, "core") < 1 + shelters / 40: need = "core"
	elif civ["era"] >= 5 and _count(civ, "port") < 1 + shelters / 30: need = "port"
	elif civ["era"] >= 4 and _count(civ, "grid") < 1 + shelters / 20: need = "grid"
	elif civ["era"] >= 3 and _count(civ, "factory") < 1 + shelters / 14: need = "factory"
	elif civ["era"] >= 2 and _count(civ, "forge") < 1 + shelters / 16: need = "forge"
	else: need = "shelter"
	if int(STRUCT_ERA.get(need, 0)) > civ["era"]: need = "shelter"          # a primitive people cannot raise what it has not invented
	var cost: float = COSTS[need]
	if civ["bp_pts"] < cost: return
	civ["bp_pts"] -= cost
	var style := _style_for(civ, need)
	var layer := _layer_for(civ, need, style)
	var r: int = civ["regions"][sim.rng.randi() % civ["regions"].size()]
	var pos := _place(sim, civ, r, style, layer)
	if pos == Vector2i(-1, -1): return
	if civ.has("_cnt"): civ["_cnt"][need] = int(civ["_cnt"].get(need, 0)) + 1
	civ["structures"].append({"kind": need, "style": style, "tile": pos, "region": r, "hp": 1.0, "state": "alive", "built": sim.tick, "age": 0, "civ": civ["id"], "layer": layer, "era": civ["era"]})
	if sim.tick - int(civ.get("last_build_ev", -99)) > 24:
		civ["last_build_ev"] = sim.tick
		sim.events.append({"tick": sim.tick, "type": "build", "text": "%s raise a %s" % [civ["name"], style.replace("_", " ")], "sp": civ["sp"], "region": r})

static func _layer_of(style: String) -> String:
	match style:
		"warren", "burrow_nook", "tunnel_net", "root_cellar": return "underground"
		"lodge", "dam", "canal", "fish_weir", "reed_raft_town": return "aquatic"
		"web_hall", "nest_cluster", "silk_line", "tripline_net", "canopy_walk", "watch_perch": return "elevated"
	return "surface"

static func _style_for(civ: Dictionary, need: String) -> String:
	var caps: Dictionary = civ["caps"]; var bp: int = civ["bp"]
	match need:
		"shelter": return shelter_style(caps, bp)
		"store": return "root_cellar" if caps["excavate"] > 0.4 else ("silk_cocoon_store" if caps["bind"] > 0.5 else "granary")
		"farm": return "fish_weir" if bp == Genome.BP.FISH else "fungus_garden" if bp == Genome.BP.INSECT else ("reed_paddy" if caps["water"] > 0.35 else "seed_plot")
		"water_work": return "dam" if caps["deposit"] > 0.3 else "canal"
		"road": return "tunnel_net" if caps["excavate"] > 0.5 else ("silk_line" if caps["bind"] > 0.5 else ("canopy_walk" if caps["home_layer"] == "elevated" else "trail"))
		"defense": return "tripline_net" if caps["bind"] > 0.45 else ("spike_ring" if caps["deposit"] > 0.3 else "thorn_hedge")
		"workshop": return "forge_hollow" if caps["excavate"] > 0.4 else "workbench"
		"monument": return "cairn_spire"
		"forge": return "forge_hollow" if caps["excavate"] > 0.4 else "kiln_works"
		"factory": return "mill_works"
		"grid": return "signal_net"
		"port": return "launch_spire"
		"core": return "mind_vault"
	return "burrow_nook"

## Advanced works follow the people's home medium (a fish civ builds its factories under water).
static func _layer_for(civ: Dictionary, need: String, style: String) -> String:
	if int(STRUCT_ERA.get(need, 0)) >= 2 and need != "monument": return civ["caps"]["home_layer"]
	return _layer_of(style)

static func _place(sim: EcoSim, civ: Dictionary, r: int, style: String, layer: String = "") -> Vector2i:
	var aquatic := (layer if layer != "" else _layer_of(style)) == "aquatic"
	var cx := (r % EcoSim.RW) * 8 + 4; var cy := (r / EcoSim.RW) * 8 + 4
	var used := {}
	for s0 in civ["structures"]: used[s0["tile"]] = true
	for k in 40:
		var rad := 1.5 + k * 0.18
		var a := sim.rng.randf() * TAU
		var t := Vector2i(clampi(cx + int(cos(a) * rad * 2.0), (r % EcoSim.RW) * 8, (r % EcoSim.RW) * 8 + 7), clampi(cy + int(sin(a) * rad * 2.0), (r / EcoSim.RW) * 8, (r / EcoSim.RW) * 8 + 7))
		if used.has(t): continue
		var wat: float = sim.water[r]
		if aquatic != (wat > 0.35) and style != "dam": continue
		return t
	return Vector2i(-1, -1)

static func _decay(sim: EcoSim, civ: Dictionary) -> void:
	var care := 1.0 if civ["pop"] > 20 else 0.4
	var keep: Array = []
	for s in civ["structures"]:
		s["age"] += 1
		if s["state"] == "ruin":
			# ruins weather away: a landmark for a few centuries, not forever (keeps the world and the save file bounded)
			if not s.has("ruin_t"): s["ruin_t"] = sim.tick
			if sim.tick - int(s["ruin_t"]) > RUIN_LIFE: continue
			keep.append(s); continue
		keep.append(s)
		if s["state"] != "alive": continue
		var rate: float = 0.004 * (1.4 if s["layer"] == "elevated" else 1.0) * (1.0 + (1.0 - civ["caps"]["reinforce"]) * 0.5)
		s["hp"] -= rate * (1.0 - 0.7 * care * minf(civ["bp_pts"] / 10.0 + 0.3, 1.0))
		if s["hp"] <= 0.0: s["state"] = "ruin"; s["hp"] = 0.4; s["ruin_t"] = sim.tick
	civ["structures"] = keep
	_recount(civ)

static func _effects(sim: EcoSim, civ: Dictionary) -> void:
	# industry has a price: each working forge/factory/port fouls its region (recovers slowly once it stops; see EcoSim.pollution).
	# Peoples that have built power cells or a mind core pollute far less: restoration is a technology, not a given.
	var clean: float = 1.0
	if civ["know"].has("cell"): clean *= 0.5
	if civ["know"].has("mind_core"): clean *= 0.5
	if Planet.accord_active(civ, sim.tick): clean *= 0.5
	var emitted := 0.0
	for s0 in civ["structures"]:
		if s0["state"] != "alive": continue
		var em: float = POLLUTION.get(s0["kind"], 0.0)
		if em > 0.0: sim.pollution[s0["region"]] += em * clean; emitted += em * clean
	sim.ghg += emitted
	civ["emit"] = lerpf(float(civ.get("emit", 0.0)), emitted, 0.05)
	var fields := {}
	for s in civ["structures"]:
		if s["state"] != "alive": continue
		var r: int = s["region"]
		match s["style"]:
			"dam", "canal":
				if sim.water[r] < 0.9 and sim.tick % 4 == 0:
					sim.water[r] = minf(sim.water[r] + 0.02, 0.9); sim.trees[r] = maxf(sim.trees[r] - 0.01, 0.0)
					_harm_region(sim, civ, r, "flooded", "layer", "underground", 0.02)
			"tunnel_net", "warren", "hive_mound":
				sim.stab[r] = maxf(sim.stab[r] - 0.004, 0.0)
				if sim.stab[r] < 0.5:
					_harm_region(sim, civ, r, "collapse", "layer", "surface", 0.03)
			"seed_plot", "reed_paddy", "fungus_garden":
				# farming improves a region's yield, but only so far (up to 1.8x its natural capacity), and a region crowded with fields wears out
				fields[r] = int(fields.get(r, 0)) + 1
				sim.trees[r] = maxf(sim.trees[r] - 0.003, 0.0)
	for fr in fields:
		if fields[fr] <= 3:      # a few fields improve the land, up to 1.8x its natural capacity
			sim.plant_k[fr] = minf(sim.plant_k[fr] * (1.0 + 0.002 * fields[fr]), maxf(sim.base_k[fr] * 1.8, 1.0))
		else:                    # soil exhaustion: every field beyond the third takes more out of the land each tick; fallow land recovers (see EcoSim)
			sim.plant_k[fr] = maxf(sim.plant_k[fr] * (1.0 - 0.0006 * (fields[fr] - 3)), sim.base_k[fr] * 0.35)

## Infrastructure harms other civs' structures in the same region (and records who did it).
static func _harm_region(sim: EcoSim, culprit: Dictionary, r: int, kind: String, key: String, val: String, dmg: float) -> void:
	# only civs that actually hold this region can be harmed here (index built once per tick in EcoSim)
	for oid in sim.region_civs.get(r, []):
		var other: Dictionary = sim.civs[oid]
		if other["id"] == culprit["id"] or other["collapsed"] >= 0: continue
		for s in other["structures"]:
			if s["region"] == r and s["state"] == "alive" and s[key] == val:
				s["hp"] -= dmg
				if sim.tick - int(other.get("harm_ev_" + kind, -99)) > 40:
					other["harm_ev_" + kind] = sim.tick
					other["culture"]["flooded"] += 1
					other["rel"][culprit["id"]] = float(other["rel"].get(culprit["id"], 0.0)) - 0.4
					sim.events.append({"tick": sim.tick, "type": "harm", "text": "%s's %s damages %s's %s" % [culprit["name"], "waterworks" if kind == "flooded" else "tunnels", other["name"], "burrows" if kind == "flooded" else "surface halls"], "sp": culprit["sp"], "region": r})

static func _expand(sim: EcoSim, civ: Dictionary, fedm: float, bought: bool = false) -> void:
	var ex: float = Society.bonus(civ, "expand")
	var growth: String = Society.profile(civ)["growth"]
	if growth == "hold" and civ["regions"].size() >= 3 + civ["era"]: return      # solitary territorial peoples hold only a few ranges
	if not bought and (civ["pop"] < 60.0 * civ["regions"].size() / ex or fedm < 0.75 or sim.tick % maxi(2, int(6.0 / ex)) != 0): return
	var r: int = civ["regions"][sim.rng.randi() % civ["regions"].size()]
	var x: int = r % EcoSim.RW + [1, -1, 0, 0][sim.rng.randi() % 4]; var y: int = r / EcoSim.RW + [0, 0, 1, -1][sim.rng.randi() % 4]
	if not sim.in_bounds(x, y): return
	var nr := sim.idx(x, y)
	if civ["regions"].has(nr) or not sim._habitable_for(civ["bp"], {}, nr): return
	if bought: civ["wealth"] -= 60.0
	civ["regions"].append(nr)
	sim.events.append({"tick": sim.tick, "type": "expand", "text": "%s %s a new region" % [civ["name"], "buy into" if bought else "settle"], "sp": civ["sp"], "region": nr})

static func _collapse(sim: EcoSim, civ: Dictionary, why: String) -> void:
	civ["collapsed"] = sim.tick
	civ["collapse_why"] = why
	# the people survive the state: its demes are free to wake into a new culture, which keeps a memory of what its ancestors knew
	# (ruins, songs, craft traditions), less than before. Without this a lineage that fell once could never rise again.
	var keep_era: int = maxi(civ["era"] - 2, 0)
	var heirloom := {}
	for fn in civ["know"]:
		if Invention.era_of(fn) <= keep_era: heirloom[fn] = civ["know"][fn]
	sim.heritage[civ["sp"]] = {"era": keep_era, "know": heirloom, "tick": sim.tick}
	for r in civ["regions"]:
		for d in sim.pops[r]:
			if d["civ"] == civ["id"]:
				d["civ"] = -1
				d["ratchet"] = maxf(d["ratchet"], 90.0)
	for s in civ["structures"]:
		if s["state"] == "alive": s["state"] = "ruin"; s["hp"] = minf(s["hp"], 0.8)
	sim.events.append({"tick": sim.tick, "type": "collapse", "text": ("%s collapses (%s); %d structures stand abandoned. " % [civ["name"], why, civ["structures"].size()]) + KindLines.fall(str(civ.get("society", ""))),
		"detail": "[%s, age %d, pop %.0f, %d regions, era %d, unrest %.2f]" % [civ.get("origin", "dawn"), sim.tick - int(civ["founded"]), float(civ.get("pop", 0.0)), civ["regions"].size(), civ["era"], float(civ["unrest"])], "sp": civ["sp"], "region": civ["home"]})

## Knowledge and conflict between neighbouring civilizations.
static func interact(sim: EcoSim) -> void:
	Memes.mutate(sim)
	if sim.tick % 12 == 0: Planet.step(sim); Innovations.step(sim)
	Personality.step(sim)
	if sim.tick % 6 == 0: Memes.shape(sim)
	Oracle.sample(sim)
	var live := []
	for c in sim.civs:
		if c["collapsed"] < 0: live.append(c)
	# neighbours via a region -> civs map (neighbourhood of 2), not all-pairs x all-region-pairs
	var at := {}
	for c in live:
		for r in c["regions"]:
			if not at.has(r): at[r] = []
			at[r].append(c["id"])
	var pairs := {}
	for c in live:
		var seen := {}
		for r in c["regions"]:
			var cx: int = r % EcoSim.RW; var cy: int = r / EcoSim.RW
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var nx := cx + dx; var ny := cy + dy
					if not sim.in_bounds(nx, ny): continue
					var lst: Array = at.get(sim.idx(nx, ny), [])
					for oid in lst:
						if oid > c["id"] and not seen.has(oid): seen[oid] = true; pairs[Vector2i(c["id"], oid)] = true
	for key in pairs:
		var a: Dictionary = sim.civs[key.x]; var b: Dictionary = sim.civs[key.y]
		if true:
			var close := true
			if not close: continue
			var rel: float = float(a["rel"].get(b["id"], 0.0))
			if not a["rel"].has(b["id"]) and a["sp"] == b["sp"]: rel = 0.5          # same species: kin start friendly
			rel *= 0.97                                                              # grudges and friendships fade without new events
			# trade: complementary knowledge or materials drifts relations up and spreads techniques
			var gain := false
			for fn in b["know"]:
				if not a["know"].has(fn) and sim.rng.randf() < (0.03 + 0.02 * a["g"][Genome.I_C_COMM]) * Society.bonus(a, "trade") * Tongue.factor(a, b):
					# learning requires a body that can use the technique
					if Invention.evaluate(fn, b["know"][fn]["design"], a["g"])["ok"]:
						a["know"][fn] = b["know"][fn].duplicate(); a["know"][fn]["learned_from"] = b["name"]
						a["culture"]["traded"] += 1; gain = true
						sim.events.append({"tick": sim.tick, "type": "trade", "text": "%s learn the %s from %s" % [a["name"], b["know"][fn]["name"], b["name"]], "sp": a["sp"], "region": a["home"]})
			if gain: rel += 0.1
			# peaceful neighbours trade goods, not only techniques
			if rel > 0.25:
				var inc: float = 0.1 * sqrt(minf(a["pop"], b["pop"]))
				if Diplomacy.has_pact(a, b, sim.tick): inc *= 2.0          # a trade pact doubles what the pair earns
				a["wealth"] += inc * Society.bonus(a, "trade"); b["wealth"] += inc * Society.bonus(b, "trade")
				rel += 0.01
			# a shared enemy draws peoples together (everyone fears the hegemon)
			if sim.hegemon >= 0 and sim.hegemon != a["id"] and sim.hegemon != b["id"] and float(a["rel"].get(sim.hegemon, 0.0)) < -0.3 and float(b["rel"].get(sim.hegemon, 0.0)) < -0.3:
				rel += 0.04
			rel = Tongue.contact(sim, a, b, rel)
			Memes.exchange(sim, a, b, rel)
			a["rel"][b["id"]] = clampf(rel, -2.0, 2.0)
			var allied: bool = a["allies"].has(b["id"])
			if rel > 0.85 and not allied and a["allies"].size() < 3 and b["allies"].size() < 3 and a["vassal_of"] != b["id"] and b["vassal_of"] != a["id"]:
				a["allies"].append(b["id"]); b["allies"].append(a["id"])
				sim.events.append({"tick": sim.tick, "type": "alliance", "text": "%s and %s swear an alliance" % [a["name"], b["name"]], "sp": a["sp"], "region": a["home"]})
			elif allied and rel < 0.2:
				a["allies"].erase(b["id"]); b["allies"].erase(a["id"])
			b["rel"][a["id"]] = clampf(float(b["rel"].get(a["id"], 0.0)) * 0.97, -2.0, 2.0)
			# war when hostile, with exhaustion: a pair that just fought rests for a generation
			var last: int = int(a.get("war_t_" + str(b["id"]), -999))
			if sim.tick - last < (30 if a["ambition"] == "military" or b["ambition"] == "military" else 40): continue
			# everyone resists a would-be world ruler: coalition pressure builds against the hegemon
			if sim.hegemon == a["id"]: b["rel"][a["id"]] = float(b["rel"].get(a["id"], 0.0)) - 0.05
			elif sim.hegemon == b["id"]: a["rel"][b["id"]] = float(a["rel"].get(b["id"], 0.0)) - 0.05
			if a.get("transcended_t", -1) >= 0 or b.get("transcended_t", -1) >= 0: continue      # beyond the world's quarrels
			var kin: bool = a.get("society", "") == b.get("society", "x")     # kin cultures squabble but do not wage wars of conquest on each other
			if kin and float(a["rel"].get(b["id"], 0.0)) > -1.6 and float(b["rel"].get(a["id"], 0.0)) > -1.6: continue      # kin never come to blows short of a deep blood feud
			var thr_a := 0.2 if (a["ambition"] == "military" and not kin) else -0.7
			var thr_b := 0.2 if (b["ambition"] == "military" and not kin) else -0.7
			# the coalition: everyone with a grievance against the world ruler is quicker to fight it, and fights harder
			var coal := 1.0
			if sim.hegemon == b["id"]: thr_a = maxf(thr_a, -0.25); coal = 2.2
			elif sim.hegemon == a["id"]: thr_b = maxf(thr_b, -0.25); coal = 2.2
			if Society.profile(a)["war"] in ["avoid", "withdraw", "reciprocal"]: thr_a = -99.0       # these peoples never open a war
			if Society.profile(b)["war"] in ["avoid", "withdraw", "reciprocal"]: thr_b = -99.0
			if float(a["rel"][b["id"]]) < thr_a and sim.rng.randf() < 0.045 * (coal if sim.hegemon == b["id"] else 1.0):
				a["war_t_" + str(b["id"])] = sim.tick; b["war_t_" + str(a["id"])] = sim.tick
				_raid(sim, a, b)
			elif float(b["rel"][a["id"]]) < thr_b and sim.rng.randf() < 0.045 * (coal if sim.hegemon == a["id"] else 1.0):
				a["war_t_" + str(b["id"])] = sim.tick; b["war_t_" + str(a["id"])] = sim.tick
				_raid(sim, b, a)

static func _raid(sim: EcoSim, att: Dictionary, dfn: Dictionary) -> void:
	var sa: float = att["pop"] * (0.5 + att["g"][Genome.I_AGGR]) * (1.0 + 0.3 * att["know"].size()) * (1.0 + 0.5 * att["era"]) * (1.2 if att["ambition"] == "military" else 1.0) * Society.bonus(att, "atk")
	var sd: float = dfn["pop"] * (0.5 + dfn["g"][Genome.I_AGGR] * 0.5) * (1.0 + 0.3 * dfn["know"].size()) * (1.0 + 0.25 * _count(dfn, "defense")) * (1.0 + 0.5 * dfn["era"]) * Society.bonus(dfn, "def") * (1.4 if Society.profile(dfn)["war"] == "mobbing" else 1.0) * (1.8 if Society.profile(dfn)["war"] == "withdraw" else 1.0)
	for al in att["allies"]:
		if al < sim.civs.size() and sim.civs[al]["collapsed"] < 0 and al != dfn["id"]: sa += 0.4 * float(sim.civs[al]["pop"]) * (1.0 + 0.5 * sim.civs[al]["era"])
	for al in dfn["allies"]:
		if al < sim.civs.size() and sim.civs[al]["collapsed"] < 0 and al != att["id"]: sd += 0.4 * float(sim.civs[al]["pop"]) * (1.0 + 0.5 * sim.civs[al]["era"])
	var win := sa * sim.rng.randf_range(0.7, 1.3) > sd * sim.rng.randf_range(0.7, 1.3)
	var w: Dictionary = att if win else dfn; var l: Dictionary = dfn if win else att
	l["culture"]["raided"] += 1
	if att["bp"] == Genome.BP.AVIAN: dfn["culture"]["sky_raids"] += 1
	w["culture"]["victory"] += 1
	Memes.absorb(sim, w, l)
	for r in l["regions"]:
		for d in sim.pops[r]:
			if d["sp"] == l["sp"]: d["n"] *= (0.8 if d["n"] > 12.0 else 0.96)          # a battle thins a big people; it cannot grind a handful to nothing
	var fn_list: Array = l["know"].keys()
	if not fn_list.is_empty():
		var fn: String = fn_list[sim.rng.randi() % fn_list.size()]
		if not w["know"].has(fn) and Invention.evaluate(fn, l["know"][fn]["design"], w["g"])["ok"]:
			w["know"][fn] = l["know"][fn].duplicate()
			sim.events.append({"tick": sim.tick, "type": "theft", "text": "%s seize the secret of the %s" % [w["name"], l["know"][fn]["name"]], "sp": w["sp"], "region": w["home"]})
	for s in l["structures"]:
		if s["state"] == "alive" and sim.rng.randf() < 0.15: s["hp"] -= 0.5
	l["rel"][w["id"]] = float(l["rel"].get(w["id"], 0.0)) - 0.2
	sim.events.append({"tick": sim.tick, "type": "war", "text": "%s defeat %s in battle" % [w["name"], l["name"]], "sp": w["sp"], "region": l["home"]})
	_war_style_effects(sim, att, dfn, w, l, win, sa, sd)
	if win: _strike_colony(sim, w, l)

## How a people fights is part of what it is (docs/STUDY_NOTES_SOCIETIES.md).
static func _war_style_effects(sim: EcoSim, att: Dictionary, dfn: Dictionary, w: Dictionary, l: Dictionary, win: bool, sa: float, sd: float) -> void:
	var style: String = Society.profile(att)["war"]
	match style:
		"raid_absorb":      # ants: raids carry off pupae, which are raised into the winner's workforce
			if win:
				for r in w["regions"]:
					for d in sim.pops[r]:
						if d["sp"] == w["sp"]: d["n"] *= 1.06
		"cannibal":         # spiders and pike: even a won fight is paid for in kin eaten
			for r in att["regions"]:
				for d in sim.pops[r]:
					if d["sp"] == att["sp"]: d["n"] *= 0.93
		"tribute":          # stoats: they cannot hold land, they exact tribute
			if win and l["vassal_of"] < 0 and w["vassal_of"] != l["id"]:
				l["vassal_of"] = w["id"]
				sim.events.append({"tick": sim.tick, "type": "vassal", "text": "%s are forced to pay tribute to %s" % [l["name"], w["name"]], "sp": w["sp"], "region": l["home"]})
			return
	# a decisive victory by a power that seeks conquest takes land (peoples that hold no fixed land do not)
	if win and (att["ambition"] == "military" or sa > sd * 2.0) and sa > sd * 1.4 and Society.profile(w)["growth"] not in ["drift", "herd"]:
		_annex(sim, w, l)

## The winner takes the loser's border region (and what stands on it); a civ left with no land is conquered.
static func _annex(sim: EcoSim, w: Dictionary, l: Dictionary) -> void:
	if l["regions"].is_empty() or w["regions"].is_empty(): return
	if sim.tick - int(w.get("last_annex", -999)) < 60: return          # armies need a generation to digest a conquest
	w["last_annex"] = sim.tick
	var best := -1; var bd := 1e9
	for lr in l["regions"]:
		for wr in w["regions"]:
			var d := absi(lr % EcoSim.RW - wr % EcoSim.RW) + absi(lr / EcoSim.RW - wr / EcoSim.RW)
			if d < bd: bd = d; best = lr
	if best < 0: return
	l["regions"].erase(best)
	if not w["regions"].has(best): w["regions"].append(best)
	var moved: Array = []
	for st in l["structures"]:
		if st["region"] == best and st["state"] == "alive": moved.append(st)
	for st in moved:
		l["structures"].erase(st); st["civ"] = w["id"]; w["structures"].append(st)
	w.erase("_cnt"); l.erase("_cnt")
	w["culture"]["victory"] += 1
	sim.events.append({"tick": sim.tick, "type": "conquest", "text": "%s annex land from %s" % [w["name"], l["name"]], "sp": w["sp"], "region": best})
	if l["regions"].is_empty(): _collapse(sim, l, "conquest")


## ------------------------------------------------------------------ ambition: wealth, vassals, dominion
static func _ambition_step(sim: EcoSim, civ: Dictionary, pop: float, fedm: float) -> void:
	# wealth: surplus of a fed, housed, trading people; economic civs are better at it
	var prod: float = pop * 0.004 * (1.0 + 0.3 * _count(civ, "store") + 0.2 * _count(civ, "farm") + 0.5 * _count(civ, "workshop") + 0.4 * _count(civ, "factory")) * (1.0 + 0.25 * civ["era"])
	prod *= (1.6 if civ["ambition"] == "economic" else 1.0) * Society.bonus(civ, "wealth")
	prod += civ["culture"]["traded"] * 0.02
	prod *= 1.0 - 0.12 * float(mini(Diplomacy.embargoes_on(civ, sim.tick), 4))          # embargoes choke trade income
	civ["wealth"] += prod * (1.0 if fedm > 0.5 else 0.3)
	# upkeep: standing works, a wide realm and rivalries all cost; a treasury can run into debt (floor -60), and debt breeds unrest and stalls research
	var hostile := 0
	for k in civ["rel"]: if float(civ["rel"][k]) < -0.5: hostile += 1
	civ["income"] = prod * (1.0 if fedm > 0.5 else 0.3)
	# upkeep is a share of what the realm earns: works and a wide realm eat into it, rivalries and war footing eat more (so wealth cannot pile up without bound)
	var upkeep: float = prod * clampf(0.30 + 0.0008 * float(civ["structures"].size()) + 0.006 * float(civ["regions"].size()) + 0.06 * float(mini(hostile, 4)), 0.3, 0.85) + 0.0006 * float(civ["structures"].size())
	civ["upkeep"] = upkeep
	civ["wealth"] = maxf(civ["wealth"] - upkeep, -60.0)
	if civ["wealth"] < 0.0: civ["unrest"] = clampf(civ["unrest"] + 0.002, 0.0, 2.0)
	# vassals pay tribute; a vassal is freed when its overlord falls
	var ov: int = civ["vassal_of"]
	if ov >= 0:
		var o: Dictionary = sim.civs[ov]
		if o["collapsed"] >= 0:
			civ["vassal_of"] = -1; civ["free_t"] = sim.tick
			sim.events.append({"tick": sim.tick, "type": "vassal", "text": "%s throw off the fall of %s and stand free" % [civ["name"], o["name"]], "sp": civ["sp"], "region": civ["home"]})
		elif civ["era"] >= o["era"] and civ["pop"] > o["pop"] * 0.7 and sim.rng.randf() < 0.04:
			civ["vassal_of"] = -1; civ["free_t"] = sim.tick
			sim.events.append({"tick": sim.tick, "type": "vassal", "text": "%s rise against %s and break free" % [civ["name"], o["name"]], "sp": civ["sp"], "region": civ["home"]})
		else:
			var tribute: float = prod * 0.25
			civ["wealth"] -= tribute; o["wealth"] += tribute
	var vcost_base := 45.0
	if civ["ambition"] != "economic" or sim.tick % 8 != civ["id"] % 8 or civ["wealth"] < vcost_base or sim.tick - int(civ.get("last_buy", -999)) < 40: return
	# economic dominion: wealth buys a weaker neighbour into its sphere (or, failing that, land)
	for other in sim.civs:
		if other["id"] == civ["id"] or other["collapsed"] >= 0 or other["vassal_of"] >= 0 or sim.hegemon == other["id"]: continue
		if sim.tick - int(other.get("free_t", -999)) < 120: continue          # a people that just won its freedom cannot be bought back at once
		if other["pop"] > civ["pop"] * 0.9 or other["era"] > civ["era"]: continue
		var price: float = vcost_base + 0.4 * other["pop"] + 35.0 * other["era"]        # absorbing a developed people is expensive
		if civ["wealth"] < price: continue
		if float(civ["rel"].get(other["id"], 0.0)) < -0.8: continue
		var near := false
		for ra in civ["regions"]:
			for rb in other["regions"]:
				if absi(ra % EcoSim.RW - rb % EcoSim.RW) <= 3 and absi(ra / EcoSim.RW - rb / EcoSim.RW) <= 3: near = true
		if not near: continue
		civ["wealth"] -= price; civ["last_buy"] = sim.tick
		other["vassal_of"] = civ["id"]
		civ["rel"][other["id"]] = float(civ["rel"].get(other["id"], 0.0)) + 0.3
		sim.events.append({"tick": sim.tick, "type": "vassal", "text": "%s bring %s into their sphere of trade" % [civ["name"], other["name"]], "sp": civ["sp"], "region": civ["home"]})
		return
	if civ["wealth"] >= 60.0: _expand(sim, civ, 1.0, true)

const HEGEMON_SHARE := 0.05      # of habitable regions held directly or through vassals

## Dominion = share of the world's habitable land under a civ (its own plus its vassals'). One civ can rise to hegemony by land
## (military/economic) or by a clear technological lead; the rest of the world then pushes back (see interact()).
static func update_dominion(sim: EcoSim) -> void:
	if sim._hab_count < 0:
		sim._hab_count = 0
		for r in sim.water.size(): if sim.water[r] < 0.9: sim._hab_count += 1
	var by_id := {}
	for c in sim.civs: if c["collapsed"] < 0: by_id[c["id"]] = c
	for id in by_id:
		var c: Dictionary = by_id[id]
		var held := {}
		for r in c["regions"]: held[r] = true
		for oid in by_id:
			var o: Dictionary = by_id[oid]
			if o["vassal_of"] == id: for r in o["regions"]: held[r] = true
		c["dominion"] = (float(held.size()) + 4.0 * float(c.get("colonies", 0))) / maxf(sim._hab_count, 1)
		c["power"] = 100.0 * float(c["dominion"]) + 12.0 * float(c["era"]) + 0.01 * float(c["wealth"]) + 0.03 * float(c["structures"].size()) - 5.0 * float(c["unrest"])
	# world power rank (1 = strongest); a people may only launch a space programme if it is one of the leading powers
	sim.kin_count = {}
	for id in by_id:
		var soc: String = String(by_id[id].get("society", ""))
		sim.kin_count[soc] = int(sim.kin_count.get(soc, 0)) + 1
	sim.top_era = 0
	for id in by_id: sim.top_era = maxi(sim.top_era, int(by_id[id]["era"]))
	var ranked: Array = by_id.values()
	ranked.sort_custom(func(a, b): return a["power"] > b["power"])
	for i in ranked.size(): ranked[i]["power_rank"] = i + 1
	# the space race is among the peoples that can already build rockets (age 5+): rank there, not against every low-age giant on the map
	var cohort: Array = ranked.filter(func(c): return int(c["era"]) >= 5)
	for i in cohort.size(): cohort[i]["power_rank"] = i + 1
	sim.power_leaders = maxi(3, int(ceil(0.5 * cohort.size()))) if not cohort.is_empty() else maxi(3, int(ceil(0.3 * ranked.size())))
	# current hegemon still qualifies?
	if sim.hegemon >= 0:
		var h: Dictionary = sim.civs[sim.hegemon]
		if h["collapsed"] >= 0 or (h["dominion"] < HEGEMON_SHARE * 0.5 and not _tech_lead(sim, h, by_id)):
			sim.events.append({"tick": sim.tick, "type": "hegemony", "text": "The hegemony of %s ends" % h["name"], "sp": h["sp"], "region": h["home"]})
			sim.hegemon = -1
		return
	var best: Dictionary = {}
	for id in by_id:
		var c: Dictionary = by_id[id]
		if c["vassal_of"] >= 0: continue
		var by_land: bool = c["dominion"] >= HEGEMON_SHARE
		if by_land or _tech_lead(sim, c, by_id):
			if best.is_empty() or c["dominion"] > best["dominion"]: best = c
	if not best.is_empty():
		sim.hegemon = best["id"]
		var how := "technological supremacy" if best["dominion"] < HEGEMON_SHARE else ("conquest" if best["ambition"] == "military" else "trade and tribute")
		sim.events.append({"tick": sim.tick, "type": "hegemony", "text": "%s rise to world hegemony through %s (%s age)" % [best["name"], how, ERA_NAMES[best["era"]]], "sp": best["sp"], "region": best["home"]})

## Technological supremacy: orbital-age or beyond, and a full age ahead of every rival.
static func _tech_lead(sim: EcoSim, c: Dictionary, by_id: Dictionary) -> bool:
	if c["era"] < 5: return false
	for id in by_id:
		if id == c["id"]: continue
		var o: Dictionary = by_id[id]
		if o["era"] > c["era"]: return false
		if o["era"] == c["era"] and int(o.get("colonies", 0)) + 3 > int(c.get("colonies", 0)): return false      # equals in era are separated by their sky works
	return true
## ------------------------------------------------------------------ internal strain, schism, domestication
## How many regions a culture can hold together, by how it governs itself (a queen's colony coheres far better than a pack of solitary territories).
## Bound on simultaneously living cultures: the world has room for only so many peoples (keeps the simulation fast and the history legible).
const MAX_LIVE_CIVS := 45
const COHESION := {"queen": 12, "matriline": 8, "elders": 8, "pair": 5, "hierarchy": 6, "alpha": 4, "chorus": 5, "none": 3}

static func _unrest_step(sim: EcoSim, civ: Dictionary, fedm: float) -> void:
	var gov: String = Society.profile(civ)["gov"]
	var limit: float = float(COHESION.get(gov, 4)) + 1.5 * civ["era"]
	var u: float = civ["unrest"]
	var excess: float = float(civ["regions"].size()) - limit
	u += 0.012 * (minf(excess, 8.0) if excess > 0.0 else excess)          # the strain of overreach is capped: beyond ~8 regions over, more land adds no more unrest, only the schism risk
	if civ["famine_t"] > 3: u += 0.02
	if civ["vassal_of"] >= 0: u += 0.012
	if sim.hegemon == civ["id"]: u += 0.006          # the burden of ruling the world: overextension grows with tenure
	u -= 0.008
	# a rich state can buy order (garrisons, courts, grain doles) at a price in wealth per region held; it only offsets a moderate overreach
	var w: float = float(civ.get("wealth", 0.0)); var nreg: int = civ["regions"].size()
	if u > 0.3 and w > 20.0 + 1.5 * nreg:
		civ["wealth"] = w - 1.2 * nreg
		u -= 0.03 * (1.0 + 0.3 * float(civ["era"])) * (2.0 if w > 100.0 * float(nreg) else 1.0)      # courts, police and bureaucracy grow with the age; a very rich state governs far better
	civ["unrest"] = clampf(u, 0.0, 2.0)
	if civ["unrest"] >= 1.5 and civ["regions"].size() >= 4 and sim.tick - int(civ.get("last_schism", -999)) > 120 and sim.rng.randf() < 0.05:
		# the world has room for only so many peoples, but an empire stretched to twice what its governance can hold breaks regardless
		# (otherwise the cap protects the very giants that should fall: a 82-region ant empire at maximum unrest held for 400 years)
		var overstretched: bool = float(civ["regions"].size()) >= 3.0 * limit and sim.live_civs < MAX_LIVE_CIVS + 60      # a hard ceiling remains: first test (2x, no ceiling) produced 157 living civs
		var kin := 0
		for o in sim.civs: if o["collapsed"] < 0 and o.get("society", "") == civ.get("society", ""): kin += 1
		if (sim.live_civs < MAX_LIVE_CIVS or overstretched) and kin < MAX_CULTURES_PER_SOCIETY + 4: _schism(sim, civ)

## Civil war: the far half of an overstretched culture breaks away as a new civilisation (same people, same knowledge, bitter feud).
static func _schism(sim: EcoSim, civ: Dictionary) -> void:
	var regs: Array = civ["regions"].duplicate()
	var home: int = civ["home"]
	regs.sort_custom(func(a, b): return absi(a % EcoSim.RW - home % EcoSim.RW) + absi(a / EcoSim.RW - home / EcoSim.RW) > absi(b % EcoSim.RW - home % EcoSim.RW) + absi(b / EcoSim.RW - home / EcoSim.RW))
	var moved: Array = regs.slice(0, maxi(1, regs.size() / 2))
	var nc: Dictionary = civ.duplicate(true)
	nc["id"] = sim.civs.size(); nc["regions"] = moved.duplicate(); nc["home"] = moved[0]; nc["founded"] = sim.tick; nc["collapsed"] = -1; nc["origin"] = "schism"; nc["peak_pop"] = 0.0; nc["grace_until"] = sim.tick + 60
	nc["name"] = _civ_name(sim, civ["sp"]); nc["leader"] = "" if civ["leader"] == "" else _leader_name(sim); nc["leader_born"] = sim.tick
	nc["last_schism"] = sim.tick; civ["last_schism"] = sim.tick
	nc["structures"] = []; nc["unrest"] = 0.1; nc["vassal_of"] = -1; nc["allies"] = []; nc["wealth"] = civ["wealth"] * 0.4; nc["rel"] = {civ["id"]: -1.0}
	nc["culture"] = civ["culture"].duplicate(); nc["pop"] = civ["pop"] * 0.5
	civ["wealth"] *= 0.6; civ["unrest"] = 0.4; civ["rel"][nc["id"]] = -1.0
	Memes.drift(sim, nc)
	for r in moved: civ["regions"].erase(r)
	for st in civ["structures"].duplicate():
		if moved.has(st["region"]):
			civ["structures"].erase(st); st["civ"] = nc["id"]; nc["structures"].append(st)
	civ.erase("_cnt"); nc.erase("_cnt")
	sim.civs.append(nc)
	for r in moved:
		for d in sim.pops[r]:
			if d["sp"] == civ["sp"]: d["civ"] = nc["id"]
	sim.events.append({"tick": sim.tick, "type": "schism", "text": "Civil war: %s breaks away from %s" % [nc["name"], civ["name"]], "sp": civ["sp"], "region": nc["home"]})

## Keeping other species: a farming people with the means takes in a gentle local species (fed, guarded, bred for temperament),
## which feeds them and changes the animals themselves. Only species a people can really handle qualify (size, medium, no minds of their own).
static func _domestication_step(sim: EcoSim, civ: Dictionary) -> void:
	if civ["era"] < 1 or sim.tick % 10 != civ["id"] % 10: return
	var dom: Dictionary = civ["domestic"]
	# effects on existing livestock
	for sp in dom:
		for r in civ["regions"]:
			for d in sim.pops[r]:
				if d["sp"] == sp:
					d["n"] *= 1.012
					var g: PackedFloat32Array = d["g"]
					g[Genome.IDX["aggr"]] = clampf(g[Genome.IDX["aggr"]] - 0.01, 0.0, 1.0)
					g[Genome.IDX["fertility"]] = clampf(g[Genome.IDX["fertility"]] + 0.006, 0.0, 1.0)
					g[Genome.IDX["fur"]] = clampf(g[Genome.IDX["fur"]] + 0.004, 0.0, 1.0)
	if dom.size() >= 3 or civ["caps"]["cultivate"] < 0.25: return
	var m_civ := sim.mass_of(civ["g"], civ["bp"])
	var best := -1; var bn := 0.0
	for r in civ["regions"]:
		for d in sim.pops[r]:
			if d["sp"] == civ["sp"] or dom.has(d["sp"]) or d["civ"] >= 0: continue
			var g: PackedFloat32Array = d["g"]
			var bp2: int = sim.species[d["sp"]]["bp"]
			if g[Genome.I_CARNIV] > 0.4 or sim.cog_index(g) > 0.2: continue
			if Genome.aquatic_bp(bp2) != Genome.aquatic_bp(civ["bp"]): continue
			var m := sim.mass_of(g, bp2)
			if m < m_civ * 0.3 or m > m_civ * 8.0: continue
			if d["n"] > bn: bn = d["n"]; best = d["sp"]
	if best >= 0 and bn > 30.0 and sim.rng.randf() < 0.3:
		dom[best] = sim.tick
		sim.events.append({"tick": sim.tick, "type": "domestication", "text": "%s begin to keep the %s" % [civ["name"], sim.species[best]["name"]], "sp": civ["sp"], "region": civ["home"]})


## ------------------------------------------------------------------ the shared goal: reaching space
## Every sentient people works toward the sky by its own road (thermal rockets, grown biological launchers, buoyant lifters, pressure-driven
## vessels from the deep, deep-bore mass drivers). The first to reach orbit lights the way: every other people's research quickens.
const SKY_BODIES := ["the greater moon", "the lesser moon", "the ember planet", "the ringed giant's moon", "the ice world", "the asteroid belt", "the far moon", "the outer rock"]
const MAX_COLONIES := 8
const MAX_CULTURES_PER_SOCIETY := 8      # no single kind of people fills the world with separate cultures (keeps lineages comparable)

static func _space_step(sim: EcoSim, civ: Dictionary) -> void:
	if civ.get("orbit_t", -1) >= 0:
		if civ["era"] >= 6 and civ.get("settled_t", -1) < 0 and sim.tick - civ["orbit_t"] > 80 and _count(civ, "core") >= 1:
			civ["settled_t"] = sim.tick
			sim.events.append({"tick": sim.tick, "type": "space", "text": "%s settle the sky: their works now stand beyond the world" % civ["name"], "sp": civ["sp"], "region": civ["home"]})
		if civ.get("settled_t", -1) >= 0: _sky_arc(sim, civ)
		return
	if civ["era"] >= 5 and civ["know"].has("launcher") and _count(civ, "port") >= 1 and civ["xp"] >= ERA_XP[5] * 1.05:
		if not _space_programme(sim, civ): return
		civ["orbit_t"] = sim.tick
		var first: bool = sim.space_first < 0
		if first: sim.space_first = civ["id"]
		sim.events.append({"tick": sim.tick, "type": "space", "text": "%s reach orbit%s: a %s climbs beyond the sky" % [civ["name"], " first of all peoples" if first else "", civ["know"]["launcher"]["name"]], "sp": civ["sp"], "region": civ["home"]})


## Reaching orbit is the prize of being a leading power, not a research milestone: the people must rank among the strongest, keep order at home
## and pay for a long programme (stages: rockets, launch site, satellite, crewed flight). War, unrest, a fall in rank or an empty treasury stall it.
const SPACE_STAGES := ["rocket works", "launch site", "first satellite", "crewed flight"]
const SPACE_COST := 0.35           # wealth per tick while the programme runs
const SPACE_TICKS := 320.0         # ticks of uninterrupted funding for the whole programme
static func _space_programme(sim: EcoSim, civ: Dictionary) -> bool:
	var prog: float = civ.get("space_prog", 0.0)
	var rank: int = int(civ.get("power_rank", 999))
	var slack: int = maxi(2, sim.power_leaders / 2)          # a programme already under way tolerates a small slip in rank (no flicker at the boundary)
	var waited: int = int(civ.get("space_wait", 0)) / 120          # every 120 ticks spent shut out widens the door by one rank: no people is excluded for ever by its rank alone
	var leading: bool = rank <= sim.power_leaders + waited or (prog >= 0.25 and rank <= sim.power_leaders + slack + waited) or sim.hegemon == civ["id"]
	if not leading: civ["space_wait"] = int(civ.get("space_wait", 0)) + 1
	var stable: bool = civ["unrest"] < 1.3 and civ["vassal_of"] < 0
	var funded: bool = civ["wealth"] >= 10.0
	if leading and stable and funded:
		civ["wealth"] -= maxf(SPACE_COST, 0.45 * float(civ.get("income", 0.0)))     # the programme takes nearly half of what the state earns
		var before := int(prog * 4.0)
		prog += (1.0 + Wonders.bonus(civ, "space")) / SPACE_TICKS
		civ["space_prog"] = prog
		if int(prog * 4.0) > before and prog < 1.0:
			sim.events.append({"tick": sim.tick, "type": "space", "text": "%s complete the %s of their space programme" % [civ["name"], SPACE_STAGES[clampi(before, 0, 3)]], "sp": civ["sp"], "region": civ["home"]})
	else:
		var was: float = prog
		prog = maxf(prog - (0.5 if not leading or not stable else 0.25) / SPACE_TICKS, 0.0)
		civ["space_prog"] = prog
		if was >= 0.25 and prog < 0.25 * floorf(was / 0.25) and sim.tick - int(civ.get("prog_warn", -999)) > 100:
			civ["prog_warn"] = sim.tick
			sim.events.append({"tick": sim.tick, "type": "space", "text": "%s's space programme falters (%s)" % [civ["name"], "no longer a leading power" if not leading else ("unrest at home" if not stable else "an empty treasury")], "sp": civ["sp"], "region": civ["home"]})
	return prog >= 1.0

## One line for the HUD: what stands between this people and orbit.
static func orbit_blocker_text(sim: EcoSim, civ: Dictionary) -> String:
	if civ.get("orbit_t", -1) >= 0: return "In orbit since tick %d" % int(civ["orbit_t"])
	var rank: int = int(civ.get("power_rank", 999))
	if int(civ.get("era", 0)) < 5: return "Orbit: reach the %s age first (now %s)" % [ERA_NAMES[5], ERA_NAMES[int(civ.get("era", 0))]]
	var know: Dictionary = civ.get("know", {})
	for need in ["launcher"]:
		if not know.has(need): return "Orbit: invent a launcher (needs %s)" % ", ".join(Invention.PREREQ["launcher"].filter(func(f): return not know.has(f)))
	if _count(civ, "port") < 1: return "Orbit: build a spaceport"
	if rank > sim.power_leaders and sim.hegemon != civ.get("id", -1): return "Orbit: rank %d of the world powers; must be top %d" % [rank, sim.power_leaders]
	if float(civ.get("unrest", 0.0)) >= 1.3: return "Orbit: unrest at home stalls the programme"
	if float(civ.get("wealth", 0.0)) < 10.0: return "Orbit: the treasury cannot fund a programme"
	return "Space programme %d%%" % int(100.0 * float(civ.get("space_prog", 0.0)))

## After the sky is settled: colonies on other bodies (they cost wealth, add dominion, and can be struck by rivals),
## then transcendence, the terminal state of a people that has built a mind core and filled its sky.
static func _sky_arc(sim: EcoSim, civ: Dictionary) -> void:
	if civ.get("transcended_t", -1) >= 0: return
	var cols: int = civ.get("colonies", 0)
	if cols < MAX_COLONIES and sim.tick - int(civ.get("last_colony", civ["settled_t"])) >= 100 and civ["wealth"] >= 40.0 * (cols + 1):
		civ["wealth"] -= 40.0 * (cols + 1)
		civ["colonies"] = cols + 1; civ["last_colony"] = sim.tick
		sim.events.append({"tick": sim.tick, "type": "space", "text": "%s found a colony on %s (%d held)" % [civ["name"], SKY_BODIES[cols], cols + 1], "sp": civ["sp"], "region": civ["home"]})
	if civ.get("colonies", 0) >= 6 and civ["know"].has("mind_core") and sim.tick - civ["settled_t"] > 400:
		civ["transcended_t"] = sim.tick
		var first: bool = sim.transcended_first < 0
		if first: sim.transcended_first = civ["id"]
		sim.events.append({"tick": sim.tick, "type": "space", "text": "%s transcend%s: their minds and works pass beyond the world's story" % [civ["name"], " first of all peoples" if first else ""], "sp": civ["sp"], "region": civ["home"]})
		_release_lands(sim, civ)

## A transcended people keeps only its home region (a sacred site) and its colonies; its other lands pass back to the world. The kin
## who stayed behind are free to wake into cultures of their own (they keep the minds, not the state), so ascending does not freeze the map.
static func _release_lands(sim: EcoSim, civ: Dictionary) -> void:
	var home: int = civ["home"]
	var freed := 0
	for r in civ["regions"].duplicate():
		if r == home: continue
		for d in sim.pops[r]:
			if d["civ"] == civ["id"]:
				d["civ"] = -1; d["ratchet"] = maxf(d["ratchet"], 60.0); freed += 1
		civ["regions"].erase(r)
	for st in civ["structures"]:
		if st["region"] != home and st["state"] == "alive":
			st["state"] = "ruin"; st["hp"] = 0.6; st["ruin_t"] = sim.tick       # left standing as ruins: monuments of those who went
	civ.erase("_cnt")
	if freed > 0:
		sim.events.append({"tick": sim.tick, "type": "space", "text": "%s leave their lands to their kin (%d peoples stay behind)" % [civ["name"], freed], "sp": civ["sp"], "region": home})

## A rival with its own sky works can strike a colony.
static func _strike_colony(sim: EcoSim, att: Dictionary, dfn: Dictionary) -> void:
	if att.get("colonies", 0) <= 0 or dfn.get("colonies", 0) <= 0 or sim.rng.randf() > 0.3: return
	dfn["colonies"] = int(dfn["colonies"]) - 1
	sim.events.append({"tick": sim.tick, "type": "space", "text": "%s strike a colony of %s from orbit (%d left)" % [att["name"], dfn["name"], dfn["colonies"]], "sp": att["sp"], "region": dfn["home"]})

## The space race: once anyone has reached orbit, every other living people's research is pushed along (they have seen it can be done).
static func space_race_boost(sim: EcoSim) -> float:
	return 1.3 if sim.space_first >= 0 else 1.0
