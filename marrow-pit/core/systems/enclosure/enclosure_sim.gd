class_name EnclosureSim
extends RefCounted
## Weekly enclosure tick and keeper actions. Pure rules: takes state + content, returns an event log.
## Numbers follow GDD section 4/5 (all TUNABLE).

const MARROW_DRIFT: float = 0.20
const MARROW_LEAK: float = 0.10
const FINAL_WEEKS: float = 4.0
const MUTATION_CAP: int = 4
const BREACH_SIGNS_BASE: float = 0.02

var reg: ContentRegistry


func _init(content: ContentRegistry) -> void:
	reg = content


# ---------- derived values ----------

func mutation_lifespan_pct(c: CreatureData) -> float:
	var pct: float = 0.0
	for mid: String in c.mutation_ids:
		pct += float(reg.get_entry("mutation", mid).get("lifespan_pct", 0))
		pct -= 2.0  # each mutation costs 2% lifespan
	return pct


func effective_stat(c: CreatureData, key: String) -> int:
	var v: int = c.stat(key)
	for mid: String in c.mutation_ids:
		var eff: Dictionary = reg.get_entry("mutation", mid).get("effects", {})
		v += int(eff.get(key, 0))
	return maxi(v, 0)


func occupancy(state: CampaignState, pen: PenData) -> float:
	var su: int = 0
	for rid: String in pen.resident_ids:
		var c: CreatureData = state.find_creature(rid)
		if c != null:
			su += c.size_su
	return float(su) / float(maxi(pen.size_su, 1))


func weekly_feed_cost(state: CampaignState) -> int:
	var total: float = 0.0
	var per_size: Dictionary = {1: 10.0, 2: 20.0, 4: 35.0, 8: 60.0}
	for c: CreatureData in state.creatures:
		if not c.alive:
			continue
		var r: Dictionary = reg.get_entry("ration", c.ration_id)
		var mult: float = float(r.get("cost_mult", 1.0))
		var chute: float = 1.0
		var pen: PenData = state.pen_of(c.id)
		if pen != null and pen.upgrades.has("feeding_chute"):
			chute = 0.9
		total += float(per_size.get(c.size_su, 20.0)) * mult * chute
	return int(round(total))


func neighbor_pressure(state: CampaignState, pen: PenData, c: CreatureData) -> float:
	var p: float = 0.0
	var halve: bool = pen.upgrades.has("warding_bells")
	for other: PenData in state.pens:
		if other == pen or not other.is_adjacent(pen):
			continue
		for rid: String in other.resident_ids:
			var n: CreatureData = state.find_creature(rid)
			if n == null:
				continue
			if n.species_id == c.species_id:
				p -= 4.0
			elif _is_predator_of(n, c):
				p += 6.0
			elif n.temper >= 70.0 or n.stress >= 60.0:
				p += 3.0
	return p * (0.5 if halve else 1.0)


func _is_predator_of(pred: CreatureData, prey: CreatureData) -> bool:
	var meat: PackedStringArray = ["carnivore"]
	var soft: PackedStringArray = ["scavenger", "herbivore"]
	return meat.has(pred.diet) and soft.has(prey.diet)


func breach_risk(state: CampaignState, pen: PenData) -> float:
	var total: float = 0.0
	var n: int = 0
	for rid: String in pen.resident_ids:
		var c: CreatureData = state.find_creature(rid)
		if c != null:
			total += c.stress
			n += 1
	var avg: float = total / float(maxi(n, 1))
	var p: float = BREACH_SIGNS_BASE + 0.01 * maxf(0.0, avg - 40.0) / 10.0
	if pen.marrow > 80.0:
		p += 0.03
	if pen.upgrades.has("reinforced_walls"):
		p -= 0.02
	p += pen.rot / 1000.0
	return clampf(p, 0.0, 0.6) if n > 0 else 0.0


func mutation_chance(state: CampaignState, pen: PenData, c: CreatureData) -> float:
	var p: float = 0.02 + 0.0015 * maxf(0.0, pen.marrow - 20.0)
	if pen.marrow < 20.0:
		return 0.0
	p += float(reg.get_entry("ration", c.ration_id).get("mutation_bonus", 0.0))
	p += 0.03 * float(pen.habitat_mutations.size())
	if c.age_weeks < int(float(c.lifespan_weeks) * 0.12):
		p *= 2.0  # whelps mutate twice as readily
	return clampf(p, 0.0, 0.30)


# ---------- the weekly tick ----------

## Advances one week. Returns an ordered event log (Array of Dictionary with a "type").
func advance_week(state: CampaignState) -> Array[Dictionary]:
	var log: Array[Dictionary] = []
	_update_marrow(state)
	for pen: PenData in state.pens:
		_resolve_breach_signs(state, pen, log)
	for c: CreatureData in state.creatures.duplicate():
		if c.alive:
			_tick_creature(state, c, log)
	for pen: PenData in state.pens:
		_tick_imprint(state, pen, log)
		_roll_breach_signs(state, pen, log)
		pen.rot = minf(100.0, pen.rot + 4.0 + 2.0 * float(pen.resident_ids.size()))
	var cost: int = weekly_feed_cost(state)
	state.marks -= cost
	log.append({"type": "feed_cost", "marks": cost})
	state.week += 1
	state.actions_left = CampaignState.ACTIONS_PER_WEEK
	log.append({"type": "week_advanced", "week": state.week})
	return log


func _update_marrow(state: CampaignState) -> void:
	var targets: Dictionary[String, float] = {}
	var snapshot: Dictionary[String, float] = {}
	for pen: PenData in state.pens:
		snapshot[pen.id] = pen.marrow
		var output: float = 0.0
		for rid: String in pen.resident_ids:
			var c: CreatureData = state.find_creature(rid)
			if c != null and c.diet == "marrow_eater":
				output -= 8.0
			if c != null and c.mutation_ids.has("mutation.marrow_vein"):
				output += 4.0
		targets[pen.id] = state.vein_pressure + pen.valve + output
	for pen: PenData in state.pens:
		var m: float = snapshot[pen.id]
		m += (targets[pen.id] - m) * MARROW_DRIFT
		for other: PenData in state.pens:
			if other != pen and other.is_adjacent(pen):
				m += (snapshot[other.id] - snapshot[pen.id]) * MARROW_LEAK
		pen.marrow = clampf(m, 0.0, 100.0)


func _tick_creature(state: CampaignState, c: CreatureData, log: Array[Dictionary]) -> void:
	var pen: PenData = state.pen_of(c.id)
	c.age_weeks += 1
	var ration: Dictionary = reg.get_entry("ration", c.ration_id)
	c.hunger = clampf(c.hunger + float(ration.get("hunger_delta", 0)), 0.0, 100.0)
	c.temper = clampf(c.temper + float(ration.get("temper_delta", 0)) - 5.0, 0.0, 100.0)
	c.fatigue = maxf(0.0, c.fatigue - 30.0)
	if c.hunger > 60.0:
		c.temper = clampf(c.temper + 8.0, 0.0, 100.0)
	if pen != null:
		var occ: float = occupancy(state, pen)
		var stress_delta: float = neighbor_pressure(state, pen, c)
		if occ > 1.0:
			stress_delta += minf(20.0, 10.0 * (occ - 1.0) * 10.0)
		for hm: String in pen.habitat_mutations:
			stress_delta += float(reg.get_entry("habitat_mutation", hm).get("stress_delta", 0))
		stress_delta -= 4.0  # a quiet week lets stress settle
		c.stress = clampf(c.stress + stress_delta, 0.0, 100.0)
		if pen.marrow > 60.0:
			c.lifespan_drain += (pen.marrow - 60.0) / 40.0
		_roll_mutation(state, pen, c, log)
	# Death by age, never without the "Final Weeks" warning having been shown first.
	var remaining: float = c.weeks_remaining(mutation_lifespan_pct(c))
	if remaining <= FINAL_WEEKS and remaining > 0.0:
		c.final_warned = true
		log.append({"type": "final_weeks", "creature_id": c.id, "weeks": int(ceil(remaining))})
	elif remaining <= 0.0:
		if c.final_warned:
			_kill(state, c, "age", log)
		else:
			c.final_warned = true  # grace week: warn first, die next week
			log.append({"type": "final_weeks", "creature_id": c.id, "weeks": 1})


func _roll_mutation(state: CampaignState, pen: PenData, c: CreatureData, log: Array[Dictionary]) -> void:
	if c.mutation_ids.size() >= MUTATION_CAP:
		return
	var rng: RngStream = state.rng.stream("mutation")
	if not rng.chance(mutation_chance(state, pen, c)):
		return
	var ids: Array[String] = reg.ids("mutation")
	var weights: Array[float] = []
	for mid: String in ids:
		var w: float = 0.0 if c.mutation_ids.has(mid) else 1.0
		var rarity: String = str(reg.get_entry("mutation", mid).get("rarity", "common"))
		w *= {"common": 1.0, "uncommon": 0.5, "rare": 0.2, "abhorrent": 0.05}.get(rarity, 1.0)
		for hm: String in pen.habitat_mutations:
			var bias: Dictionary = reg.get_entry("habitat_mutation", hm).get("mutation_bias", {})
			w *= 1.0 + float(bias.get(mid, 0.0))
		weights.append(w)
	var idx: int = rng.weighted_index(weights)
	if idx < 0:
		return
	c.mutation_ids.append(ids[idx])
	log.append({"type": "mutation_gained", "creature_id": c.id, "mutation_id": ids[idx]})


func _tick_imprint(state: CampaignState, pen: PenData, log: Array[Dictionary]) -> void:
	for rid: String in pen.resident_ids:
		var c: CreatureData = state.find_creature(rid)
		if c == null:
			continue
		for mid: String in c.mutation_ids:
			var cat: String = str(reg.get_entry("mutation", mid).get("category", ""))
			pen.imprint[cat] = float(pen.imprint.get(cat, 0.0)) + 10.0
	for cat: String in pen.imprint.keys():
		if pen.imprint[cat] >= 100.0 and pen.habitat_mutations.size() < PenData.MAX_HABITAT_MUTATIONS:
			var pool: Array[String] = []
			for hid: String in reg.ids("habitat_mutation"):
				if str(reg.get_entry("habitat_mutation", hid).get("category", "")) == cat and not pen.habitat_mutations.has(hid):
					pool.append(hid)
			pen.imprint[cat] = 0.0
			if not pool.is_empty():
				var pick: String = pool[state.rng.stream("mutation").range_int(0, pool.size() - 1)]
				pen.habitat_mutations.append(pick)
				log.append({"type": "habitat_mutated", "pen_id": pen.id, "habitat_mutation_id": pick})


func _roll_breach_signs(state: CampaignState, pen: PenData, log: Array[Dictionary]) -> void:
	if pen.signs:
		return
	if state.rng.stream("events").chance(breach_risk(state, pen)):
		pen.signs = true
		log.append({"type": "breach_signs", "pen_id": pen.id})


## Signs from last week now escalate to a breach unless the pen was reinforced.
func _resolve_breach_signs(state: CampaignState, pen: PenData, log: Array[Dictionary]) -> void:
	if not pen.signs:
		return
	var p: float = 0.3 if pen.reinforced else 1.0
	pen.signs = false
	pen.reinforced = false
	if state.rng.stream("events").chance(p):
		state.pending_breaches.append(pen.id)
		log.append({"type": "breach", "pen_id": pen.id})
	else:
		log.append({"type": "breach_averted", "pen_id": pen.id})


func _kill(state: CampaignState, c: CreatureData, cause: String, log: Array[Dictionary]) -> void:
	c.alive = false
	var pen: PenData = state.pen_of(c.id)
	if pen != null:
		pen.resident_ids.erase(c.id)
		c.enclosure_id = ""
	var sp: Dictionary = reg.get_entry("creature", c.species_id)
	var bones: int = VerdictSim.bone_yield(int(sp.get("bone_value", 8)), c.mutation_ids.size(), c.wins, c.mutation_ids.has("mutation.marrow_echo"))
	VerdictSim.queue_ceremony(state, c, bones, cause)
	log.append({"type": "creature_died", "creature_id": c.id, "cause": cause})


# ---------- keeper actions (each costs one action unless noted) ----------

func _spend(state: CampaignState) -> bool:
	if state.actions_left <= 0:
		return false
	state.actions_left -= 1
	return true


func _res(ok: bool, error: String = "") -> Dictionary:
	return {"ok": ok, "error": error}


func set_ration(state: CampaignState, creature_id: String, ration_id: String) -> Dictionary:
	var c: CreatureData = state.find_creature(creature_id)
	if c == null or not c.alive or not reg.has_entry("ration", ration_id):
		return _res(false, "invalid")
	if not _spend(state):
		return _res(false, "no_actions")
	c.ration_id = ration_id
	return _res(true)


func handle(state: CampaignState, creature_id: String) -> Dictionary:
	var c: CreatureData = state.find_creature(creature_id)
	if c == null or not c.alive:
		return _res(false, "invalid")
	if not _spend(state):
		return _res(false, "no_actions")
	var pen: PenData = state.pen_of(creature_id)
	var gain: int = 3 + state.rng.stream("events").range_int(0, 3)
	if pen != null and pen.upgrades.has("watch_slit"):
		gain = int(gain * 1.5)
	c.keeper_bond += gain
	c.stress = maxf(0.0, c.stress - 10.0)
	return _res(true)


func train(state: CampaignState, creature_id: String, stat_key: String) -> Dictionary:
	var c: CreatureData = state.find_creature(creature_id)
	if c == null or not c.alive or not CreatureData.STAT_KEYS.has(stat_key):
		return _res(false, "invalid")
	if not bool(reg.get_entry("ration", c.ration_id).get("allows_training", true)):
		return _res(false, "ration_too_lean")
	if not _spend(state):
		return _res(false, "no_actions")
	var ring_pen: PenData = state.pen_of(c.id)
	c.fatigue = minf(100.0, c.fatigue + (7.0 if ring_pen != null and ring_pen.upgrades.has("training_ring") else 10.0))
	var base: Dictionary = reg.get_entry("creature", c.species_id).get("base_stats", {})
	var cap: int = int(round(float(int(base.get(stat_key, 0)) + 8) * c.quality))
	var roll_ok: bool = state.rng.stream("events").chance(0.6)
	if roll_ok and c.stat(stat_key) < cap:
		c.stats[stat_key] = c.stat(stat_key) + 1
		return {"ok": true, "error": "", "gained": true}
	return {"ok": true, "error": "", "gained": false}


func clean(state: CampaignState, pen_id: String) -> Dictionary:
	var pen: PenData = state.find_pen(pen_id)
	if pen == null:
		return _res(false, "invalid")
	if not _spend(state):
		return _res(false, "no_actions")
	pen.rot = 0.0
	return _res(true)


func reinforce(state: CampaignState, pen_id: String) -> Dictionary:
	var pen: PenData = state.find_pen(pen_id)
	if pen == null:
		return _res(false, "invalid")
	if not _spend(state):
		return _res(false, "no_actions")
	pen.reinforced = true
	return _res(true)


func move(state: CampaignState, creature_id: String, pen_id: String) -> Dictionary:
	var c: CreatureData = state.find_creature(creature_id)
	var dest: PenData = state.find_pen(pen_id)
	if c == null or dest == null or not c.alive:
		return _res(false, "invalid")
	var su: int = 0
	for rid: String in dest.resident_ids:
		su += state.find_creature(rid).size_su
	if su + c.size_su > dest.size_su:
		return _res(false, "pen_full")
	if dest.resident_ids.has(creature_id):
		return _res(false, "already_there")
	if not _spend(state):
		return _res(false, "no_actions")
	var src: PenData = state.pen_of(creature_id)
	if src != null:
		src.resident_ids.erase(creature_id)
	dest.resident_ids.append(creature_id)
	c.enclosure_id = dest.id
	c.stress = minf(100.0, c.stress + 5.0)
	return _res(true)


## Free action: resolve a pending breach. choice: "seal" | "drive" | "fight".
func respond_to_breach(state: CampaignState, pen_id: String, choice: String) -> Array[Dictionary]:
	var log: Array[Dictionary] = []
	if not state.pending_breaches.has(pen_id):
		return log
	state.pending_breaches.erase(pen_id)
	var pen: PenData = state.find_pen(pen_id)
	if pen == null:
		return log
	var rng: RngStream = state.rng.stream("events")
	match choice:
		"fight":
			# Opt-in and always labelled "may kill" in the UI.
			var fighters: Array[CreatureData] = []
			for rid: String in pen.resident_ids:
				fighters.append(state.find_creature(rid))
			if fighters.size() >= 2:
				var a: CreatureData = fighters[0]
				var b: CreatureData = fighters[1]
				var sa: float = float(effective_stat(a, "mig") + effective_stat(a, "vig")) + rng.next_float() * 10.0
				var sb: float = float(effective_stat(b, "mig") + effective_stat(b, "vig")) + rng.next_float() * 10.0
				var loser: CreatureData = b if sa >= sb else a
				if rng.chance(0.4):
					_kill(state, loser, "breach_fight", log)
				else:
					loser.stress = minf(100.0, loser.stress + 15.0)
					loser.fatigue = minf(100.0, loser.fatigue + 30.0)
		_:
			# Seal and Drive cost Fatigue and Stress but never a life.
			for rid: String in pen.resident_ids:
				var c: CreatureData = state.find_creature(rid)
				c.fatigue = minf(100.0, c.fatigue + 15.0)
				c.stress = minf(100.0, c.stress + 8.0)
	log.append({"type": "breach_resolved", "pen_id": pen_id, "choice": choice})
	return log
