extends "res://tests/test_case.gd"
## Rebindable controls.

func before_each_reset() -> void:
	Keys.reset()

func test_defaults_are_unique_and_complete() -> void:
	Keys.reset()
	var seen := {}
	for a in Keys.ACTIONS:
		check(not seen.has(a[2]), "%s default key is not shared" % a[0])
		seen[a[2]] = a[0]
		check(Keys.code(a[0]) == int(a[2]) and Keys.action_for(int(a[2])) == a[0], "%s maps both ways" % a[0])
	check(Keys.action_for(KEY_ESCAPE) == "" and Keys.action_for(KEY_1) == "", "Esc and the number keys are not rebindable actions")

func test_rebinding_swaps_instead_of_duplicating_and_persists() -> void:
	Keys.reset()
	var swapped := Keys.set_key("strike", KEY_Y)
	check(swapped == "" and Keys.code("strike") == KEY_Y and Keys.action_for(KEY_SPACE) == "", "a free key just binds")
	swapped = Keys.set_key("mate", KEY_Q)          # Q is the special move
	check(swapped == "ability" and Keys.code("mate") == KEY_Q and Keys.code("ability") == KEY_R, "taking a used key swaps the two")
	var seen := {}
	var dup := false
	for a in Keys.ACTIONS:
		if seen.has(Keys.code(a[0])): dup = true
		seen[Keys.code(a[0])] = true
	check(not dup, "no key has two meanings after rebinding")
	var d := Keys.to_dict()
	Keys.reset()
	check(Keys.code("strike") == KEY_SPACE, "reset restores defaults")
	Keys.from_dict(d)
	check(Keys.code("strike") == KEY_Y and Keys.code("mate") == KEY_Q and Keys.code("ability") == KEY_R, "saved bindings load back")
	check(Keys.set_key("strike", KEY_Y) == "", "binding the key it already has changes nothing")
	Keys.reset()

func test_a_corrupt_settings_file_cannot_create_duplicates() -> void:
	Keys.from_dict({"mate": KEY_Q, "ability": KEY_Q, "nonsense": KEY_A})
	var seen := {}
	var dup := false
	for a in Keys.ACTIONS:
		if seen.has(Keys.code(a[0])): dup = true
		seen[Keys.code(a[0])] = true
	check(not dup, "duplicates from an edited file are repaired")
	check(not Keys.map.has("nonsense"), "unknown actions are ignored")
	Keys.reset()
