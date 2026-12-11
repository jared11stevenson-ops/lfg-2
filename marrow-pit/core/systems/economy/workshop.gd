class_name Workshop
extends RefCounted
## Pen upgrades (GDD 5.9) and serums (GDD 9.4). Costs come from data; everything returns {ok, error}.

const GROWTH_COOLDOWN_WEEKS: int = 4
const VALVE_STEP: float = 20.0


static func _res(ok: bool, error: String = "") -> Dictionary:
	return {"ok": ok, "error": error}


static func can_afford(state: CampaignState, marks: int, bones: int) -> bool:
	return state.marks >= marks and state.bones >= bones


static func buy_upgrade(reg: ContentRegistry, state: CampaignState, pen_id: String, upgrade_id: String) -> Dictionary:
	var u: Dictionary = reg.get_entry("upgrade", upgrade_id)
	var pen: PenData = state.find_pen(pen_id)
	if u.is_empty() or pen == null:
		return _res(false, "invalid")
	var key: String = str(u["key"])
	if key == "pen_expansion":
		if pen.size_su >= 16:
			return _res(false, "max_size")
	elif pen.upgrades.has(key):
		return _res(false, "already_owned")
	if not can_afford(state, int(u["marks"]), int(u["bones"])):
		return _res(false, "cannot_afford")
	state.marks -= int(u["marks"])
	state.bones -= int(u["bones"])
	if key == "pen_expansion":
		pen.size_su *= 2
	else:
		pen.upgrades.append(key)
	return _res(true)


## Marrow Valve: shift a pen's Marrow target by +/-20 (requires the upgrade).
static func set_valve(state: CampaignState, pen_id: String, direction: int) -> Dictionary:
	var pen: PenData = state.find_pen(pen_id)
	if pen == null:
		return _res(false, "invalid")
	if not pen.upgrades.has("marrow_valve"):
		return _res(false, "needs_valve")
	pen.valve = clampf(pen.valve + VALVE_STEP * float(signi(direction)), -VALVE_STEP, VALVE_STEP)
	return _res(true)


static func use_serum(reg: ContentRegistry, state: CampaignState, creature_id: String, serum_id: String) -> Dictionary:
	var s: Dictionary = reg.get_entry("serum", serum_id)
	var c: CreatureData = state.find_creature(creature_id)
	if s.is_empty() or c == null or not c.alive:
		return _res(false, "invalid")
	if state.bones < int(s["bones"]):
		return _res(false, "cannot_afford")
	match str(s["effect"]):
		"growth":
			var stat_key: String = str(s["stat"])
			var last: int = int(c.last_growth.get(stat_key, -999))
			if state.week - last < GROWTH_COOLDOWN_WEEKS:
				return _res(false, "cooldown")
			var base: Dictionary = reg.get_entry("creature", c.species_id).get("base_stats", {})
			var cap: int = int(round(float(int(base.get(stat_key, 0)) + 8) * c.quality))
			if c.stat(stat_key) >= cap:
				return _res(false, "at_potential")
			c.stats[stat_key] = c.stat(stat_key) + 1
			c.last_growth[stat_key] = state.week
		"mend":
			if c.wounds <= 0:
				return _res(false, "nothing_to_mend")
			c.wounds -= 1
		"stress":
			c.stress = clampf(c.stress + float(s["amount"]), 0.0, 100.0)
		"temper":
			c.temper = clampf(c.temper + float(s["amount"]), 0.0, 100.0)
		"clear_grudges":
			if c.grudges.is_empty():
				return _res(false, "nothing_to_clear")
			c.grudges.clear()
		_:
			return _res(false, "unknown_effect")
	state.bones -= int(s["bones"])
	return _res(true)


static func sell_bones(state: CampaignState, amount: int) -> int:
	var n: int = clampi(amount, 0, state.bones)
	state.bones -= n
	state.marks += n * 5
	return n * 5
