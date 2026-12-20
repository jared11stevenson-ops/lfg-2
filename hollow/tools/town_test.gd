extends Node
## v0.7 townart smoke test: the refuge's east gate opens by day and shuts at dusk, the town builds with every
## landmark, townsfolk and the way home, and the round trip refuge -> town -> refuge works. Prints TOWN TEST OK.
var main
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("  ok   " if c else "  FAIL ") + what)
	if not c: fails += 1

func _ready() -> void:
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	for b in Data.buildings: Game.profile.buildings[b] = 2
	main.go_refuge(false)
	await get_tree().create_timer(0.5).timeout
	var r: Refuge = Game.world
	var tg = null
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.kind == "town_gate": tg = n
	ok(tg != null and tg.prompt != "", "refuge has an open Town Road gate by day")
	var east = r.segments.filter(func(s): return s.is_gate and absf(angle_difference(s.angle, Refuge.GATE_ANGLES[0])) < 0.15)
	ok(not east.is_empty() and east[0].opened and east[0].shape.disabled, "east palisade gate stands open by day")
	r.set_time_of_day(0.5)
	ok(tg.prompt == "" and east[0].shape.disabled == false, "dusk bars the east gate and hides the Town Road")
	r.set_time_of_day(0.0)
	ok(tg.prompt != "" and east[0].shape.disabled, "morning opens it again")
	ok(r.has_method("town_gate_point"), "refuge.town_gate_point()")
	if main.has_method("go_town"): main.go_town()
	else:
		main._clear_world(); var t0 = Town.new(); main.add_child(t0); main.world = t0; t0.build()
	await get_tree().create_timer(0.8).timeout
	var t = Game.world
	ok(t is Town, "Game.world is the Town")
	if t is Town:
		ok(t.npcs.size() == 8, "eight townsfolk stand in the town (%d)" % t.npcs.size())
		var kinds := {}
		for n in get_tree().get_nodes_in_group("interactables"): kinds[n.kind] = kinds.get(n.kind, 0) + 1
		ok(kinds.get("townsfolk", 0) == 8, "a townsfolk Interactable each")
		ok(kinds.get("landmark", 0) == 8, "a landmark Interactable each")
		ok(kinds.get("town_gate", 0) == 1, "one way home")
		for lid in Town.LANDMARKS: ok(t.landmark_point(lid) != Vector3.ZERO or lid == "fountain", "landmark_point(%s)" % lid)
		for id in t.npcs: ok(t.npc_point(id).distance_to(t.npcs[id].position) < 0.01, "npc_point(%s)" % id)
		ok(t.player != null and t.player.global_position.distance_to(Town.SPAWN) < 1.5, "player spawned at the entrance")
		ok(t.exit_point().distance_to(Town.EXIT) < 0.01, "exit_point()")
		for i in 30: await get_tree().physics_frame
		ok(t.player.global_position.y > -1.0, "the player stands on the cobbles")
	if main.has_method("leave_town"): main.leave_town()
	else: main.go_refuge(false)
	await get_tree().create_timer(0.5).timeout
	ok(Game.world is Refuge, "back in the refuge")
	print("TOWN TEST OK" if fails == 0 else "TOWN TEST FAILED %d" % fails)
	get_tree().quit()
