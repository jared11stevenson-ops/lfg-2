extends TestCase

var reg: ContentRegistry

func _reg() -> ContentRegistry:
	if reg == null:
		reg = ContentRegistry.new()
		reg.load_dir("res://data")
	return reg

func _mk(cid: String, scale: float = 1.0, extra: Dictionary = {}) -> CreatureData:
	var c := CreatureData.new()
	c.id = cid
	c.species_id = "creature.ash_hound"
	c.size_su = 2
	var base: Dictionary = {"vig": 10, "mig": 10, "spd": 10, "ref": 10, "hide": 2, "nerve": 10, "dis": 50}
	for k: String in base:
		var v: int = int(base[k])
		if k in ["vig", "mig", "spd", "ref"]:
			v = int(round(float(v) * scale))
		c.stats[k] = int(extra.get(k, v))
	return c

func _a(c: CreatureData) -> Array[CreatureData]:
	var out: Array[CreatureData] = [c]
	return out

func _duel(seed_value: int, ca: CreatureData, cb: CreatureData, orders: Dictionary = {}, arena: Dictionary = {}) -> Dictionary:
	return CombatSim.run(_reg(), _a(ca), _a(cb), orders, RngStream.new(seed_value), arena)

func _count(events: Array, type: String) -> int:
	var n: int = 0
	for e: Variant in events:
		var d: Dictionary = e
		if str(d["type"]) == type:
			n += 1
	return n

func _winrate(a_scale: float, orders: Dictionary, bouts: int, tweak: Callable = Callable()) -> float:
	var wins: int = 0
	for s: int in bouts:
		var ca: CreatureData = _mk("a", a_scale)
		var cb: CreatureData = _mk("b")
		if tweak.is_valid():
			tweak.call(ca, cb)
		var r: Dictionary = _duel(s + 1, ca, cb, orders)
		if str(r["winner"]) == "a":
			wins += 1
	return float(wins) / float(bouts)

func test_hp_formula() -> void:
	assert_eq(CombatSim.max_hp_for(10), 160)
	var r: Dictionary = _duel(1, _mk("a"), _mk("b"))
	var first: Dictionary = (r["events"] as Array[Dictionary])[0]
	assert_eq(first["type"], "bout_start")

func test_hide_factor_formula() -> void:
	assert_true(absf(CombatSim.hide_factor(0.0) - 1.0) < 0.0001)
	assert_true(absf(CombatSim.hide_factor(4.0) - 100.0 / 120.0) < 0.0001)

func test_orders_data_has_eleven() -> void:
	assert_eq(_reg().ids("order").size(), 11)
	for id: String in _reg().ids("order"):
		assert_true(_reg().get_entry("order", id).has("name_key"))

func test_determinism_same_seed_same_hash() -> void:
	var o: Dictionary = {"a": {"opening": "order.press"}}
	var h1: String = CombatSim.replay_hash((_duel(42, _mk("a"), _mk("b"), o))["events"])
	var h2: String = CombatSim.replay_hash((_duel(42, _mk("a"), _mk("b"), o))["events"])
	assert_eq(h1, h2)

func test_different_seeds_differ() -> void:
	var hashes: Dictionary = {}
	for s: int in 10:
		hashes[CombatSim.replay_hash((_duel(s, _mk("a"), _mk("b")))["events"])] = true
	assert_true(hashes.size() >= 8, "seeds produce varied logs: %d" % hashes.size())

func test_stronger_creature_wins_majority() -> void:
	var rate: float = _winrate(1.5, {}, 200)
	assert_true(rate > 0.70, "strong win rate %f" % rate)

func test_even_matchup_is_balanced() -> void:
	var rate: float = _winrate(1.0, {}, 200)
	assert_true(rate > 0.30 and rate < 0.70, "even win rate %f" % rate)

func test_downed_never_dies() -> void:
	for s: int in 40:
		var ca: CreatureData = _mk("a", 2.0)
		var cb: CreatureData = _mk("b", 0.6)
		var r: Dictionary = _duel(s, ca, cb)
		assert_true(ca.alive and cb.alive, "alive flag untouched")
		assert_true((r["downed"] as Array[String]).has("b") or str(r["winner"]) != "a")
		for id: String in r["hp"]:
			assert_true(int((r["hp"] as Dictionary)[id]) >= 0)
		for e: Dictionary in (r["events"] as Array[Dictionary]):
			assert_true(str(e["type"]) != "death" and str(e["type"]) != "killed")

func test_hit_chance_bounds() -> void:
	var fast: CreatureData = _mk("a", 1.0, {"ref": 30})
	var slow: CreatureData = _mk("b", 1.0, {"ref": 3})
	var seen: Array[int] = []
	for s: int in 20:
		var r: Dictionary = _duel(s, fast, slow)
		for e: Dictionary in (r["events"] as Array[Dictionary]):
			if e.has("hit_pct"):
				seen.append(int(e["hit_pct"]))
		var r2: Dictionary = _duel(s, slow, fast)
		for e: Dictionary in (r2["events"] as Array[Dictionary]):
			if e.has("hit_pct"):
				seen.append(int(e["hit_pct"]))
	assert_true(seen.size() > 0)
	assert_true(seen.min() >= 10 and seen.max() <= 95, "bounds %d..%d" % [seen.min(), seen.max()])
	assert_eq(seen.max(), 95)
	assert_eq(seen.min(), 10)

func _avg_damage_to(hide_value: int) -> float:
	var total: int = 0
	var n: int = 0
	for s: int in 30:
		var r: Dictionary = _duel(s, _mk("a"), _mk("b", 1.0, {"hide": hide_value}))
		for e: Dictionary in (r["events"] as Array[Dictionary]):
			if str(e["type"]) == "attack" and str(e["actor"]) == "a" and not bool(e["crit"]):
				total += int(e["damage"])
				n += 1
	return float(total) / float(maxi(n, 1))

func test_hide_reduces_damage() -> void:
	var lo: float = _avg_damage_to(0)
	var hi: float = _avg_damage_to(12)
	assert_true(hi < lo * 0.75, "hide %f vs %f" % [hi, lo])

func test_orders_change_outcomes() -> void:
	var press: float = _winrate(1.0, {"a": {"opening": "order.press"}}, 100)
	var hold: float = _winrate(1.0, {"a": {"opening": "order.hold"}}, 100)
	assert_ne(press, hold)
	var h1: String = CombatSim.replay_hash(_duel(3, _mk("a"), _mk("b"), {"a": {"opening": "order.press"}})["events"])
	var h2: String = CombatSim.replay_hash(_duel(3, _mk("a"), _mk("b"), {"a": {"opening": "order.circle"}})["events"])
	assert_ne(h1, h2)

func test_disobedient_creature_balks() -> void:
	var c: CreatureData = _mk("a", 1.0, {"dis": 0})
	c.stress = 90.0
	var balks: int = 0
	for s: int in 30:
		var r: Dictionary = _duel(s, c, _mk("b"), {"a": {"opening": "order.cull"}})
		for e: Dictionary in (r["events"] as Array[Dictionary]):
			if str(e["type"]) == "order" and not bool(e["obeyed"]):
				balks += 1
	assert_true(balks > 5, "balks %d" % balks)

func test_grudge_effect_visible() -> void:
	var ca: CreatureData = _mk("a")
	ca.grudges["b"] = 100
	var r: Dictionary = _duel(5, ca, _mk("b"))
	var events: Array[Dictionary] = r["events"]
	var found_mem: bool = false
	var found_dmg: bool = false
	for e: Dictionary in events:
		if str(e["type"]) == "memory" and str(e["memory"]) == "grudge":
			found_mem = true
			assert_eq(int(e["dmg_pct"]), 10)
			assert_eq(int(e["obey_pen"]), 20)
		if str(e["type"]) == "attack" and str(e["actor"]) == "a":
			assert_eq(int(e["grudge_pct"]), 10)
			found_dmg = true
	assert_true(found_mem and found_dmg)

func test_grudge_raises_win_rate() -> void:
	var base: float = _winrate(1.0, {}, 200)
	var grudged: float = _winrate(1.0, {}, 200, func(ca: CreatureData, _cb: CreatureData) -> void:
		ca.grudges["b"] = 100)
	assert_true(grudged > base, "%f vs %f" % [grudged, base])

func test_grudgebearer_doubles_effect() -> void:
	var ca: CreatureData = _mk("a")
	ca.grudges["b"] = 100
	ca.mutation_ids.append("mutation.grudgebearer")
	var r: Dictionary = _duel(5, ca, _mk("b"))
	for e: Dictionary in (r["events"] as Array[Dictionary]):
		if str(e["type"]) == "memory":
			assert_eq(int(e["dmg_pct"]), 20)

func test_fear_memory_flinches() -> void:
	var cb: CreatureData = _mk("b", 1.0, {"nerve": 3})
	var arena: Dictionary = {"memories": {"b": [{"type": "fear", "subject": "a", "intensity": 100}]}}
	var flinches: int = 0
	for s: int in 20:
		var r: Dictionary = _duel(s, _mk("a"), cb, {}, arena)
		flinches += _count(r["events"], "flinch")
	assert_true(flinches > 0)

func test_event_log_well_formed() -> void:
	var r: Dictionary = _duel(9, _mk("a"), _mk("b"), {}, {"interventions": [{"tick": 2, "type": "goad", "target": "a"}]})
	var events: Array[Dictionary] = r["events"]
	var last_tick: int = 0
	for e: Dictionary in events:
		assert_true(e.has("tick") and e.has("type"))
		assert_true(int(e["tick"]) >= last_tick)
		last_tick = int(e["tick"])
		for k: Variant in e:
			var t: int = typeof(e[k])
			assert_true(t == TYPE_INT or t == TYPE_STRING or t == TYPE_FLOAT or t == TYPE_BOOL or t == TYPE_ARRAY, "type of %s" % str(k))
	assert_eq(str(events[events.size() - 1]["type"]), "bout_end")
	assert_eq(int(r["ticks"]), last_tick)

func test_rng_uses_only_passed_stream() -> void:
	var combat := RngStream.new(11)
	var other := RngStream.new(99)
	var snap: Dictionary = other.to_dict()
	CombatSim.run(_reg(), _a(_mk("a")), _a(_mk("b")), {}, combat)
	assert_eq(other.to_dict(), snap, "unrelated stream untouched")
	var c2 := RngStream.new(11)
	CombatSim.run(_reg(), _a(_mk("a")), _a(_mk("b")), {}, c2)
	assert_eq(combat.to_dict(), c2.to_dict(), "consumption is deterministic")

func test_inputs_not_mutated() -> void:
	var ca: CreatureData = _mk("a")
	ca.temper = 65.0
	var before: Dictionary = ca.to_dict()
	_duel(2, ca, _mk("b"), {}, {"interventions": [{"tick": 1, "type": "goad", "target": "a"}]})
	assert_eq(ca.to_dict(), before)

func test_fuzz_1000_bouts_terminate() -> void:
	var gen := RngStream.new(2024)
	var orders_list: Array[String] = _reg().ids("order")
	for i: int in 1000:
		var ca: CreatureData = _mk("a", 0.4 + gen.next_float() * 1.6)
		var cb: CreatureData = _mk("b", 0.4 + gen.next_float() * 1.6)
		ca.temper = gen.next_float() * 100.0
		cb.stress = gen.next_float() * 100.0
		ca.fatigue = gen.next_float() * 100.0
		cb.size_su = [1, 2, 4, 8][gen.range_int(0, 3)]
		if gen.chance(0.3):
			ca.mutation_ids.append("mutation.hooked_maw")
		var o: Dictionary = {"a": {"opening": orders_list[gen.range_int(0, orders_list.size() - 1)],
			"triggers": [{"cond": "my_hp_lt_30", "order": "order.hold"}]},
			"b": {"opening": orders_list[gen.range_int(0, orders_list.size() - 1)]}}
		var r: Dictionary = _duel(i, ca, cb, o)
		assert_true(int(r["ticks"]) <= CombatSim.MAX_TICKS)
		assert_true(["a", "b", "draw"].has(str(r["winner"])))
	assert_true(true)

func test_tick_cap_reached_without_damage_dealers() -> void:
	var ca: CreatureData = _mk("a", 1.0, {"mig": 0, "hide": 15, "vig": 30})
	var cb: CreatureData = _mk("b", 1.0, {"mig": 0, "hide": 15, "vig": 30})
	var r: Dictionary = _duel(1, ca, cb, {"a": {"opening": "order.hold"}, "b": {"opening": "order.hold"}})
	assert_true(int(r["ticks"]) <= CombatSim.MAX_TICKS)
	assert_true(["a", "b", "draw"].has(str(r["winner"])))

func _pair(seed_value: int, bond: int) -> Dictionary:
	var a1: CreatureData = _mk("a1")
	var a2: CreatureData = _mk("a2")
	a1.bonds["a2"] = bond
	a2.bonds["a1"] = bond
	var sa: Array[CreatureData] = [a1, a2]
	var sb: Array[CreatureData] = [_mk("b1"), _mk("b2")]
	return CombatSim.run(_reg(), sa, sb, {}, RngStream.new(seed_value))

func test_two_vs_two_runs_and_packmates_bonus() -> void:
	var r: Dictionary = _pair(3, 60)
	assert_true(["a", "b"].has(str(r["winner"])) or str(r["winner"]) == "draw")
	assert_true(_count(r["events"], "pack_bonus") >= 2)
	assert_eq(_count(_pair(3, 0)["events"], "pack_bonus"), 0)
	var bonded: int = 0
	for s: int in 100:
		if str(_pair(s, 60)["winner"]) == "a":
			bonded += 1
	var plain: int = 0
	for s: int in 100:
		if str(_pair(s, 0)["winner"]) == "a":
			plain += 1
	assert_true(bonded > plain, "%d vs %d" % [bonded, plain])

func test_intervention_whistle_costs_and_limits() -> void:
	var ivs: Array = [
		{"tick": 1, "type": "whistle", "target": "a"},
		{"tick": 2, "type": "whistle", "target": "a"},
		{"tick": 5, "type": "steady", "target": "a"},
		{"tick": 9, "type": "goad", "target": "a"},
		{"tick": 13, "type": "goad", "target": "a"}]
	var r: Dictionary = _duel(4, _mk("a"), _mk("b", 0.5), {}, {"interventions": ivs})
	var events: Array[Dictionary] = r["events"]
	var applied: int = _count(events, "intervention")
	var denied: int = _count(events, "intervention_denied")
	assert_true(applied <= CombatSim.MAX_INTERVENTIONS)
	assert_true(denied >= 1)
	assert_true(int(r["resolve_left"]) >= 0)

func test_intervention_cooldown_denied() -> void:
	var ivs: Array = [{"tick": 1, "type": "whistle", "target": "a"}, {"tick": 2, "type": "steady", "target": "a"}]
	var r: Dictionary = _duel(4, _mk("a"), _mk("b"), {}, {"interventions": ivs})
	var reasons: Array[String] = []
	for e: Dictionary in (r["events"] as Array[Dictionary]):
		if str(e["type"]) == "intervention_denied":
			reasons.append(str(e["reason"]))
	assert_true(reasons.has("cooldown"))

func test_whistle_free_at_kin_bond() -> void:
	var c: CreatureData = _mk("a")
	c.keeper_bond = 90
	var r: Dictionary = _duel(4, c, _mk("b"), {}, {"interventions": [{"tick": 1, "type": "whistle", "target": "a"}]})
	assert_eq(int(r["resolve_left"]), 3)

func test_goad_reports_bond_loss() -> void:
	var r: Dictionary = _duel(4, _mk("a"), _mk("b"), {}, {"interventions": [{"tick": 1, "type": "goad", "target": "a"}]})
	assert_eq(int((r["bond_delta"] as Dictionary)["a"]), -2)
	assert_eq(int(r["resolve_left"]), 2)

func test_throw_the_cloth_concedes() -> void:
	var r: Dictionary = _duel(4, _mk("a", 3.0), _mk("b", 0.5), {}, {"interventions": [{"tick": 3, "type": "throw_the_cloth", "target": "a"}]})
	assert_eq(str(r["winner"]), "b")
	assert_true(bool(r["conceded"]))

func test_second_heart_refuses_killing_blow() -> void:
	var seen: int = 0
	for s: int in 30:
		var cb: CreatureData = _mk("b", 0.5)
		cb.mutation_ids.append("mutation.second_heart")
		var r: Dictionary = _duel(s, _mk("a", 2.0), cb)
		seen += _count(r["events"], "second_heart")
	assert_true(seen > 0)

func test_wounds_reported_with_scar_ids_not_death() -> void:
	var total: int = 0
	for s: int in 20:
		var r: Dictionary = _duel(s, _mk("a", 1.5), _mk("b"))
		for w: Dictionary in (r["wounds"] as Array[Dictionary]):
			total += 1
			assert_true(str(w["scar_id"]).begins_with("scar."))
			assert_true(CombatSim.SCAR_LOCATIONS.has(str(w["location"])))
		assert_true((r["wounds"] as Array[Dictionary]).size() <= 6)
	assert_true(total > 0)

func test_spare_order_yields_instead_of_kill() -> void:
	var yields: int = 0
	for s: int in 40:
		var r: Dictionary = _duel(s, _mk("a", 1.5), _mk("b"), {"a": {"opening": "order.spare"}}, {})
		yields += _count(r["events"], "yield")
		if _count(r["events"], "yield") > 0:
			var hp: int = int((r["hp"] as Dictionary)["b"])
			assert_true(hp > 0, "yielded creature keeps HP")
	assert_true(yields > 0)

func test_trigger_orders_fire_once() -> void:
	var o: Dictionary = {"a": {"opening": "order.press", "triggers": [{"cond": "my_hp_lt_60", "order": "order.hold"}]}}
	var r: Dictionary = _duel(8, _mk("a", 0.8), _mk("b", 1.2), o)
	var trig: int = 0
	for e: Dictionary in (r["events"] as Array[Dictionary]):
		if str(e["type"]) == "order" and str(e["reason"]) == "trigger":
			trig += 1
	assert_true(trig <= 1)
