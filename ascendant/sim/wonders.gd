class_name Wonders
## Wonders: one-of-a-kind works that any people able to invent the underlying craft may raise, in the manner its own body builds. The first to finish a wonder holds it
## (the claim travels with the building: conquest or ruin moves it). Nothing locks a people in: its goal is re-chosen every 120 ticks and at once if a rival finishes first,
## it may build several different wonders, and it never needs a particular doctrine, path or species to qualify - only the function (tool) and an age.
## bonus keys as Society plus "space" (speeds the space programme).
const CATALOG := {
	"great_granary":   {"name": "the Great Granary", "fn": "preserve", "era": 2, "cost": 70.0, "bonus": {"food": 0.25, "pop": 0.1}},
	"lighthouse":      {"name": "the Tide Beacon", "fn": "float", "era": 2, "cost": 80.0, "bonus": {"trade": 0.25, "expand": 0.1}},
	"hall_of_echoes":  {"name": "the Hall of Echoes", "fn": "sense", "era": 2, "cost": 80.0, "bonus": {"research": 0.15, "def": 0.1}},
	"great_bulwark":   {"name": "the Great Bulwark", "fn": "armor", "era": 2, "cost": 90.0, "bonus": {"def": 0.3}},
	"deep_archive":    {"name": "the Deep Archive", "fn": "dig", "era": 3, "cost": 100.0, "bonus": {"research": 0.2, "def": 0.1}},
	"grand_exchange":  {"name": "the Grand Exchange", "fn": "carry", "era": 3, "cost": 110.0, "bonus": {"trade": 0.3, "wealth": 0.15}},
	"sky_loom":        {"name": "the Sky Loom", "fn": "loom", "era": 3, "cost": 110.0, "bonus": {"wealth": 0.2, "trade": 0.1}},
	"engine_cathedral": {"name": "the Engine Cathedral", "fn": "engine", "era": 3, "cost": 130.0, "bonus": {"research": 0.2, "atk": 0.1}},
	"lens_observatory": {"name": "the Lens Observatory", "fn": "lens", "era": 4, "cost": 160.0, "bonus": {"research": 0.3}},
	"voice_grid":      {"name": "the Grid of Voices", "fn": "circuit", "era": 4, "cost": 170.0, "bonus": {"research": 0.2, "trade": 0.2}},
	"cell_garden":     {"name": "the Cell Garden", "fn": "cell", "era": 5, "cost": 200.0, "bonus": {"pop": 0.2, "research": 0.15}},
	"skyhook":         {"name": "the Skyhook", "fn": "launcher", "era": 5, "cost": 240.0, "bonus": {"space": 0.35, "def": 0.1}},
	"mind_orrery":     {"name": "the Mind Orrery", "fn": "mind_core", "era": 6, "cost": 300.0, "bonus": {"research": 0.4}},
}

## The wonders a people holds now (refreshed from its standing structures, so a conquered or ruined wonder stops counting).
static func refresh(civ: Dictionary) -> void:
	var w: Array = []
	for s in civ["structures"]:
		if s["state"] == "alive" and s.has("wonder") and not w.has(s["wonder"]): w.append(s["wonder"])
	civ["wonders"] = w

static func bonus(civ: Dictionary, key: String) -> float:
	var v := 0.0
	for id in civ.get("wonders", []): v += float(CATALOG[id]["bonus"].get(key, 0.0))
	return v

static func owner(sim: EcoSim, id: String) -> int:
	for c in sim.civs:
		if c["collapsed"] < 0 and (c.get("wonders", []) as Array).has(id): return c["id"]
	return -1

## Wonders this people could pursue right now: it knows the craft well enough, is old enough, and nobody else holds it.
static func options(sim: EcoSim, civ: Dictionary) -> Array:
	var out: Array = []
	var held: Array = civ.get("wonders", [])
	for id in CATALOG:
		var w: Dictionary = CATALOG[id]
		if int(civ["era"]) < int(w["era"]) or held.has(id): continue
		if not civ["know"].has(w["fn"]) or float(civ["know"][w["fn"]]["score"]) < 0.5: continue
		if owner(sim, id) >= 0: continue
		out.append(id)
	return out

## Re-choose the goal every 120 ticks, or at once when the goal is gone (claimed by a rival).
static func step(sim: EcoSim, civ: Dictionary) -> void:
	if sim.tick % 8 == civ["id"] % 8: refresh(civ)
	var goal: String = civ.get("wonder_goal", "")
	var stale: bool = goal != "" and (owner(sim, goal) >= 0 or sim.tick - int(civ.get("goal_t", 0)) > 120)
	if goal != "" and not stale: return
	if sim.tick % 8 != civ["id"] % 8: return
	var opts := options(sim, civ)
	if opts.is_empty(): civ["wonder_goal"] = ""; return
	# preference: wonders whose bonus matches the people's ambition and held doctrines, with a dash of chance so no two peoples follow the same road
	var best: String = opts[0]; var bv := -99.0
	for id in opts:
		var v := sim.rng.randf() * 0.25
		var b: Dictionary = CATALOG[id]["bonus"]
		for k in b:
			match civ.get("ambition", "economic"):
				"technological": v += float(b[k]) * (1.2 if k in ["research", "space"] else 0.3)
				"military": v += float(b[k]) * (1.2 if k in ["def", "atk", "expand"] else 0.3)
				_: v += float(b[k]) * (1.2 if k in ["wealth", "trade", "food", "pop"] else 0.3)
		if v > bv: bv = v; best = id
	civ["wonder_goal"] = best; civ["goal_t"] = sim.tick

## Called from _build: spend saved building points on the goal wonder once it is affordable and the people has a settled base.
static func try_build(sim: EcoSim, civ: Dictionary) -> bool:
	var goal: String = civ.get("wonder_goal", "")
	if goal == "" or owner(sim, goal) >= 0: return false
	if Civ._count(civ, "shelter") < 6: return false
	var w: Dictionary = CATALOG[goal]
	var price: float = float(w["cost"]) * (1.0 + 0.5 * float((civ.get("wonders", []) as Array).size()))      # each wonder held makes the next dearer: no people hoards the world
	if float(civ.get("wp", 0.0)) < price: return false
	var style: String = style_for(civ)
	var layer: String = Civ._layer_of(style) if Civ._layer_of(style) != "surface" else String(civ["caps"]["home_layer"])
	var r: int = civ["regions"][sim.rng.randi() % civ["regions"].size()]
	var pos: Vector2i = Civ._place(sim, civ, r, style, layer)
	if pos == Vector2i(-1, -1): return false
	civ["wp"] = float(civ.get("wp", 0.0)) - price
	civ["structures"].append({"kind": "monument", "style": style, "tile": pos, "region": r, "hp": 1.0, "state": "alive", "built": sim.tick, "age": 0, "civ": civ["id"], "layer": layer, "era": civ["era"], "wonder": goal})
	civ.erase("_cnt")
	refresh(civ)
	civ["wonder_goal"] = ""
	sim.events.append({"tick": sim.tick, "type": "wonder", "text": ("%s complete %s (%s). " % [civ["name"], w["name"], style.replace("_", " ")]) + WonderLines.line(goal), "sp": civ["sp"], "region": r})
	return true

## Each people raises wonders in its own manner: the look follows the body (diggers go under, spinners weave, fliers perch, swimmers dam).
static func style_for(civ: Dictionary) -> String:
	var caps: Dictionary = civ["caps"]
	if caps["excavate"] > 0.45: return "hive_mound" if civ["bp"] == Genome.BP.INSECT else "warren"
	if caps["bind"] > 0.5: return "web_hall"
	if caps["home_layer"] == "elevated": return "nest_cluster"
	if caps["home_layer"] == "aquatic": return "lodge" if caps["deposit"] > 0.3 else "fish_weir"
	if caps["deposit"] > 0.3: return "dam"
	return "cairn_spire"
