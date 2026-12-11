class_name BoutFlow
extends RefCounted
## Orchestrates one bout day: opponent, combat, verdict, purse, wounds. Pure rules over CombatSim/VerdictSim.

const BOUT_FATIGUE: float = 35.0
const SCAR_PREFIX: String = "scar."

var reg: ContentRegistry
var state: CampaignState


func _init(content: ContentRegistry, campaign: CampaignState) -> void:
	reg = content
	state = campaign


## Creatures able to fight: alive, past whelp stage, not deeply wounded.
func eligible(c: CreatureData) -> bool:
	if not c.alive or c.wounds >= 2:
		return false
	return float(c.age_weeks) >= float(c.lifespan_weeks) * 0.12


func eligible_fighters() -> Array[CreatureData]:
	var out: Array[CreatureData] = []
	for c: CreatureData in state.creatures:
		if eligible(c) and state.pen_of(c.id) != null:
			out.append(c)
	return out


## Builds an opposing creature scaled to the week. Uses the "events" stream.
func generate_opponent(tier_offset: int = 0) -> CreatureData:
	var rng: RngStream = state.rng.stream("events")
	var species: Array[String] = reg.ids("creature")
	var allowed: Array[String] = []
	for sid: String in species:
		if sid != "creature.grave_wyrm" or state.week >= 11:
			allowed.append(sid)
	var sid: String = allowed[rng.range_int(0, allowed.size() - 1)]
	var c: CreatureData = CreatureFactory.create(reg, CampaignState.new(), sid, rng)
	c.id = "opp_%d_%d" % [state.week, state.bouts_fought]
	var boost: int = (state.week - 1) / 3 + tier_offset
	for k: String in CreatureData.STAT_KEYS:
		c.stats[k] = c.stat(k) + boost
	c.age_weeks = int(float(c.lifespan_weeks) * 0.3)
	c.given_name = "Rival %s" % sid.get_slice(".", 1).capitalize()
	return c


func purse(win: bool) -> int:
	return (50 + 10 * state.week) if win else 20


## Fights the bout. Returns {combat, winner_is_player, vote, ctx, player, opponent, purse}.
func fight(player: CreatureData, opponent: CreatureData, opening_order: String, interventions: Array = []) -> Dictionary:
	var rng: RngStream = state.rng.stream("combat")
	var orders: Dictionary = {player.id: {"opening": opening_order, "triggers": []}}
	var arena: Dictionary = {"interventions": interventions}
	var a: Array[CreatureData] = [player]
	var b: Array[CreatureData] = [opponent]
	var res: Dictionary = CombatSim.run(reg, a, b, orders, rng, arena)
	state.bouts_fought += 1
	var player_won: bool = str(res["winner"]) == "a"
	var heat: float = float(res.get("heat", 0))
	var ctx: Dictionary = {
		"heat": heat,
		"loser_abhorrent": _has_abhorrent(opponent if player_won else player),
		"loser_renown": (opponent if player_won else player).renown,
		"winner_spared": opening_order == "order.spare" and player_won,
		"winner_culled": opening_order == "order.cull" and player_won,
		"loser_valiant": _loser_valiant(res, player_won, player if player_won else opponent, opponent if player_won else player),
		"crit_blow": _last_blow_crit(res),
		"patron_pressure": PatronSim.crowd_pressure(reg, state),
	}
	var vote: Dictionary = VerdictSim.crowd_vote(ctx, state.rng.stream("crowd"))
	player.fatigue = minf(100.0, player.fatigue + BOUT_FATIGUE)
	_apply_wounds(res, player)
	return {"combat": res, "winner_is_player": player_won, "vote": vote, "ctx": ctx,
		"player": player, "opponent": opponent, "heat": heat}


func _last_blow_crit(res: Dictionary) -> bool:
	var events: Array = res["events"]
	for i: int in range(events.size() - 1, -1, -1):
		var e: Dictionary = events[i]
		if str(e["type"]) == "attack" and int(e.get("damage", 0)) > 0:
			return bool(e.get("crit", false))
	return false


func _has_abhorrent(c: CreatureData) -> bool:
	for m: String in c.mutation_ids:
		if str(reg.get_entry("mutation", m).get("rarity", "")) == "abhorrent":
			return true
	return false


## Valiant: the loser dealt >= 40% of the winner's max HP during the bout.
func _loser_valiant(res: Dictionary, player_won: bool, winner: CreatureData, loser: CreatureData) -> bool:
	var dealt: int = 0
	for e: Dictionary in res["events"]:
		if str(e["type"]) == "attack" and str(e["actor"]) == loser.id:
			dealt += int(e.get("damage", 0))
	var winner_max_hp: int = CombatSim.max_hp_for(winner.stat("vig"))
	return float(dealt) >= 0.4 * float(winner_max_hp)


func _apply_wounds(res: Dictionary, player: CreatureData) -> void:
	for w: Variant in res.get("wounds", []):
		var wd: Dictionary = w
		if str(wd.get("creature_id", "")) == player.id:
			player.wounds += 1
			player.scars.append({"id": str(wd.get("scar_id", "scar.cut")), "bout": state.bouts_fought, "week": state.week})


## Applies the verdict. choice: "slay" | "spare" | "plead" (for a lost bout) | "cloth".
## Returns {favor_delta, marks, bones, died: String creature_id or "", plead: Dictionary}.
func apply_verdict(fought: Dictionary, choice: String, disposition: String = "pragmatic") -> Dictionary:
	var player: CreatureData = fought["player"]
	var opp: CreatureData = fought["opponent"]
	var vote: Dictionary = fought["vote"]
	var k: float = float(vote["k"])
	var out: Dictionary = {"favor_delta": 0, "marks": 0, "bones": 0, "died": "", "plead": {}, "decision": ""}
	var won: bool = bool(fought["winner_is_player"])
	var heat: float = float(fought["heat"])
	if won:
		var delta: int = VerdictSim.favor_for_win(heat) + VerdictSim.favor_for_choice(choice, k, str(vote["lean"]))
		out["favor_delta"] = delta
		VerdictSim.apply_favor(state, delta)
		out["marks"] = purse(true)
		state.marks += int(out["marks"])
		player.wins += 1
		out["titles"] = CareerSim.update_titles(player)
		player.renown += 2 + int(heat / 25.0)
		out["decision"] = choice
		if choice == "slay":
			out["bones"] = _bank_enemy_bones(opp)
		return out
	# Player's creature lost: the rival decides; the player may Plead.
	state.marks += purse(false)
	out["marks"] = purse(false)
	VerdictSim.apply_favor(state, VerdictSim.FAVOR_LOSE)
	out["favor_delta"] = VerdictSim.FAVOR_LOSE
	var decision: String = VerdictSim.opponent_decision(disposition, float(vote["vote"]))
	if decision == "slay" and choice == "plead":
		out["plead"] = VerdictSim.plead(state, k)
		decision = "spare"
	if choice == "cloth":
		VerdictSim.apply_favor(state, VerdictSim.FAVOR_THROW_CLOTH)
		out["favor_delta"] = int(out["favor_delta"]) + VerdictSim.FAVOR_THROW_CLOTH
		decision = "spare"
	out["decision"] = decision
	if decision == "slay":
		var bones: int = VerdictSim.slay(reg, state, player, "verdict")
		out["died"] = player.id
		out["bones"] = bones      # own bones always return to the player (via the queued ceremony)
		VerdictSim.queue_ceremony(state, player, bones, "verdict")
	return out


func _bank_enemy_bones(opp: CreatureData) -> int:
	var sp: Dictionary = reg.get_entry("creature", opp.species_id)
	var y: int = VerdictSim.bone_yield(int(sp.get("bone_value", 8)), opp.mutation_ids.size(), opp.wins, opp.mutation_ids.has("mutation.marrow_echo"))
	state.bones += y
	return y
