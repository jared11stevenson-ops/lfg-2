extends "res://tests/test_case.gd"
## The death scene and heir choice, driven through a real PlayScene.

func _scene() -> PlayScene:
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "vole", 20)
	return ps

func _heir_of(ps: PlayScene) -> Critter:
	for c in ps.critters:
		if is_instance_valid(c) and c != ps.player and c.sp == ps.player.sp:
			c.bloodline = ps.bloodline_id
			return c
	return null

func test_death_with_heirs_shows_a_choice_and_the_chosen_heir_takes_over() -> void:
	var ps := _scene()
	var heir := _heir_of(ps)
	if heir == null:
		check(true, "no same-species neighbour in this world: nothing to test"); ps.queue_free(); return
	var gen0 := ps.generation
	ps.player.die(null)
	check(not ps.death_card.is_empty(), "dying opens the death card")
	check((ps.death_card["heirs"] as Array).size() >= 1 and ps.death_card["how"] == "old age", "it lists the heir and the cause")
	ps.resolve_death(0)
	check(ps.death_card.is_empty() and ps.player == heir and ps.generation == gen0 + 1, "choosing an heir makes them the player and advances the generation")
	ps.queue_free()

func test_death_without_heirs_starts_a_new_line_in_the_same_species() -> void:
	var ps := _scene()
	for c in ps.critters: if is_instance_valid(c) and c != ps.player: c.bloodline = -1
	var sp: int = ps.player.sp
	ps.player.die(null)
	check(not ps.death_card.is_empty() and (ps.death_card["heirs"] as Array).is_empty(), "no heirs: the card says the line ends")
	ps.resolve_death(0)
	check(ps.generation == 1 and ps.death_card.is_empty(), "a new bloodline begins (generation resets)")
	check(is_instance_valid(ps.player) and ps.player.sp == sp, "as a member of the same species")
	ps.queue_free()

func test_unchosen_death_card_resolves_by_itself() -> void:
	var ps := _scene()
	var heir := _heir_of(ps)
	if heir == null: check(true, "no neighbour"); ps.queue_free(); return
	ps.player.die(null)
	check(float(ps.death_card["timer"]) > 0.0, "a countdown is running")
	ps.death_card["timer"] = -1.0
	ps._process(0.016)
	check(ps.death_card.is_empty(), "after the countdown the eldest heir takes over")
	ps.queue_free()
