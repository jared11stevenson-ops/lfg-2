extends SceneTree
## Usage: godot --path . -s tools/capture.gd -- <scene_path> <out_png>
## Renders a scene for a few frames and saves the viewport. Needs a display (xvfb) not --headless.
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var scene_path: String = args[0]
	var out: String = args[1]
	root.get_node("GameState").call("new_run", 5)
	change_scene_to_file(scene_path)
	for i: int in 8:
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(out)
	print("saved ", out, " ", img.get_size())
	quit()
