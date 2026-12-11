class_name CareerSim
extends RefCounted
## Career arcs: titles earned from the record, and retirement (a one-way, always-optional exit).

const RETIRE_MIN_AGE_FRAC: float = 0.60     # Waning stage or later
const TITLE_WINS: Array[int] = [3, 6, 10]
const TITLE_KEYS: Array[String] = ["TITLE_PIT_FIGHTER", "TITLE_VICTOR", "TITLE_CHAMPION"]


static func can_retire(c: CreatureData) -> bool:
	return c.alive and float(c.age_weeks) >= float(c.lifespan_weeks) * RETIRE_MIN_AGE_FRAC


## Grants any titles the creature's win count has earned. Returns newly granted title keys.
static func update_titles(c: CreatureData) -> Array[String]:
	var granted: Array[String] = []
	for i: int in TITLE_WINS.size():
		if c.wins >= TITLE_WINS[i] and not c.titles.has(TITLE_KEYS[i]):
			c.titles.append(TITLE_KEYS[i])
			granted.append(TITLE_KEYS[i])
	return granted


## Retires a creature: it leaves the kennel with a payout and a Hall of Bones entry (no bones, no death).
static func retire(reg: ContentRegistry, state: CampaignState, c: CreatureData) -> Dictionary:
	if not can_retire(c):
		return {"ok": false, "error": "too_young"}
	if state.creatures.filter(func(x: CreatureData) -> bool: return x.alive).size() <= 1:
		return {"ok": false, "error": "last_creature"}
	update_titles(c)
	var payout: int = VerdictSim.appraisal(reg, c) / 2
	var favor_gain: int = 3 if c.wins >= 3 else 0
	c.alive = false
	var pen: PenData = state.pen_of(c.id)
	if pen != null:
		pen.resident_ids.erase(c.id)
	c.enclosure_id = ""
	state.marks += payout
	VerdictSim.apply_favor(state, favor_gain)
	state.hall_of_bones.append({"name": c.given_name, "species_id": c.species_id, "epitaph": "Retired in honor", "week": state.week, "cause": "retired"})
	return {"ok": true, "payout": payout, "favor": favor_gain}
