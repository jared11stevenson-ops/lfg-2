extends Node
var main
func _ready() -> void:
	Game.new_profile(); Game.new_character("exorcist", "Bot", false)
	main.go_run(Game.gen_roads()[1])
	await get_tree().create_timer(1.0).timeout
	var p = Game.player
	var best = null; var bd = 1e9
	for e in get_tree().get_nodes_in_group("enemies"):
		var d = e.global_position.distance_to(p.global_position)
		if d < bd: bd = d; best = e
	p.global_position = best.global_position + Vector3(0, 0.2, 4.5); p.yaw = 0.0
	await get_tree().create_timer(1.2).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/s_enemy.png")
	get_tree().quit()
