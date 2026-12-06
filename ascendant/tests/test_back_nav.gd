extends "res://tests/test_case.gd"
## Phone Back button / back swipe: rules (core/back_nav.gd), the title's step-back and the open-panel id.

func _act(over: Dictionary) -> String:
	var s := {"end": false, "title": false, "title_mode": "", "play": true, "death": false, "paused": false, "panel": "", "since_last": 99.0}
	s.merge(over, true)
	return BackNav.decide(s)

func test_back_in_a_run_pauses_resumes_and_closes_panels() -> void:
	check(_act({}) == "escape", "nothing open: back acts like the pause button")
	check(_act({"paused": true}) == "resume", "pause menu open: back resumes")
	check(_act({"panel": "journal"}) == "close_panel", "a panel open: back closes it")
	check(_act({"paused": true, "panel": "journal"}) == "resume", "pause menu wins over a panel behind it")
	check(_act({"death": true}) == "ignore", "the heir card is up: back does nothing (the choice must be made)")
	check(_act({"end": true}) == "ignore", "the end card is up: back does nothing")
	check(_act({"play": false}) == "ignore", "nothing loaded: back does nothing")

func test_back_on_the_title_steps_back_and_needs_two_presses_to_exit() -> void:
	check(_act({"title": true, "title_mode": "new"}) == "title_back", "a title sub-screen: back steps back")
	check(_act({"title": true, "title_mode": "settings"}) == "title_back", "settings: back steps back")
	check(_act({"title": true, "title_mode": "generating"}) == "ignore", "while the world is made: back does nothing")
	check(_act({"title": true, "title_mode": "title", "since_last": 99.0}) == "exit_hint", "first press on the title shows the hint")
	check(_act({"title": true, "title_mode": "title", "since_last": 1.0}) == "exit", "a second press within the window exits")
	check(_act({"title": true, "title_mode": "title", "since_last": BackNav.EXIT_WINDOW + 0.1}) == "exit_hint", "a late second press is a first press again")
	check(_act({"title": true, "title_mode": "title", "play": true}) == "exit_hint", "the live backdrop run behind the title does not count as a run")

func test_title_screen_steps_back_one_screen() -> void:
	var t := TitleScreen.new()
	tree_root.add_child(t)
	t._build_title()
	check(not t.go_back(), "the main title screen has nothing to step back to")
	for m in ["new", "settings", "load", "controls"]:
		t._build_title()
		match m:
			"new": t._build_new()
			"settings": t._build_settings()
			"load": t._build_load()
			"controls": t._build_controls()
		check(t.mode == m, "opened %s" % m)
		if m == "controls":
			t.rebind = "move_up"
			check(t.go_back() and t.mode == "controls" and t.rebind == "", "controls: back first cancels a key change")
		var stepped := t.go_back()
		check(stepped and (t.mode == "title" or (m == "controls" and t.mode == "settings")), "%s: back steps out (now %s)" % [m, t.mode])
	t.mode = "generating"
	check(not t.go_back(), "while generating there is nothing to step back to")
	t.queue_free()

func test_play_reports_the_open_panel() -> void:
	var ps := PlayScene.new()
	check(ps.open_panel_id() == "", "no panel open")
	for pr in [["show_hall", "hall"], ["show_journal", "journal"], ["show_diplo", "diplomacy"], ["show_blood", "bloodline"], ["show_people", "people"], ["show_oracle", "oracle"], ["show_help", "help"]]:
		ps.set(pr[0], true)
		check(ps.open_panel_id() == pr[1], "%s -> %s" % [pr[0], pr[1]])
		ps.set(pr[0], false)
	ps.free()
