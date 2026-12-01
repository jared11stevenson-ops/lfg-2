extends "res://tests/test_case.gd"

func test_scopes_split_my_story_from_the_world() -> void:
	check(Journal.scope_of({"type": "era", "sp": 3, "text": "x"}, 3) == "me", "my people's age is mine")
	check(Journal.scope_of({"type": "era", "sp": 4, "text": "x"}, 3) == "", "another people's age is not")
	check(Journal.scope_of({"type": "space", "sp": 4, "text": "x"}, 3) == "world", "anyone's orbit is world news")
	check(Journal.scope_of({"type": "wonder", "sp": 4, "text": "x"}, 3) == "world", "anyone's wonder too")
	check(Journal.scope_of({"type": "space", "sp": 3, "text": "x"}, 3) == "me", "mine wins when it is mine")
	check(Journal.scope_of({"type": "harm", "sp": 3, "text": "x"}, 3) == "", "minor combat noise is skipped")

func test_visible_filters_and_life_events_show_in_my_story() -> void:
	var es := [{"tick": 1, "text": "a", "scope": "me"}, {"tick": 2, "text": "b", "scope": "world"}, {"tick": 3, "text": "c", "scope": "life"}]
	check(Journal.visible(es, "me").size() == 2, "my story = mine + my generations")
	check(Journal.visible(es, "world").size() == 1, "world = world")
	check(Journal.visible(es, "all").size() == 3, "all")
	check("died" in Journal.life("died", 2, "old age") or "Generation 2" in Journal.life("died", 2, "old age"), "life text names the generation")

func test_journal_action_is_bound_and_free() -> void:
	Keys.reset()
	check(Keys.action_for(KEY_J) == "journal", "J opens the journal")
	var seen := {}
	for a in Keys.ACTIONS:
		check(not seen.has(Keys.code(a[0])), "%s key unique" % a[0]); seen[Keys.code(a[0])] = true
