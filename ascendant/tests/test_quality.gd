extends "res://tests/test_case.gd"
## Quality tiers: what each level changes and when PerfTier raises it.
func _reset() -> void:
	Quality.set_tier(0); Engine.max_fps = 0; Settings.battery_saver = false

func test_tier_tables_get_lighter_as_the_tier_rises() -> void:
	check(Quality.FAR_STRIDE.size() == 3 and Quality.NEAR_DIST2.size() == 3 and Quality.LAYER_SLOW.size() == 3 and Quality.SIM_SHARE.size() == 3, "three tiers everywhere")
	check(Quality.NEAR_DIST2[0] > Quality.NEAR_DIST2[1] and Quality.NEAR_DIST2[1] > Quality.NEAR_DIST2[2], "fewer animals count as near")
	check(Quality.LAYER_SLOW[0] < Quality.LAYER_SLOW[1] and Quality.LAYER_SLOW[1] < Quality.LAYER_SLOW[2], "plants and structures redraw less often")
	check(Quality.SIM_SHARE[0] == 1.0 and Quality.SIM_SHARE[2] < Quality.SIM_SHARE[1], "the simulation slice shrinks")
	Quality.set_tier(9); check(Quality.tier == 2, "tiers clamp high")
	Quality.set_tier(-3); check(Quality.tier == 0, "and low")
	_reset()

func test_tier_one_caps_the_frame_rate_and_tier_zero_does_not() -> void:
	_reset()
	check(PerfTier.fps_cap() == 0 and Engine.max_fps == 0, "tier 0 is uncapped")
	Quality.set_tier(1)
	check(PerfTier.fps_cap() == 30 and Engine.max_fps == 30, "tier 1 caps at 30 fps so the pacing stays even")
	_reset()
	check(Engine.max_fps == 0, "going back lifts the cap")

func test_a_steady_35_fps_raises_tier_one_once() -> void:
	_reset()
	var pt := PerfTier.new(); var raised: Array = []
	for i in 35 * 20:
		var r := pt.sample(1.0 / 35.0)
		if r != 0: raised.append(r)
	check(raised == [1] and Quality.tier == 1, "35 fps for 20 s raises tier 1 once and never tier 2 (got %s)" % str(raised))
	_reset()

func test_a_slow_phone_goes_to_the_lightest_tier_and_a_fast_one_stays_put() -> void:
	_reset()
	var pt := PerfTier.new(); var got := 0
	for i in 15 * 20: got = maxi(got, pt.sample(1.0 / 15.0))
	check(got == 2 and Quality.tier == 2, "15 fps for 20 s reaches tier 2")
	_reset()
	var fast := PerfTier.new(); var any := 0
	for i in 60 * 30: any += fast.sample(1.0 / 60.0)
	check(any == 0 and Quality.tier == 0, "60 fps for 30 s changes nothing")
	var locked := PerfTier.new(); locked.locked = true; any = 0
	for i in 10 * 30: any += locked.sample(1.0 / 10.0)
	check(any == 0 and Quality.tier == 0, "a locked sampler never changes the tier")
	_reset()

func test_short_dips_do_not_raise_the_tier() -> void:
	_reset()
	var pt := PerfTier.new(); var any := 0
	for rep in 6:
		for i in 5 * 20: any += pt.sample(1.0 / 20.0)        # 5 s at 20 fps...
		for i in 6 * 60: any += pt.sample(1.0 / 60.0)        # ...then 6 s at 60 fps
	check(any == 0 and Quality.tier == 0, "five-second dips that recover are ignored")
	_reset()

func test_the_simulation_slice_follows_the_tier() -> void:
	_reset()
	var ps := PlayScene.new()
	ps.backdrop = false; ps.speed_idx = 0
	check(ps.sim_slice_usec() == PlayScene.SIM_SLICE_USEC, "tier 0: the full slice")
	Quality.set_tier(2)
	check(ps.sim_slice_usec() == int(PlayScene.SIM_SLICE_USEC * Quality.SIM_SHARE[2]), "tier 2: a smaller slice")
	ps.backdrop = true; check(ps.sim_slice_usec() == PlayScene.SIM_SLICE_USEC, "the title backdrop keeps its own slice")
	ps.free(); _reset()
