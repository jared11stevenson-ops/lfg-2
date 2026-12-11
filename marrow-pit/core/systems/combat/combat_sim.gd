class_name CombatSim
extends RefCounted
## Pure, deterministic arena combat (GDD section 7). Emits a replayable event log; never kills:
## HP 0 is Down and death is decided by the verdict. All randomness comes from the passed RngStream.

const HP_BASE: int = 60
const HP_PER_VIG: int = 10
const DMG_PER_MIG: float = 1.5
const DEFAULT_BASE_ATTACK: float = 5.0
const METER_THRESHOLD: float = 100.0
const GAIN_BASE: float = 5.0
const GAIN_PER_SPD: float = 0.5
const START_METER_MAX: int = 30
const AMBUSH_METER: float = 30.0
const HIT_BASE: float = 70.0
const HIT_PER_REF: float = 3.0
const HIT_PER_SIZE_STEP: float = 4.0
const HIT_MIN: float = 10.0
const HIT_MAX: float = 95.0
const CRIT_BASE: float = 5.0
const CRIT_CAP: float = 40.0
const CRIT_MULT: float = 1.5
const DMG_ROLL_MIN: float = 0.85
const DMG_ROLL_SPAN: float = 0.30
const HIDE_K: float = 5.0
const BLEED_PCT: float = 0.01
const BLEED_TICKS: int = 6
const BLEED_MAX_STACKS: int = 3
const WROTH_TEMPER: float = 70.0
const BERSERK_TEMPER: float = 90.0
const WROTH_DMG: float = 0.10
const WROTH_DIS: int = 20
const FRAYED_STRESS: float = 60.0
const BREAKING_STRESS: float = 85.0
const FRAYED_NERVE: int = 3
const HUNGER_VIG_PENALTY_AT: float = 85.0
const HUNGER_VIG_MULT: float = 0.8
const OBEY_MIN: float = 15.0
const OBEY_MAX: float = 98.0
const TRIGGER_DIS_STEP: int = 35
const GRUDGE_DMG_PER: float = 10.0   # i / 10 percent
const GRUDGE_DMG_CAP: float = 10.0
const GRUDGE_OBEY_DIV: float = 5.0
const FEAR_NERVE_DIV: float = 20.0
const FEAR_NERVE_CAP: float = 5.0
const MASTERY_HIT_DIV: float = 20.0
const MASTERY_HIT_CAP: float = 5.0
const MASTERY_CRIT: float = 2.0
const PACK_BOND_MIN: int = 50
const PACK_DMG: float = 0.10
const FLINCH_MAX_CHANCE: float = 0.5
const NERVE_FLINCH_SCALE: float = 40.0
const SIGNIFICANT_HIT_FRAC: float = 0.20
const MAX_SIG_HITS: int = 3
const SCAR_MARK: float = 0.60
const SCAR_WOUND: float = 0.30
const MAIM_FATIGUE_AT: float = 60.0
const MAIM_FATIGUE_BONUS: float = 0.05
const HEAT_BASE: int = 25
const HEAT_PER_HIT: int = 1
const HEAT_PER_CRIT: int = 3
const MAX_TICKS: int = 600
const MAX_INTERVENTIONS: int = 3
const INTERVENTION_COOLDOWN: int = 3
const DEFAULT_RESOLVE: int = 3
const REFLECT_DAMAGE: int = 2
const OPENING_STRIKE_BONUS: float = 0.25
const GLASS_CRIT: float = 10.0
const REND_PEN: int = 2
const SCAR_LOCATIONS: PackedStringArray = ["eye", "jaw", "foreleg", "hindleg", "flank", "spine"]
const SEVERITIES: PackedStringArray = ["mark", "wound", "maim"]
const DEFAULT_PRESS: String = "order.press"
const DEFAULT_HOLD: String = "order.hold"
const DEFAULT_HOLD_BELOW: float = 0.5

var _reg: ContentRegistry
var _rng: RngStream
var _fx: EnclosureSim
var _fighters: Array[CombatFighter] = []
var _by_id: Dictionary = {}
var _events: Array[Dictionary] = []
var _tick: int = 0
var _heat: int = HEAT_BASE
var _arena: Dictionary = {}
var _resolve: int = DEFAULT_RESOLVE
var _used: int = 0
var _last_intervention: int = -1000
var _conceded: bool = false


static func run(reg: ContentRegistry, side_a: Array[CreatureData], side_b: Array[CreatureData],
		orders: Dictionary, rng: RngStream, arena: Dictionary = {}) -> Dictionary:
	var sim := CombatSim.new()
	return sim._run(reg, side_a, side_b, orders, rng, arena)


static func replay_hash(events: Array[Dictionary]) -> String:
	return JSON.stringify(events, "", true).sha256_text()


## HP formula exposed for tests and UI: 60 + 10 x VIG.
static func max_hp_for(vig: int) -> int:
	return HP_BASE + HP_PER_VIG * vig


static func hide_factor(hide_value: float) -> float:
	return 100.0 / (100.0 + HIDE_K * maxf(hide_value, 0.0))


# ---------- setup ----------

func _run(reg: ContentRegistry, side_a: Array[CreatureData], side_b: Array[CreatureData],
		orders: Dictionary, rng: RngStream, arena: Dictionary) -> Dictionary:
	_reg = reg
	_rng = rng
	_fx = EnclosureSim.new(reg)
	_arena = arena
	_heat = int(arena.get("heat", HEAT_BASE))
	_resolve = int(arena.get("resolve", DEFAULT_RESOLVE))
	var mem: Dictionary = arena.get("memories", {})
	for c: CreatureData in side_a:
		_add_fighter(c, "a", orders, mem)
	for c: CreatureData in side_b:
		_add_fighter(c, "b", orders, mem)
	var ambush: String = str(arena.get("ambush", ""))
	for f: CombatFighter in _fighters:
		f.meter = float(_rng.range_int(0, START_METER_MAX)) + f.ref / 2.0
		if f.id == ambush:
			f.meter += AMBUSH_METER
	_emit("bout_start", {"a": _ids("a"), "b": _ids("b"), "heat": _heat})
	_announce_memories()
	for f: CombatFighter in _fighters:
		_issue_order(f, f.opening_order, "opening")
	var schedule: Array = arena.get("interventions", [])
	var winner: String = ""
	while winner == "" and _tick < MAX_TICKS:
		_tick += 1
		for iv: Variant in schedule:
			var d: Dictionary = iv
			if int(d.get("tick", 0)) == _tick:
				_intervene(d)
		_tick_bleed()
		winner = _check_end()
		if winner != "":
			break
		_tick_actions()
		_tick_decay()
		winner = _check_end()
	if winner == "":
		winner = _decide_by_hp()
	var wounds: Array[Dictionary] = _roll_wounds()
	_emit("bout_end", {"winner": winner})
	var downed: Array[String] = []
	var hp: Dictionary = {}
	var bond_delta: Dictionary = {}
	for f: CombatFighter in _fighters:
		if f.downed:
			downed.append(f.id)
		hp[f.id] = f.hp
		bond_delta[f.id] = f.bond_delta
	return {"winner": winner, "events": _events, "ticks": _tick, "downed": downed, "hp": hp,
		"wounds": wounds, "heat": _heat, "resolve_left": _resolve, "bond_delta": bond_delta,
		"conceded": _conceded}


func _ids(side: String) -> Array[String]:
	var out: Array[String] = []
	for f: CombatFighter in _fighters:
		if f.side == side:
			out.append(f.id)
	return out


func _add_fighter(c: CreatureData, side: String, orders: Dictionary, mem: Dictionary) -> void:
	var f := CombatFighter.new()
	f.id = c.id
	f.side = side
	f.data = c
	f.temper = c.temper
	f.stress = c.stress
	f.fatigue = c.fatigue
	f.bond = c.keeper_bond
	var vig: float = float(_fx.effective_stat(c, "vig"))
	if c.hunger > HUNGER_VIG_PENALTY_AT:
		vig = floorf(vig * HUNGER_VIG_MULT)
	f.vig = int(vig)
	f.hp_max = max_hp_for(f.vig)
	f.hp = f.hp_max
	f.mig = _fx.effective_stat(c, "mig")
	f.spd = maxf(float(_fx.effective_stat(c, "spd")) - c.fatigue / 10.0, 0.0)
	f.ref = maxf(float(_fx.effective_stat(c, "ref")) - c.fatigue / 10.0, 0.0)
	f.hide = _fx.effective_stat(c, "hide")
	f.nerve = _fx.effective_stat(c, "nerve")
	if c.stress >= FRAYED_STRESS:
		f.nerve = maxi(f.nerve - FRAYED_NERVE, 0)
	f.dis = _fx.effective_stat(c, "dis")
	if c.temper >= WROTH_TEMPER:
		f.dis = maxi(f.dis - WROTH_DIS, 0)
	f.size_class = _size_class(c.size_su)
	var sp: Dictionary = _reg.get_entry("creature", c.species_id)
	f.base_attack = float(sp.get("base_attack", DEFAULT_BASE_ATTACK))
	f.first_hit_blocked = c.mutation_ids.has("mutation.ribcage_gate")
	f.first_attack_dodged = c.mutation_ids.has("mutation.spring_hocks")
	f.second_heart = c.mutation_ids.has("mutation.second_heart")
	f.opening_strike = c.mutation_ids.has("mutation.antler_crown")
	var my: Dictionary = orders.get(c.id, {})
	f.opening_order = str(my.get("opening", ""))
	var slots: int = 1 + int(f.dis / TRIGGER_DIS_STEP)
	var trig: Array = my.get("triggers", [])
	for t: Variant in trig:
		if f.triggers.size() >= slots:
			break
		f.triggers.append(t as Dictionary)
		f.fired.append(false)
	var ml: Array = mem.get(c.id, [])
	for m: Variant in ml:
		f.memories.append(m as Dictionary)
	_fighters.append(f)
	_by_id[f.id] = f


func _size_class(su: int) -> int:
	var n: int = 0
	var v: int = maxi(su, 1)
	while v > 1:
		v = v >> 1
		n += 1
	return n


func _announce_memories() -> void:
	for f: CombatFighter in _fighters:
		for e: CombatFighter in _fighters:
			if e.side == f.side:
				continue
			var g: int = int(f.data.grudges.get(e.id, 0))
			if g > 0:
				_emit("memory", {"actor": f.id, "target": e.id, "memory": "grudge", "intensity": g,
					"dmg_pct": int(_grudge_dmg(f, e) * 100.0), "obey_pen": int(_grudge_obey(f, e))})
			for m: Dictionary in f.memories:
				if str(m.get("subject", "")) == e.id:
					_emit("memory", {"actor": f.id, "target": e.id, "memory": str(m.get("type", "")),
						"intensity": int(m.get("intensity", 0)), "dmg_pct": 0, "obey_pen": 0})
		for p: CombatFighter in _fighters:
			if p != f and p.side == f.side and _pack_bonus(f, p) > 0.0:
				_emit("pack_bonus", {"actor": f.id, "target": p.id, "dmg_pct": int(PACK_DMG * 100.0)})


# ---------- memory modifiers ----------

func _grudgebearer(f: CombatFighter) -> float:
	return 2.0 if f.data.mutation_ids.has("mutation.grudgebearer") else 1.0


## Fractional damage bonus (0.10 = +10%).
func _grudge_dmg(f: CombatFighter, e: CombatFighter) -> float:
	var i: float = float(f.data.grudges.get(e.id, 0))
	return minf(i / GRUDGE_DMG_PER, GRUDGE_DMG_CAP) * _grudge_mult_scale(f) / 100.0


func _grudge_mult_scale(f: CombatFighter) -> float:
	return _grudgebearer(f)


func _grudge_obey(f: CombatFighter, e: CombatFighter) -> float:
	return float(f.data.grudges.get(e.id, 0)) / GRUDGE_OBEY_DIV * _grudgebearer(f)


func _pack_bonus(f: CombatFighter, p: CombatFighter) -> float:
	if int(f.data.bonds.get(p.id, 0)) >= PACK_BOND_MIN:
		return PACK_DMG
	return 0.0


func _memory_i(f: CombatFighter, type: String, subject: String) -> float:
	var best: float = 0.0
	for m: Dictionary in f.memories:
		if str(m.get("type", "")) == type and str(m.get("subject", "")) == subject:
			best = maxf(best, float(m.get("intensity", 0)))
	return best


# ---------- orders ----------

func _om(order_id: String, key: String, default_value: float = 0.0) -> float:
	return float(_reg.get_entry("order", order_id).get(key, default_value))


func _default_order(f: CombatFighter) -> String:
	return DEFAULT_PRESS if f.hp_frac() >= DEFAULT_HOLD_BELOW else DEFAULT_HOLD


func _obey_pct(f: CombatFighter, target: CombatFighter) -> float:
	var p: float = 30.0 + 0.6 * float(f.dis) + 0.1 * float(f.bond) - 0.25 * f.stress \
		- 0.2 * maxf(f.temper - 50.0, 0.0)
	if target != null:
		p -= _grudge_obey(f, target)
	if f.stress >= BREAKING_STRESS:
		p *= 0.5
	return clampf(p, OBEY_MIN, OBEY_MAX)


func _first_enemy(f: CombatFighter) -> CombatFighter:
	for e: CombatFighter in _fighters:
		if e.side != f.side and not e.downed:
			return e
	return null


func _issue_order(f: CombatFighter, order_id: String, reason: String) -> void:
	if order_id == "" or not _reg.has_entry("order", order_id):
		f.order = _default_order(f)
		return
	var tgt: CombatFighter = _first_enemy(f)
	var pct: float = _obey_pct(f, tgt)
	var obeyed: bool = false
	if f.auto_obey:
		obeyed = true
		f.auto_obey = false
	else:
		obeyed = _rng.chance(pct / 100.0)
	_emit("order", {"actor": f.id, "order": order_id, "reason": reason, "obeyed": obeyed,
		"obey_pct": int(pct)})
	if not obeyed:
		f.order = _default_order(f)
		return
	if order_id == "order.fury_release":
		if f.fury_used or f.temper < _om(order_id, "min_temper"):
			return
		f.fury_used = true
		f.temper = maxf(f.temper - _om(order_id, "temper_spent"), 0.0)
		f.fury_actions = int(_om(order_id, "fury_actions"))
		f.fury_ignore = int(_om(order_id, "fury_ignore"))
		return
	f.order = order_id
	f.stress = maxf(f.stress + _om(order_id, "stress_on_activate"), 0.0)


func _cond_true(f: CombatFighter, cond: String) -> bool:
	var e: CombatFighter = _first_enemy(f)
	match cond:
		"my_hp_lt_60":
			return f.hp_frac() < 0.6
		"my_hp_lt_30":
			return f.hp_frac() < 0.3
		"enemy_hp_lt_30":
			return e != null and e.hp_frac() < 0.3
		"took_crit":
			return f.took_crit
		"packmate_downed":
			for p: CombatFighter in _fighters:
				if p != f and p.side == f.side and p.downed:
					return true
			return false
		"heat_ge_70":
			return _heat >= 70
	return false


func _eval_triggers(f: CombatFighter) -> void:
	for i: int in f.triggers.size():
		if f.fired[i]:
			continue
		var t: Dictionary = f.triggers[i]
		if _cond_true(f, str(t.get("cond", ""))):
			f.fired[i] = true
			if str(t.get("cond", "")) == "took_crit":
				f.took_crit = false
			_issue_order(f, str(t.get("order", "")), "trigger")


func _pick_target(f: CombatFighter, order_id: String) -> CombatFighter:
	var best: CombatFighter = null
	var mode: String = str(_reg.get_entry("order", order_id).get("target", ""))
	for e: CombatFighter in _fighters:
		if e.side == f.side or e.downed or e.hauled > 0:
			continue
		if best == null:
			best = e
		elif mode == "weakest" and e.hp_frac() < best.hp_frac():
			best = e
		elif mode == "biggest" and e.mig > best.mig:
			best = e
	return best


# ---------- tick phases ----------

func _gain(f: CombatFighter) -> float:
	var bonus: float = _om(f.order, "gain")
	if f.order == "order.circle" and f.spd < _om(f.order, "slow_spd_threshold"):
		bonus *= _om(f.order, "slow_factor", 1.0)
	var spd: float = f.spd - (float(int(_om("order.maim", "cripple_spd"))) if f.cripple >= int(_om("order.maim", "cripple_stacks", 3.0)) else 0.0)
	var g: float = (GAIN_BASE + GAIN_PER_SPD * maxf(spd, 0.0)) * (1.0 + bonus) * (1.0 - f.fatigue / 200.0)
	if f.pinned > 0:
		g -= _om("order.pin", "pin_gain_loss")
	return maxf(g, 0.0)


func _tick_actions() -> void:
	var ready: Array[CombatFighter] = []
	for f: CombatFighter in _fighters:
		if f.is_active():
			f.meter += _gain(f)
			if f.meter >= METER_THRESHOLD:
				ready.append(f)
	if ready.size() > 1:
		var coin: Dictionary = {}
		for f: CombatFighter in ready:
			coin[f.id] = _rng.next_u32()
		ready.sort_custom(func(x: CombatFighter, y: CombatFighter) -> bool:
			if x.ref != y.ref:
				return x.ref > y.ref
			if x.temper != y.temper:
				return x.temper > y.temper
			return int(coin[x.id]) > int(coin[y.id]))
	for f: CombatFighter in ready:
		if not f.is_active():
			continue
		f.meter -= METER_THRESHOLD
		_act(f)
		if _check_end() != "":
			return


func _tick_bleed() -> void:
	for f: CombatFighter in _fighters:
		if f.bleed_ticks > 0 and not f.downed:
			var per: int = maxi(1, int(round(float(f.hp_max) * BLEED_PCT)))
			var mult: float = 0.5 if f.data.mutation_ids.has("mutation.tallow_blood") else 1.0
			var amt: int = maxi(1, int(round(float(per * f.bleed_stacks) * mult)))
			f.bleed_ticks -= 1
			_apply_damage(f, amt, "", "bleed")
			if f.bleed_ticks <= 0:
				f.bleed_stacks = 0


func _tick_decay() -> void:
	for f: CombatFighter in _fighters:
		if f.pinned > 0:
			f.pinned -= 1
		if f.hauled > 0:
			f.hauled -= 1


func _act(f: CombatFighter) -> void:
	var berserk: bool = f.temper >= BERSERK_TEMPER
	if f.fury_ignore > 0 or berserk:
		if f.fury_ignore > 0:
			f.fury_ignore -= 1
		f.order = DEFAULT_PRESS
	else:
		_eval_triggers(f)
	var target: CombatFighter = _pick_target(f, f.order)
	if target == null:
		return
	_attack(f, target)
	if f.goad_actions > 0:
		f.goad_actions -= 1
	if f.steady_actions > 0:
		f.steady_actions -= 1
		if f.steady_actions == 0:
			f.nerve = maxi(f.nerve - int(_iv("intervention.steady", "nerve")), 0)
	if f.fury_actions > 0:
		f.fury_actions -= 1
	if f.no_flinch > 0:
		f.no_flinch -= 1


func _attack(a: CombatFighter, d: CombatFighter) -> void:
	var o: String = a.order
	var d_o: String = d.order
	var finisher: bool = d.hp_frac() < _om(o, "finisher_hp", 2.0) and _om(o, "finisher_hp") > 0.0
	if d.first_attack_dodged:
		d.first_attack_dodged = false
		_emit("miss", {"actor": a.id, "target": d.id, "reason": "dodge", "hit_pct": 0})
		return
	# hit chance
	var circle_scale: float = 1.0
	if d_o == "order.circle" and d.spd < _om(d_o, "slow_spd_threshold"):
		circle_scale = _om(d_o, "slow_factor", 1.0)
	var mastery: float = minf(_memory_i(a, "mastery", d.id) / MASTERY_HIT_DIV, MASTERY_HIT_CAP)
	var size_mod: float = HIT_PER_SIZE_STEP * float(d.size_class - a.size_class)
	var hit_pct: float = clampf(HIT_BASE + HIT_PER_REF * (a.ref - d.ref) + size_mod + mastery \
		+ _om(o, "hit_mod") + _om(d_o, "enemy_hit_mod") * circle_scale, HIT_MIN, HIT_MAX)
	var auto_hit: bool = a.bait_ready
	var hit: bool = auto_hit or _rng.chance(hit_pct / 100.0)
	if not hit:
		_emit("miss", {"actor": a.id, "target": d.id, "reason": "miss", "hit_pct": int(round(hit_pct))})
		if d_o == "order.bait":
			d.bait_ready = true
		return
	var bait_bonus: float = 0.0
	if auto_hit:
		a.bait_ready = false
		bait_bonus = _om("order.bait", "bait_bonus")
	if d.first_hit_blocked:
		d.first_hit_blocked = false
		_emit("blocked", {"actor": a.id, "target": d.id, "reason": "ribcage_gate"})
		return
	# crit
	var no_crit: bool = finisher and _om(o, "no_crit") > 0.0
	var crit_pct: float = minf(CRIT_BASE + maxf(a.ref - d.ref, 0.0) + _om(o, "crit_mod") \
		+ (GLASS_CRIT if a.data.mutation_ids.has("mutation.glass_bones") else 0.0) \
		+ (MASTERY_CRIT if mastery > 0.0 else 0.0), CRIT_CAP)
	var crit: bool = false
	if not no_crit:
		crit = _rng.chance(crit_pct / 100.0)
	# damage
	var mult: float = 1.0 + _om(o, "dmg_dealt") + _om(d_o, "dmg_taken")
	if o == "order.circle" and a.spd < _om(o, "slow_spd_threshold"):
		mult = 1.0 + _om(o, "dmg_dealt") * _om(o, "slow_factor", 1.0) + _om(d_o, "dmg_taken")
	if finisher:
		mult += _om(o, "finisher_dmg")
	mult += bait_bonus
	if a.temper >= WROTH_TEMPER:
		mult += WROTH_DMG
	if a.fury_actions > 0:
		mult += _om("order.fury_release", "fury_dmg")
	if a.goad_actions > 0:
		mult += a.goad_dmg
	if a.opening_strike:
		a.opening_strike = false
		mult += OPENING_STRIKE_BONUS
	mult += _grudge_dmg(a, d)
	for p: CombatFighter in _fighters:
		if p != a and p.side == a.side and not p.downed:
			mult += _pack_bonus(a, p)
	mult = maxf(mult, 0.0)
	var roll: float = DMG_ROLL_MIN + DMG_ROLL_SPAN * _rng.next_float()
	var raw: float = (a.base_attack + DMG_PER_MIG * float(a.mig)) * mult * roll * (CRIT_MULT if crit else 1.0)
	var pen: int = REND_PEN if a.data.mutation_ids.has("mutation.rend_talons") else 0
	var dmg: int = maxi(1, int(round(raw * hide_factor(float(maxi(0, d.hide - pen))))))
	_emit("attack", {"actor": a.id, "target": d.id, "order": o, "hit_pct": int(round(hit_pct)),
		"crit": crit, "damage": dmg, "grudge_pct": int(_grudge_dmg(a, d) * 100.0)})
	_heat = mini(_heat + (HEAT_PER_CRIT if crit else HEAT_PER_HIT), 100)
	if crit:
		d.took_crit = true
	if crit or float(dmg) >= float(d.hp_max) * SIGNIFICANT_HIT_FRAC:
		d.sig_hits.append({"crit": crit})
	_apply_damage(d, dmg, a.id, "hit")
	# on-hit effects
	if a.data.mutation_ids.has("mutation.hooked_maw") and not d.downed:
		d.bleed_stacks = mini(d.bleed_stacks + 1, BLEED_MAX_STACKS)
		d.bleed_ticks = BLEED_TICKS
		_emit("bleed", {"actor": a.id, "target": d.id, "stacks": d.bleed_stacks})
	if o == "order.maim" and not d.downed:
		d.cripple += int(_om(o, "cripple_per_hit"))
		_emit("cripple", {"actor": a.id, "target": d.id, "stacks": d.cripple})
	if o == "order.pin" and not d.downed:
		d.pinned = int(_om(o, "pin_ticks"))
		_emit("pin", {"actor": a.id, "target": d.id, "ticks": d.pinned})
	if d.data.mutation_ids.has("mutation.bone_spurs") and not a.downed:
		_apply_damage(a, REFLECT_DAMAGE, d.id, "reflect")
	if finisher and o == "order.spare" and not d.downed \
			and d.hp_frac() <= _om(o, "yield_hp"):
		d.downed = true
		d.yielded = true
		_emit("yield", {"actor": d.id, "target": a.id})
	if not d.downed and d.hp > 0:
		_maybe_flinch(a, d)


func _maybe_flinch(a: CombatFighter, d: CombatFighter) -> void:
	var fear: float = _memory_i(d, "fear", a.id)
	if fear <= 0.0 or d.no_flinch > 0:
		return
	var nerve: float = float(d.nerve) - minf(fear / FEAR_NERVE_DIV, FEAR_NERVE_CAP)
	var chance: float = FLINCH_MAX_CHANCE * fear / 100.0 * clampf(1.0 - nerve / NERVE_FLINCH_SCALE, 0.0, 1.0)
	if _rng.chance(chance):
		d.meter -= GAIN_BASE + GAIN_PER_SPD * d.spd
		_emit("flinch", {"actor": d.id, "target": a.id})


func _apply_damage(t: CombatFighter, amount: int, src: String, kind: String) -> void:
	if t.downed:
		return
	var left: int = t.hp - amount
	if left <= 0 and t.second_heart:
		t.second_heart = false
		left = 1
		_emit("second_heart", {"actor": t.id})
	t.hp = maxi(left, 0)
	if kind != "hit":
		_emit(kind, {"actor": src, "target": t.id, "damage": amount, "hp": t.hp})
	if t.hp <= 0:
		t.downed = true
		_emit("downed", {"actor": t.id, "target": src})


func _check_end() -> String:
	var a_alive: int = 0
	var b_alive: int = 0
	for f: CombatFighter in _fighters:
		if not f.downed:
			if f.side == "a":
				a_alive += 1
			else:
				b_alive += 1
	if a_alive == 0 and b_alive == 0:
		return "draw"
	if a_alive == 0:
		return "b"
	if b_alive == 0:
		return "a"
	return ""


func _decide_by_hp() -> String:
	var a: float = 0.0
	var b: float = 0.0
	for f: CombatFighter in _fighters:
		if f.side == "a":
			a += float(f.hp)
		else:
			b += float(f.hp)
	if absf(a - b) < 0.5:
		return "draw"
	return "a" if a > b else "b"


# ---------- interventions (GDD 7.7) ----------

func _iv(id: String, key: String, default_value: float = 0.0) -> float:
	return float(_reg.get_entry("intervention", id).get(key, default_value))


func _deny(d: Dictionary, reason: String) -> void:
	_emit("intervention_denied", {"actor": str(d.get("target", "")), "intervention": str(d.get("type", "")), "reason": reason})


## Player interventions apply only to side "a". d = {tick, type, target}.
func _intervene(d: Dictionary) -> void:
	var type: String = str(d.get("type", ""))
	var id: String = "intervention.%s" % type
	var f: CombatFighter = _by_id.get(str(d.get("target", "")), null)
	if not _reg.has_entry("intervention", id):
		_deny(d, "unknown")
		return
	if id == "intervention.throw_the_cloth":
		_conceded = true
		for x: CombatFighter in _fighters:
			if x.side == "a" and not x.downed:
				x.downed = true
		_emit("intervention", {"actor": "", "intervention": type, "cost": 0})
		return
	if f == null or f.side != "a" or f.downed:
		_deny(d, "bad_target")
		return
	if _used >= MAX_INTERVENTIONS:
		_deny(d, "limit")
		return
	if _tick - _last_intervention < INTERVENTION_COOLDOWN:
		_deny(d, "cooldown")
		return
	var cost: int = int(_iv(id, "resolve"))
	if id == "intervention.whistle" and f.bond >= int(_iv(id, "kin_free_bond", 80.0)):
		cost = 0
	if cost > _resolve:
		_deny(d, "resolve")
		return
	_resolve -= cost
	_used += 1
	_last_intervention = _tick
	match id:
		"intervention.whistle":
			f.auto_obey = true
			f.no_flinch = int(_iv(id, "no_flinch_actions"))
		"intervention.goad":
			f.temper = minf(f.temper + _iv(id, "temper"), 100.0)
			f.goad_actions = int(_iv(id, "actions"))
			f.goad_dmg = _iv(id, "dmg")
			f.bond_delta += int(_iv(id, "bond_delta"))
		"intervention.steady":
			f.temper = maxf(f.temper + _iv(id, "temper"), 0.0)
			f.stress = maxf(f.stress + _iv(id, "stress"), 0.0)
			f.nerve += int(_iv(id, "nerve"))
			f.steady_actions = int(_iv(id, "actions"))
		"intervention.haul_back":
			f.hauled = int(_iv(id, "ticks"))
	_emit("intervention", {"actor": f.id, "intervention": type, "cost": cost})


# ---------- wounds (GDD 7.9; reported, never fatal) ----------

func _roll_wounds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: CombatFighter in _fighters:
		var n: int = mini(f.sig_hits.size(), MAX_SIG_HITS)
		for i: int in n:
			var loc: String = SCAR_LOCATIONS[_rng.range_int(0, SCAR_LOCATIONS.size() - 1)]
			var r: float = _rng.next_float()
			var maim_p: float = 1.0 - SCAR_MARK - SCAR_WOUND
			if f.fatigue > MAIM_FATIGUE_AT:
				maim_p += MAIM_FATIGUE_BONUS
			var sev: int = 0
			if r >= 1.0 - maim_p:
				sev = 2
			elif r >= SCAR_MARK:
				sev = 1
			if f.downed:
				sev = mini(sev + 1, 2)
			var scar_id: String = "scar.%s.%s" % [loc, SEVERITIES[sev]]
			out.append({"creature_id": f.id, "location": loc, "severity": SEVERITIES[sev], "scar_id": scar_id})
			_emit("wound", {"actor": f.id, "location": loc, "severity": SEVERITIES[sev], "scar_id": scar_id})
	return out


func _emit(type: String, fields: Dictionary) -> void:
	var e: Dictionary = {"tick": _tick, "type": type}
	e.merge(fields)
	_events.append(e)
