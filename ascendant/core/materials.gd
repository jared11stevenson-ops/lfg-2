class_name Materials
extends RefCounted
## Materials are bundles of physical properties (0..1). Nothing here says "tier".
## Properties: hard, flex, dens, sharp (can hold an edge), tens (tensile), insul, buoy, water (resists water), stick (adhesive), brit (brittle)
const PROPS := ["hard", "flex", "dens", "sharp", "tens", "insul", "buoy", "water", "stick", "brit", "cond"]
const DB := {
	"flint":   {"hard": 0.85, "flex": 0.0, "dens": 0.7, "sharp": 0.95, "tens": 0.1, "insul": 0.1, "buoy": 0.0, "water": 0.9, "stick": 0.0, "brit": 0.8, "src": "rock"},
	"stone":   {"hard": 0.8, "flex": 0.0, "dens": 0.9, "sharp": 0.2, "tens": 0.1, "insul": 0.3, "buoy": 0.0, "water": 0.9, "stick": 0.0, "brit": 0.4, "src": "rock"},
	"clay":    {"hard": 0.2, "flex": 0.3, "dens": 0.7, "sharp": 0.0, "tens": 0.1, "insul": 0.5, "buoy": 0.0, "water": 0.3, "stick": 0.4, "brit": 0.3, "src": "water"},
	"mud":     {"hard": 0.1, "flex": 0.2, "dens": 0.6, "sharp": 0.0, "tens": 0.05, "insul": 0.5, "buoy": 0.0, "water": 0.2, "stick": 0.6, "brit": 0.2, "src": "soil"},
	"wood":    {"hard": 0.5, "flex": 0.35, "dens": 0.45, "sharp": 0.3, "tens": 0.5, "insul": 0.5, "buoy": 0.7, "water": 0.5, "stick": 0.0, "brit": 0.3, "src": "tree"},
	"reed":    {"hard": 0.15, "flex": 0.85, "dens": 0.15, "sharp": 0.0, "tens": 0.5, "insul": 0.4, "buoy": 0.9, "water": 0.5, "stick": 0.0, "brit": 0.1, "src": "shore"},
	"fiber":   {"hard": 0.05, "flex": 0.95, "dens": 0.1, "sharp": 0.0, "tens": 0.6, "insul": 0.4, "buoy": 0.4, "water": 0.2, "stick": 0.0, "brit": 0.0, "src": "plant"},
	"leaf":    {"hard": 0.05, "flex": 0.8, "dens": 0.05, "sharp": 0.0, "tens": 0.2, "insul": 0.3, "buoy": 0.6, "water": 0.7, "stick": 0.0, "brit": 0.1, "src": "tree"},
	"bone":    {"hard": 0.7, "flex": 0.1, "dens": 0.5, "sharp": 0.6, "tens": 0.5, "insul": 0.1, "buoy": 0.2, "water": 0.8, "stick": 0.0, "brit": 0.5, "src": "carcass"},
	"chitin":  {"hard": 0.6, "flex": 0.3, "dens": 0.2, "sharp": 0.5, "tens": 0.6, "insul": 0.3, "buoy": 0.4, "water": 0.9, "stick": 0.0, "brit": 0.3, "src": "carcass"},
	"fur":     {"hard": 0.0, "flex": 0.9, "dens": 0.1, "sharp": 0.0, "tens": 0.2, "insul": 0.95, "buoy": 0.3, "water": 0.4, "stick": 0.0, "brit": 0.0, "src": "carcass"},
	"shell":   {"hard": 0.65, "flex": 0.0, "dens": 0.5, "sharp": 0.3, "tens": 0.2, "insul": 0.3, "buoy": 0.3, "water": 1.0, "stick": 0.0, "brit": 0.6, "src": "shore"},
	"silk":    {"hard": 0.05, "flex": 0.95, "dens": 0.05, "sharp": 0.0, "tens": 0.95, "insul": 0.3, "buoy": 0.3, "water": 0.5, "stick": 0.3, "brit": 0.0, "src": "secrete"},
	"resin":   {"hard": 0.4, "flex": 0.15, "dens": 0.3, "sharp": 0.0, "tens": 0.2, "insul": 0.4, "buoy": 0.3, "water": 0.95, "stick": 0.95, "brit": 0.5, "src": "secrete"},
	"wax":     {"hard": 0.2, "flex": 0.4, "dens": 0.25, "sharp": 0.0, "tens": 0.1, "insul": 0.6, "buoy": 0.5, "water": 1.0, "stick": 0.5, "brit": 0.3, "src": "secrete"},
	"salt":    {"hard": 0.3, "flex": 0.0, "dens": 0.5, "sharp": 0.1, "tens": 0.0, "insul": 0.1, "buoy": 0.0, "water": 0.0, "stick": 0.0, "brit": 0.7, "src": "dry"},
}

static func prop(m: String, p: String) -> float:
	if DB.has(m): return DB[m].get(p, 0.0)
	return PROCESSED[m].get(p, 0.0)

## PROCESSED materials: nothing in nature; a civilisation has to reach the era AND have a body/biology that can make them.
## "path" = the technological route that produces it (see Civ.tech_path): thermal (fire/metal), biological (secretions, growth),
## hydraulic (water/mineral chemistry), subterranean (deep mining), aerial (light structures). "any" = every route reaches it.
const PROCESSED := {
	# era 2
	"bronze":      {"era": 2, "path": "thermal", "hard": 0.85, "flex": 0.05, "dens": 0.8, "sharp": 0.7, "tens": 0.5, "insul": 0.0, "buoy": 0.0, "water": 0.8, "stick": 0.0, "brit": 0.2, "cond": 0.6},
	"brick":       {"era": 2, "path": "thermal", "hard": 0.6, "flex": 0.0, "dens": 0.7, "sharp": 0.0, "tens": 0.1, "insul": 0.6, "buoy": 0.0, "water": 0.9, "stick": 0.0, "brit": 0.5, "cond": 0.0},
	"lacquer":     {"era": 2, "path": "biological", "hard": 0.6, "flex": 0.15, "dens": 0.3, "sharp": 0.0, "tens": 0.3, "insul": 0.5, "buoy": 0.3, "water": 1.0, "stick": 0.3, "brit": 0.3, "cond": 0.0},
	"lime_cement": {"era": 2, "path": "hydraulic", "hard": 0.7, "flex": 0.0, "dens": 0.8, "sharp": 0.0, "tens": 0.15, "insul": 0.3, "buoy": 0.0, "water": 0.95, "stick": 0.5, "brit": 0.4, "cond": 0.0},
	"cast_copper": {"era": 2, "path": "subterranean", "hard": 0.7, "flex": 0.1, "dens": 0.85, "sharp": 0.5, "tens": 0.55, "insul": 0.0, "buoy": 0.0, "water": 0.7, "stick": 0.0, "brit": 0.25, "cond": 0.9},
	"light_frame": {"era": 2, "path": "aerial", "hard": 0.4, "flex": 0.4, "dens": 0.08, "sharp": 0.0, "tens": 0.75, "insul": 0.3, "buoy": 0.8, "water": 0.5, "stick": 0.0, "brit": 0.2, "cond": 0.0},
	# era 3
	"steel":       {"era": 3, "path": "thermal", "hard": 0.95, "flex": 0.1, "dens": 0.85, "sharp": 0.92, "tens": 0.9, "insul": 0.0, "buoy": 0.0, "water": 0.5, "stick": 0.0, "brit": 0.1, "cond": 0.7},
	"glass":       {"era": 3, "path": "thermal", "hard": 0.7, "flex": 0.0, "dens": 0.5, "sharp": 0.5, "tens": 0.1, "insul": 0.3, "buoy": 0.0, "water": 1.0, "stick": 0.0, "brit": 0.9, "cond": 0.0},
	"biopolymer":  {"era": 3, "path": "biological", "hard": 0.4, "flex": 0.55, "dens": 0.12, "sharp": 0.0, "tens": 0.9, "insul": 0.5, "buoy": 0.4, "water": 1.0, "stick": 0.4, "brit": 0.05, "cond": 0.0},
	"grown_timber":{"era": 3, "path": "biological", "hard": 0.8, "flex": 0.3, "dens": 0.3, "sharp": 0.3, "tens": 0.85, "insul": 0.5, "buoy": 0.6, "water": 0.8, "stick": 0.0, "brit": 0.1, "cond": 0.0},
	"reef_ceramic":{"era": 3, "path": "hydraulic", "hard": 0.85, "flex": 0.0, "dens": 0.6, "sharp": 0.2, "tens": 0.3, "insul": 0.4, "buoy": 0.1, "water": 1.0, "stick": 0.0, "brit": 0.5, "cond": 0.0},
	"cast_iron":   {"era": 3, "path": "subterranean", "hard": 0.9, "flex": 0.0, "dens": 0.9, "sharp": 0.6, "tens": 0.6, "insul": 0.0, "buoy": 0.0, "water": 0.4, "stick": 0.0, "brit": 0.45, "cond": 0.7},
	"laminate":    {"era": 3, "path": "aerial", "hard": 0.55, "flex": 0.3, "dens": 0.1, "sharp": 0.0, "tens": 0.85, "insul": 0.4, "buoy": 0.7, "water": 0.9, "stick": 0.3, "brit": 0.1, "cond": 0.0},
	# era 4
	"polymer":     {"era": 4, "path": "any", "hard": 0.4, "flex": 0.6, "dens": 0.1, "sharp": 0.0, "tens": 0.75, "insul": 0.8, "buoy": 0.5, "water": 1.0, "stick": 0.3, "brit": 0.05, "cond": 0.0},
	"alloy":       {"era": 4, "path": "thermal", "hard": 1.0, "flex": 0.1, "dens": 0.55, "sharp": 0.9, "tens": 1.0, "insul": 0.0, "buoy": 0.0, "water": 0.9, "stick": 0.0, "brit": 0.05, "cond": 0.8},
	"bioceramic":  {"era": 4, "path": "biological", "hard": 0.9, "flex": 0.1, "dens": 0.4, "sharp": 0.4, "tens": 0.7, "insul": 0.5, "buoy": 0.2, "water": 1.0, "stick": 0.0, "brit": 0.2, "cond": 0.1},
	"pressure_glass":{"era": 4, "path": "hydraulic", "hard": 0.85, "flex": 0.05, "dens": 0.5, "sharp": 0.3, "tens": 0.5, "insul": 0.3, "buoy": 0.1, "water": 1.0, "stick": 0.0, "brit": 0.3, "cond": 0.0},
	"deep_alloy":  {"era": 4, "path": "subterranean", "hard": 0.98, "flex": 0.1, "dens": 0.8, "sharp": 0.8, "tens": 0.95, "insul": 0.0, "buoy": 0.0, "water": 0.8, "stick": 0.0, "brit": 0.08, "cond": 0.85},
	"aerogel":     {"era": 4, "path": "aerial", "hard": 0.3, "flex": 0.3, "dens": 0.02, "sharp": 0.0, "tens": 0.4, "insul": 1.0, "buoy": 0.95, "water": 0.9, "stick": 0.0, "brit": 0.5, "cond": 0.0},
	# era 5
	"composite":   {"era": 5, "path": "any", "hard": 0.9, "flex": 0.2, "dens": 0.2, "sharp": 0.2, "tens": 1.0, "insul": 0.5, "buoy": 0.3, "water": 1.0, "stick": 0.0, "brit": 0.05, "cond": 0.1},
	"semiconductor":{"era": 5, "path": "any", "hard": 0.6, "flex": 0.0, "dens": 0.5, "sharp": 0.0, "tens": 0.2, "insul": 0.5, "buoy": 0.0, "water": 0.9, "stick": 0.0, "brit": 0.6, "cond": 0.5},
	# era 6
	"neurofibre":  {"era": 6, "path": "any", "hard": 0.3, "flex": 0.7, "dens": 0.1, "sharp": 0.0, "tens": 0.9, "insul": 0.2, "buoy": 0.2, "water": 0.9, "stick": 0.0, "brit": 0.0, "cond": 1.0},
	"metamaterial":{"era": 6, "path": "any", "hard": 0.95, "flex": 0.4, "dens": 0.1, "sharp": 0.4, "tens": 1.0, "insul": 0.9, "buoy": 0.7, "water": 1.0, "stick": 0.0, "brit": 0.0, "cond": 0.6},
}

## Land resources each route needs within reach of the people (geography decides who can advance):
## thermal: fuel (forest) + ore (hills); hydraulic: water + mineral stock (hills or seabed); subterranean: ore + deep rock;
## biological: fertile soil for its secretions; aerial: plant fibre; "any" materials need nothing special (by then they are synthesised).
const ROUTE_NEEDS := {"thermal": ["fuel", "ore"], "hydraulic": ["water", "ore"], "subterranean": ["ore", "deep"], "biological": ["soil"], "aerial": ["fiber"]}
## Specific materials can add to the route's needs.
const EXTRA_NEEDS := {"brick": ["clay"], "lime_cement": ["lime"], "glass": ["sand"]}

## Processed materials a civilisation of this era and technological route can make, given the resources `have` (a set of tags) it can reach.
static func processed_for(era: int, path: String, have: Dictionary = {}) -> Array:
	var out := []
	for k in PROCESSED:
		var m: Dictionary = PROCESSED[k]
		if int(m["era"]) > era or not (m["path"] == "any" or m["path"] == path): continue
		if m["path"] != "any" and not have.is_empty():
			var ok := true
			for need in ROUTE_NEEDS.get(m["path"], []) + EXTRA_NEEDS.get(k, []):
				if not have.has(need): ok = false; break
			if not ok: continue
		out.append(k)
	return out

## Which raw materials can this species+region supply? (biology gates materials: only silk-makers have silk)
static func available(region_water: float, trees: float, elev: float, soil: float, secrete: float, dry: bool) -> Array:
	var a := ["mud", "fiber"]
	if elev > 0.55: a.append_array(["stone", "flint"])
	if region_water > 0.2: a.append_array(["clay", "reed", "shell"])
	if trees > 0.25: a.append_array(["wood", "leaf"])
	if trees > 0.5: a.append("resin")
	if dry: a.append("salt")
	a.append_array(["bone", "chitin", "fur"])     # from carcasses (scavenged)
	if secrete > 0.45:
		a.append("silk")
		a.append("wax")
	return a
