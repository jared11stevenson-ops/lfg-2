extends "res://tests/test_case.gd"
## Quality tiers: what each level changes and when PerfTier raises it.
func _reset() -> void:
	Quality.set_tier(0); Engine.max_fps = 0; Settings.battery_saver = false

func test_tier_tables_get_lighter_as_the_tier_rises() -> void:
	for arr in [Quality.NEAR_DIST2, Quality.NEAR_IV, Quality.FAR_IV, Quality.IDLE_IV, Quality.ROWS_CAP, Quality.PER_CAP, Quality.SEG_SCALE, Quality.RINGS, Quality.LAYER_SLOW, Quality.SIM_SHARE]:
		check(arr.size() == 3, "three tiers everywhere")
	check(Quality.NEAR_DIST2[0] > Quality.NEAR_DIST2[1] and Quality.NEAR_DIST2[1] > Quality.NEAR_DIST2[2], "fewer animals count as near")
	check(Quality.FAR_IV[0] < Quality.FAR_IV[1] and Quality.FAR_IV[1] < Quality.FAR_IV[2], "far animals redraw less often")
	check(Quality.IDLE_IV[0] < Quality.IDLE_IV[1] and Quality.IDLE_IV[1] < Quality.IDLE_IV[2], "idle animals redraw less often")
	for t in 3: check(Quality.FAR_IV[t] >= Quality.NEAR_IV[t] and Quality.IDLE_IV[t] >= Quality.FAR_IV[t] * 0.5, "idle is never faster than far by much (tier %d)" % t)
	check(Quality.ROWS_CAP[2] >= 3 and Quality.PER_CAP[2] >= 2 and Quality.RINGS[2] >= 2, "detail never drops below what the meshes need")
	check(Quality.ROWS_CAP[0] >= 5 and Quality.PER_CAP[0] >= 5 and Quality.SEG_SCALE[0] == 1.0 and Quality.RINGS[0] == 3, "tier 0 keeps the full art")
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

func test_art_detail_caps_apply_only_to_creature_art() -> void:
	_reset()
	var full_dome := Ink.Batch.new(); Ink.dome(full_dome, Vector2.ZERO, 10.0, 8.0, 0.0, Color.RED, 0.0, 20)
	var pts: Array = [Vector2(0, 0), Vector2(10, 4), Vector2(20, 0), Vector2(30, 6)]
	var full_smooth := Ink.smooth(pts, 4).size()
	var sp := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(20, 0)]); var ws := PackedFloat32Array([3.0, 4.0, 3.0])
	var full_strip := Ink.Batch.new(); Ink.strip(full_strip, sp, ws, Color.RED, 0.0, Color(0, 0, 0, 0), Callable(), 5)
	Quality.set_tier(2)
	var d2 := Ink.Batch.new(); Ink.dome(d2, Vector2.ZERO, 10.0, 8.0, 0.0, Color.RED, 0.0, 20)
	check(d2.pts.size() == full_dome.pts.size() and Ink.smooth(pts, 4).size() == full_smooth, "rocks, plants and structures are not touched by the tier")
	Ink.lod = true
	var d3 := Ink.Batch.new(); Ink.dome(d3, Vector2.ZERO, 10.0, 8.0, 0.0, Color.RED, 0.0, 20)
	check(d3.pts.size() < full_dome.pts.size() and d3.pts.size() >= 7, "a creature dome has fewer vertices at tier 2 (%d vs %d)" % [d3.pts.size(), full_dome.pts.size()])
	check(Ink.smooth(pts, 4).size() < full_smooth, "creature splines have fewer samples")
	var s3 := Ink.Batch.new(); Ink.strip(s3, sp, ws, Color.RED, 0.0, Color(0, 0, 0, 0), Callable(), 5)
	check(s3.pts.size() == 3 * 3 and full_strip.pts.size() == 3 * 5, "a creature strip has 3 rows instead of 5")
	Quality.set_tier(0)
	var d4 := Ink.Batch.new(); Ink.dome(d4, Vector2.ZERO, 10.0, 8.0, 0.0, Color.RED, 0.0, 20)
	check(d4.pts.size() == full_dome.pts.size(), "tier 0 draws the full art even for creatures")
	# frame cap by screen refresh rate (phones only)
	check(PerfTier.cap_for(120.0, false, 0, true) == 60, "a 120 Hz phone screen is held to 60 fps")
	check(PerfTier.cap_for(144.0, false, 0, true) == 72, "a 144 Hz one to 72")
	check(PerfTier.cap_for(90.0, false, 0, true) == 0 and PerfTier.cap_for(60.0, false, 0, true) == 0, "90 and 60 Hz screens are left to vsync (half of 90 would be choppy)")
	check(PerfTier.cap_for(-1.0, false, 0, true) == 0 and PerfTier.cap_for(0.0, false, 0, true) == 0, "an unknown refresh rate means no cap")
	check(PerfTier.cap_for(240.0, false, 0, false) == 0 and PerfTier.cap_for(120.0, false, 0, false) == 0, "desktops are never capped by refresh rate")
	check(PerfTier.cap_for(120.0, true, 0, true) == 30 and PerfTier.cap_for(120.0, false, 1, true) == 30 and PerfTier.cap_for(60.0, false, 2, false) == 30, "battery saver and the lighter tiers still cap at 30 everywhere")
	Ink.lod = false; _reset()

func test_the_drawing_tier_is_remembered_and_recovers_after_good_sessions() -> void:
	var s0 := Settings.perf_start; var g0 := Settings.perf_good
	Settings.perf_start = 0; Settings.perf_good = 0
	check(PerfTier.start_tier(0, 0) == 0 and PerfTier.start_tier(2, 0) == 2 and PerfTier.start_tier(1, 2) == 2 and PerfTier.start_tier(9, 0) == 2 and PerfTier.start_tier(-3, 1) == 1, "a run starts at the saved tier, never below one already in force, clamped to 0-2")
	PerfTier.note_raised(1)
	check(Settings.perf_start == 1 and Settings.perf_good == 0, "a raise to tier 1 is remembered")
	PerfTier.note_raised(2); PerfTier.note_raised(1)
	check(Settings.perf_start == 2, "the saved tier only goes up when raised (2 stays 2)")
	Settings.perf_good = 2
	PerfTier.note_raised(2)
	check(Settings.perf_good == 0, "a raise restarts the count of good sessions")
	var changed := true
	for i in 2: changed = PerfTier.note_good_session() and changed
	check(Settings.perf_start == 2 and Settings.perf_good == 2, "two good sessions are not enough")
	PerfTier.note_good_session()
	check(Settings.perf_start == 1 and Settings.perf_good == 0, "the third lowers the saved tier by one (the next run tries one tier better)")
	for i in 3: PerfTier.note_good_session()
	check(Settings.perf_start == 0, "three more lower it to full")
	check(PerfTier.note_good_session() == false and Settings.perf_start == 0 and Settings.perf_good == 0, "at full quality there is nothing to count and nothing to save")
	Settings.perf_start = s0; Settings.perf_good = g0

func test_the_saved_tier_survives_a_settings_save_and_load() -> void:
	var s0 := Settings.perf_start; var g0 := Settings.perf_good
	Settings.perf_start = 2; Settings.perf_good = 1; Settings.save_all()
	Settings.perf_start = 0; Settings.perf_good = 0; Settings.load_all()
	check(Settings.perf_start == 2 and Settings.perf_good == 1, "both numbers come back after a save and a load")
	Settings.perf_start = s0; Settings.perf_good = g0; Settings.save_all()

