extends Node
var main
func _ready() -> void:
	Game.new_profile(); Game.new_character("watchman", "Bot", false)
	main.go_refuge()
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/s_refuge.png")
	main.go_run(Game.gen_roads()[0])
	await get_tree().create_timer(2.0).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/s_dungeon.png")
	var d = Game.world
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(Game.player.global_position) < 40: Game.player.global_position = e.global_position + Vector3(0,0,9); break
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/s_enemy.png")
	main.open_tree(); await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/s_tree.png")
	get_tree().quit()
