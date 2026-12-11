class_name ExpeditionRun
extends RefCounted
## One expedition: Track -> Approach -> Capture. All outcomes come from explicit RNG + inputs.
## Guarantees (GDD): Withdraw is always available before Capture and costs only the week;
## a Hand is never Lost unless the player chose to push on past an Ambush warning.

enum Stage { TRACK, APPROACH, CAPTURE, DONE }

const AMBUSH_DREAD: int = 80
const MAX_LEAD: int = 3

var reg: ContentRegistry
var state: CampaignState
var zone_id: String = ""
var stage: Stage = Stage.TRACK
var dread: int = 0
var lead: int = 0
var loot_bonus: int = 0
var cards: Array[Dictionary] = []
var card_index: int = 0
var ambush_warned: bool = false
var pushed_on: bool = false
var withdrawn: bool = false
var result: Dictionary = {}


func _init(content: ContentRegistry, campaign: CampaignState) -> void:
	reg = content
	state = campaign


static func zone_unlocked(state: CampaignState, zone: Dictionary) -> bool:
	return state.week >= int(zone.get("unlock_week", 1)) and state.favor >= int(zone.get("unlock_favor", 0))


func ready_hands() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for h: Dictionary in state.hands:
		if str(h["status"]) == "ready" or (str(h["status"]) == "hurt" and int(h["hurt_until_week"]) <= state.week):
			out.append(h)
	return out


## Pays the zone cost and begins. Returns {ok, error}.
func start(the_zone_id: String) -> Dictionary:
	var zone: Dictionary = reg.get_entry("zone", the_zone_id)
	if zone.is_empty():
		return {"ok": false, "error": "unknown_zone"}
	if not zone_unlocked(state, zone):
		return {"ok": false, "error": "locked"}
	if state.marks < int(zone["cost"]):
		return {"ok": false, "error": "cannot_afford"}
	if ready_hands().is_empty():
		return {"ok": false, "error": "no_hands"}
	state.marks -= int(zone["cost"])
	zone_id = the_zone_id
	dread = int(zone["danger"]) * 10
	stage = Stage.TRACK
	return {"ok": true, "error": ""}


func danger() -> int:
	return int(reg.get_entry("zone", zone_id).get("danger", 1))


## Track stage: accuracy 0..1 from the finger-drag. Builds Lead stars, loses trail adds Dread.
func finish_track(accuracy: float) -> void:
	if stage != Stage.TRACK:
		return
	var a: float = clampf(accuracy, 0.0, 1.0)
	lead = clampi(int(floor(a * 3.0 + 0.2)), 0, MAX_LEAD)
	dread = clampi(dread + int(round((1.0 - a) * 20.0)), 0, 100)
	_draw_cards()
	stage = Stage.APPROACH


func _draw_cards() -> void:
	var pool: Array[Dictionary] = []
	for cid: String in reg.ids("expedition_card"):
		var c: Dictionary = reg.get_entry("expedition_card", cid)
		if int(c.get("min_danger", 1)) <= danger():
			pool.append(c)
	var rng: RngStream = state.rng.stream("expedition")
	var n: int = rng.range_int(2, 3)
	cards.clear()
	while cards.size() < n and not pool.is_empty():
		var i: int = rng.range_int(0, pool.size() - 1)
		cards.append(pool[i])
		pool.remove_at(i)
	card_index = 0


func current_card() -> Dictionary:
	if stage != Stage.APPROACH or card_index >= cards.size():
		return {}
	return cards[card_index]


func choose(choice_id: String) -> bool:
	var card: Dictionary = current_card()
	if card.is_empty():
		return false
	for ch: Variant in card["choices"]:
		var choice: Dictionary = ch
		if str(choice["id"]) == choice_id:
			lead = clampi(lead + int(choice["lead"]), 0, MAX_LEAD)
			dread = clampi(dread + int(choice["dread"]), 0, 100)
			loot_bonus += int(choice["loot"])
			card_index += 1
			if card_index >= cards.size():
				stage = Stage.CAPTURE
				ambush_warned = dread >= AMBUSH_DREAD
			return true
	return false


## Always available before the capture is attempted. No penalty beyond the lost week; half the cost back.
func withdraw() -> Dictionary:
	if stage == Stage.DONE:
		return {"ok": false}
	var refund: int = int(reg.get_entry("zone", zone_id).get("cost", 0)) / 2
	state.marks += refund
	withdrawn = true
	stage = Stage.DONE
	result = {"outcome": "withdrawn", "refund": refund, "creature": null, "injuries": []}
	return {"ok": true, "refund": refund}


func push_on() -> void:
	if ambush_warned:
		pushed_on = true


## Resolve capture from the Tether score (0..100). Builds the creature, loot and injuries.
func resolve_capture(score_value: int) -> Dictionary:
	if stage != Stage.CAPTURE:
		return {}
	var outcome: String = TetherSim.outcome_for(score_value)
	var zone: Dictionary = reg.get_entry("zone", zone_id)
	var rng: RngStream = state.rng.stream("expedition")
	var out: Dictionary = {"outcome": outcome, "creature": null, "injuries": [], "loot": {}}
	if outcome != "escape":
		var c: CreatureData = _make_specimen(zone, rng)
		if outcome == "rough":
			c.wounds = 1
			c.temper = 60.0
			c.hunger = 30.0
		else:
			c.temper = 30.0
		state.creatures.append(c)
		out["creature"] = c
	out["injuries"] = _roll_injuries(outcome, rng)
	out["loot"] = _roll_loot(zone, rng)
	stage = Stage.DONE
	result = out
	return out


func _make_specimen(zone: Dictionary, rng: RngStream) -> CreatureData:
	var weights: Array[float] = []
	var ids: Array[String] = []
	var table: Dictionary = zone["species"]
	for k: Variant in table:
		ids.append(str(k))
		weights.append(float(table[k]))
	var species_id: String = ids[maxi(rng.weighted_index(weights), 0)]
	var c: CreatureData = CreatureFactory.create(reg, state, species_id, rng)
	for k: String in CreatureData.STAT_KEYS:
		c.stats[k] = c.stat(k) + lead
	# Age band: whelp 10%, prime 70%, waning 20%.
	var roll: float = rng.next_float()
	var band_start: float = 0.0 if roll < 0.10 else (0.15 if roll < 0.80 else 0.65)
	c.age_weeks = int(float(c.lifespan_weeks) * (band_start + rng.next_float() * 0.1))
	var mrange: Array = zone["mutation_range"]
	var n_mut: int = rng.range_int(int(mrange[0]), int(mrange[1]))
	var all: Array[String] = reg.ids("mutation")
	for i: int in n_mut:
		var m: String = all[rng.range_int(0, all.size() - 1)]
		if not c.mutation_ids.has(m):
			c.mutation_ids.append(m)
	return c


func _roll_injuries(outcome: String, rng: RngStream) -> Array[Dictionary]:
	var injuries: Array[Dictionary] = []
	var ambush: bool = ambush_warned and pushed_on
	if outcome != "escape" and not ambush:
		return injuries
	var hands: Array[Dictionary] = ready_hands()
	if hands.is_empty():
		return injuries
	var hand: Dictionary = hands[rng.range_int(0, hands.size() - 1)]
	var lose_chance: float = 0.35 if ambush else 0.0   # Lost only after choosing to push on past a warning
	var status: String = "lost" if rng.chance(lose_chance) else "hurt"
	for h: Dictionary in state.hands:
		if h["id"] == hand["id"]:
			h["status"] = status
			h["hurt_until_week"] = state.week + 2
	injuries.append({"hand_id": hand["id"], "name": hand["name"], "status": status})
	return injuries


func _roll_loot(zone: Dictionary, rng: RngStream) -> Dictionary:
	var danger_v: int = int(zone["danger"])
	var bones: int = clampi(rng.range_int(1, 2 + danger_v) + loot_bonus + lead / 2, 1, 6)
	var marks: int = clampi(rng.range_int(5, 10 * danger_v) + 3 * lead, 5, 40)
	var vial: int = 1 if rng.chance(0.15 + 0.1 * float(lead)) else 0
	state.bones += bones
	state.marks += marks
	state.marrow_vials += vial
	return {"bones": bones, "marks": marks, "vials": vial}
