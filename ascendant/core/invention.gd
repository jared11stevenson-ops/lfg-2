class_name Invention
extends RefCounted
## Functional invention: a FUNCTION is a practical problem; a DESIGN assigns materials to roles.
## The score is computed from material properties and the inventor's biology; there is no tech tree.
## A function only becomes known knowledge when a working design (score >= threshold) is made.

## role weights: property -> weight (negative = must be low). `need`: minimum body capability.
const FUNCS := {
	"cut":     {"roles": {"edge": {"sharp": 1.0, "hard": 0.5, "brit": -0.4}, "haft": {"tens": 0.4, "flex": 0.2, "dens": -0.2}}, "bind": "haft", "need": {"c_manip": 0.24}, "verb": "cutter"},
	"pierce":  {"roles": {"point": {"sharp": 0.9, "hard": 0.6, "brit": -0.5}, "shaft": {"tens": 0.6, "dens": -0.4, "flex": 0.1}}, "need": {"c_manip": 0.24}, "verb": "spear"},
	"pound":   {"roles": {"head": {"dens": 0.9, "hard": 0.6, "brit": -0.3}, "haft": {"tens": 0.5, "hard": 0.2}}, "need": {"c_manip": 0.25, "strength": 0.3}, "verb": "maul"},
	"dig":     {"roles": {"blade": {"hard": 0.7, "sharp": 0.3, "brit": -0.4}, "haft": {"tens": 0.4}}, "need": {"c_manip": 0.2}, "verb": "digger"},
	"bind":    {"roles": {"strand": {"tens": 1.0, "flex": 0.7}}, "need": {"c_manip": 0.2}, "verb": "cordage"},
	"contain": {"roles": {"wall": {"water": 0.8, "hard": 0.3, "brit": -0.3}, "seal": {"stick": 0.6, "water": 0.7}}, "need": {"c_manip": 0.35}, "verb": "vessel"},
	"carry":   {"roles": {"frame": {"flex": 0.4, "tens": 0.6, "dens": -0.4}, "strap": {"tens": 0.8, "flex": 0.5}}, "need": {"c_manip": 0.3}, "verb": "carrier"},
	"roof":    {"roles": {"cover": {"water": 0.8, "insul": 0.5, "flex": 0.3}, "frame": {"tens": 0.5, "hard": 0.3, "dens": -0.2}}, "need": {"c_manip": 0.25}, "verb": "roof"},
	"float":   {"roles": {"hull": {"buoy": 1.0, "water": 0.5, "dens": -0.5}, "bind": {"tens": 0.5}}, "need": {"c_manip": 0.3}, "verb": "raft"},
	"trap":    {"roles": {"mesh": {"tens": 0.8, "flex": 0.5}, "lure": {"stick": 0.6}}, "need": {"c_manip": 0.3, "c_plan": 0.3}, "verb": "snare"},
	"preserve":{"roles": {"agent": {"water": 0.6, "insul": 0.3}, "cure": {"stick": 0.1}}, "need": {"c_plan": 0.3}, "verb": "cache"},
	"sense":   {"roles": {"thread": {"tens": 0.9, "flex": 0.6}, "anchor": {"hard": 0.3}}, "need": {"c_spatial": 0.3}, "verb": "tripline"},
	"armor":   {"roles": {"plate": {"hard": 0.7, "dens": -0.3, "brit": -0.4}, "lining": {"insul": 0.4, "flex": 0.6}}, "need": {"c_manip": 0.3}, "verb": "guard"},
	# ---- later eras: each needs better minds as well as better materials ----
	"lever":   {"era": 1, "roles": {"beam": {"tens": 0.6, "hard": 0.4, "dens": -0.2}, "fulcrum": {"hard": 0.6, "dens": 0.4}}, "need": {"c_manip": 0.3, "c_plan": 0.3}, "verb": "lever"},
	"irrigate":{"era": 1, "roles": {"channel": {"water": 0.8, "hard": 0.3}, "gate": {"flex": 0.3, "water": 0.7}}, "need": {"c_plan": 0.35}, "verb": "sluice"},
	"wheel":   {"era": 2, "roles": {"rim": {"hard": 0.5, "tens": 0.5, "dens": -0.3}, "axle": {"hard": 0.7, "brit": -0.5}}, "need": {"c_manip": 0.35, "c_plan": 0.4}, "verb": "wheel"},
	"kiln":    {"era": 2, "roles": {"wall": {"insul": 0.7, "hard": 0.5, "water": 0.3}, "lining": {"hard": 0.5, "insul": 0.5, "brit": -0.2}}, "need": {"c_plan": 0.4}, "verb": "kiln"},
	"engine":  {"era": 3, "roles": {"cylinder": {"hard": 0.7, "tens": 0.6, "water": 0.4}, "seal": {"stick": 0.5, "water": 0.8, "flex": 0.3}}, "need": {"c_manip": 0.35, "c_plan": 0.5, "c_learn": 0.4}, "verb": "engine"},
	"loom":    {"era": 3, "roles": {"frame": {"hard": 0.5, "tens": 0.5}, "thread": {"tens": 0.9, "flex": 0.6}}, "need": {"c_manip": 0.3, "c_plan": 0.45}, "verb": "loom"},
	"circuit": {"era": 4, "roles": {"conductor": {"cond": 1.0}, "insulator": {"insul": 0.9, "water": 0.5}}, "need": {"c_plan": 0.55, "c_learn": 0.5, "c_memory": 0.45}, "verb": "circuit"},
	"lens":    {"era": 4, "roles": {"element": {"water": 0.6, "hard": 0.5, "brit": -0.1}, "mount": {"hard": 0.5, "dens": -0.2}}, "need": {"c_plan": 0.5, "c_spatial": 0.4}, "verb": "lens"},
	"cell":    {"era": 5, "roles": {"electrode": {"cond": 0.9, "hard": 0.3}, "casing": {"insul": 0.6, "water": 0.9, "hard": 0.4}}, "need": {"c_plan": 0.6, "c_learn": 0.55}, "verb": "power cell"},
	"launcher":{"era": 5, "roles": {"hull": {"tens": 0.9, "hard": 0.6, "dens": -0.5, "water": 0.5}, "motor": {"hard": 0.7, "tens": 0.7, "cond": 0.3}}, "need": {"c_plan": 0.65, "c_manip": 0.3, "c_learn": 0.55}, "verb": "launcher"},
	"mind_core":{"era": 6, "roles": {"substrate": {"cond": 0.8, "water": 0.6}, "lattice": {"hard": 0.5, "insul": 0.6, "tens": 0.5}}, "need": {"c_plan": 0.7, "c_learn": 0.65, "c_memory": 0.6}, "verb": "mind core"},
}

## What a body can do with the world, however it holds things: a hand, a prehensile tail, a bill, claws, jaws, silk, or many bodies
## working as one (colonial builders). Evolves by selection (the `grip` gene), so a tail that starts as a crude anchor can become a tool.
static func effective_manip(g: PackedFloat32Array) -> float:
	var hand: float = Genome.get_g(g, "c_manip")
	var organ: float = Genome.get_g(g, "grip") * 0.9
	var collective: float = 0.9 * Genome.get_g(g, "c_coop") * Genome.get_g(g, "social") * (1.0 if Genome.get_g(g, "secrete") > 0.4 else 0.0)
	var secreted: float = 0.6 * Genome.get_g(g, "secrete")      # fabrication by secretion: spider silk, ant/bee wax and resin, stickleback spiggin, snail mucus-cement
	return maxf(hand, maxf(organ, maxf(collective, secreted)))

## Era of a function (0 = primitive hand tools from raw materials).
## The technology graph: a function can only be attempted once the ones it builds on are known (real lineages: the wheel needs levers and cordage, an engine needs a
## kiln-made metal, a wheel and a lever; circuits need engines' machinery and glasswork; a launcher needs engines, circuits and optics).
const PREREQ := {
	"wheel": ["lever", "bind"], "kiln": ["dig", "contain"], "loom": ["bind", "cut"], "armor": ["bind"], "irrigate": ["dig"], "float": ["bind"],
	"engine": ["kiln", "wheel", "lever"], "circuit": ["engine", "kiln"], "lens": ["kiln", "contain"],
	"cell": ["circuit", "contain"], "launcher": ["engine", "circuit", "lens"], "mind_core": ["circuit", "cell", "lens"],
}
static func prereqs_met(know: Dictionary, fn: String) -> bool:
	for p in PREREQ.get(fn, []):
		if not know.has(p): return false
	return true

static func era_of(fn: String) -> int:
	return int(FUNCS[fn].get("era", 0))

static func score_role(role_w: Dictionary, mat: String) -> float:
	var s := 0.0; var norm := 0.0
	for p in role_w:
		var w: float = role_w[p]
		var v: float = Materials.prop(mat, p)
		if w >= 0.0:
			s += w * v
		else:
			s += (-w) * (1.0 - v)    # negative weight = prefers LOW property
		norm += absf(w)
	return s / maxf(norm, 0.001)

## design: {role: material}. g: inventor genome (for capability checks). Returns {ok, score, parts, reasons}
static func evaluate(func_id: String, design: Dictionary, g: PackedFloat32Array, assist: float = 0.0, inst: float = 0.0) -> Dictionary:
	# inst (0..1): institutional knowledge. A culture with many crafts, schools and records does not need every individual to be a genius: the planning/learning/memory/spatial
	# demands fall by up to 30% (hands-on skill, c_manip, is never discounted)
	# assist (0..1): the idea has been seen done by another people, so the body-need thresholds are eased (copying is easier than inventing)
	var f: Dictionary = FUNCS[func_id]
	var res := {"ok": false, "score": 0.0, "parts": {}, "reasons": [], "func": func_id}
	for need in f["need"]:
		var have: float = Genome.get_g(g, need)
		if need == "c_manip": have = effective_manip(g)
		var disc := 1.0 - 0.45 * assist
		if need != "c_manip": disc *= 1.0 - 0.3 * inst
		if have < float(f["need"][need]) * disc:
			res["reasons"].append("body cannot manage this: needs %s %.2f (has %.2f)" % [need, f["need"][need], have])
			return res
	var tot := 0.0; var n := 0
	var weakest := 1.0
	for role in f["roles"]:
		if not design.has(role):
			res["reasons"].append("missing part: " + role)
			return res
		var sc := score_role(f["roles"][role], design[role])
		res["parts"][role] = sc
		tot += sc; n += 1; weakest = minf(weakest, sc)
		if sc < 0.35: res["reasons"].append("%s: %s is a poor %s" % [func_id, design[role], role])
	# the weakest part limits the whole (a spear with a rotten shaft is a bad spear)
	var score := (tot / n) * 0.55 + weakest * 0.45
	# skill from dexterity/planning improves workmanship but never creates function from nothing
	score *= 0.85 + 0.15 * (effective_manip(g) * 0.6 + Genome.get_g(g, "c_plan") * 0.4)
	res["score"] = score
	res["ok"] = score >= 0.5
	if not res["ok"] and res["reasons"].is_empty(): res["reasons"].append("works poorly (%.0f%%)" % (score * 100.0))
	return res

static func design_name(func_id: String, design: Dictionary) -> String:
	var f: Dictionary = FUNCS[func_id]
	var first_role: String = f["roles"].keys()[0]
	return "%s %s" % [String(design[first_role]).capitalize(), f["verb"]]

## best design from a pool of materials (what a competent inventor would try). Used by tribes & hints.
static func best_design(func_id: String, pool: Array, g: PackedFloat32Array) -> Dictionary:
	var f: Dictionary = FUNCS[func_id]
	var design := {}
	for role in f["roles"]:
		var best := ""; var bs := -1.0
		for m in pool:
			var s := score_role(f["roles"][role], m)
			if s > bs: bs = s; best = m
		if best == "": return {}
		design[role] = best
	return design
