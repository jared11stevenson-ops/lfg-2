extends "res://tests/test_case.gd"
## BLOODLINE life loop (game/ascent.gd life mode inside the normal play scene): nemesis on death, heir inherits mutations, council modifiers consumed.

func _play() -> PlayScene:
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "stoat", 40)
	ps.start_ascent("stoat", true)
	return ps

func _foe(ps: PlayScene) -> Critter:
	for c in ps.critters:
		if is_instance_valid(c) and c != ps.player and c.sp != ps.player.sp and not Genome.aquatic_bp(c.bp): return c
	return null

func test_inherit_is_two_most_stacked_at_half() -> void:
	var inh := Ascent.inherit_from({"venom": 3, "thorns": 2, "nose": 1})
	assert_eq(inh.size(), 2, "two mutations pass on")
	assert_eq(int(inh.get("venom", 0)), 2, "3 stacks -> 2"); assert_eq(int(inh.get("thorns", 0)), 1, "2 stacks -> 1")
	assert_eq(Ascent.inherit_from({}).size(), 0, "nothing to inherit")

func test_pair_weight_paces_evolutions() -> void:
	var tr := Mutations.traits_of({"carniv": 0.5})
	check(Mutations.pair_weight("thorns", tr, {"venom": 1}) > Mutations.weight("thorns", tr) * 2.5, "the missing half of a started pair is favoured")
	assert_eq(Mutations.pair_weight("thorns", tr, {}), Mutations.weight("thorns", tr), "no pair started: plain weight")

func test_life_mode_death_names_a_nemesis_and_heir_inherits() -> void:
	if tree_root == null: check(true); return
	var ps := _play()
	var asc := ps.ascent
	check(asc != null and asc.life_mode, "the normal game runs a life loop")
	asc.owned = {"venom": 3, "thorns": 2, "nose": 1}
	var k := _foe(ps)
	check(k != null, "a foe of another species exists")
	if k == null: ps.queue_free(); return
	var heir: Critter = ps._make_critter(ps.player.genome.duplicate(), ps.player.bp, ps.player.sp, ps.player.position, 0.4)
	heir.bloodline = ps.bloodline_id
	var ended: Array = []
	asc.life_ended.connect(func(info): ended.append(info))
	ps._player_died(k)
	assert_eq(ended.size(), 1, "life_ended emitted once")
	if not ended.is_empty():
		assert_eq(str(ended[0]["cause"]), "killed", "cause")
		assert_eq(int((ended[0]["killer"] as Dictionary).get("critter_id", -1)), k.id, "killer recorded")
	check(not ps.death_card.is_empty(), "the normal death card follows in life mode")
	check(ps.death_card.has("nemesis"), "the killer became a named nemesis on the card")
	check(not ps.nemesis.reg.by_critter(k.id).is_empty(), "nemesis registry has the killer")
	check((ps.death_card.get("inherit", []) as Array).size() == 2, "the card lists the inherited mutations")
	var rows: Array = ps.death_card.get("heirs", [])
	if not rows.is_empty(): check(str(rows[0]["note"]).find("inherits") >= 0, "heir row shows the inheritance")
	ps.resolve_death(0)
	check(ps.player == heir or rows.is_empty(), "the heir took over")
	assert_eq(int(asc.owned.get("venom", 0)), 2, "heir starts with Venom Spit x2")
	assert_eq(int(asc.owned.get("thorns", 0)), 1, "heir starts with Thorn Fur x1")
	check(not asc.owned.has("nose"), "the third mutation is lost")
	check(asc.t == 0.0 and asc.level == 1 and not asc.over, "a fresh life clock")
	ps.queue_free()

func test_life_damage_curve_and_menu_in_a_life() -> void:
	check(is_equal_approx(Ascent.life_dmg_mult(0.0), Ascent.LIFE_DMG_EARLY), "a young life takes the early share of damage")
	check(Ascent.life_dmg_mult(120.0) > Ascent.life_dmg_mult(30.0) and Ascent.life_dmg_mult(400.0) <= Ascent.LIFE_DMG_LATE + 0.001, "damage taken rises with age, capped")
	if tree_root == null: return
	var ps := _play()
	var asc: Ascent = ps.ascent
	var hud := AscentHud.new(); hud.asc = asc          # (the run HUD is built in _ready; a unit test checks its layout rules directly)
	check(not hud.pause_shown(), "a life uses the phone MENU, not the run's own pause button")
	check(hud.menu_pad() != Vector2.ZERO, "the run bars keep clear of the MENU button")
	hud.free()
	var menu_btn := {}
	if ps.touch != null:
		for b in ps.touch.btns: if b["id"] == "menu": menu_btn = b
	if not menu_btn.is_empty(): check(ps.touch._visible_btn(menu_btn) or ps.touch._modal_open(), "MENU is visible in a life")
	ps.queue_free()

func test_council_modifiers_change_and_are_consumed() -> void:
	if tree_root == null: check(true); return
	var ps := _play()
	var asc := ps.ascent
	var civ := {"sp": ps.player.sp, "collapsed": -1, "era": 99, "id": 9999}
	ps.sim.civs.append(civ)
	ps.sim.player_sp = ps.player.sp
	var lm := Council.life_modifiers_of(civ)
	lm["food"] = -0.5; lm["raiders"] = 2; lm["heir_vigor"] = 0.2; lm["helpers"] = 1; lm["shelter"] = 1
	var hp0 := ps.player.hp_max
	asc._apply_life_mods()
	assert_near(asc.food_mult, 0.5, 0.001, "food -50%")
	assert_eq(asc.raid_pending, 2, "two raiders queued")
	assert_eq(asc.helpers, 1, "one kin helper")
	check(not asc.den.is_empty(), "a safe den")
	assert_near(ps.player.hp_max, hp0 * 1.2, 0.01, "heir vigour +20% health")
	check(Council.life_modifiers(ps.sim).is_empty(), "consumed: the next life will not feel them again")
	ps.sim.civs.erase(civ)
	ps.queue_free()

func test_a_line_always_has_an_heir_in_life_mode() -> void:
	if tree_root == null: check(true); return
	var ps := _play()
	for c in ps.critters: if is_instance_valid(c) and c != ps.player: c.bloodline = -5          # no young of the line
	ps.ascent.owned = {"fangs": 2}
	ps._player_died(null)
	var rows: Array = ps.death_card.get("heirs", [])
	check(rows.size() >= 1, "kin young are offered as heirs (%d)" % rows.size())
	var gen0 := ps.generation
	ps.resolve_death(0)
	assert_eq(ps.generation, gen0 + 1, "the line continues (generation +1)")
	assert_eq(int(ps.ascent.owned.get("fangs", 0)), 1, "and the heir inherits")
	ps.queue_free()
