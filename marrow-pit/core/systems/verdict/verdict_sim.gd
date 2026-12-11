class_name VerdictSim
extends RefCounted
## Crowd vote, favor costs, Plead, death/bones and Ceremony (GDD section 8). Pure rules.

const FAVOR_MIN: int = 0
const FAVOR_MAX: int = 100
const MARKS_PER_FAVOR_SHORTFALL: int = 20
const DEBT_PER_FAVOR_SHORTFALL: int = 100


## ctx keys (all optional): heat, crit_blow, loser_abhorrent, arena_temperament, loser_circled,
## winner_gorer, winner_merciful, loser_renown, loser_valiant, winner_spared, winner_culled, patron_pressure.
static func kill_pressure(ctx: Dictionary) -> float:
	var k: float = 40.0
	k += 0.30 * float(ctx.get("heat", 0.0))
	k += 10.0 if bool(ctx.get("crit_blow", false)) else 0.0
	k += 15.0 if bool(ctx.get("loser_abhorrent", false)) else 0.0
	k += float(ctx.get("arena_temperament", 0.0))
	k += 10.0 if bool(ctx.get("loser_circled", false)) else 0.0
	k += 5.0 if bool(ctx.get("winner_gorer", false)) else 0.0
	k -= 5.0 if bool(ctx.get("winner_merciful", false)) else 0.0
	k -= 0.25 * float(ctx.get("loser_renown", 0.0))
	k -= 10.0 if bool(ctx.get("loser_valiant", false)) else 0.0
	k -= 10.0 if bool(ctx.get("winner_spared", false)) else 0.0
	k += 8.0 if bool(ctx.get("winner_culled", false)) else 0.0
	k += float(ctx.get("patron_pressure", 0.0))
	return k


## Seeded normal noise (Box-Muller) from the crowd stream.
static func gauss(rng: RngStream, sigma: float) -> float:
	var u1: float = maxf(rng.next_float(), 1e-9)
	var u2: float = rng.next_float()
	return sigma * sqrt(-2.0 * log(u1)) * cos(TAU * u2)


## Returns {k, vote, lean: "slay"|"spare"}.
static func crowd_vote(ctx: Dictionary, rng: RngStream) -> Dictionary:
	var k: float = kill_pressure(ctx)
	var vote: float = clampf(k + gauss(rng, 6.0), 0.0, 100.0)
	return {"k": k, "vote": vote, "lean": "slay" if vote > 50.0 else "spare"}


## Opposing lanista decision when the player's creature lost. disposition: merciless|pragmatic|showman|merciful
static func opponent_decision(disposition: String, vote: float) -> String:
	match disposition:
		"merciless":
			return "slay" if vote >= 40.0 else "spare"
		"pragmatic":
			return "slay" if vote > 50.0 else "spare"
		"showman":
			return "slay" if vote > 50.0 else "spare"
		"merciful":
			return "spare"
	return "spare"


## Favor delta for the player's own call after a win. choice: "slay"|"spare".
static func favor_for_choice(choice: String, k: float, lean: String) -> int:
	if choice == lean:
		return 1
	if choice == "spare":
		return -(2 + int(floor(0.5 * (k - 50.0))))
	return -(4 + int(floor(0.5 * (50.0 - k))))


static func favor_for_win(heat: float) -> int:
	return 2 + int(floor(heat / 25.0))


const FAVOR_LOSE: int = -1
const FAVOR_THROW_CLOTH: int = -6


static func plead_cost(k: float) -> int:
	return maxi(0, 4 + int(floor(0.6 * (k - 50.0))))


## Applies a favor delta with clamping. Returns the new favor.
static func apply_favor(state: CampaignState, delta: int) -> int:
	state.favor = clampi(state.favor + delta, FAVOR_MIN, FAVOR_MAX)
	return state.favor


## Plead always succeeds if the cost can be paid, paying shortfall in favor, then marks, then debt.
## Returns {favor_paid, marks_paid, debt_added, spared: true}.
static func plead(state: CampaignState, k: float) -> Dictionary:
	var cost: int = plead_cost(k)
	var from_favor: int = mini(cost, state.favor)
	state.favor -= from_favor
	var shortfall: int = cost - from_favor
	var marks_paid: int = 0
	var debt_added: int = 0
	if shortfall > 0:
		var affordable: int = mini(shortfall, maxi(state.marks, 0) / MARKS_PER_FAVOR_SHORTFALL)
		marks_paid = affordable * MARKS_PER_FAVOR_SHORTFALL
		state.marks -= marks_paid
		var remaining: int = shortfall - affordable
		debt_added = remaining * DEBT_PER_FAVOR_SHORTFALL
		state.debt += debt_added
	return {"cost": cost, "favor_paid": from_favor, "marks_paid": marks_paid, "debt_added": debt_added, "spared": true}


static func bone_yield(bone_value: int, mutation_count: int, wins: int, marrow_echo: bool) -> int:
	var y: float = float(bone_value) * (1.0 + 0.25 * float(mutation_count) + 0.05 * float(wins))
	if marrow_echo:
		y *= 1.5
	return int(round(y))


static func appraisal(reg: ContentRegistry, c: CreatureData) -> int:
	var sp: Dictionary = reg.get_entry("creature", c.species_id)
	var rare: int = 0
	for mid: String in c.mutation_ids:
		var r: String = str(reg.get_entry("mutation", mid).get("rarity", "common"))
		if r == "rare" or r == "abhorrent":
			rare += 1
	var factor: float = 1.0
	var frac: float = float(c.age_weeks) / float(maxi(c.lifespan_weeks, 1))
	if frac < 0.12:
		factor = 0.6
	elif frac >= 0.85:
		factor = 0.3
	elif frac >= 0.60:
		factor = 0.7
	var base: float = float(int(sp.get("bone_value", 8)) * 15 + 25 * c.titles.size() + 40 * rare + 5 * c.wins)
	return int(round(base * factor))


## Kills a creature (verdict or age) and removes it from its pen. Returns bones yielded (not yet banked).
static func slay(reg: ContentRegistry, state: CampaignState, c: CreatureData, cause: String) -> int:
	c.alive = false
	var pen: PenData = state.pen_of(c.id)
	if pen != null:
		pen.resident_ids.erase(c.id)
	c.enclosure_id = ""
	var sp: Dictionary = reg.get_entry("creature", c.species_id)
	return bone_yield(int(sp.get("bone_value", 8)), c.mutation_ids.size(), c.wins, c.mutation_ids.has("mutation.marrow_echo"))


## Ceremony. fate: "grind" | "keep" | "sow". Records the Hall of Bones entry in every case.
static func ceremony(reg: ContentRegistry, state: CampaignState, c: CreatureData, bones: int, fate: String, epitaph: String, cause: String) -> Dictionary:
	var out: Dictionary = {"fate": fate, "bones": 0, "trophy": false, "imprint": 0.0}
	match fate:
		"keep":
			state.trophies.append({"name": c.given_name, "species_id": c.species_id, "kind": "skull"})
			out["trophy"] = true
		"sow":
			var pen: PenData = state.pens[0] if not state.pens.is_empty() else null
			if pen != null and not c.mutation_ids.is_empty():
				var cat: String = str(reg.get_entry("mutation", c.mutation_ids[0]).get("category", ""))
				pen.imprint[cat] = float(pen.imprint.get(cat, 0.0)) + 60.0
				out["imprint"] = 60.0
		_:
			state.bones += bones
			out["bones"] = bones
	state.hall_of_bones.append({"name": c.given_name, "species_id": c.species_id, "epitaph": epitaph.left(24), "week": state.week, "cause": cause})
	return out


## Whether the player may spare/slay (player won) is always their call; this returns the lean for the UI.
static func lean_text_key(lean: String) -> String:
	return "UI_VERDICT_LEAN_SLAY" if lean == "slay" else "UI_VERDICT_LEAN_SPARE"


## Queues a Bone Ceremony for a creature that died (verdict or age). Bones are banked only when resolved.
static func queue_ceremony(state: CampaignState, c: CreatureData, bones: int, cause: String) -> void:
	for pc: Dictionary in state.pending_ceremonies:
		if str(pc["creature_id"]) == c.id:
			return
	state.pending_ceremonies.append({"creature_id": c.id, "name": c.given_name, "species_id": c.species_id, "bones": bones, "cause": cause})


## Resolves the oldest pending ceremony. Returns the ceremony() result, or {} if none queued.
static func resolve_next_ceremony(reg: ContentRegistry, state: CampaignState, fate: String, epitaph: String) -> Dictionary:
	if state.pending_ceremonies.is_empty():
		return {}
	var pc: Dictionary = state.pending_ceremonies.pop_front()
	var c: CreatureData = state.find_creature(str(pc["creature_id"]))
	if c == null:
		return {}
	return ceremony(reg, state, c, int(pc["bones"]), fate, epitaph, str(pc["cause"]))


## Generated epitaph options reflecting the creature's record (no hard-coded display text in UI).
static func epitaph_keys(c: CreatureData) -> Array[String]:
	var keys: Array[String] = ["EPITAPH_PLAIN"]
	if c.wins >= 3:
		keys.append("EPITAPH_VICTOR")
	if c.kills > 0:
		keys.append("EPITAPH_KILLER")
	if c.keeper_bond >= 15:
		keys.append("EPITAPH_BONDED")
	if c.mutation_ids.size() >= 2:
		keys.append("EPITAPH_MARKED")
	if c.age_weeks * 4 >= c.lifespan_weeks * 3:
		keys.append("EPITAPH_OLD")
	return keys
