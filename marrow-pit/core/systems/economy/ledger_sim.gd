class_name LedgerSim
extends RefCounted
## Debt clock and creditor claims (GDD 9.1, 9.8). Pure rules; the week turn calls tally().

const INTEREST_RATE: float = 0.03
const GENTLE_INTEREST_RATE: float = 0.02
const GENTLE_NOTICE_MISSES: int = 3   # Gentle: a Claim needs three consecutive misses
const FIXED_WEEKLY: int = 30 + 45        # lodging + pen rent for 3 starting pens
const LATE_FEE_RATE: float = 0.10
const NOTICE2_SHORTFALL: int = 600


static func minimum_due(week: int) -> int:
	if week <= 4:
		return 200
	if week <= 8:
		return 300
	return 400


static func interest_for(debt: int, gentle: bool = false) -> int:
	return int(floor(float(debt) * (GENTLE_INTEREST_RATE if gentle else INTEREST_RATE)))


## Extra voluntary payment is always allowed and reduces the balance. Returns amount actually paid.
static func pay(state: CampaignState, amount: int) -> int:
	var a: int = clampi(amount, 0, mini(maxi(state.marks, 0), state.debt))
	state.marks -= a
	state.debt -= a
	state.paid_this_tally += a
	return a


## Runs the weekly Tally for the current week: interest, then required installment check.
## Returns {interest, due, paid, shortfall, notice: 0|1|2, claim: Dictionary}.
static func tally(reg: ContentRegistry, state: CampaignState) -> Dictionary:
	var interest: int = interest_for(state.debt, state.gentle)
	state.debt += interest
	var due: int = minimum_due(state.week) + state.shortfall
	var late_fee: int = int(floor(float(state.shortfall) * LATE_FEE_RATE))
	due += late_fee
	var claim: Dictionary = {}
	if state.claim_armed:
		claim = execute_claim(reg, state)
	# Automatic minimum payment from available marks (partial accepted).
	var owed: int = mini(due, state.debt)
	var paying: int = mini(maxi(state.marks, 0), owed)
	state.marks -= paying
	state.debt -= paying
	var paid_total: int = paying + state.paid_this_tally
	var short: int = maxi(0, owed - paying - state.paid_this_tally)
	state.paid_this_tally = 0
	var notice: int = 0
	if short > 0:
		state.missed_tallies += 1
		state.shortfall = short
		notice = 1
		var misses_needed: int = GENTLE_NOTICE_MISSES if state.gentle else 2
		if state.missed_tallies >= misses_needed or (short > NOTICE2_SHORTFALL and not state.gentle):
			notice = 2
			if claim.is_empty():
				state.claim_armed = true   # triggers on the NEXT tally only
	else:
		state.missed_tallies = 0
		state.shortfall = 0
		state.claim_armed = false
	return {"interest": interest, "due": due, "paid": paid_total, "shortfall": short, "notice": notice, "claim": claim, "late_fee": late_fee}


## The creature a Claim would take now (highest Appraisal), or null if it would be the only one.
static func claim_target(reg: ContentRegistry, state: CampaignState) -> CreatureData:
	var alive: Array[CreatureData] = []
	for c: CreatureData in state.creatures:
		if c.alive:
			alive.append(c)
	if alive.size() <= 1:
		return null
	var best: CreatureData = alive[0]
	for c: CreatureData in alive:
		if VerdictSim.appraisal(reg, c) > VerdictSim.appraisal(reg, best):
			best = c
	return best


## Seizes a creature. A Claim never takes the only creature (a Writ of Service is issued instead).
static func execute_claim(reg: ContentRegistry, state: CampaignState) -> Dictionary:
	state.claim_armed = false
	var target: CreatureData = claim_target(reg, state)
	if target == null:
		return {"type": "writ_of_service"}
	target.alive = false
	var pen: PenData = state.pen_of(target.id)
	if pen != null:
		pen.resident_ids.erase(target.id)
	target.enclosure_id = ""
	state.hall_of_bones.append({"name": target.given_name, "species_id": target.species_id, "epitaph": "Claimed by the House", "week": state.week, "cause": "claimed"})
	return {"type": "claimed", "creature_id": target.id, "appraisal": VerdictSim.appraisal(reg, target)}


## Substitute (appraisal >= 80%) or a Bone Bond (50% of appraisal in bones) avoids the claim.
static func avoid_claim(reg: ContentRegistry, state: CampaignState, substitute_id: String = "") -> bool:
	if not state.claim_armed:
		return false
	var target: CreatureData = claim_target(reg, state)
	if target == null:
		return false
	var ap: int = VerdictSim.appraisal(reg, target)
	if substitute_id != "":
		var sub: CreatureData = state.find_creature(substitute_id)
		if sub == null or not sub.alive or sub == target:
			return false
		if float(VerdictSim.appraisal(reg, sub)) >= 0.8 * float(ap):
			state.claim_armed = false
			var res: Dictionary = {"type": "claimed", "creature_id": sub.id}
			sub.alive = false
			var pen: PenData = state.pen_of(sub.id)
			if pen != null:
				pen.resident_ids.erase(sub.id)
			return not res.is_empty()
		return false
	var bond: int = int(ceil(0.5 * float(ap)))
	if state.bones >= bond:
		state.bones -= bond
		state.claim_armed = false
		return true
	return false
