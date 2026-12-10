class_name EcoSim
extends RefCounted
## Population-level living ecosystem. One tick = one season. Regions hold demes of species
## (mean genome + genetic spread). Evolution here is real selection on the same genes that drive
## the creature's body, abilities and art: no scripted outcomes.

const RW := 32
const RH := 32
const MASS_BP := [1.0, 0.35, 0.03, 0.006, 0.12, 0.5, 0.4, 0.25, 0.05, 0.3, 0.03, 0.004, 0.01, 0.6, 0.3]
const GI := {}  # filled lazily

var seed_: int = 1
var rng := RandomNumberGenerator.new()
var tick: int = 0
# --- world (region grid)
var elev := PackedFloat32Array(); var moist := PackedFloat32Array(); var temp := PackedFloat32Array()
var water := PackedFloat32Array(); var trees := PackedFloat32Array(); var soil := PackedFloat32Array()
var fert := PackedFloat32Array(); var plant := PackedFloat32Array(); var plant_k := PackedFloat32Array()
var season_amp := PackedFloat32Array()
# --- life
var species: Array = []          # Dictionary: id,parent,bp,name,born,extinct,arch
var pops: Array = []             # per region: Array of deme Dictionaries
var events: Array = []           # {tick,type,text,sp,region}
var stats_hist: Array = []
var sapient_events: Array = []
var debug_name := ""
var power_leaders: int = 3
var kin_count: Dictionary = {}      # society id -> living cultures of that kind of people (refreshed with the dominion pass)
var player_sp: int = -1           # species of the player's people (its civilisation is offered doctrine choices instead of an AI pick)
var top_era: int = 0              # highest era among living peoples (refreshed with the dominion pass); laggards catch up faster
var dawn_only: Array = []          # experiments: when no_dawns is set, only these species may (re)awaken
static var aquatic_awaken := false      # experiment (off by default): lets aquatic kinds awaken without a manipulator (tentacle, fin, mouth, claw)
var no_dawns := false             # experiments: only the peoples founded by hand exist
var hegemon := -1                 # civ id holding world hegemony, or -1
var pollution := PackedFloat32Array()  # 0..1 fouling of each region by industry; cuts plant capacity, decays slowly when the works stop
var base_k := PackedFloat32Array()   # carrying capacity each region started with (restoration and ecological accounting)
var shock := PackedFloat32Array()  # per-region plant multiplier from droughts/winters/impacts, relaxing back to 1
var warming := 0.0               # persistent greenhouse warming from industry (see Planet)
var ghg := 0.0                   # greenhouse stock
var biosphere := 1.0             # 0..1 planetary health meter (Planet.health)
var planet_flags: Dictionary = {}
var player_civ_hint := -1        # set by the play layer so AI accords never act for the player's people
var temp_off := 0.0               # global temperature offset from cold snaps, heat waves and volcanic winters (decays)
var plague := {}                  # active plague: {sp, regions:{r:true}, end}
var disasters := 0
var region_civs := {}              # region -> ids of living civs holding it (rebuilt each tick before civs act)
var heritage := {}                 # species id -> {era, know}: what a fallen culture's descendants remember
var live_civs := 0
var space_first := -1
var transcended_first := -1
var profiling := false
var prof := {}             # civ id that reached orbit first, or -1
var history: Array = []           # key events retired from the rolling event log (bounded)
var _hab_count := -1
var civs: Array = []
var last_global_split := -99
var stab := PackedFloat32Array()

func idx(x: int, y: int) -> int: return y * RW + x
func in_bounds(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < RW and y < RH

# ------------------------------------------------------------------ world generation
func generate(seed_in: int, founders: Array = Archetypes.LIST) -> void:
	seed_ = seed_in
	rng.seed = seed_
	var n := RW * RH
	for a in [elev, moist, temp, water, trees, soil, fert, plant, plant_k, season_amp, stab, shock, base_k, pollution]:
		a.resize(n)
	shock.fill(1.0); pollution.fill(0.0); temp_off = 0.0; warming = 0.0; ghg = 0.0; biosphere = 1.0; planet_flags = {}; plague = {}; disasters = 0
	var ne := FastNoiseLite.new(); ne.seed = seed_; ne.frequency = 0.045; ne.fractal_octaves = 4
	var nm := FastNoiseLite.new(); nm.seed = seed_ + 11; nm.frequency = 0.06; nm.fractal_octaves = 3
	var nt := FastNoiseLite.new(); nt.seed = seed_ + 23; nt.frequency = 0.03
	for y in RH:
		for x in RW:
			var i := idx(x, y)
			var e := ne.get_noise_2d(x, y) * 0.5 + 0.5
			# island-ish falloff keeps oceans at map edges
			var dx := (x - RW * 0.5) / (RW * 0.5); var dy := (y - RH * 0.5) / (RH * 0.5)
			e -= pow(clampf(sqrt(dx * dx + dy * dy), 0.0, 1.4), 2.6) * 0.38
			elev[i] = e
			moist[i] = clampf(nm.get_noise_2d(x, y) * 0.5 + 0.5, 0.0, 1.0)
			temp[i] = clampf(0.62 - (e - 0.4) * 0.5 + nt.get_noise_2d(x, y) * 0.5 + (y - RH * 0.5) / RH * 0.35, 0.0, 1.0)
	for i in n:
		var e := elev[i]
		var w := 0.0
		if e < 0.30: w = 1.0
		elif e < 0.34: w = 0.6 + (0.34 - e) * 10.0 * 0.4   # shallows / marsh
		elif moist[i] > 0.78 and e < 0.45: w = 0.4         # lakes / wet bogs
		water[i] = clampf(w, 0.0, 1.0)
		soil[i] = clampf(0.9 - maxf(e - 0.55, 0.0) * 2.0, 0.1, 1.0) * (0.3 if water[i] > 0.8 else 1.0)
		trees[i] = clampf((moist[i] - 0.35) * 1.6, 0.0, 1.0) * (1.0 - water[i]) * clampf(1.2 - absf(temp[i] - 0.55) * 1.8, 0.0, 1.0)
		fert[i] = clampf(moist[i] * 0.8 + 0.2, 0.0, 1.0) * clampf(1.1 - absf(temp[i] - 0.55) * 1.4, 0.1, 1.0) * (1.0 - water[i] * 0.4)
		plant_k[i] = 900.0 * fert[i] * (0.4 + 0.6 * soil[i]) * (1.0 + trees[i] * 0.5) + (400.0 * water[i] if water[i] > 0.3 else 0.0)  # algae/reeds
		base_k[i] = plant_k[i]
		plant[i] = plant_k[i] * 0.6
		season_amp[i] = clampf(absf(temp[i] - 0.5) * 1.2 + 0.1, 0.0, 1.0)
		stab[i] = 1.0
	pops.clear()
	for i in n: pops.append([])
	species.clear(); events.clear(); civs.clear(); sapient_events.clear(); tick = 0; hegemon = -1; _hab_count = -1; heritage = {}; live_civs = 0; space_first = -1; transcended_first = -1
	# seed founders into suitable regions
	# herbivores/omnivores first, predators last: a predator seeded where nothing edible lives starves in ~7 ticks
	var ordered: Array = founders.duplicate()
	ordered.sort_custom(func(x, y): return float(x["g"].get("carniv", 0.3)) < float(y["g"].get("carniv", 0.3)))
	for a in ordered:
		var sid := _new_species(a["name"], a["bp"], -1, a["id"])
		var tries := 0; var placed := 0
		var want := 3 + rng.randi() % 3
		var predator: bool = float(a["g"].get("carniv", 0.3)) >= 0.7
		if predator:
			# rank every habitable region by how much this predator could actually catch there; seed in the best few
			var g0 := Archetypes.make_genome(a, rng, 0.03)
			var need := 5.0 * 50.0 * upkeep_of(g0, a["bp"], mass_of(g0, a["bp"])) * g0[Genome.I_CARNIV]
			var cands: Array = []
			for r in n:
				if not _habitable_for(a["bp"], a["g"], r): continue
				var sc := _catchable_prey(r, g0, a["bp"])
				if sc > 0.0: cands.append([sc, rng.randf(), r])
			cands.sort_custom(func(x, y): return x[0] > y[0])
			var good: Array = cands.filter(func(c): return c[0] >= need)
			if good.size() > want:
				for k in range(good.size() - 1, 0, -1):          # seeded shuffle (Array.shuffle() would use the unseeded global RNG and break determinism)
					var j := rng.randi() % (k + 1)
					var tmp = good[k]; good[k] = good[j]; good[j] = tmp
				good = good.slice(0, want)
			elif good.size() == 0:
				good = cands.slice(0, want)
			for c in good:
				_add_deme(c[2], sid, maxf(14.0, (30.0 + rng.randf() * 40.0) * 0.15) if a["bp"] != 3 else 400.0, Archetypes.make_genome(a, rng, 0.03))
				placed += 1
			tries = 9999 if placed > 0 else 0       # nothing catchable anywhere (e.g. a worm too small for any prey deme): it lives on the soil-fauna pool, so seed it normally
		while placed < want and tries < 600:
			tries += 1
			var r := rng.randi() % n
			if _habitable_for(a["bp"], a["g"], r):
				var g := Archetypes.make_genome(a, rng, 0.03)
				_add_deme(r, sid, 30.0 + rng.randf() * 40.0 if a["bp"] != 3 else 400.0, g)
				placed += 1

## Biomass in a region that a predator with genome g could actually take (size window, same medium), used to seed predators.
func _catchable_prey(r: int, g: PackedFloat32Array, bp: int) -> float:
	var m := mass_of(g, bp)
	var tot := 0.0
	for d in pops[r]:
		var gj: PackedFloat32Array = d["g"]
		var bj: int = species[d["sp"]]["bp"]
		if gj[Genome.I_CARNIV] >= 0.75: continue
		var mj := mass_of(gj, bj)
		if mj > m * 2.5 or mj < m * 0.0008: continue
		if Genome.aquatic_bp(bj) != Genome.aquatic_bp(bp) and gj[Genome.I_AQUA] < 0.5 and g[Genome.I_AQUA] < 0.5 and Genome.aquatic_bp(bj): continue
		tot += d["n"] * mj
	return tot

## Regions within `rad` (grid distance) of region c.
func regions_near(c: int, rad: int) -> Array:
	var out: Array = []
	var cx := c % RW; var cy := c / RW
	for y in range(maxi(cy - rad, 0), mini(cy + rad + 1, RH)):
		for x in range(maxi(cx - rad, 0), mini(cx + rad + 1, RW)):
			if absi(x - cx) + absi(y - cy) <= rad: out.append(idx(x, y))
	return out

## Climate and catastrophe: droughts, floods, cold snaps, heat waves, volcanic winters, plagues and (rarely) impacts.
## They create bottlenecks, extinctions and openings for new species, and test every civilisation's resilience.
func _world_events() -> void:
	temp_off *= 0.985
	for r in shock.size():
		if shock[r] < 1.0: shock[r] = minf(shock[r] + (1.0 - shock[r]) * 0.03, 1.0)
	if not plague.is_empty() and tick >= plague["end"]:
		events.append({"tick": tick, "type": "disaster", "text": FlavorText.disaster("plague_end", tick, species[plague["sp"]]["name"]), "sp": plague["sp"], "region": -1})
		plague = {}
	if rng.randf() > 0.016: return
	var c := rng.randi() % (RW * RH)
	var roll := rng.randf()
	disasters += 1
	if roll < 0.3:
		for r in regions_near(c, 3 + rng.randi() % 4): shock[r] = minf(shock[r], 0.4)
		events.append({"tick": tick, "type": "disaster", "text": FlavorText.disaster("drought", tick), "sp": -1, "region": c})
	elif roll < 0.45:
		for r in regions_near(c, 3 + rng.randi() % 3):
			shock[r] = minf(shock[r], 0.65)
			for d in pops[r]:
				if not Genome.aquatic_bp(species[d["sp"]]["bp"]) and d["g"][Genome.I_AQUA] < 0.5: d["n"] *= 0.82
		events.append({"tick": tick, "type": "disaster", "text": FlavorText.disaster("flood", tick), "sp": -1, "region": c})
	elif roll < 0.6:
		temp_off -= 0.12
		events.append({"tick": tick, "type": "disaster", "text": FlavorText.disaster("cold", tick), "sp": -1, "region": -1})
	elif roll < 0.7:
		temp_off += 0.1
		events.append({"tick": tick, "type": "disaster", "text": FlavorText.disaster("heat", tick), "sp": -1, "region": -1})
	elif roll < 0.77:
		temp_off -= 0.07
		for r in shock.size(): shock[r] = minf(shock[r], 0.75)
		events.append({"tick": tick, "type": "disaster", "text": FlavorText.disaster("volcano", tick), "sp": -1, "region": -1})
	elif roll < 0.99:
		if not plague.is_empty(): return
		var tot := {}
		for r in pops.size():
			for d in pops[r]: tot[d["sp"]] = tot.get(d["sp"], 0.0) + d["n"]
		if tot.is_empty(): return
		var best := -1; var bv := -1.0
		for k in tot:
			var v: float = tot[k] * (0.5 + rng.randf())        # big, crowded lineages are most exposed
			if v > bv: bv = v; best = k
		var regs := {}
		for r in regions_near(c, 9):
			for d in pops[r]:
				if d["sp"] == best: regs[r] = true
		if regs.is_empty(): return
		plague = {"sp": best, "regions": regs, "end": tick + 25}
		events.append({"tick": tick, "type": "disaster", "text": PlagueLines.text(str(species[best]["arch"]), tick, species[best]["name"]), "sp": best, "region": c})
	else:
		for r in regions_near(c, 9):
			shock[r] = minf(shock[r], 0.3)
			for d in pops[r]:
				var m := mass_of(d["g"], species[d["sp"]]["bp"])
				d["n"] *= 0.35 if m > 0.8 else 0.7
		temp_off -= 0.08
		events.append({"tick": tick, "type": "disaster", "text": FlavorText.disaster("impact", tick), "sp": -1, "region": c})

## The world's story so far: the events worth remembering, in order.
func _trim_events() -> void:
	var keep := ["dawn", "era", "hegemony", "conquest", "collapse", "disaster", "schism", "domestication", "speciation", "space"]
	var cut := events.size() - 2500
	for i in cut:
		if events[i]["type"] in keep: history.append(events[i])
	events = events.slice(cut)
	if history.size() > 800: history = history.slice(history.size() - 800)

func chronicle(max_n: int = 60) -> Array:
	var keep := ["dawn", "era", "hegemony", "conquest", "collapse", "disaster", "schism", "alliance", "domestication", "vassal", "speciation", "space"]
	var out: Array = []
	for e in history + events:
		if e["type"] in keep: out.append("t%d  %s" % [e["tick"], e["text"]])
	if out.size() > max_n: out = out.slice(out.size() - max_n)
	return out

## Long experiments survive their wall-clock limit: a checkpoint is the whole world (including rng state) in one Godot variant file.
func save_checkpoint(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_var(save_dict(), false)
	f.close()
	return true

func load_checkpoint(path: String) -> bool:
	if not FileAccess.file_exists(path): return false
	var f := FileAccess.open(path, FileAccess.READ)
	var d = f.get_var(false)
	f.close()
	if typeof(d) != TYPE_DICTIONARY: return false
	load_dict(d)
	return true

## Saves from before a field existed get sensible defaults instead of crashing.
func _migrate_civs() -> void:
	for c in civs:
		var defaults := {"era": 0, "xp": 0.0, "ambition": "economic", "path": "thermal", "wealth": 0.0, "vassal_of": -1, "dominion": 0.0, "unrest": 0.0, "allies": [], "domestic": {}, "society": "vole"}
		for k in defaults:
			if not c.has(k): c[k] = defaults[k]
		for st in c["structures"]:
			if not st.has("era"): st["era"] = 0

func _habitable_for(bp: int, tmpl: Dictionary, r: int) -> bool:
	var w := water[r]
	var aquatic: bool = Genome.aquatic_bp(bp)
	if bp == Genome.BP.LANDCRAB: return w < 0.85 and (w > 0.1 or moist[r] > 0.45)       # shores, mangroves and palm groves, never the open sea
	if bp == Genome.BP.CRUST: return w > 0.6         # deep-sea crabs live on the deep floor only
	if aquatic: return w > 0.35
	if bp == Genome.BP.TURTLE: return w > 0.3 and w < 0.95       # rivers, lakes and swamps: it needs water but must be able to bask and nest on land
	if bp == Genome.BP.BAT: return w < 0.85 and (trees[r] > 0.12 or elev[r] > 0.6)        # needs a roost: forest or cliffs/caves
	if bp == Genome.BP.WORM: return w < 0.6 and moist[r] > 0.35 and (trees[r] > 0.1 or elev[r] > 0.55)   # damp, dark ground
	if bp == Genome.BP.MOLLUSC: return w < 0.8 and (moist[r] > 0.3 or w > 0.15)
	if w > 0.92: return false
	if bp == Genome.BP.AMPHIB: return w > 0.15 or moist[r] > 0.5
	return true

func _new_species(nm: String, bp: int, parent: int, arch: String) -> int:
	var id := species.size()
	species.append({"id": id, "parent": parent, "bp": bp, "name": nm, "born": tick, "extinct": -1, "arch": arch, "peak": 0.0})
	if parent >= 0 and parent < species.size():      # a daughter lineage keeps what its parent evolved
		var ps: Dictionary = species[parent]
		if ps.has("caps"): species[id]["caps"] = (ps["caps"] as Dictionary).duplicate()
		if ps.has("unlocked"): species[id]["unlocked"] = (ps["unlocked"] as Array).duplicate()
		if ps.has("innov"): species[id]["innov"] = (ps["innov"] as Dictionary).duplicate()
	return id

func _add_deme(r: int, sp: int, n: float, g: PackedFloat32Array, sd: float = 0.05) -> Dictionary:
	var d := {"sp": sp, "n": n, "g": g.duplicate(), "sd": sd, "ratchet": 0.0, "fed": 0.7, "civ": -1, "know": 0.0, "age": 0}
	pops[r].append(d)
	return d

# ------------------------------------------------------------------ trait helpers (hot path)
static func T(g: PackedFloat32Array, name: String) -> float:
	return g[Genome.IDX[name]]

func mass_of(g: PackedFloat32Array, bp: int) -> float:
	return pow(0.3 + g[Genome.I_SIZE] * 1.5, 3.0) * MASS_BP[bp] * (0.8 + g[Genome.I_GIRTH] * 0.8)

func upkeep_of(g: PackedFloat32Array, bp: int, m: float) -> float:
	return 0.35 * pow(m, 0.75) * (0.7 + 0.8 * g[Genome.I_METAB]) * (1.0 + 0.9 * Genome.brain_cost(g)) * (1.0 + 0.3 * g[Genome.I_ARMOR]) + 0.002

# ------------------------------------------------------------------ main step
func step() -> void:
	step_begin()
	while not step_slice(1 << 40): pass

## ---- time-sliced stepping: the game advances the world a little every frame instead of freezing for a whole tick ----
## step_begin() starts a tick; step_slice(budget_usec) does work until the budget is spent and returns true once the tick is complete.
## Same phase order as step(), so the result is identical to a blocking step.
var _ph := 0
var _ph_i := 0
var _sphase := 0.0
var stepping := false

func step_begin() -> void:
	tick += 1
	_sphase = sin((tick % 4) / 4.0 * TAU)
	_world_events()
	_ph = 0; _ph_i = 0; stepping = true

func step_slice(budget_usec: int) -> bool:
	var t0 := Time.get_ticks_usec()
	while stepping:
		match _ph:
			0:
				var n := RW * RH
				while _ph_i < n:
					_step_region(_ph_i, _sphase)
					_ph_i += 1
					if (_ph_i & 7) == 0 and Time.get_ticks_usec() - t0 > budget_usec: return false
				_ph = 1; _ph_i = 0
			1:
				if _ph_i == 0: _moves = []
				var n1 := RW * RH
				if _ph_i < n1:
					var upto := mini(_ph_i + 64, n1)
					_migrate_scan(_ph_i, upto); _ph_i = upto
				else:
					var k := _ph_i - n1
					if k < _moves.size():
						var upto2 := mini(k + 200, _moves.size())
						_migrate_apply(k, upto2); _ph_i = n1 + upto2
					else:
						_moves = []; _ph = 2; _ph_i = 0
			2:
				if _ph_i == 0:
					region_civs = {}
					live_civs = 0
					for c0 in civs:
						if c0["collapsed"] < 0:
							live_civs += 1
							for r0 in c0["regions"]:
								if not region_civs.has(r0): region_civs[r0] = []
								region_civs[r0].append(c0["id"])
				while _ph_i < civs.size():
					Civ.step(self, civs[_ph_i])
					_ph_i += 1
					if Time.get_ticks_usec() - t0 > budget_usec: return false
				_ph = 3
			3:
				if tick % 3 == 0: Civ.interact(self)
				_ph = 4
			4:
				if tick % 8 == 0: Civ.update_dominion(self)
				_ph = 5
			5:
				if tick % 12 != 0: _ph = 6; _ph_i = 0
				else:
					if _ph_i == 0: _speciate_gather()
					while _ph_i < _spec_keys.size():
						_speciate_one(_spec_keys[_ph_i]); _ph_i += 1
						if Time.get_ticks_usec() - t0 > budget_usec: return false
					_spec_by_sp = {}; _spec_keys = []; _ph = 6; _ph_i = 0
			6:
				_cull()
				if planet_flags.get("council", false): Council.step(self)          # the player's council (overhaul prototype; off unless the play scene turns it on)
				if tick % 4 == 0: _record()
				if tick % 50 == 0 and events.size() > 3500: _trim_events()
				stepping = false
		if stepping and Time.get_ticks_usec() - t0 > budget_usec: return false
	return true

func _step_region(r: int, sphase: float) -> void:
	var ds: Array = pops[r]
	# --- plants
	var tmod := clampf(1.0 - absf(temp[r] + temp_off + warming + sphase * 0.12 * season_amp[r] - 0.58) * 1.8, 0.05, 1.0)
	pollution[r] *= 0.996
	if plant_k[r] < base_k[r]: plant_k[r] += (base_k[r] - plant_k[r]) * 0.002        # worn land slowly recovers when it is left alone
	var B := plant[r]; var K := maxf(plant_k[r] * shock[r] * (1.0 - minf(pollution[r], 0.8)), 1.0)
	B += (0.55 * tmod * (0.4 + moist[r])) * B * (1.0 - B / K) + K * 0.012
	if ds.is_empty():
		plant[r] = minf(B, K)
		return
	var _tg := Time.get_ticks_usec() if profiling else 0
	# --- gather deme stats
	var cnt := ds.size()
	var mass := PackedFloat32Array(); var upk := PackedFloat32Array(); var carn := PackedFloat32Array()
	var bps := PackedInt32Array()
	mass.resize(cnt); upk.resize(cnt); carn.resize(cnt); bps.resize(cnt)
	var herb_demand := 0.0; var prey_total := 0.0; var pred_n := 0.0; var nonpred_n := 0.0
	var pv := 0.0; var ps := 0.0; var pw := 0.0
	for i in cnt:
		var d: Dictionary = ds[i]
		var g: PackedFloat32Array = d["g"]
		var bp: int = species[d["sp"]]["bp"]
		bps[i] = bp
		# body mass and upkeep change only as selection moves the genome (every few ticks): cached per deme, refreshed every 4 ticks
		if tick - int(d.get("_mt", -99)) >= 4:
			var m0 := mass_of(g, bp)
			d["_m"] = m0; d["_u"] = upkeep_of(g, bp, m0); d["_mt"] = tick + (r + i) % 3
		mass[i] = d["_m"]; upk[i] = d["_u"]; carn[i] = g[Genome.I_CARNIV]
		herb_demand += d["n"] * upk[i] * (1.0 - carn[i])
		if carn[i] < 0.75:
			prey_total += d["n"] * mass[i]
		if carn[i] > 0.45:
			pred_n += d["n"] * carn[i] * (0.5 + g[Genome.I_AGGR]) * minf(mass[i] * 8.0 + 0.05, 1.0)
			pv += d["n"] * g[Genome.I_VISION]; ps += d["n"] * g[Genome.I_SPEED]; pw += d["n"]
		else:
			nonpred_n += d["n"]
	if profiling: prof["gather"] = int(prof.get("gather", 0)) + Time.get_ticks_usec() - _tg
	var avail := B * 0.7
	var plant_fed := 1.0 if herb_demand <= 0.0 else minf(1.0, avail / herb_demand)
	B -= minf(avail, herb_demand)
	plant[r] = clampf(B, 0.0, K * 1.2)
	var pred_v := pv / maxf(pw, 1.0); var pred_s := ps / maxf(pw, 1.0)
	var pressure := clampf(pred_n / (nonpred_n * 0.25 + 8.0), 0.0, 1.5)
	var _tp := Time.get_ticks_usec() if profiling else 0
	# --- predation
	var meal := PackedFloat32Array(); meal.resize(cnt); meal.fill(0.0)
	var lost := PackedFloat32Array(); lost.resize(cnt); lost.fill(0.0)   # prey energy lost
	var E := PackedFloat32Array(); E.resize(cnt)
	var Etot := 0.0
	for j in cnt:
		E[j] = ds[j]["n"] * mass[j];
	for i in cnt:
		if carn[i] < 0.12: continue
		var di: Dictionary = ds[i]
		var gi: PackedFloat32Array = di["g"]
		var Di: float = di["n"] * upk[i] * carn[i] / 0.8     # must catch 25% more than it needs: 20% is lost in assimilation
		if Di <= 0.0: continue
		var elig := 0.0
		var wts := PackedFloat32Array(); wts.resize(cnt); wts.fill(0.0)
		for j in cnt:
			if j == i or ds[j]["sp"] == di["sp"]: continue
			if mass[j] > mass[i] * 2.5 or mass[j] < mass[i] * 0.0008: continue
			var gj: PackedFloat32Array = ds[j]["g"]
			var s := 0.45 + 0.9 * (gi[Genome.I_SPEED] - gj[Genome.I_SPEED]) + 0.45 * (gi[Genome.I_VISION] - gj[Genome.I_CAMO] * 0.8) - 0.55 * gj[Genome.I_ARMOR] - 0.5 * gj[Genome.I_BURROW] * 0.5 + 0.3 * gi[Genome.I_AGGR] * 0.5 + 0.25 * gi[Genome.I_C_COOP] * gi[Genome.I_SOCIAL]
			s = clampf(s, 0.02, 0.95)
			# aquatic/terrestrial separation
			var aq_i := gi[Genome.I_AQUA]; var aq_j := gj[Genome.I_AQUA]
			var overlap := 1.0 - absf(aq_i - aq_j) * 0.8
			if Genome.aquatic_bp(bps[j]) and not Genome.aquatic_bp(bps[i]) and aq_i < 0.5: overlap *= 0.4
			if Genome.aquatic_bp(bps[i]) and not Genome.aquatic_bp(bps[j]): overlap *= 0.6
			# Holling type-III refuge: rare prey are hard to find, so a thin deme is not hunted to zero (predators switch to common prey)
			var w := E[j] * s * maxf(overlap, 0.05) * E[j] / (E[j] + 3.0)
			var cj: int = ds[j]["civ"]
			if cj >= 0 and cj < civs.size() and civs[cj]["collapsed"] < 0:
				w *= 1.0 - minf(0.75, 0.15 + 0.1 * float(civs[cj]["era"]))      # a people with walls, watches and hunting parties is hard prey; more so with every age
			wts[j] = w; elig += w
		if elig <= 0.0: continue
		# intake saturates at demand, and a predator can only ever take a fraction of what is catchable
		var take := minf(Di, elig * 0.5)
		for j in cnt:
			if wts[j] > 0.0:
				var f := take * wts[j] / elig
				f = minf(f, E[j] * 0.55 - lost[j])
				if f > 0.0:
					lost[j] += f; meal[i] += f * 0.8   # 20% inefficiency
	if profiling: prof["predation"] = int(prof.get("predation", 0)) + Time.get_ticks_usec() - _tp
	# --- invertebrate/soil fauna: a renewable background prey pool (worms, beetles, flies) that small predators and
	# insectivores can top up from when no catchable vertebrate/insect deme is present. Without it moles, frogs and
	# skinks starve in a world whose only small prey is a handful of ant colonies.
	var fauna := 55.0 * fert[r] * (0.4 + 0.6 * moist[r]) * (0.3 + 0.7 * soil[r]) * (1.0 - 0.5 * water[r])
	if fauna > 0.0:
		var deficit_sum := 0.0
		var deficit := PackedFloat32Array(); deficit.resize(cnt); deficit.fill(0.0)
		for i in cnt:
			if carn[i] < 0.12 or mass[i] > 0.8 or Genome.aquatic_bp(bps[i]): continue
			var need: float = ds[i]["n"] * upk[i] * carn[i]
			deficit[i] = maxf(need - meal[i], 0.0) / 0.8
			deficit_sum += deficit[i]
		if deficit_sum > 0.0:
			var share := minf(1.0, fauna / deficit_sum)
			for i in cnt:
				if deficit[i] > 0.0: meal[i] += deficit[i] * share * 0.8
	# --- demography + selection
	var ctx := {"temp": temp[r] + temp_off + warming, "water": water[r], "trees": trees[r], "soil": soil[r], "plant": clampf(B / K, 0.0, 1.0),
		"pressure": pressure, "pred_v": pred_v, "pred_s": pred_s, "amp": season_amp[r], "div": clampf(cnt / 8.0, 0.0, 1.0),
		"prey": clampf(prey_total / 300.0, 0.0, 1.0), "scar": 1.0 - plant_fed,
		"dark": clampf(0.2 + trees[r] * 0.6 + (0.3 if elev[r] > 0.6 else 0.0), 0.0, 1.0)}
	var _td := Time.get_ticks_usec() if profiling else 0
	var dead := []
	for i in cnt:
		var d: Dictionary = ds[i]
		var g: PackedFloat32Array = d["g"]
		var nn: float = d["n"]
		var cr := carn[i]
		var Dp := nn * upk[i]
		var fed_plant := plant_fed
		var fed_meat := 1.0 if cr <= 0.01 else clampf(meal[i] / maxf(nn * upk[i] * cr, 0.0001), 0.0, 1.0)
		var fed := (1.0 - cr) * fed_plant + cr * fed_meat
		# omnivores buffer: if meat short they eat plants a bit
		if cr > 0.1 and cr < 0.8:
			fed = maxf(fed, plant_fed * 0.55 * (1.0 - cr) + fed_meat * cr)
		d["fed"] = lerpf(d["fed"], fed, 0.5)
		var ls := lerpf(0.6, 1.6, g[Genome.I_LIFESPAN]) * (1.0 + 0.4 * (1.0 - g[Genome.I_METAB]))
		# environment stress
		var tt := temp[r] + temp_off + warming + sphase * 0.12 * season_amp[r]
		var stress := maxf(0.0, tt - 0.5) * (1.0 - g[Genome.I_HEAT]) + maxf(0.0, 0.5 - tt) * (1.0 - g[Genome.I_COLD])
		var aqs := 0.0
		if Genome.aquatic_bp(bps[i]): aqs = 0.0 if water[r] > 0.35 else 1.0
		else: aqs = maxf(0.0, water[r] - 0.7) * (1.0 - g[Genome.I_AQUA]) * 1.2 + maxf(0.0, 0.25 - water[r]) * g[Genome.I_AQUA] * 0.4
		if bps[i] == Genome.BP.AMPHIB: aqs += maxf(0.0, 0.3 - moist[r]) * 0.8
		var plague_m := 0.0
		if not plague.is_empty() and plague["sp"] == d["sp"] and plague["regions"].has(r):
			plague_m = (0.08 + 0.14 * clampf(nn / 400.0, 0.0, 1.0)) * (0.5 if d["civ"] >= 0 and d["civ"] < civs.size() and int(civs[d["civ"]].get("era", 0)) >= 3 else 1.0)      # dense herds suffer most; industrial medicine halves it
		var cull_m := 0.0
		if d["civ"] >= 0: cull_m = 0.035 * (1.0 - clampf(cog_index(g) / 0.5, 0.0, 1.0))      # the weakest minds in a sentient people do not last
		var mort := cull_m + plague_m + 0.03 / ls + pow(1.0 - d["fed"], 1.5) * 0.38 + stress * 0.25 + aqs * 0.25
		var predl := lost[i] / maxf(mass[i], 0.0001)
		var fert := (0.5 + g[Genome.I_FERTILITY] * 1.5) / (0.5 + pow(mass[i], 0.3))
		# space/territory limit: small bodies pack denser, but no deme grows without bound (food was the only brake before)
		var cap_n := 500.0 / (sqrt(maxf(mass[i], 0.0001)) + 0.05)
		var cid: int = d["civ"]
		if cid >= 0 and cid < civs.size(): cap_n *= (1.0 + 0.35 * int(civs[cid].get("era", 0))) * Society.bonus(civs[cid], "pop")      # farms, cities and industry house more of a people
		var crowd := clampf(nn / cap_n, 0.0, 1.0)
		var birth := 0.16 * fert * clampf((d["fed"] - 0.45) / 0.4, 0.0, 1.0) * (1.0 - crowd * crowd)
		# social species reproduce better near conspecific mass; Allee effect for tiny demes
		if nn < 6.0: birth *= 0.5 + nn / 12.0
		var newn := nn * (1.0 - clampf(mort, 0.0, 0.95)) + nn * birth - predl
		if debug_name != "" and species[d["sp"]]["name"] == debug_name: print("DBG t%d r%d n=%.2f fed=%.2f fed_meat=%.2f mort=%.3f birth=%.3f predl=%.3f" % [tick, r, nn, d["fed"], fed_meat, mort, birth, predl / maxf(nn, 0.01)])
		d["n"] = maxf(newn, 0.0)
		d["age"] += 1
		ctx["sapient"] = 1.0 if d["civ"] >= 0 else 0.0
		var _ts := Time.get_ticks_usec() if profiling else 0
		if (tick + r + i) % SELECT_EVERY == 0: _select(d, ctx, bps[i], r, float(SELECT_EVERY))     # staggered: each deme adapts every few ticks, with the step scaled to match
		if profiling: prof["select"] = int(prof.get("select", 0)) + Time.get_ticks_usec() - _ts; _ts = Time.get_ticks_usec()
		_cognition_step(d, r, bps[i])
		if profiling: prof["cognition"] = int(prof.get("cognition", 0)) + Time.get_ticks_usec() - _ts
		if d["n"] < 0.8: dead.append(d)
	for d in dead:
		ds.erase(d)
	if profiling: prof["demography_total"] = int(prof.get("demography_total", 0)) + Time.get_ticks_usec() - _td

# ------------------------------------------------------------------ fitness / selection
func fitness(g: PackedFloat32Array, bp: int, c: Dictionary) -> float:
	var f := 0.0
	var tt: float = c["temp"]
	f -= (maxf(0.0, tt - 0.5) * (1.0 - g[Genome.I_HEAT]) + maxf(0.0, 0.5 - tt) * (1.0 - g[Genome.I_COLD])) * 1.4
	var w: float = c["water"]
	if not Genome.aquatic_bp(bp):
		f += (w - 0.35) * (g[Genome.I_AQUA] - 0.4) * 0.9
	f -= g[Genome.I_AQUA] * 0.08 * (1.0 - w) if not Genome.aquatic_bp(bp) else 0.0
	var cr := g[Genome.I_CARNIV]
	var size := g[Genome.I_SIZE]
	# foraging
	var plantf: float = c["plant"]
	f += (1.0 - cr) * plantf * (0.45 + 0.3 * g[Genome.I_SMELL] + 0.15 * g[Genome.I_C_SPATIAL]) * 0.9
	f -= (1.0 - cr) * c["scar"] * size * 0.7
	var hunt := 0.4 * g[Genome.I_SPEED] + 0.3 * g[Genome.I_VISION] + 0.3 * g[Genome.I_AGGR] + 0.2 * g[Genome.I_C_COOP] * g[Genome.I_SOCIAL] + 0.25 * g[Genome.I_STRENGTH]
	f += cr * c["prey"] * hunt * 1.2
	# darkness niche: lures work best under canopy and in caves; echolocation beats vision there; both are paid for
	f += cr * g[Genome.I_GLOW] * c["dark"] * 0.45
	f += cr * g[Genome.I_HEARING] * c["dark"] * (0.2 if bp == Genome.BP.BAT else 0.05)
	f -= g[Genome.I_GLOW] * (0.1 + 0.15 * c["pressure"])
	# predation avoidance
	var pp: float = c["pressure"]
	var def: float = 0.4 * g[Genome.I_SPEED] * (1.0 - c["pred_s"] * 0.3) + 0.35 * g[Genome.I_CAMO] * (1.0 - c["pred_v"] * 0.6) + 0.35 * g[Genome.I_ARMOR] + 0.25 * (g[Genome.I_HEARING] + g[Genome.I_VISION]) * 0.5 + 0.3 * g[Genome.I_BURROW] * c["soil"] + 0.3 * g[Genome.I_CLIMB] * c["trees"] + 0.25 * g[Genome.I_SOCIAL] * (0.5 + g[Genome.I_C_COMM]) + 0.25 * g[Genome.I_TOXIN]
	f += pp * def * 1.1
	# costs (every adaptation is paid for)
	f -= size * size * 0.35 * (0.5 + g[Genome.I_METAB])
	f -= g[Genome.I_ARMOR] * 0.32 + g[Genome.I_TOXIN] * 0.18 + g[Genome.I_BURROW] * 0.1 + g[Genome.I_SPEED] * 0.14 + g[Genome.I_VISION] * 0.06 + g[Genome.I_SECRETE] * 0.05
	f -= (1.0 - g[Genome.I_LIFESPAN]) * 0.05 + g[Genome.I_LIFESPAN] * g[Genome.I_FERTILITY] * 0.2
	f -= Genome.brain_cost(g) * (0.55 + 0.5 * c["scar"])
	# cognition benefits are niche-dependent (never universally superior)
	var complex: float = 0.35 * c["div"] + 0.35 * c["amp"] + 0.3 * (1.0 - plantf)
	var omni := 1.0 - absf(cr - 0.5) * 2.0
	f += complex * (0.35 * g[Genome.I_C_SPATIAL] + 0.3 * g[Genome.I_C_MEMORY] + 0.2 * g[Genome.I_C_CURIO] + 0.2 * g[Genome.I_C_LEARN] * 0.8) * 1.1
	f += g[Genome.I_SOCIAL] * (0.8 * g[Genome.I_C_COMM] * g[Genome.I_C_COOP]) * (0.35 + pp) * 1.2
	f += omni * maxf(g[Genome.I_C_MANIP] * g[Genome.I_LIMB], g[Genome.I_GRIP]) * complex * 0.9      # any manipulator pays, not only limbs
	f -= g[Genome.I_GRIP] * 0.12
	f += g[Genome.I_C_PLAN] * c["amp"] * 0.35
	# --- sentient demes: the smartest and best-equipped prevail, the weakest lines die off ---
	var sap: float = c.get("sapient", 0.0)
	if sap > 0.0:
		var mind := cog_index(g)
		f += sap * (1.6 * mind + 1.1 * g[Genome.I_GRIP] * (0.5 + 0.5 * g[Genome.I_C_PLAN]) + 0.5 * g[Genome.I_C_LEARN] * g[Genome.I_C_MEMORY])
		f -= sap * 0.9 * maxf(0.0, 0.45 - mind)                      # a culture cannot carry minds below the threshold for long
	# niche-specific cognitive payoffs (different bodies reward different minds)
	f += g[Genome.I_BURROW] * c["soil"] * (0.5 * g[Genome.I_C_SPATIAL] + 0.5 * g[Genome.I_C_PLAN]) * 0.3      # tunnel navigation & planning
	f += g[Genome.I_SECRETE] * (0.5 * g[Genome.I_C_PLAN] + 0.5 * Invention.effective_manip(g)) * 0.3                     # silk engineering
	f += g[Genome.I_AQUA] * g[Genome.I_SOCIAL] * g[Genome.I_C_COOP] * 0.4 * c["water"] * 0.5                   # schooling coordination
	return f

const SELECT_EVERY := 5

## Uniform noise with the same variance as a Gaussian (sd*sqrt(12)): selection does not need bell-shaped mutations, and it is several times cheaper.
## Three trial variants, unrolled over typed arrays: this is the hottest loop in the whole simulation.
func _select(d: Dictionary, ctx: Dictionary, bp: int, r: int, m: float = 1.0) -> void:
	var g: PackedFloat32Array = d["g"]
	var sd: float = d["sd"]
	var amp := sd * 3.4641
	var v0 := g.duplicate(); var v1 := g.duplicate(); var v2 := g.duplicate()
	for i in Genome.N:
		var gi := g[i]
		v0[i] = clampf(gi + (rng.randf() - 0.5) * amp, 0.0, 1.0)
		v1[i] = clampf(gi + (rng.randf() - 0.5) * amp, 0.0, 1.0)
		v2[i] = clampf(gi + (rng.randf() - 0.5) * amp, 0.0, 1.0)
	var caps: Dictionary = species[d["sp"]].get("caps", {})
	Genome.constrain(v0, bp, caps); Genome.constrain(v1, bp, caps); Genome.constrain(v2, bp, caps)
	var f0 := fitness(v0, bp, ctx); var f1 := fitness(v1, bp, ctx); var f2 := fitness(v2, bp, ctx)
	var mean_f := (f0 + f1 + f2) / 3.0
	var d0 := f0 - mean_f; var d1 := f1 - mean_f; var d2 := f2 - mean_f
	var sf := sqrt((d0 * d0 + d1 * d1 + d2 * d2) / 3.0) + 0.02
	var lr := (0.9 + 0.5 * float(ctx.get("sapient", 0.0))) * m
	var k0 := d0 / sf * lr / 6.0; var k1 := d1 / sf * lr / 6.0; var k2 := d2 / sf * lr / 6.0      # lr * step / K * 0.5 with K = 3
	var nn: float = d["n"]
	var dm := (sd * 0.9 / sqrt(maxf(nn, 2.0)) * sqrt(m)) * 3.4641     # drift: small demes wander
	for i in Genome.N:
		var gi := g[i]
		var st := k0 * (v0[i] - gi) + k1 * (v1[i] - gi) + k2 * (v2[i] - gi)
		g[i] = clampf(gi + st + (rng.randf() - 0.5) * dm, 0.0, 1.0)
	Genome.constrain(g, bp, caps)
	d["g"] = g
	d["sd"] = clampf(sd * pow(0.992, m) + (0.0007 + (0.0006 if nn > 50.0 else 0.0)) * m, 0.02, 0.075)

# ------------------------------------------------------------------ intelligence
func cog_index(g: PackedFloat32Array) -> float:
	# multidimensional capability gate: weakest critical dimensions matter, not the mean
	var comm := g[Genome.I_C_COMM]; var coop := g[Genome.I_C_COOP]; var manip := g[Genome.I_C_MANIP]
	var learn := g[Genome.I_C_LEARN]; var mem := g[Genome.I_C_MEMORY]; var plan := g[Genome.I_C_PLAN]
	return pow(maxf(comm, 0.01) * maxf(coop, 0.01) * maxf(learn, 0.01) * maxf(mem, 0.01), 0.25) * (0.5 + 0.5 * manip) * (0.7 + 0.3 * plan)

func _cognition_step(d: Dictionary, r: int, bp: int) -> void:
	var g: PackedFloat32Array = d["g"]
	var ci := cog_index(g)
	var nn: float = d["n"]
	var ok: bool = ci > 0.26 and nn > 25.0 and d["fed"] > 0.65 and g[Genome.I_SOCIAL] > 0.3
	if ok:
		d["ratchet"] += ci * ci * 2.0
	else:
		d["ratchet"] = maxf(d["ratchet"] - 1.5, 0.0)
	var crowd := 1.0
	var same_n := 0
	if d["civ"] < 0 and d["ratchet"] > 70.0:       # each existing culture of the same species makes another independent dawn harder (shared ideas diffuse instead)
		var same := 0
		var soc_id: String = Society.id_for(species[d["sp"]]["arch"], species[d["sp"]]["bp"])
		for c in civs: if c.get("society", "") == soc_id and c["collapsed"] < 0: same += 1       # one lineage's cultures diffuse, they do not re-found endlessly
		same_n = same
		crowd = 1.0 + float(same) * (1.0 + 0.25 * float(same))     # superlinear: a lineage that already runs many cultures founds new ones ever more slowly
	if (not no_dawns or dawn_only.has(d["sp"])) and d["civ"] < 0 and live_civs < Civ.MAX_LIVE_CIVS + 25 and same_n < Civ.MAX_CULTURES_PER_SOCIETY and d["ratchet"] > 70.0 * crowd and ci > 0.3 and nn > 60.0 and (Invention.effective_manip(g) > 0.28 or g[Genome.I_SECRETE] > 0.5 or g[Genome.I_BURROW] > 0.5 or (aquatic_awaken and Genome.aquatic_bp(int(species[d["sp"]]["bp"])))):      # any manipulator will do: hand, tail, bill, claw, jaw
		# a deme that joins an existing culture of its species is not a new "dawn of mind"; only a newly founded civ is
		var civs_before := civs.size()
		Civ.found(self, d, r)
		if civs.size() > civs_before:
			sapient_events.append({"tick": tick, "region": r, "sp": d["sp"], "ci": ci, "n": nn})
			events.append({"tick": tick, "type": "dawn", "text": "%s awaken to shared culture" % species[d["sp"]]["name"], "sp": d["sp"], "region": r})

# ------------------------------------------------------------------ migration / speciation
const NB_DX := [1, -1, 0, 0]
const NB_DY := [0, 0, 1, -1]
const NO_TEMPLATE := {}

var _moves: Array = []

## Migration is two passes so it can be time-sliced: scan regions for movers (in chunks), then apply the moves (in chunks).
func _migrate() -> void:
	_moves = []
	_migrate_scan(0, RW * RH)
	_migrate_apply(0, _moves.size())
	_moves = []

func _migrate_scan(r0: int, r1: int) -> void:
	var moves: Array = _moves
	for r in range(r0, r1):
		var ds: Array = pops[r]
		for d in ds:
			var g: PackedFloat32Array = d["g"]
			var bp: int = species[d["sp"]]["bp"]
			var mob := 0.02 + 0.07 * g[Genome.I_SPEED] + (0.06 if bp == Genome.BP.AVIAN else 0.0) + (0.03 if d["fed"] < 0.6 else 0.0)
			var x := r % RW; var y := r / RW
			var best := -1; var bests := -1.0
			for k in 4:
				var nx: int = x + NB_DX[k]; var ny: int = y + NB_DY[k]
				if not in_bounds(nx, ny): continue
				var nr := idx(nx, ny)
				if not _habitable_for(bp, NO_TEMPLATE, nr): continue
				if not Genome.aquatic_bp(bp) and g[Genome.I_AQUA] < 0.5 and bp != Genome.BP.AVIAN and water[nr] > 0.8: continue
				var sc := plant[nr] / maxf(plant_k[nr], 1.0) + rng.randf() * 0.4
				if sc > bests: bests = sc; best = nr
			if best >= 0 and rng.randf() < mob and d["n"] > 3.0:
				moves.append([r, d, best, d["n"] * mob * 0.6])

func _migrate_apply(i0: int, i1: int) -> void:
	for mi in range(i0, i1):
		var m: Array = _moves[mi]
		var r: int = m[0]; var d: Dictionary = m[1]; var tgt: int = m[2]; var amt: float = m[3]
		if not pops[r].has(d): continue
		d["n"] -= amt
		var found := false
		for e in pops[tgt]:
			if e["sp"] == d["sp"]:
				var tot: float = e["n"] + amt
				var eg: PackedFloat32Array = e["g"]
				var dg: PackedFloat32Array = d["g"]
				for i in Genome.N:
					eg[i] = (eg[i] * e["n"] + dg[i] * amt) / tot   # gene flow
				e["n"] = tot; e["sd"] = maxf(e["sd"], d["sd"] * 0.9)
				found = true
				break
		if not found:
			var nd := _add_deme(tgt, d["sp"], amt, d["g"], d["sd"])
			nd["fed"] = d["fed"]

var _spec_by_sp: Dictionary = {}
var _spec_keys: Array = []

func _speciate() -> void:
	_speciate_gather()
	for sp in _spec_keys: _speciate_one(sp)
	_spec_by_sp = {}; _spec_keys = []

## Speciation is split so it can be time-sliced: gather the demes per species once, then examine one species at a time.
func _speciate_gather() -> void:
	_spec_by_sp = {}
	for r in RW * RH:
		for d in pops[r]:
			if not _spec_by_sp.has(d["sp"]): _spec_by_sp[d["sp"]] = []
			_spec_by_sp[d["sp"]].append([r, d])
	_spec_keys = _spec_by_sp.keys()

func _speciate_one(sp) -> void:
	var list: Array = _spec_by_sp[sp]
	if list.size() < 2: return
	while true:
		# union-find over adjacency + genetic compatibility
		var parent := {}
		for i in list.size(): parent[i] = i
		var find := func(x: int) -> int:
			while parent[x] != x:
				parent[x] = parent[parent[x]]
				x = parent[x]
			return x
		# neighbours through a region index: O(demes) instead of comparing every pair of a species' demes
		var at_region := {}
		for i in list.size():
			var rr: int = list[i][0]
			if not at_region.has(rr): at_region[rr] = []
			at_region[rr].append(i)
		for i in list.size():
			var ri: int = list[i][0]
			var xi := ri % RW; var yi := ri / RW
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx := xi + dx; var ny := yi + dy
					if nx < 0 or ny < 0 or nx >= RW or ny >= RH: continue
					for j in at_region.get(ny * RW + nx, []):
						if j <= i: continue
						if Genome.distance(list[i][1]["g"], list[j][1]["g"]) < 0.13:
							var a: int = find.call(i); var b: int = find.call(j)
							if a != b: parent[a] = b
		var comps := {}
		for i in list.size():
			var c: int = find.call(i)
			if not comps.has(c): comps[c] = []
			comps[c].append(list[i])
		if comps.size() < 2: break
		var arr: Array = comps.values()
		arr.sort_custom(func(a, b): return _comp_n(a) > _comp_n(b))
		var main: Array = arr[0]
		var main_mean := _comp_mean(main)
		for ci in range(1, arr.size()):
			var comp: Array = arr[ci]
			if _comp_n(comp) < 40.0 or tick - last_global_split < 10: continue
			if tick - int(species[sp].get('last_split', -999)) < 160: continue
			if Genome.distance(main_mean, _comp_mean(comp)) < 0.2: continue
			species[sp]['last_split'] = tick; last_global_split = tick
			var bp: int = species[sp]["bp"]
			var nm := _species_name(species[sp]["name"], _comp_mean(comp), main_mean, bp)
			var nsp := _new_species(nm, bp, sp, species[sp]["arch"])
			for e in comp:
				e[1]["sp"] = nsp
			events.append({"tick": tick, "type": "speciation", "text": "%s diverges from %s" % [nm, species[sp]["name"]], "sp": nsp, "region": comp[0][0]})
		break

func _comp_n(c: Array) -> float:
	var s := 0.0
	for e in c: s += e[1]["n"]
	return s

func _comp_mean(c: Array) -> PackedFloat32Array:
	var m := Genome.blank(); m.fill(0.0)
	var tot := 0.0
	for e in c:
		var g: PackedFloat32Array = e[1]["g"]; var w: float = e[1]["n"]
		for i in Genome.N: m[i] += g[i] * w
		tot += w
	for i in Genome.N: m[i] /= maxf(tot, 0.0001)
	return m

func _species_name(base: String, g: PackedFloat32Array, ref: PackedFloat32Array, bp: int) -> String:
	# name from the trait that diverged most (names stay tied to real differences)
	var best := ""; var bd := 0.0
	var tags := {"size": ["Greater", "Lesser"], "speed": ["Swift", "Slow"], "burrow": ["Delving", "Surface"], "aqua": ["Marsh", "Upland"], "climb": ["Canopy", "Ground"],
		"armor": ["Plated", "Soft"], "camo": ["Veiled", "Bright"], "carniv": ["Hunting", "Grazing"], "heat": ["Sunward", "Shade"], "cold": ["Frost", "Thaw"], "vision": ["Keen", "Dim"], "toxin": ["Venom", "Mild"]}
	for k in tags:
		var d := T(g, k) - T(ref, k)
		if absf(d) > bd: bd = absf(d); best = tags[k][0] if d > 0 else tags[k][1]
	var root := base
	for pre in ["Greater ", "Lesser ", "Swift ", "Slow ", "Delving ", "Surface ", "Marsh ", "Upland ", "Canopy ", "Ground ", "Plated ", "Soft ", "Veiled ", "Bright ", "Hunting ", "Grazing ", "Sunward ", "Shade ", "Frost ", "Thaw ", "Keen ", "Dim ", "Venom ", "Mild "]:
		if root.begins_with(pre): root = root.substr(pre.length())
	return "%s %s" % [best if best != "" else "Variant", root]

func _cull() -> void:
	var alive := {}
	for r in RW * RH:
		for d in pops[r]:
			alive[d["sp"]] = true
	for s in species:
		if s["extinct"] < 0 and not alive.has(s["id"]) and s["born"] < tick:
			s["extinct"] = tick
			events.append({"tick": tick, "type": "extinction", "text": FlavorText.disaster("extinction", tick, s["name"]), "sp": s["id"], "region": -1})

# ------------------------------------------------------------------ analytics
func totals() -> Dictionary:
	var tot := {}
	for r in RW * RH:
		for d in pops[r]:
			tot[d["sp"]] = tot.get(d["sp"], 0.0) + d["n"]
	return tot

func _record() -> void:
	var tot := totals()
	var maxci := 0.0
	var ratch := 0.0
	for r in RW * RH:
		for d in pops[r]:
			var ci := cog_index(d["g"])
			if ci > maxci: maxci = ci
			if d["ratchet"] > ratch: ratch = d["ratchet"]
	stats_hist.append({"tick": tick, "species": tot.size(), "total": tot.values().reduce(func(a, b): return a + b, 0.0), "max_ci": maxci, "max_ratchet": ratch, "sapient": sapient_events.size(), "ever": species.size()})

# ------------------------------------------------------------------ persistence
func save_dict() -> Dictionary:
	return {"v": 1, "seed": seed_, "tick": tick, "rng_state": rng.state, "elev": elev, "moist": moist, "temp": temp, "water": water, "trees": trees, "soil": soil, "fert": fert,
		"plant": plant, "plant_k": plant_k, "season_amp": season_amp, "stab": stab, "species": species, "pops": pops, "events": events, "sapient": sapient_events, "civs": civs, "hegemon": hegemon, "space_first": space_first, "transcended_first": transcended_first, "history": history, "plague": plague, "heritage": heritage, "shock": shock, "base_k": base_k, "pollution": pollution, "temp_off": temp_off, "warming": warming, "ghg": ghg, "biosphere": biosphere, "planet_flags": planet_flags,
		"stats": stats_hist, "lgs": last_global_split}

func load_dict(d: Dictionary) -> void:
	seed_ = d["seed"]; tick = d["tick"]; rng.seed = seed_; rng.state = d["rng_state"]
	elev = d["elev"]; moist = d["moist"]; temp = d["temp"]; water = d["water"]; trees = d["trees"]; soil = d["soil"]; fert = d["fert"]
	plant = d["plant"]; plant_k = d["plant_k"]; season_amp = d["season_amp"]; stab = d["stab"]
	species = d["species"]; pops = d["pops"]; events = d["events"]; sapient_events = d["sapient"]; civs = d["civs"]; hegemon = int(d.get("hegemon", -1)); space_first = int(d.get("space_first", -1)); transcended_first = int(d.get("transcended_first", -1)); _migrate_civs(); base_k = d.get("base_k", plant_k.duplicate())
	pollution = d.get("pollution", PackedFloat32Array())
	if pollution.size() != RW * RH:
		pollution = PackedFloat32Array(); pollution.resize(RW * RH); pollution.fill(0.0)
	shock = d.get("shock", PackedFloat32Array())
	temp_off = float(d.get("temp_off", 0.0)); warming = float(d.get("warming", 0.0)); ghg = float(d.get("ghg", 0.0)); biosphere = float(d.get("biosphere", 1.0)); planet_flags = d.get("planet_flags", {})
	if shock.size() != RW * RH:
		shock = PackedFloat32Array(); shock.resize(RW * RH); shock.fill(1.0)
	stats_hist = d["stats"]; last_global_split = d["lgs"]
	history = d.get("history", []); plague = d.get("plague", {}); heritage = d.get("heritage", {}); region_civs = {}; _hab_count = -1; stepping = false
