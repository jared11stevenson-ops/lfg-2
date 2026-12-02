class_name Memes
extends RefCounted
## EXPERIMENTAL: cultural DNA. Norms, rituals and taboos are replicators that live in peoples, mutate, compete and spread.
## Transmission is success-biased (prestige of the richer/more advanced people), conformist (a meme many neighbours hold spreads
## easier) and channel-gated (a meme needs a body that can carry it; different body plans copy each other less faithfully).
## Memes change the same multipliers as doctrines (via Society.bonus), but they are never chosen: they arise and drift.
## effects: {stat: +/-amount}. gate: "" | "comm" | "wing" | "burrow" | "hand" | "group". rival: meme that cannot coexist.

const MAX_HELD := 6
static var shaping := true       # gene-culture coevolution on/off (measurement toggle)
const SHAPE_RATE := 0.003        # trait shift per shaping pass (every 6 ticks): up to ~0.35 over 700 ticks if nature does not push back
## which traits a norm pushes the bodies and minds of its people toward (+1) or away from (-1): culture as a selection pressure
const GENES := {
	"inquiry": {"c_curio": 1, "c_learn": 1}, "taboo_novel": {"c_curio": -1}, "ancestor": {"lifespan": 1, "c_memory": 1},
	"duel": {"aggr": 1, "strength": 1}, "peace_oath": {"aggr": -1, "social": 1}, "guest_right": {"social": 1, "c_comm": 1},
	"ledger": {"c_plan": 1, "c_manip": 1}, "song_law": {"c_comm": 1, "hearing": 1}, "deep_hearth": {"burrow": 1},
	"crowd_feast": {"fertility": 1, "social": 1}, "apprentice": {"c_learn": 1, "c_coop": 1}, "scout_cult": {"speed": 1, "stamina": 1},
	"fast_days": {"metab": -1, "stamina": 1}, "relic_cult": {"lifespan": 1}, "calendar": {"c_plan": 1, "c_spatial": 1},
	"tithe": {"c_coop": 1}, "gleaning": {"fertility": 1}}
const GAIN_SCALE := 0.75      # the pool leaned positive-sum in session 27's A/B (orbit ~3% earlier); gains are trimmed, costs kept
static var enabled := true
const POOL := [
	{"id": "tithe", "name": "Harvest Tithe", "fx": {"food": 0.12, "wealth": -0.05}, "gate": "", "rival": "gleaning"},
	{"id": "gleaning", "name": "Free Gleaning", "fx": {"food": 0.05, "pop": 0.08}, "gate": "", "rival": "tithe"},
	{"id": "ancestor", "name": "Ancestor Rites", "fx": {"def": 0.12, "research": -0.06}, "gate": "", "rival": "inquiry"},
	{"id": "inquiry", "name": "Open Inquiry", "fx": {"research": 0.16, "def": -0.05}, "gate": "", "rival": "ancestor"},
	{"id": "taboo_novel", "name": "Taboo on Novelty", "fx": {"def": 0.08, "research": -0.14}, "gate": "", "rival": "inquiry"},
	{"id": "duel", "name": "Honour Duels", "fx": {"atk": 0.14, "pop": -0.05}, "gate": "", "rival": "peace_oath"},
	{"id": "peace_oath", "name": "Peace Oath", "fx": {"trade": 0.14, "atk": -0.1}, "gate": "", "rival": "duel"},
	{"id": "guest_right", "name": "Guest Right", "fx": {"trade": 0.12, "wealth": 0.05}, "gate": "", "rival": ""},
	{"id": "ledger", "name": "Knot Ledgers", "fx": {"wealth": 0.14, "research": 0.05}, "gate": "hand", "rival": ""},
	{"id": "song_law", "name": "Song-Law", "fx": {"research": 0.12, "trade": 0.08}, "gate": "comm", "rival": ""},
	{"id": "storm_rite", "name": "Sky Pilgrimage", "fx": {"expand": 0.14, "def": -0.04}, "gate": "wing", "rival": ""},
	{"id": "deep_hearth", "name": "Deep Hearth Rite", "fx": {"pop": 0.12, "expand": -0.06}, "gate": "burrow", "rival": ""},
	{"id": "crowd_feast", "name": "Great Feasts", "fx": {"pop": 0.1, "wealth": -0.04}, "gate": "group", "rival": ""},
	{"id": "apprentice", "name": "Apprentice Lines", "fx": {"research": 0.12, "wealth": 0.04}, "gate": "", "rival": ""},
	{"id": "scout_cult", "name": "Scout Cult", "fx": {"expand": 0.12, "atk": 0.04}, "gate": "", "rival": ""},
	{"id": "fast_days", "name": "Fast Days", "fx": {"food": -0.05, "research": 0.1, "def": 0.04}, "gate": "", "rival": ""},
	{"id": "relic_cult", "name": "Relic Cult", "fx": {"wealth": -0.08, "def": 0.12, "pop": 0.05}, "gate": "", "rival": ""},
	{"id": "calendar", "name": "Star Calendar", "fx": {"food": 0.1, "research": 0.1}, "gate": "", "rival": ""},
]

static func index_of(id: String) -> int:
	for i in POOL.size():
		if POOL[i]["id"] == id: return i
	return -1

static func can_carry(civ: Dictionary, m: Dictionary) -> bool:
	var g: PackedFloat32Array = civ["g"]
	match m["gate"]:
		"comm": return g[Genome.I_C_COMM] > 0.35
		"wing": return civ.get("bp", -1) in [Genome.BP.AVIAN, Genome.BP.BAT, Genome.BP.INSECT]
		"burrow": return g[Genome.I_BURROW] > 0.3
		"hand": return Invention.effective_manip(g) > 0.35
		"group": return civ["pop"] > 40.0
	return true

static func held(civ: Dictionary) -> Array:
	if not civ.has("memes"): civ["memes"] = []
	return civ["memes"]

static func bonus(civ: Dictionary, key: String) -> float:
	var v := 0.0
	for id in civ.get("memes", []):
		var i := index_of(id)
		if i >= 0:
			var x: float = float(POOL[i]["fx"].get(key, 0.0))
			v += x * (GAIN_SCALE if x > 0.0 else 1.0)
	return v

static func _add(sim: EcoSim, civ: Dictionary, id: String, how: String) -> bool:
	var m: Array = held(civ)
	if m.has(id): return false
	var i := index_of(id)
	if i < 0 or not can_carry(civ, POOL[i]): return false
	var rv: String = POOL[i]["rival"]
	if rv != "" and m.has(rv):
		if sim.rng.randf() < 0.5: return false       # the old norm resists
		m.erase(rv)
	if m.size() >= MAX_HELD: m.remove_at(sim.rng.randi() % m.size())      # a norm is forgotten
	m.append(id)
	if not civ.has("meme_src"): civ["meme_src"] = {}
	civ["meme_src"][id] = {"how": how, "tick": sim.tick}
	sim.events.append({"tick": sim.tick, "type": "meme", "text": "%s: %s (%s)" % [civ["name"], POOL[i]["name"], how], "sp": civ["sp"], "region": civ["home"]})
	return true

## a norm arises spontaneously (cultural mutation); richer, more social peoples invent more
static func mutate(sim: EcoSim) -> void:
	if not enabled: return
	for c in sim.civs:
		if c["collapsed"] >= 0: continue
		if sim.rng.randf() > 0.02 * (0.5 + float(c["g"][Genome.I_C_COMM])): continue
		_add(sim, c, POOL[sim.rng.randi() % POOL.size()]["id"], "arose")
		# an inherited norm can also be lost
		if sim.rng.randf() < 0.08 and held(c).size() > 2: c["memes"].remove_at(sim.rng.randi() % c["memes"].size())

## spread between neighbours: one meme per exchange, success- and conformity-biased
static func exchange(sim: EcoSim, a: Dictionary, b: Dictionary, rel: float) -> void:
	if not enabled: return
	if rel < -0.5: return
	_copy(sim, a, b, rel)
	_copy(sim, b, a, rel)

static func _prestige(c: Dictionary) -> float:
	return 0.3 + 0.25 * float(c.get("era", 0)) + 0.002 * minf(float(c["pop"]), 200.0)

static func _copy(sim: EcoSim, to: Dictionary, src: Dictionary, rel: float) -> void:
	var sm: Array = src.get("memes", [])
	if sm.is_empty(): return
	var id: String = sm[sim.rng.randi() % sm.size()]
	var have: Array = held(to)
	if have.has(id): return
	var p := 0.012 + 0.02 * clampf(rel, 0.0, 1.0)
	p *= clampf(_prestige(src) / maxf(_prestige(to), 0.3), 0.4, 2.0)
	p *= Tongue.factor(to, src)
	if sim.rng.randf() < p: _add(sim, to, id, "learned from " + src["name"])

static func summary(civ: Dictionary) -> String:
	var out := []
	for id in civ.get("memes", []): out.append(POOL[index_of(id)]["name"])
	return ", ".join(out)

## conquest: the victor takes one norm from the defeated, and the defeated may lose a norm of its own
static func absorb(sim: EcoSim, winner: Dictionary, loser: Dictionary) -> void:
	if not enabled: return
	var lm: Array = loser.get("memes", [])
	if not lm.is_empty() and sim.rng.randf() < 0.35: _add(sim, winner, lm[sim.rng.randi() % lm.size()], "taken from the conquered " + loser["name"])
	var wm: Array = winner.get("memes", [])
	if not wm.is_empty() and sim.rng.randf() < 0.2: _add(sim, loser, wm[sim.rng.randi() % wm.size()], "imposed by " + winner["name"])

## a schism: the splinter keeps its parent's norms, but one is swapped for a fresh one (founder effect plus drift)
static func drift(sim: EcoSim, splinter: Dictionary) -> void:
	if not enabled: return
	var m: Array = held(splinter)
	if not m.is_empty(): m.remove_at(sim.rng.randi() % m.size())
	_add(sim, splinter, POOL[sim.rng.randi() % POOL.size()]["id"], "founders' novelty")

## player action: swap one norm each way with a neighbour. Needs goodwill; the body decides what can cross.
static func exchange_action(sim: EcoSim, me: Dictionary, other: Dictionary, rel: float) -> Dictionary:
	var take: Array = []
	for id in other.get("memes", []):
		if not held(me).has(id) and can_carry(me, POOL[index_of(id)]): take.append(id)
	if take.is_empty(): return {"ok": false, "text": "They hold no norm your people could carry."}
	var p := clampf(0.35 + 0.4 * rel, 0.1, 0.9) * Tongue.factor(me, other)
	if sim.rng.randf() > p: return {"ok": false, "text": "Their elders refuse to share their ways."}
	var pick: String = take[sim.rng.randi() % take.size()]
	_add(sim, me, pick, "cultural exchange with " + other["name"])
	var give: Array = []
	for id in held(me):
		if not held(other).has(id) and can_carry(other, POOL[index_of(id)]) and id != pick: give.append(id)
	if not give.is_empty(): _add(sim, other, give[sim.rng.randi() % give.size()], "cultural exchange with " + me["name"])
	return {"ok": true, "text": "Your people take up %s." % POOL[index_of(pick)]["name"]}

## why does this people hold this norm? the recorded cause, or "" if unknown
static func why(civ: Dictionary, id: String) -> String:
	var src: Dictionary = civ.get("meme_src", {}).get(id, {})
	if src.is_empty(): return "origin unknown"
	return "%s, tick %d" % [src["how"], int(src["tick"])]

const TRAIT_WORDS := {"c_curio": "curiosity", "c_learn": "learning", "c_comm": "communication", "c_plan": "planning", "c_manip": "dexterity", "c_coop": "cooperation",
	"c_memory": "memory", "c_spatial": "spatial sense", "aggr": "aggression", "social": "sociability", "burrow": "burrowing", "lifespan": "longevity",
	"metab": "metabolism", "strength": "strength", "speed": "speed", "stamina": "stamina", "fertility": "fertility", "hearing": "hearing"}
const MILESTONE := 0.1           # journal line each time a people's customs have pushed a trait this far (cumulative, in trait units)
const MILESTONE_CAP := 0.3       # no more lines for a trait after this much cumulative pressure
const LINE_COOLDOWN := 100       # at most one such line per people per this many ticks

static func word_of(t: String) -> String:
	return str(TRAIT_WORDS.get(t, str(t)))

## net pressure on each trait from a people's held norms: {trait: -n..+n}
static func pressure(civ: Dictionary) -> Dictionary:
	var out := {}
	for id in civ.get("memes", []):
		for t in GENES.get(id, {}):
			out[t] = int(out.get(t, 0)) + int(GENES[id][t])
	return out

## gene-culture coevolution: every shaping pass each living people's animals drift a little toward what its norms favour
static func shape(sim: EcoSim) -> void:
	if not enabled or not shaping: return
	for c in sim.civs:
		if c["collapsed"] >= 0: continue
		var pr := pressure(c)
		if pr.is_empty(): continue
		if not c.has("gc_pushed"): c["gc_pushed"] = {}
		for t in pr:      # cumulative pressure this people's customs have applied, and a journal line at each milestone
			var before: float = float(c["gc_pushed"].get(t, 0.0))
			var after: float = before + SHAPE_RATE * signf(float(pr[t])) * minf(absf(float(pr[t])), 2.0)
			c["gc_pushed"][t] = after
			if c["id"] == sim.player_civ_hint and absf(after) <= MILESTONE_CAP + 1e-6 and sim.tick - int(c.get("gc_line_t", -9999)) >= LINE_COOLDOWN and int(floor(absf(after) / MILESTONE)) > int(floor(absf(before) / MILESTONE)):
				c["gc_line_t"] = sim.tick
				var who := ""
				for id in c.get("memes", []):
					if GENES.get(id, {}).has(t) and signf(float(GENES[id][t])) == signf(float(pr[t])): who = POOL[index_of(id)]["name"]; break
				sim.events.append({"tick": sim.tick, "type": "meme", "text": "%s's customs are breeding toward %s %s (%s)" % [c["name"], "higher" if float(pr[t]) > 0.0 else "lower", word_of(t), who], "sp": c["sp"], "region": c["home"]})
		for r in c["regions"]:
			for d in sim.pops[r]:
				if d["civ"] != c["id"]: continue
				var g: PackedFloat32Array = d["g"]
				for t in pr:
					var i: int = Genome.IDX[t]
					g[i] = clampf(g[i] + SHAPE_RATE * signf(float(pr[t])) * minf(absf(float(pr[t])), 2.0), 0.0, 1.0)
				Genome.constrain(g, int(sim.species[d["sp"]]["bp"]))

## "curiosity+, aggression-" for the panel
static func pressure_text(id: String) -> String:
	var parts := []
	for t in GENES.get(id, {}):
		parts.append("%s%s" % [word_of(t), "+" if int(GENES[id][t]) > 0 else "-"])
	return ", ".join(parts)
