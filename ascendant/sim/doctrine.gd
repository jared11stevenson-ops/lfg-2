class_name Doctrine
## Doctrines: at every new age a people chooses one way of doing things from three offered. They are the "life-paths" of a civilisation: each shifts what
## the people is good at (the same bonus keys Society uses), leans its inventors toward certain problems, and some are only open to bodies that can carry them.
## AI peoples choose by their own traits and ambition; the player's people is offered the choice (keys 1/2/3) and the next 60 ticks to decide.
## bonus keys: pop, expand, atk, def, wealth, research, trade, food.  need: gene thresholds ("g" >= v) / flags.  fn: functions its inventors lean toward.
const POOL := {
	"granary_creed":   {"name": "Granary Creed", "text": "Store against lean years: bigger, steadier populations.", "bonus": {"pop": 0.15, "food": 0.2}, "fn": ["preserve", "contain", "irrigate"], "min_era": 1},
	"drover_march":    {"name": "Drover's March", "text": "Move with the herds and claim the land they graze.", "bonus": {"expand": 0.3, "def": -0.05}, "fn": ["carry", "wheel"], "min_era": 1},
	"warrens_of_craft": {"name": "Warrens of Craft", "text": "Every household a workshop: tools improve faster.", "bonus": {"research": 0.18, "wealth": 0.05}, "fn": ["cut", "pound", "lever"], "min_era": 1},
	"iron_creed":      {"name": "Iron Creed", "text": "Strength is law: stronger arms, harder walls.", "bonus": {"atk": 0.25, "def": 0.15, "wealth": -0.05}, "fn": ["pierce", "armor"], "min_era": 1},
	"tide_trade":      {"name": "Tide-Traders", "text": "Prosper by carrying goods between peoples.", "bonus": {"trade": 0.3, "wealth": 0.1}, "fn": ["float", "carry"], "min_era": 1, "need": {"aqua_or_wing": 1}},
	"hive_assembly":   {"name": "Hive Assembly", "text": "Thought shared by all: ideas spread fast, unrest eases.", "bonus": {"research": 0.2, "pop": 0.05}, "fn": ["sense", "bind"], "min_era": 1, "need": {"c_comm": 0.45}},
	"sky_roosts":      {"name": "Sky Roosts", "text": "Raise the realm into the air: reach and sight over distance.", "bonus": {"expand": 0.2, "def": 0.1, "research": 0.05}, "fn": ["lens", "sense"], "min_era": 1, "need": {"wing": 1}},
	"deep_works":      {"name": "Deep Works", "text": "Dig down: safe, enduring holdings and quarried wealth.", "bonus": {"def": 0.2, "wealth": 0.12}, "fn": ["dig", "kiln"], "min_era": 1, "need": {"burrow": 0.4}},
	"scholar_courts":  {"name": "Scholar Courts", "text": "Honour those who study; knowledge outranks gold.", "bonus": {"research": 0.3, "wealth": -0.08}, "fn": ["lens", "circuit", "engine"], "min_era": 2},
	"guild_charter":   {"name": "Guild Charters", "text": "Trades organised and protected: wealth compounds.", "bonus": {"wealth": 0.25, "trade": 0.15}, "fn": ["loom", "kiln", "engine"], "min_era": 2},
	"war_levy":        {"name": "War Levy", "text": "Permanent muster: conquest pays for itself.", "bonus": {"atk": 0.3, "expand": 0.15, "wealth": -0.1}, "fn": ["engine", "armor", "pierce"], "min_era": 2},
	"shared_larder":   {"name": "Shared Larder", "text": "Public stores and fair shares: stability and numbers.", "bonus": {"pop": 0.2, "food": 0.15}, "fn": ["preserve", "irrigate"], "min_era": 2},
	"open_sky_program": {"name": "Open Sky Programme", "text": "A people's dream of orbit funds its schools and foundries.", "bonus": {"research": 0.2, "wealth": 0.08, "def": -0.05}, "fn": ["engine", "circuit", "cell", "launcher"], "min_era": 3},
	"ember_pacts":     {"name": "Ember Pacts", "text": "Treaties as a weapon: allies and trade routes outweigh armies.", "bonus": {"trade": 0.3, "def": 0.1, "atk": -0.1}, "fn": ["circuit", "lens"], "min_era": 3},
	"mind_lattice":    {"name": "Mind Lattice", "text": "Networks of thought across the realm: the road to transcendence.", "bonus": {"research": 0.35}, "fn": ["circuit", "cell", "mind_core"], "min_era": 4},
	"fortress_orbit":  {"name": "Orbital Fortress", "text": "Hold the high ground: colonies and defences in the sky.", "bonus": {"def": 0.3, "atk": 0.15}, "fn": ["launcher", "armor", "cell"], "min_era": 4},
	"seed_banks":      {"name": "Seed Banks", "text": "Every field keeps a spare year's seed: famine loses its teeth.", "bonus": {"food": 0.18, "pop": 0.06}, "fn": ["preserve", "contain"], "min_era": 1},
	"watch_towers":    {"name": "Watch Towers", "text": "Eyes on every horizon: raids are seen early.", "bonus": {"def": 0.2, "expand": 0.05}, "fn": ["lens", "armor"], "min_era": 1},
	"road_wardens":    {"name": "Road Wardens", "text": "Safe roads draw caravans from every direction.", "bonus": {"trade": 0.22, "def": 0.05}, "fn": ["wheel", "carry"], "min_era": 1},
	"hearth_schools":  {"name": "Hearth Schools", "text": "Every household teaches the next: knowledge is never lost.", "bonus": {"research": 0.18, "pop": 0.05}, "fn": ["cut", "sense"], "min_era": 1},
	"ritual_calendar": {"name": "Ritual Calendar", "text": "Sowing, harvest and rest on a fixed rhythm: work is organised.", "bonus": {"food": 0.12, "wealth": 0.06}, "fn": ["sense", "preserve"], "min_era": 1},
	"mutual_defence":  {"name": "Mutual Defence", "text": "Neighbours answer each other's alarms.", "bonus": {"def": 0.18, "trade": 0.06}, "fn": ["armor", "sense"], "min_era": 1},
	"pioneer_law":     {"name": "Pioneer Law", "text": "Settlers carry the charter with them: new land, old rules.", "bonus": {"expand": 0.25, "wealth": -0.04}, "fn": ["carry", "roof"], "min_era": 1},
	"salt_and_smoke":  {"name": "Salt and Smoke", "text": "Preserved food travels and keeps: armies and cities eat.", "bonus": {"food": 0.15, "expand": 0.08}, "fn": ["preserve", "kiln"], "min_era": 1},
	"bridge_builders": {"name": "Bridge-Builders", "text": "Every river a road: the realm grows along its crossings.", "bonus": {"expand": 0.2, "trade": 0.1}, "fn": ["lever", "bind"], "min_era": 2},
	"public_granaries": {"name": "Public Granaries", "text": "Stores held for all: unrest eases, numbers rise.", "bonus": {"pop": 0.15, "food": 0.1}, "fn": ["contain", "roof"], "min_era": 2},
	"toll_charters":   {"name": "Toll Charters", "text": "Every bridge and ford pays its way: a steady purse.", "bonus": {"wealth": 0.2, "trade": 0.05}, "fn": ["wheel", "float"], "min_era": 2},
	"standing_watch":  {"name": "Standing Watch", "text": "Full-time guards turn raids into rumours.", "bonus": {"def": 0.25, "wealth": -0.06}, "fn": ["pierce", "armor"], "min_era": 2},
	"surveyors_guild": {"name": "Surveyors' Guild", "text": "Maps and measures: the land is known before it is claimed.", "bonus": {"research": 0.15, "expand": 0.1}, "fn": ["lens", "lever"], "min_era": 2},
	"mint_and_scale":  {"name": "Mint and Scale", "text": "Standard weights, standard coin: trade trusts itself.", "bonus": {"wealth": 0.15, "trade": 0.15}, "fn": ["kiln", "lever"], "min_era": 2},
	"cohort_levies":   {"name": "Cohort Levies", "text": "Every season a share of the young serve and learn.", "bonus": {"atk": 0.18, "research": 0.05}, "fn": ["armor", "engine"], "min_era": 2},
	"water_lords":     {"name": "Water Courts", "text": "Judges of canals and wells: fields thrive by rule.", "bonus": {"food": 0.2, "wealth": 0.04}, "fn": ["irrigate", "dig"], "min_era": 2},
	"arc_lamps":       {"name": "Arc Lamps", "text": "Light by night: work, learning and watch never stop.", "bonus": {"research": 0.18, "def": 0.06}, "fn": ["circuit", "lens"], "min_era": 3},
	"rail_charters":   {"name": "Rail Charters", "text": "Iron roads bind the realm: goods and armies move as one.", "bonus": {"trade": 0.22, "expand": 0.15}, "fn": ["engine", "wheel"], "min_era": 3},
	"clean_works":     {"name": "Clean Works", "text": "Filters and flues: industry without the fouling.", "bonus": {"food": 0.1, "pop": 0.1}, "fn": ["cell", "circuit"], "min_era": 3},
	"signal_corps":    {"name": "Signal Corps", "text": "Messages in an instant: orders, prices and warnings fly.", "bonus": {"trade": 0.15, "atk": 0.08, "research": 0.08}, "fn": ["circuit", "sense"], "min_era": 3},
	"survey_of_stars": {"name": "Survey of the Stars", "text": "Telescopes and tables: a people learns where it lives.", "bonus": {"research": 0.25}, "fn": ["lens", "cell"], "min_era": 3},
	"orbital_academy": {"name": "Orbital Academy", "text": "Teachers, pilots and engineers raised for the sky.", "bonus": {"research": 0.2, "wealth": -0.04}, "fn": ["launcher", "mind_core"], "min_era": 4},
	"steward_charter": {"name": "Steward's Charter", "text": "The world is a lease: harvest what you can restore.", "bonus": {"food": 0.12, "pop": 0.08, "wealth": -0.05}, "fn": ["cell", "irrigate"], "min_era": 4},
	# signature doctrines: one per kind of animal, offered only to that kind (its real-world habits turned into a way of life)
	"sig_vole": {"name": "Runway Network", "text": "Grass-tunnel runways link every burrow: people and goods move unseen.", "bonus": {"expand": 0.25, "food": 0.1}, "fn": ["dig", "carry"], "min_era": 1, "arch": "vole"},
	"sig_hare": {"name": "Sentinel Chain", "text": "A thumping alarm runs the whole warren: nothing surprises it.", "bonus": {"def": 0.2, "expand": 0.15}, "fn": ["sense", "armor"], "min_era": 1, "arch": "hare"},
	"sig_reedgnaw": {"name": "Dam Engineers", "text": "Lodges and dams hold the water: fields thrive behind them.", "bonus": {"wealth": 0.15, "food": 0.2}, "fn": ["irrigate", "dig"], "min_era": 1, "arch": "reedgnaw"},
	"sig_mole": {"name": "Deep Library", "text": "Knowledge is kept in the dark where nothing burns.", "bonus": {"research": 0.25, "def": 0.1}, "fn": ["dig", "preserve"], "min_era": 1, "arch": "mole"},
	"sig_squirrel": {"name": "Cache Economy", "text": "Every season's surplus is buried and remembered: wealth in the ground.", "bonus": {"wealth": 0.25, "food": 0.15}, "fn": ["preserve", "contain"], "min_era": 1, "arch": "squirrel"},
	"sig_stoat": {"name": "Hunting Packs", "text": "Kits learn the hunt young: organised, relentless, mobile.", "bonus": {"atk": 0.3, "expand": 0.1}, "fn": ["pierce", "trap"], "min_era": 1, "arch": "stoat"},
	"sig_frog": {"name": "Chorus Law", "text": "Judgement by the great evening chorus: whole marshes agree.", "bonus": {"trade": 0.2, "research": 0.1}, "fn": ["sense", "float"], "min_era": 1, "arch": "frog"},
	"sig_toad": {"name": "Venom Craft", "text": "Toxins refined into medicine and weapon alike.", "bonus": {"def": 0.25, "atk": 0.1}, "fn": ["preserve", "armor"], "min_era": 1, "arch": "toad"},
	"sig_weaver": {"name": "Silk Network", "text": "Threads carry messages and goods across the realm.", "bonus": {"trade": 0.25, "research": 0.15}, "fn": ["bind", "loom"], "min_era": 1, "arch": "weaver"},
	"sig_ant": {"name": "Colony Algorithm", "text": "Countless simple rules, one vast working mind.", "bonus": {"pop": 0.25, "research": 0.15}, "fn": ["dig", "carry"], "min_era": 1, "arch": "ant"},
	"sig_rook": {"name": "Parliament of Rooks", "text": "Counsel among the clever: tools, tricks and gossip spread fast.", "bonus": {"research": 0.25, "trade": 0.1}, "fn": ["cut", "lens"], "min_era": 1, "arch": "rook"},
	"sig_kestrel": {"name": "Sky Patrol", "text": "Hovering sentries see every border.", "bonus": {"atk": 0.2, "expand": 0.2}, "fn": ["lens", "pierce"], "min_era": 1, "arch": "kestrel"},
	"sig_skink": {"name": "Sun-Basking Rites", "text": "Warm stones, slow metabolisms, long patience.", "bonus": {"food": 0.2, "pop": 0.1}, "fn": ["kiln", "preserve"], "min_era": 1, "arch": "skink"},
	"sig_minnow": {"name": "Shoal Mind", "text": "Thousands turn as one: defence by coordination.", "bonus": {"research": 0.15, "def": 0.2}, "fn": ["sense", "float"], "min_era": 1, "arch": "minnow"},
	"sig_pike": {"name": "Ambush Doctrine", "text": "Wait in the reeds, strike once.", "bonus": {"atk": 0.3, "def": 0.1}, "fn": ["pierce", "trap"], "min_era": 1, "arch": "pike"},
	"sig_moonjelly": {"name": "Bloom Tides", "text": "When the tide is right the people multiply across the sea.", "bonus": {"pop": 0.3, "expand": 0.1}, "fn": ["float", "sense"], "min_era": 1, "arch": "moonjelly"},
	"sig_mossnail": {"name": "Shell Fortresses", "text": "Every home a stone shell: slow, patient, nearly unbreakable.", "bonus": {"def": 0.35}, "fn": ["armor", "contain"], "min_era": 1, "arch": "mossnail"},
	"sig_abysscrab": {"name": "Vent Forges", "text": "Metal pulled from the hot dark floor.", "bonus": {"wealth": 0.2, "research": 0.1}, "fn": ["kiln", "armor"], "min_era": 1, "arch": "abysscrab"},
	"sig_nightbat": {"name": "Echo Atlas", "text": "Maps of the dark made of sound: roosts, routes, rumours.", "bonus": {"research": 0.2, "trade": 0.15}, "fn": ["sense", "lens"], "min_era": 1, "arch": "nightbat"},
	"sig_glowworm": {"name": "Lantern Signals", "text": "Pulses of light carry law across caves and kilometres.", "bonus": {"trade": 0.2, "research": 0.2}, "fn": ["sense", "circuit"], "min_era": 1, "arch": "glowworm"},
	"sig_seahorse": {"name": "Pair-Bond Houses", "text": "Households built on lifelong pairs: steady, loyal, crowded.", "bonus": {"pop": 0.15, "def": 0.15, "trade": 0.1}, "fn": ["bind", "float"], "min_era": 1, "arch": "seahorse"},
	"sig_oarfish": {"name": "Deep Prophets", "text": "Visions from the abyss shape a long-sighted people.", "bonus": {"research": 0.3}, "fn": ["sense", "lens"], "min_era": 1, "arch": "oarfish"},
	"sig_snapper": {"name": "Patient Lure", "text": "The ambusher's patience becomes economic policy.", "bonus": {"wealth": 0.2, "def": 0.2}, "fn": ["trap", "contain"], "min_era": 1, "arch": "snapper"},
	"sig_coconutcrab": {"name": "Shell Exchange", "text": "Homes are outgrown, passed along and inherited: nobody sleeps unhoused.", "bonus": {"def": 0.2, "pop": 0.15}, "fn": ["armor", "contain"], "min_era": 1, "arch": "coconutcrab"},
	"sig_cockroach": {"name": "Quorum Rule", "text": "A crowd decides, and a crowd survives almost anything.", "bonus": {"food": 0.2, "research": 0.15}, "fn": ["preserve", "sense"], "min_era": 1, "arch": "cockroach"},
	"sig_porcupine": {"name": "Quill Wall", "text": "Every border bristles: nobody attacks twice.", "bonus": {"def": 0.35, "atk": 0.1}, "fn": ["armor", "pierce"], "min_era": 1, "arch": "porcupine"}
}

const MAX_HELD := 4
const ELDERS_TICKS := 60      # an unchosen offer resolves itself after this many world ticks (time is slowed while one is waiting)

static func _meets(g: PackedFloat32Array, bp: int, d: Dictionary) -> bool:
	var need: Dictionary = d.get("need", {})
	for k in need:
		match k:
			"aqua_or_wing":
				if not (Genome.aquatic_bp(bp) or bp in [Genome.BP.AVIAN, Genome.BP.BAT, Genome.BP.INSECT]): return false
			"wing":
				if not (bp in [Genome.BP.AVIAN, Genome.BP.BAT, Genome.BP.INSECT]): return false
			_:
				if Genome.get_g(g, k) < float(need[k]): return false
	return true

## Three doctrines this people could adopt at this age (open to its body, not already held).
static func offers(sim: EcoSim, civ: Dictionary, era: int) -> Array:
	var held: Array = civ.get("doctrines", [])
	var ok: Array = []
	var arch: String = ""
	if civ.has("sp") and civ["sp"] < sim.species.size(): arch = String(sim.species[civ["sp"]]["arch"])
	var sig_id := ""
	for id in POOL:
		var d: Dictionary = POOL[id]
		if d.has("arch"):
			if d["arch"] == arch and not held.has(id) and int(d["min_era"]) <= era: sig_id = id          # always available to its own kind, at any later age
			continue
		if held.has(id) or int(d["min_era"]) > era or era - int(d["min_era"]) > 2: continue
		if _meets(civ.get("g", Genome.blank()), int(civ.get("bp", 0)), d): ok.append(id)
	ok.sort()
	var out: Array = []
	if sig_id != "": out.append(sig_id)          # the people's own signature doctrine is always one of the three choices until adopted
	while out.size() < 3 and not ok.is_empty():
		out.append(ok.pop_at(sim.rng.randi() % ok.size()))
	return out

## How much a people leans to a doctrine: its ambition and body decide for the AI.
static func appeal(civ: Dictionary, id: String) -> float:
	var b: Dictionary = POOL[id]["bonus"]
	var w: Dictionary = {"economic": {"wealth": 1.0, "trade": 1.0, "pop": 0.6, "food": 0.5, "research": 0.4, "expand": 0.4, "atk": 0.0, "def": 0.2},
		"military": {"atk": 1.2, "def": 0.8, "expand": 0.8, "pop": 0.4, "wealth": 0.3, "research": 0.2, "trade": 0.0, "food": 0.2},
		"technological": {"research": 1.4, "wealth": 0.5, "trade": 0.3, "pop": 0.3, "def": 0.2, "expand": 0.2, "atk": 0.0, "food": 0.2}}[civ.get("ambition", "economic")]
	var s := 0.0
	for k in b: s += float(b[k]) * float(w.get(k, 0.0))
	return s

static func adopt(sim: EcoSim, civ: Dictionary, id: String) -> void:
	if not POOL.has(id): return
	if not civ.has("doctrines"): civ["doctrines"] = []
	(civ["doctrines"] as Array).append(id)
	if (civ["doctrines"] as Array).size() > MAX_HELD:        # customs fade: nobody is bound to their first choices for ever
		var gone: String = (civ["doctrines"] as Array).pop_front()
		sim.events.append({"tick": sim.tick, "type": "doctrine", "text": "%s let the %s lapse" % [civ.get("name", "?"), POOL[gone]["name"]], "sp": civ.get("sp", 0), "region": civ.get("home", 0)})
	civ["offer"] = []
	sim.events.append({"tick": sim.tick, "type": "doctrine", "text": "%s embrace the %s: %s" % [civ.get("name", "?"), POOL[id]["name"], POOL[id]["text"]], "sp": civ.get("sp", 0), "region": civ.get("home", 0)})

## Called when a people enters a new age.
static func on_new_era(sim: EcoSim, civ: Dictionary, era: int) -> void:
	learn_path(sim, civ)
	var offered := offers(sim, civ, era)
	if offered.is_empty(): return
	if sim.player_sp >= 0 and civ.get("sp", -1) == sim.player_sp and int(civ.get("vassal_of", -1)) < 0:
		civ["offer"] = offered; civ["offer_t"] = sim.tick          # the player's people waits for a choice (see step())
		return
	var best: String = offered[0]; var bv := -99.0
	for id in offered:
		var v := appeal(civ, id) + sim.rng.randf() * 0.08
		if v > bv: bv = v; best = id
	adopt(sim, civ, best)

## An unchosen offer resolves itself after 60 ticks (the elders choose).
static func step(sim: EcoSim, civ: Dictionary) -> void:
	var off: Array = civ.get("offer", [])
	if off.is_empty() or sim.tick - int(civ.get("offer_t", 0)) < ELDERS_TICKS: return
	var best: String = off[0]; var bv := -99.0
	for id in off:
		var v := appeal(civ, id)
		if v > bv: bv = v; best = id
	adopt(sim, civ, best)

static func bonus(civ: Dictionary, key: String) -> float:
	var v := 0.0
	for id in civ.get("doctrines", []): v += float(POOL[id]["bonus"].get(key, 0.0))
	return v

## Functions the doctrines lean the people's inventors toward.
static func fn_lean(civ: Dictionary) -> Array:
	var out: Array = []
	for id in civ.get("doctrines", []): out.append_array(POOL[id]["fn"])
	return out

## The player's people: the strongest living culture of the player's species (by age reached).
static func players_civ(sim: EcoSim, sp: int) -> Dictionary:
	var mine: Dictionary = {}
	for c in sim.civs:
		if c["sp"] == sp and c["collapsed"] < 0 and (mine.is_empty() or c["era"] > mine["era"]): mine = c
	return mine

## Technology is never one road: at each new age a people may take up another route (aerial, subterranean, thermal, hydraulic, biological) it has seen a more
## advanced people use. It keeps its old route too (up to three), so its materials and tools grow broader, never narrower.
static func learn_path(sim: EcoSim, civ: Dictionary) -> void:
	if not civ.has("paths"): civ["paths"] = [civ.get("path", "thermal")]
	var paths: Array = civ["paths"]
	if paths.size() >= 3 or sim.rng.randf() > 0.4: return
	var cands: Array = []
	for o in sim.civs:
		if o["collapsed"] < 0 and o["id"] != civ.get("id", -1) and int(o["era"]) > int(civ.get("era", 0)) and not paths.has(o["path"]) and float(civ.get("rel", {}).get(o["id"], 0.0)) > -0.8: cands.append(o["path"])
	if cands.is_empty(): return
	var p: String = cands[sim.rng.randi() % cands.size()]
	paths.append(p)
	sim.events.append({"tick": sim.tick, "type": "tech", "text": "%s take up the %s road of invention alongside their own" % [civ.get("name", "?"), p], "sp": civ.get("sp", 0), "region": civ.get("home", 0)})
