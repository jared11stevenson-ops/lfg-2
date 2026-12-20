extends Node
var main
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main.show_title()
	await get_tree().create_timer(1.5, true).timeout
	main.open_settings()
	await get_tree().create_timer(0.6, true).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/ui_settings.png")
	get_tree().quit()
