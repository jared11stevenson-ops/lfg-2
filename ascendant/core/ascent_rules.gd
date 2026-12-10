class_name AscentRules
extends RefCounted
## Ascent mode: the clock of a run. Pure functions of the run time (seconds) so tests can check the escalation.
## A run lasts RUN_LEN seconds; surviving it is a triumph. Threat grows steadily, with timed elites, two apex-predator bosses
## and four weather / season shocks that change the rules for a minute.

const RUN_LEN := 600.0
## Timed beats: t (s), kind (swarm | elite | boss | shock), and for shocks the id.
const EVENTS := [
	{"t": 45.0, "kind": "swarm", "n": 10},
	{"t": 100.0, "kind": "elite", "n": 1},
	{"t": 150.0, "kind": "shock", "id": "frost"},
	{"t": 200.0, "kind": "elite", "n": 2},
	{"t": 240.0, "kind": "shock", "id": "bloom"},
	{"t": 300.0, "kind": "boss", "n": 1},
	{"t": 340.0, "kind": "shock", "id": "drought"},
	{"t": 400.0, "kind": "elite", "n": 3},
	{"t": 450.0, "kind": "shock", "id": "storm"},
	{"t": 480.0, "kind": "swarm", "n": 18},
	{"t": 540.0, "kind": "boss", "n": 1},
]
const SHOCK_LEN := 50.0
const SHOCKS := {
	"frost":   {"name": "Killing Frost", "text": "Foes slow, but no regeneration and little forage", "foe_speed": 0.8, "foe_dmg": 1.0, "forage": 0.4, "regen": 0.0, "tint": Color(0.75, 0.85, 1.0, 0.16)},
	"bloom":   {"name": "Bloom", "text": "Forage everywhere: eat and grow", "foe_speed": 1.0, "foe_dmg": 1.0, "forage": 3.0, "regen": 1.0, "tint": Color(0.6, 1.0, 0.5, 0.10)},
	"drought": {"name": "Drought", "text": "No forage; starving foes bite harder and run faster", "foe_speed": 1.15, "foe_dmg": 1.3, "forage": 0.0, "regen": 1.0, "tint": Color(1.0, 0.7, 0.35, 0.14)},
	"storm":   {"name": "Thunderstorm", "text": "Lightning strikes where the rings glow: keep moving", "foe_speed": 1.0, "foe_dmg": 1.0, "forage": 1.0, "regen": 1.0, "tint": Color(0.35, 0.4, 0.7, 0.20)},
}

## Seconds between spawn groups: every 1.5 s at the start, every 0.45 s by the end.
static func spawn_every(t: float) -> float:
	return maxf(0.45, 1.5 - t / 520.0)

## Foes in one spawn group.
static func group_size(t: float) -> int:
	return 1 + int(t / 120.0)

## Most hostile animals alive at once (the creature drawing is the frame cost: capped).
static func max_alive(t: float) -> int:
	return mini(8 + int(t / 14.0), 40)

## Toughness of an ordinary foe, as multiples of the player's own opening bite (1.0 = one bite kills it).
static func foe_hp(t: float) -> float:
	return 0.9 + t / 75.0

## A foe's bite as a fraction of the player's starting health.
static func foe_bite(t: float) -> float:
	return minf(0.045 + t / 9000.0, 0.13)

static func tier_hp(tier: String) -> float:
	return {"fodder": 1.0, "elite": 7.0, "boss": 45.0}.get(tier, 1.0)

static func tier_bite(tier: String) -> float:
	return {"fodder": 1.0, "elite": 1.8, "boss": 2.6}.get(tier, 1.0)

static func tier_xp(tier: String) -> int:
	return {"fodder": 1, "elite": 8, "boss": 40}.get(tier, 1)

## The shock in force at time t, or "".
static func shock_at(t: float) -> String:
	for e in EVENTS:
		if str(e["kind"]) == "shock" and t >= float(e["t"]) and t < float(e["t"]) + SHOCK_LEN: return str(e["id"])
	return ""

## Events whose time falls in (t0, t1].
static func events_between(t0: float, t1: float) -> Array:
	var out: Array = []
	for e in EVENTS:
		if float(e["t"]) > t0 and float(e["t"]) <= t1: out.append(e)
	return out

## Legacy score of a finished run.
static func score(t: float, kills: int, level: int, evolutions: int, bosses: int, triumph: bool) -> int:
	return int(t) + kills * 10 + level * 40 + evolutions * 150 + bosses * 250 + (1000 if triumph else 0)

## Legacy marks (the Hall's currency for perks) earned by a run's score.
static func marks_for(sc: int) -> int:
	return maxi(1, sc / 120)
