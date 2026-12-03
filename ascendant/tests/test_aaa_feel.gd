extends "res://tests/test_case.gd"
func test_impact_scales_with_the_hit_and_ignores_bystanders() -> void:
	check(Impact.shake(5.0, 20.0, false, false) == 0.0, "fights the player is not in do not shake the screen")
	var small := Impact.shake(1.0, 30.0, false, true); var big := Impact.shake(15.0, 30.0, false, true)
	check(big > small and small > 0.0, "a bigger hit shakes harder (%.1f vs %.1f)" % [big, small])
	check(Impact.shake(8.0, 20.0, true, true) > Impact.shake(8.0, 20.0, false, true), "being hit shakes more than hitting")
	check(Impact.shake(999.0, 1.0, true, true) <= Impact.MAX_SHAKE, "shake is capped")
	check(Impact.sparks(0.5) >= 3 and Impact.sparks(99.0) <= 16 and Impact.sparks(8.0) > Impact.sparks(1.0), "sparks scale with damage and are capped")
	var s := 10.0
	for i in 40: s = Impact.decay(s, 0.05)
	check(s == 0.0, "shake dies away within two seconds")
func test_day_night_grade() -> void:
	check(Grading.daylight(0.25) > 0.95 and Grading.night(0.75) > 0.95, "noon is bright and midnight is dark")
	check(Grading.params(0.75, 0)["dark"] > Grading.params(0.25, 0)["dark"] + 0.3, "night darkens the view")
	check(Grading.params(0.25, 3)["sat"] < Grading.params(0.25, 1)["sat"], "frost drains colour, bloom enriches it")
	var warm: Color = Grading.params(0.02, 1)["tint"]; var noon: Color = Grading.params(0.25, 1)["tint"]
	check(warm.r / warm.b > noon.r / noon.b, "sunrise is warmer than noon")
	check(Grading.params(0.75, 2, 0.0)["dark"] == 0.0, "strength 0 turns the grade off")
	var names := {}
	for i in 20: names[Grading.phase_name(i / 20.0)] = true
	check(names.size() >= 4, "the day has named parts: %s" % str(names.keys()))
func test_atmosphere_follows_season_and_hour() -> void:
	check(Atmosphere.mode_for(3, 0.25) == "snow" and Atmosphere.mode_for(3, 0.75) == "snow", "frost brings snow day and night")
	check(Atmosphere.mode_for(2, 0.25) == "leaves", "harvest days drop leaves")
	check(Atmosphere.mode_for(1, 0.75) == "fireflies" and Atmosphere.mode_for(0, 0.75) == "fireflies", "warm nights have fireflies")
	check(Atmosphere.mode_for(1, 0.25) == "pollen", "warm days drift with pollen")
func test_a_hit_in_the_real_scene_shakes_and_throws_sparks() -> void:
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 60)
	var other: Critter = null
	for c in ps.critters:
		if c != ps.player and is_instance_valid(c): other = c; break
	check(other != null, "there is something to fight")
	if other != null:
		other.take_hit(6.0, ps.player, Vector2.ZERO)
		check(ps.shake_amt > 0.0, "the player hitting something shakes the camera (%.1f)" % ps.shake_amt)
		check(ps.world.fx.sparks.size() >= 3, "and throws sparks (%d)" % ps.world.fx.sparks.size())
		ps.shake_amt = 0.0
		var a: Critter = null; var b: Critter = null
		for c in ps.critters:
			if c != ps.player and is_instance_valid(c):
				if a == null: a = c
				elif b == null: b = c
		if a != null and b != null: a.take_hit(6.0, b, Vector2.ZERO); check(ps.shake_amt == 0.0, "a fight between others does not")
	ps.queue_free()
func test_slow_machine_guard_drops_to_lite_but_not_during_warmup() -> void:
	var u := Umwelt.new()
	for i in 100: u._guard(0.2)
	check(not u.lite, "the slow first seconds do not trip the guard")
	u.t = 20.0
	for i in 20: u._guard(0.2)
	check(not u.lite, "four slow seconds are not enough")
	for i in 20: u._guard(0.2)
	check(u.lite and u.guard_note != "", "sustained slowness switches to the lite look and says so")
	var v := Umwelt.new(); v.t = 20.0
	for i in 400: v._guard(0.016 if i % 7 else 0.2)
	check(not v.lite, "occasional hitches do not trip it")
	u.free(); v.free()
