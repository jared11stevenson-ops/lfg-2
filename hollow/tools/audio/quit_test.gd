extends Node
## Leak check: enter the refuge (adaptive music playing), start a sting and quit immediately.
var main
func _ready() -> void:
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	main.go_refuge(false)
	await get_tree().create_timer(2.0).timeout
	print("[quit_test] music=", Sfx.current_music())
	Sfx._play_sting("sting_victory")
	Sfx._set_amb([], 2.0)
	await get_tree().process_frame
	get_tree().quit()
