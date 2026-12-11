class_name WeekFlow
extends RefCounted
## End-of-week turn: enclosure tick, then Tally (interest/installment/claims); Reckoning at week 12.

const RECKONING_WEEK: int = CampaignState.CAMPAIGN_WEEKS


## Returns {events, tally, season_over, ending}. Never mutates after season_over.
static func end_week(reg: ContentRegistry, state: CampaignState) -> Dictionary:
	if state.season_over:
		return {"events": [], "tally": {}, "season_over": true, "ending": state.ending}
	var stipend: int = PatronSim.weekly_stipend(reg, state)
	state.marks += stipend
	var sim := EnclosureSim.new(reg)
	var tally_week: int = state.week
	var events: Array[Dictionary] = sim.advance_week(state)
	# Tally uses the week that just ended for the installment schedule.
	var saved_week: int = state.week
	state.week = tally_week
	var tally: Dictionary = LedgerSim.tally(reg, state)
	state.week = saved_week
	if tally_week >= RECKONING_WEEK:
		_reckoning(state)
	return {"events": events, "tally": tally, "stipend": stipend, "season_over": state.season_over, "ending": state.ending}


static func _reckoning(state: CampaignState) -> void:
	state.season_over = true
	var alive: int = 0
	for c: CreatureData in state.creatures:
		if c.alive:
			alive += 1
	var champion: bool = Tournament.is_champion(state)
	var free: bool = state.debt <= 0
	if champion and free:
		state.ending = "glory"
	elif champion:
		state.ending = "legend"      # champion of the pit, still in the House's chains
	elif free:
		state.ending = "freedom"
	elif alive == 0:
		state.ending = "claimed"
	else:
		state.ending = "indenture"


## Contextual hint key for the hub, derived from state (no saved tutorial flags). "" when none applies.
static func hint_key(state: CampaignState) -> String:
	if state.season_over:
		return ""
	if not state.pending_ceremonies.is_empty():
		return "HINT_CEREMONY"
	if state.claim_armed or state.shortfall > 0:
		return "HINT_DEBT_WARNING"
	if Tournament.is_open(state):
		return "HINT_TOURNAMENT"
	if state.week == 1 and state.bouts_fought == 0:
		return "HINT_FIRST_WEEK"
	if state.bouts_fought == 0:
		return "HINT_NO_BOUT_YET"
	return ""
