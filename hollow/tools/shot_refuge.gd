extends Node
var main
func _ready() -> void:
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	main.go_refuge(false)
	await get_tree().create_timer(2.0).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/s_refuge.png")
	get_tree().quit()
