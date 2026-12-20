extends Node
## Exercises every UI panel/station, then a boss run with god-mode, extraction and summary.
var main
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.new_profile()
	Game.new_character("prophet", "Bot", false)
	Game.profile.silver = 9999
	for m in Game.profile.mats: Game.profile.mats[m] = 99
	for sid in Data.survivors: Game.rescue(sid) if Game.has_method("rescue") else null
	main.go_refuge()
	await get_tree().process_frame
	for it in 6:
		Game.add_item(Items.generate(10, Game.rng, "rare"), false)
	var c = Game.ch(); c.points = 30
	for f in [main.open_inventory, main.open_skills, main.open_tree, main.open_codex, main.open_roads]:
		f.call(); await get_tree().process_frame; await get_tree().process_frame; main._close_panel()
	print("PANELS OK")
	for sid in Data.survivors:
		main.open_station(sid); await get_tree().process_frame; main._close_panel()
	print("STATIONS OK")
	# tree allocate test
	var n = 0
	for id in Passives.nodes:
		if Passives.can_allocate(c.alloc, id):
			Game.allocate(id); n += 1
			if n > 8: break
	print("TREE alloc tried ", n)
	main.go_run(Game.gen_roads()[0])
	await get_tree().process_frame
	var d: Dungeon = Game.world
	var p: Player = Game.player
	# find boss
	for ch in d.get_children():
		if ch is Boss:
			p.global_position = ch.global_position + Vector3(4, 0, 0); print("BOSS ", ch.name); ch.activate(); ch.take_hit(null, {"raw": 1e6}) if false else null
	await get_tree().create_timer(2.0).timeout
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.alive: e.hp = 1
	await get_tree().create_timer(2.0).timeout
	main.open_inventory(); await get_tree().process_frame; main._close_panel()
	d._finish(true)
	await get_tree().process_frame
	print("SUMMARY OK  DONE")
	get_tree().quit()
