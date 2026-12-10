class_name Mutations
extends RefCounted
## Ascent mode: the mutation cards a level-up offers. Pure data and rules (no nodes), so tests can drive them.
## Each card is weighted by how strongly the species' real body already leans that way (`traits_of` reads the phenotype and genome):
## a spider is offered silk and venom far more often than a hare is, a bat echolocation, a porcupine thorns.
## What each card DOES lives in game/ascent.gd (stat changes on the Critter, or a periodic effect the run drives).

const MAX_STACK := 5
## id: name, short effect text, the trait that makes it likely ("" = everyone equally), colour.
const CATALOG := {
	"fangs":   {"name": "Sharper Fangs", "desc": "+22% bite damage", "trait": "carniv", "col": Color(0.95, 0.35, 0.3)},
	"hide":    {"name": "Thick Hide", "desc": "+armour, +10% health", "trait": "armor", "col": Color(0.7, 0.6, 0.45)},
	"sprint":  {"name": "Sprinter's Legs", "desc": "+12% speed", "trait": "speed", "col": Color(0.4, 0.85, 1.0)},
	"heart":   {"name": "Great Heart", "desc": "+22% health, heal now", "trait": "", "col": Color(1.0, 0.45, 0.55)},
	"regen":   {"name": "Regeneration", "desc": "heal 1% health per second", "trait": "", "col": Color(0.45, 1.0, 0.5)},
	"venom":   {"name": "Venom Spit", "desc": "spit venom at the nearest foe", "trait": "toxin", "col": Color(0.55, 1.0, 0.25)},
	"thorns":  {"name": "Thorn Fur", "desc": "foes touching you are pricked", "trait": "quills", "col": Color(0.9, 0.85, 0.55)},
	"echo":    {"name": "Echo Pulse", "desc": "a sound pulse stuns and hurts around you", "trait": "hear", "col": Color(0.75, 0.6, 1.0)},
	"silk":    {"name": "Silk Snare", "desc": "webs slow foes near you", "trait": "secrete", "col": Color(0.92, 0.95, 1.0)},
	"pack":    {"name": "Pack Call", "desc": "a kin fights at your side", "trait": "social", "col": Color(1.0, 0.75, 0.35)},
	"burrow":  {"name": "Burrow Burst", "desc": "DODGE erupts: damages foes around you", "trait": "digs", "col": Color(0.65, 0.5, 0.3)},
	"wings":   {"name": "Wing Gust", "desc": "+8% speed; a gust throws foes back", "trait": "wing", "col": Color(0.7, 0.9, 1.0)},
	"frenzy":  {"name": "Frenzy", "desc": "strike 18% faster", "trait": "carniv", "col": Color(1.0, 0.55, 0.2)},
	"nose":    {"name": "Keen Nose", "desc": "+45% pick-up reach, +10% XP", "trait": "smell", "col": Color(0.95, 0.9, 0.4)},
	"lungs":   {"name": "Deep Lungs", "desc": "+35% stamina recovery", "trait": "", "col": Color(0.6, 0.8, 0.9)},
}
## Evolutions: two mutations owned with at least `need` stacks between them unlock a named evolution, offered as a gold card at the next level-up.
const EVOLUTIONS := {
	"bramble":  {"name": "Toxic Bramble", "a": "venom", "b": "thorns", "need": 3, "desc": "thorns poison: double damage, stun"},
	"fortress": {"name": "Living Fortress", "a": "hide", "b": "regen", "need": 3, "desc": "regeneration x2, +armour"},
	"blur":     {"name": "Blur", "a": "sprint", "b": "frenzy", "need": 3, "desc": "+10% speed, strikes cost no stamina"},
	"widow":    {"name": "Widow's Web", "a": "silk", "b": "venom", "need": 3, "desc": "webs also burn with venom"},
	"chorus":   {"name": "Hunting Chorus", "a": "echo", "b": "pack", "need": 3, "desc": "+1 kin; pulses heal your pack"},
	"jaws":     {"name": "Apex Jaws", "a": "fangs", "b": "heart", "need": 3, "desc": "+35% bite; every kill heals 4%"},
	"night":    {"name": "Night Hunter", "a": "wings", "b": "echo", "need": 3, "desc": "pulse reach x1.6, faster pulses"},
	"ambush":   {"name": "Ambush Predator", "a": "burrow", "b": "fangs", "need": 3, "desc": "burrow bursts hit 3x as hard"},
}

## The traits that weight the cards, 0..1, read from the real body (phenotype) and genome.
static func traits_of(ph: Dictionary, genome: PackedFloat32Array = PackedFloat32Array()) -> Dictionary:
	var social := 0.3
	if genome.size() > 0 and Genome.IDX.has("social"): social = genome[Genome.IDX["social"]]
	return {
		"carniv": clampf(float(ph.get("carniv", 0.3)), 0.0, 1.0),
		"armor": clampf(float(ph.get("armor", 0.0)) * 1.2, 0.0, 1.0),
		"speed": clampf(float(ph.get("speed", 100.0)) / 260.0, 0.0, 1.0),
		"toxin": clampf(float(ph.get("toxin", 0.0)), 0.0, 1.0),
		"quills": clampf(float(ph.get("quills", 0.0)) * 1.5, 0.0, 1.0),
		"hear": clampf(float(ph.get("hear", 0.3)), 0.0, 1.0),
		"secrete": clampf(float(ph.get("secrete", 0.0)), 0.0, 1.0),
		"social": clampf(social, 0.0, 1.0),
		"digs": 1.0 if bool(ph.get("digs", false)) else 0.1,
		"wing": clampf(float(ph.get("wing", 0.0)) * 1.3, 0.0, 1.0),
		"smell": clampf(float(ph.get("smell", 100.0)) / 300.0, 0.0, 1.0),
	}

## How likely a card is for this body: 1 for everyone, up to 6 for a body built for it.
static func weight(id: String, traits: Dictionary) -> float:
	var tr: String = CATALOG[id]["trait"]
	if tr == "": return 1.6
	return 0.5 + 5.5 * float(traits.get(tr, 0.0))

## The weight with evolution pacing: the missing half of a pair you have started is 3x as likely (so named evolutions actually happen).
static func pair_weight(id: String, traits: Dictionary, owned: Dictionary) -> float:
	var w := weight(id, traits)
	for e in EVOLUTIONS:
		var d: Dictionary = EVOLUTIONS[e]
		if (d["a"] == id and owned.has(d["b"])) or (d["b"] == id and owned.has(d["a"])): return w * 3.0
	return w

## Evolutions now available: both parents owned, enough stacks between them, not yet taken.
static func ready_evolutions(owned: Dictionary, evolved: Dictionary) -> Array:
	var out: Array = []
	for e in EVOLUTIONS:
		if evolved.has(e): continue
		var d: Dictionary = EVOLUTIONS[e]
		var a := int(owned.get(d["a"], 0)); var b := int(owned.get(d["b"], 0))
		if a > 0 and b > 0 and a + b >= int(d["need"]): out.append(e)
	return out

## The cards for one level-up: up to one gold evolution card first, then weighted picks without repeats; never a maxed mutation.
## Each card: {"id", "kind": "mut"|"evo", "name", "desc", "stack": the stack it would become}.
static func offer(traits: Dictionary, owned: Dictionary, evolved: Dictionary, rng: RandomNumberGenerator, n: int = 3) -> Array:
	var cards: Array = []
	var evos := ready_evolutions(owned, evolved)
	if not evos.is_empty():
		var e: String = evos[rng.randi() % evos.size()]
		cards.append({"id": e, "kind": "evo", "name": EVOLUTIONS[e]["name"], "desc": EVOLUTIONS[e]["desc"], "stack": 1})
	var pool: Array = []
	for id in CATALOG:
		if int(owned.get(id, 0)) < MAX_STACK: pool.append(id)
	while cards.size() < n and not pool.is_empty():
		var tot := 0.0
		for id in pool: tot += pair_weight(id, traits, owned)
		var x := rng.randf() * tot
		var pick: String = pool[pool.size() - 1]
		for id in pool:
			x -= pair_weight(id, traits, owned)
			if x <= 0.0: pick = id; break
		pool.erase(pick)
		cards.append({"id": pick, "kind": "mut", "name": CATALOG[pick]["name"], "desc": CATALOG[pick]["desc"], "stack": int(owned.get(pick, 0)) + 1})
	return cards

## XP needed to go from `level` to the next: the first level-up comes after a handful of kills, later ones need more.
static func xp_to_next(level: int) -> int:
	return 18 + 6 * (level - 1) + int(pow(float(maxi(level - 6, 0)), 1.6))

## Take a card: returns the new owned / evolved dictionaries' state (in place).
static func take(card: Dictionary, owned: Dictionary, evolved: Dictionary) -> void:
	if str(card["kind"]) == "evo": evolved[card["id"]] = true
	else: owned[card["id"]] = mini(int(owned.get(card["id"], 0)) + 1, MAX_STACK)

static func name_of(id: String) -> String:
	if CATALOG.has(id): return CATALOG[id]["name"]
	if EVOLUTIONS.has(id): return EVOLUTIONS[id]["name"]
	return id
