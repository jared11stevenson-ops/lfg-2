extends "res://tests/test_case.gd"
func _play() -> PlayScene:
	Profile.reset_for_tests("user://test_profile.dat")
	Settings.difficulty = 1; Settings.reduce_motion = false; Settings.lefty = false; Settings.touch_scale = 1.0; Settings.touch_opacity = 1.0
	Touch.active = false
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	return ps

func test_play_scene_has_the_aaa_systems_wired() -> void:
	var ps := _play()
	check(ps.feel != null and ps.aaa != null and ps.world.has_meta("feel") and ps.world.has_meta("wevents"), "feel, layer and world hooks exist")
	check(ps.trials.size() == 3 and ps.hall.trials.size() == 3, "three trials for this world")

func test_real_hit_builds_combo_and_records_damage() -> void:
	var ps := _play()
	var p: Critter = ps.player
	var victim: Critter = null
	for c in ps.critters:
		if c != p and is_instance_valid(c) and c.targetable(): victim = c; break
	check(victim != null, "there is somebody to hit")
	if victim == null: return
	victim.hp = 1000.0; victim.hp_max = 1000.0
	victim.position = p.position + Vector2(20, 0); p.heading = 0.0
	p.cooldown = 0.0; p.windup = 0.0; p.stun = 0.0
	p._do_lunge()
	check(ps.feel.combo == 1 and ps.stats.get_run("damage_dealt") > 0.0, "a landed strike starts the chain and counts damage")
	var first := victim.hp
	p.cooldown = 0.0; p._do_lunge()
	check(ps.feel.combo == 2, "the second strike chains")
	check(ps.stats.get_run("max_combo") == 2.0, "best combo recorded")
	check(first > victim.hp, "and it hurt")

func test_a_lethal_hit_on_the_player_is_survived_once_and_scaled_by_difficulty() -> void:
	var ps := _play()
	var p: Critter = ps.player
	Settings.difficulty = 0
	p.hp = 1000.0; p.hp_max = 1000.0; p.dodge_t = 0.0
	p.take_hit(100.0, null, Vector2.ZERO)
	var gentle := 1000.0 - p.hp
	Settings.difficulty = 2
	p.hp = 1000.0; p.dodge_t = 0.0
	p.take_hit(100.0, null, Vector2.ZERO)
	var harsh := 1000.0 - p.hp
	check(harsh > gentle * 1.5, "Harsh hurts clearly more than Gentle")
	Settings.difficulty = 1
	p.hp = 1.0; p.dodge_t = 0.0
	p.take_hit(500.0, null, Vector2.ZERO)
	check(not p.is_queued_for_deletion() and p.hp > 0.0, "the first lethal hit is survived (second wind)")
	check(ps.feel.hurt_flash > 0.3 and ps.stats.get_run("damage_taken") > 0.0, "and it shows on the vignette and in the stats")

func test_a_hit_during_a_dodge_is_a_perfect_dodge() -> void:
	var ps := _play()
	var p: Critter = ps.player
	p.stamina = 1.0; p.dodge_t = 0.0
	check(p.dodge(), "dodge starts")
	var hp0 := p.hp
	p.take_hit(5.0, null, Vector2.ZERO)
	check(p.hp == hp0 and ps.stats.get_run("perfects") == 1.0, "the hit misses and counts as perfect")
	check(p.buff_t > 0.0, "the next strike is doubled")

func test_player_death_summary_and_marks() -> void:
	var ps := _play()
	ps.stats.add("kills", 2.0)
	var marks0 := Profile.marks()
	ps.feel.wind_used = true
	ps._player_died(null)
	check(ps.death_card.has("summary") and (ps.death_card["summary"] as Array).size() == 2, "the death card carries a two-line life summary")
	check(Profile.marks() == marks0 + 5 and ps.stats.get_run("deaths") == 1.0, "a finished life pays 5 marks")

func test_aaa_process_tracks_run_stats_and_fires_trials_and_achievements() -> void:
	var ps := _play()
	for i in 3: ps._aaa_process(0.5)
	check(ps.stats.get_run("run_seconds") > 1.0, "time alive is counted")
	ps.stats.add("kills", 1.0)
	ps._aaa_slow()
	check(Achievements.unlocked("first_blood") and ps.toasts.items.any(func(t): return str(t["text"]).begins_with("Achievement")), "an achievement unlocks with a toast")
	var t: Dictionary = ps.trials[0]
	ps.stats.add(str(t["stat"]), float(t["goal"]) + 1.0)
	var m0 := Profile.marks()
	ps._aaa_slow()
	check(ps.trials_done.has(str(t["id"])) and Profile.marks() >= m0 + int(t["reward"]), "a finished trial pays its marks")
	var n := ps.trials_done.size()
	ps._aaa_slow()
	check(ps.trials_done.size() == n, "and only once")

func test_seeing_a_new_kind_is_logged_once() -> void:
	var ps := _play()
	Critter.view_rect = Rect2(Vector2(-1e7, -1e7), Vector2(2e7, 2e7))
	var before := Bestiary.seen_count()
	ps._aaa_slow()
	var after := Bestiary.seen_count()
	check(after > before, "kinds in view enter the bestiary")
	ps._aaa_slow()
	check(Bestiary.seen_count() == after, "and are not counted twice")

func test_world_event_banner_and_effect_on_the_player() -> void:
	var ps := _play()
	ps.wevents.next_in = 0.0
	ps._aaa_process(0.1)
	check(ps.wevents.current != "" and not ps.banners.items.is_empty(), "an event starts with a banner")
	ps.wevents.current = "storm"; ps.wevents.t_left = 20.0
	var storm: float = ps.player.max_speed()
	ps.wevents.current = ""
	var calm: float = ps.player.max_speed()
	check(storm < calm, "a storm slows the player")

func test_keys_and_actions_open_the_hall_map_and_context() -> void:
	var ps := _play()
	ps.do_action("hall")
	check(ps.show_hall, "H opens the Hall"); ps.do_action("hall"); check(not ps.show_hall, "and closes it")
	var was := ps.show_minimap
	ps.do_action("map"); check(ps.show_minimap != was, "M toggles the minimap")
	var k := InputEventKey.new(); k.keycode = KEY_H; k.pressed = true
	ps._unhandled_key_input(k)
	check(ps.show_hall, "the H key opens the Hall")
	var d := InputEventKey.new(); d.keycode = KEY_RIGHT; d.pressed = true
	ps._unhandled_key_input(d)
	check(ps.hall.tab == 1, "arrows move between tabs while the Hall is open")
	var e := InputEventKey.new(); e.keycode = KEY_ENTER; e.pressed = true
	ps.hall.tab = 4; ps.hall.sel = 0; ps._unhandled_key_input(e)
	check(ps.toasts.items.any(func(t): return str(t["text"]).begins_with("Difficulty")), "Enter on an option changes it and says so")
	Settings.difficulty = 1

func test_touch_controls_lefty_size_act_and_hall_buttons() -> void:
	var ps := _play()
	Touch.active = true
	var tc := TouchControls.new(); tc.play = ps; tc._layout()
	var strike_x: float = tc.button_center("strike").x
	Settings.lefty = true; tc._layout()
	check(tc.button_center("strike").x < 300.0 and strike_x > 600.0, "left-handed mode mirrors the action buttons")
	Settings.lefty = false
	var r1: float = (tc.btns.filter(func(b): return b["id"] == "strike")[0] as Dictionary)["r"]
	Settings.touch_scale = 1.3; tc._layout()
	var r2: float = (tc.btns.filter(func(b): return b["id"] == "strike")[0] as Dictionary)["r"]
	check(r2 > r1 * 1.25, "button size follows the option")
	Settings.touch_scale = 1.0; tc._layout()
	var ids: Array = tc.btns.map(func(b): return b["id"])
	# WP3 phone strip: HALL, MAP and SNAP are MENU rows; ACT is the context button (EAT when there is nothing to do here)
	var rows: Array = tc.menu_rows().map(func(r): return r["id"])
	check("use" in ids and "menu" in ids and "hall" in rows and "map" in rows and "snap" in rows, "the context button, MENU, and HALL / MAP / SNAP rows exist")
	check((tc.use_label() == "EAT") == ps.aaa.context().is_empty(), "the context button says ACT's verb only when there is something to do")
	check(tc.button_center("stick").x == 150.0, "the spotlight can find the stick")
	ps.show_hall = true
	check(tc._panel_id() == "hall", "the Hall counts as a panel for the pad")
	Touch.active = false; tc.free()

func test_markers_and_context_on_a_live_world() -> void:
	var ps := _play()
	var mk := Markers.compute(ps)
	check(mk.size() <= 11, "the marker list is capped per kind")
	var ctx := ContextAction.pick(ps)
	check(ctx.is_empty() or ctx.has("id"), "context action is either empty or a real action")
