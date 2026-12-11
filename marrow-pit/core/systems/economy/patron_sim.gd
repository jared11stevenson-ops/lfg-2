class_name PatronSim
extends RefCounted
## Patrons appear as Favor crosses their threshold: each pays a weekly stipend and leans the crowd.
## Derived entirely from Favor, so no extra saved state.

const MAX_PRESSURE: float = 10.0


static func active(reg: ContentRegistry, state: CampaignState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pid: String in reg.ids("patron"):
		var p: Dictionary = reg.get_entry("patron", pid)
		if state.favor >= int(p["min_favor"]):
			out.append(p)
	return out


static func weekly_stipend(reg: ContentRegistry, state: CampaignState) -> int:
	var total: int = 0
	for p: Dictionary in active(reg, state):
		total += int(p["stipend"])
	return total


## Net crowd pressure from patrons, clamped to +/-10 (GDD 8.1).
static func crowd_pressure(reg: ContentRegistry, state: CampaignState) -> float:
	var total: float = 0.0
	for p: Dictionary in active(reg, state):
		total += float(p["pressure"])
	return clampf(total, -MAX_PRESSURE, MAX_PRESSURE)
