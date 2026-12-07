extends "res://tests/test_case.gd"
func _fresh() -> void:
	Profile.reset_for_tests("user://test_profile.dat")
	Settings.difficulty = 1; Settings.reduce_motion = false

func test_combo_chain_scales_and_caps_and_breaks() -> void:
	_fresh()
	var st := RunStats.new(); st.persist = false
	var f := Feel.new(Toasts.new(), st)
	assert_near(f.combo_mult(), 1.0, 0.0001, "no combo = x1")
	for i in 3: f.register_hit()
	assert_near(f.combo_mult(), 1.16, 0.0001, "third chained hit = +16%")
	for i in 20: f.register_hit()
	assert_near(f.combo_mult(), 1.4, 0.0001, "capped at +40%")
	check(st.get_run("max_combo") == 23.0, "best combo tracked")
	f.on_player_hurt(2.0, 10.0, 0.0)
	assert_near(f.combo_mult(), 1.0, 0.0001, "getting hurt breaks the chain")
	f.register_hit(); f.update(3.0, 1.0)
	check(f.combo == 0, "the chain times out after 2.2 s")

func test_hitstop_only_for_real_hits_and_respects_reduce_motion() -> void:
	_fresh()
	check(Feel.hitstop_for(1.0) == 0.0, "a nick does not freeze the game")
	check(Feel.hitstop_for(5.0) > 0.05 and Feel.hitstop_for(50.0) <= 0.09, "bigger hits freeze longer, capped")
	var f := Feel.new()
	f.request_hitstop(0.05)
	check(f.time_scale() < 0.5, "time slows during hit-stop")
	f.hitstop_until_ms = 0
	check(f.time_scale() == 1.0, "and returns to normal")
	Settings.reduce_motion = true; f.request_hitstop(0.05)
	check(f.time_scale() == 1.0, "reduce motion turns hit-stop off")
	Settings.reduce_motion = false

func test_hurt_vignette_heartbeat_and_decay() -> void:
	_fresh()
	var f := Feel.new()
	f.on_player_hurt(3.0, 10.0, 1.2)
	check(f.hurt_flash > 0.5 and absf(f.hurt_dir - 1.2) < 0.001, "a hit sets the vignette and its direction")
	f.update(1.0, 1.0)
	check(f.hurt_flash < 0.01, "the vignette fades")
	var beats := 0
	for i in 40: if f.update(0.1, 0.1): beats += 1
	check(beats >= 3, "low health beats about every second")
	var calm := 0
	for i in 40: if f.update(0.1, 0.9): calm += 1
	check(calm == 0, "no heartbeat when healthy")

func test_second_wind_and_perfect_dodge_on_a_real_player() -> void:
	_fresh()
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	var p: Critter = ps.player
	var f := Feel.new(Toasts.new(), RunStats.new())
	p.hp = 0.0
	check(f.try_second_wind(p) and p.hp > 0.0 and p.dodge_t > 0.5, "the first lethal hit is survived")
	p.hp = 0.0
	check(not f.try_second_wind(p), "only once per life")
	f.new_life(); Settings.difficulty = 2
	check(not f.try_second_wind(p), "not on Harsh")
	Settings.difficulty = 1
	p.stamina = 0.2; p.buff_t = 0.0
	check(f.on_perfect_dodge(p) and p.stamina > 0.4 and p.buff_t > 2.0, "perfect dodge refunds stamina and arms a double strike")
	check(not f.on_perfect_dodge(p), "but only once per dodge")

func test_status_icons_follow_the_body() -> void:
	_fresh()
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	var p: Critter = ps.player
	p.energy = 0.1; p.hp = p.hp_max * 0.2; p.buff_t = 2.0
	var ids: Array = Status.list(p, 4).map(func(s): return s["id"])
	check("hungry" in ids and "injured" in ids and "empowered" in ids and "combo" in ids, "hungry, injured, empowered and combo show")
	p.energy = 0.9; p.hp = p.hp_max; p.buff_t = 0.0
	check(Status.list(p, 0).filter(func(s): return s["id"] in ["hungry", "injured", "empowered"]).is_empty(), "and clear when they stop being true")

func test_achievements_unlock_once_and_pay_marks() -> void:
	_fresh()
	check(Achievements.DEFS.size() == 24, "24 achievements")
	var st := RunStats.new()
	st.add("kills", 1)
	var got: Array = Achievements.evaluate()
	check(got.size() == 1 and got[0]["id"] == "first_blood", "first blood on the first kill")
	check(Profile.marks() == 15, "an unlock pays 15 marks")
	check(Achievements.evaluate().is_empty(), "and never twice")
	st.add("kills", 9); st.peak("max_combo", 5)
	var ids: Array = Achievements.evaluate().map(func(d): return d["id"])
	check("hunter" in ids and "combo5" in ids, "later goals unlock when their counters pass")

func test_trials_are_three_distinct_and_seeded() -> void:
	_fresh()
	var a := Trials.pick(42); var b := Trials.pick(42); var c := Trials.pick(43)
	check(a.size() == 3 and a[0]["id"] == b[0]["id"] and a[1]["id"] == b[1]["id"], "the same seed gives the same trials")
	check(a[0]["id"] != a[1]["id"] and a[1]["id"] != a[2]["id"] and a[0]["id"] != a[2]["id"], "three different trials")
	var diff := false
	for i in 3: if a[i]["id"] != c[i]["id"]: diff = true
	check(diff, "another world gets other trials")
	var st := RunStats.new(); st.persist = false; st.add("kills", 5)
	check(Trials.progress({"stat": "kills", "goal": 10}, st) == 0.5, "progress is run counter over goal")

func test_marks_buy_perks_and_perks_apply() -> void:
	_fresh()
	check(not Meta.buy("hide"), "no marks, no perk")
	Profile.add_marks(100)
	check(Meta.buy("hide") and Profile.marks() == 75, "buying spends marks")
	check(not Meta.buy("hide"), "a perk is bought once")
	assert_near(Meta.hp_mult(), 1.1, 0.0001, "Thick Hide gives +10% health")
	assert_near(Meta.wind_heal(), 0.4, 0.0001, "second wind heals 40% by default")
	Profile.add_marks(-70); Meta.buy("breath")
	assert_near(Meta.wind_heal(), 0.4, 0.0001, "(not enough marks for Deep Breath)")
	Profile.add_marks(100); Meta.buy("breath")
	assert_near(Meta.wind_heal(), 0.6, 0.0001, "Deep Breath: 60%")

func test_bestiary_records_first_meetings_across_runs() -> void:
	_fresh()
	check(Bestiary.note("vole", 12), "a new kind is news")
	check(not Bestiary.note("vole", 30), "the second meeting is not")
	check(Bestiary.seen_count() == 1 and Bestiary.total() >= 20, "counts")
	var e: Array = Bestiary.entries()
	check(e[0]["seen"] and e[0]["year"] == 12 and e[1]["name"] == "???", "unmet kinds are hidden")

func test_difficulty_scales_damage_and_hunger() -> void:
	_fresh()
	Settings.difficulty = 0
	check(Difficulty.damage_taken() < 1.0 and Difficulty.hunger() < 1.0 and Difficulty.second_wind_allowed(), "Gentle is gentler")
	Settings.difficulty = 2
	check(Difficulty.damage_taken() > 1.0 and Difficulty.hunger() > 1.0 and not Difficulty.second_wind_allowed(), "Harsh bites and has no second wind")
	Difficulty.cycle(); check(Difficulty.name_of() == "Gentle", "cycling wraps")
	Settings.difficulty = 1

func test_world_events_start_run_fade_and_change_the_day() -> void:
	var we := WorldEvents.new(); var rng := RandomNumberGenerator.new(); rng.seed = 5
	we.next_in = 1.0
	var started := ""
	for i in 40: 
		var s := we.update(0.1, rng)
		if s != "": started = s
	check(started != "" and we.current == started, "an event starts after its quiet gap")
	check(we.darkness() >= 0.0 and we.speed_mult() > 0.0, "it has effects")
	we.t_left = 15.0; we.current = "eclipse"
	check(we.darkness() > 0.5, "an eclipse darkens the day")
	we.current = "storm"; we.t_left = 20.0
	check(we.speed_mult() < 1.0 and we.hunger_mult() > 1.0, "a storm slows and starves")
	we.current = "storm"; we.t_left = 0.05
	we.update(0.1, rng)
	check(we.current == "" and we.seen == 1 and we.next_in >= 90.0, "it ends and counts")

func test_toasts_dedupe_fade_and_expire() -> void:
	var t := Toasts.new()
	t.add("a"); t.add("a"); t.add("b", "gold")
	check(t.items.size() == 2, "the same text is not stacked")
	for i in 6: t.add("x%d" % i)
	check(t.items.size() == 4, "the queue is capped")
	check(Toasts.alpha({"t": 3.5, "ttl": 3.5}) < 0.2 and Toasts.alpha({"t": 2.0, "ttl": 3.5}) > 0.99, "fade in at the start, solid in the middle")
	t.update(10.0)
	check(t.items.is_empty(), "everything expires")

func test_daily_seed_is_a_pure_function_of_the_date() -> void:
	check(Daily.seed_for(2026, 12, 5) == Daily.seed_for(2026, 12, 5), "same date same seed")
	check(Daily.seed_for(2026, 12, 5) != Daily.seed_for(2026, 12, 6), "next day another world")
	check(Daily.label().begins_with("Daily 20"), "label shows the date")

func test_photo_names_and_perf_tier() -> void:
	check(Photo.file_name({"year": 2026, "month": 1, "day": 2, "hour": 3, "minute": 4, "second": 5}) == "ascendant_20260102_030405.png", "photo file name")
	var pt := PerfTier.new(); var asked := false
	for i in 12 * 60: if pt.sample(1.0 / 12.0) == 2: asked = true
	check(asked and pt.fps < 24.0, "12 fps for a minute asks for the lightest tier")
	Quality.set_tier(0)
	var pt2 := PerfTier.new(); var asked2 := false
	for i in 60 * 20: if pt2.sample(1.0 / 60.0) != 0: asked2 = true
	check(not asked2 and Quality.tier == 0, "a steady 60 fps never does")
	Settings.battery_saver = true; check(PerfTier.fps_cap() == 30, "battery saver caps at 30"); Settings.battery_saver = false
	check(PerfTier.fps_cap() == 0, "off means uncapped")
	Quality.set_tier(0)

func test_hall_navigation_buying_and_options() -> void:
	_fresh()
	var h := Hall.new()
	check(h.tab == 0, "opens on Trials")
	h.key(KEY_RIGHT); check(h.tab == 1 and h.rows().size() == 24, "achievements tab lists 24")
	h.key(KEY_RIGHT); check(h.tab == 2 and h.rows().size() == 5, "right arrow opens Perks")
	h.key(KEY_DOWN); check(h.sel == 1, "down selects the next row")
	check(h.activate().contains("Not enough"), "a perk you cannot afford says so")
	Profile.add_marks(50); h.sel = 0
	check(h.activate() == "Thick Hide bought", "buying a perk works")
	h.key(KEY_RIGHT); h.key(KEY_RIGHT); check(h.tab == 4, "Bestiary then Options")
	h.sel = 0; Settings.difficulty = 1; h.activate()
	check(Settings.difficulty == 2, "OK steps the difficulty")
	h.sel = 1; h.activate(); check(Settings.lefty, "left-handed toggles")
	h.sel = 5; h.activate(); check(Settings.battery_saver, "battery saver toggles"); h.activate()
	check(not Settings.battery_saver, "and back")
	var sv0 := Settings.sense_view; var sm0 := Settings.safe_mode
	h.sel = 6; h.activate(); check(Settings.sense_view != sv0 and h.option_value(6) == ("on" if Settings.sense_view else "off"), "the senses view option toggles (the N key, for phones)"); h.activate()
	check(Settings.sense_view == sv0, "and back")
	h.sel = 7; h.activate(); check(Settings.safe_mode != sm0 and h.option_value(7) == ("off" if Settings.safe_mode else "on"), "the full effects option toggles safe mode"); h.activate()
	check(Settings.safe_mode == sm0 and Hall.OPTIONS.size() == 8, "and back")
	Settings.difficulty = 1; Settings.lefty = false; PerfTier.apply_cap(); Settings.save_all()          # the option rows save as they change: leave the file as it was
	for i in 5: h.key(KEY_LEFT)
	check(h.tab == 4, "tabs wrap around")

func test_edge_markers_point_at_offscreen_things() -> void:
	var view := Vector2(1024, 576)
	check(Markers.edge(Vector2(100, 50), Vector2.ZERO, 1.0, view).is_empty(), "something on screen needs no arrow")
	var e := Markers.edge(Vector2(2000, 0), Vector2.ZERO, 1.0, view)
	check(not e.is_empty() and absf(e["pos"].x - (1024.0 - 36.0)) < 1.0 and absf(e["angle"]) < 0.01, "something far to the right sits on the right edge")
	var e2 := Markers.edge(Vector2(0, -3000), Vector2.ZERO, 1.0, view)
	check(absf(e2["pos"].y - 36.0) < 1.0, "far above sits on the top edge")

func test_an_arrow_never_sits_on_the_mate_box() -> void:
	var box := Rect2(326, 14, 520, 92)
	var top := Vector2(500, 36)
	var moved := Markers.clear_of(top, box)
	check(moved.x == top.x and moved.y > box.end.y, "a top-edge arrow over the box moves below it, same column")
	check(not box.grow(14.0).has_point(moved), "and is clear of the box")
	check(Markers.clear_of(Vector2(60, 300), box) == Vector2(60, 300), "an arrow elsewhere stays where it was")
	check(Markers.clear_of(top, Rect2()) == top, "no box, no change")
	var t := Touch.active; Touch.active = true
	var r := Hud.mate_panel_rect(1024.0)
	check(r.position.y < 20.0 and r.end.y < 120.0, "the phone box is a short strip at the top, so the arrow still has room below it")
	Touch.active = t

func test_the_action_prompt_slides_off_a_touch_button_it_would_cover() -> void:
	var r := Rect2(805.0, 405.0, 310.0, 24.0)          # as found in the 1024-wide phone view: centred over the player, across the "+" button
	var plus := [Vector2(984.0, 384.0), 58.0]
	var moved := AaaLayer.prompt_clear_of(r, [plus], 1920.0)
	check(not moved.intersects(Rect2(Vector2(984.0, 384.0) - Vector2(58.0, 58.0), Vector2(116.0, 116.0))), "the prompt no longer overlaps the button")
	check(moved.size == r.size and moved.position.x < r.position.x, "it slid left (the button is to its right) and kept its size")
	var left_button := AaaLayer.prompt_clear_of(r, [[Vector2(850.0, 384.0), 58.0]], 1920.0)
	check(left_button.position.x > r.position.x, "a button left of the prompt's middle pushes it right instead")
	check(AaaLayer.prompt_clear_of(r, [[Vector2(1500.0, 384.0), 58.0]], 1920.0) == r, "a button far away changes nothing")
	check(AaaLayer.prompt_clear_of(Rect2(-30.0, 405.0, 310.0, 24.0), [], 1920.0).position.x >= 4.0, "the prompt stays on screen")

func test_phone_toasts_start_above_the_hint_box_and_show_two() -> void:
	var desk := AaaLayer.toast_plan(720.0, false)
	check(desk == Vector2(524.0, 4.0), "desktop: unchanged (starts 196 above the bottom, four shown)")
	var ph := AaaLayer.toast_plan(576.0, true)
	var hint_top := 380.0          # the top of a three-line hint box at 1024 x 576 (measured in the staged screenshot)
	check(ph.x + 26.0 <= hint_top, "phone: the newest toast ends above a three-line hint box")
	check(int(ph.y) == 2, "phone: two toasts at most, so the stack stops short of the player")
	check(ph.x - 30.0 * (ph.y - 1.0) >= 576.0 * 0.5 + 28.0, "and the oldest shown toast is still below the player (screen centre plus a small body)")

func test_touch_tutorial_walks_the_first_steps() -> void:
	Settings.hints = true
	check(TouchTutorial.target({}, 5.0) == "stick", "first: the stick")
	check(TouchTutorial.target({"move": true}, 5.0) == "graze" or TouchTutorial.target({"move": true}, 5.0) == "strike", "then the next undone step")
	check(TouchTutorial.target({}, 700.0) == "", "nothing after ten minutes")
