class_name Tournament
extends RefCounted
## Week-12 final tournament: three escalating bouts. A loss ends the run of bouts (the verdict still applies).

const ROUNDS: int = 3
const FINAL_WEEK: int = CampaignState.CAMPAIGN_WEEKS


static func is_open(state: CampaignState) -> bool:
	return state.week >= FINAL_WEEK and state.tournament_round < ROUNDS + 1 and not state.season_over


static func current_round(state: CampaignState) -> int:
	if state.tournament_round == 0:
		return 1
	return state.tournament_round


## Opponent tier offset for the current round (round 3 is the champion).
static func tier_offset(state: CampaignState) -> int:
	return 2 + current_round(state)


## Records a bout result and advances. Returns "next" | "champion" | "eliminated".
static func record_result(state: CampaignState, won: bool) -> String:
	if not is_open(state):
		return "closed"
	var round_now: int = current_round(state)
	if won:
		state.tournament_wins += 1
		if round_now >= ROUNDS:
			state.tournament_round = ROUNDS + 1
			return "champion"
		state.tournament_round = round_now + 1
		return "next"
	state.tournament_round = ROUNDS + 1
	return "eliminated"


static func is_champion(state: CampaignState) -> bool:
	return state.tournament_wins >= ROUNDS
