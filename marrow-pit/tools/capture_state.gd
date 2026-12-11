extends SceneTree
## Like capture.gd but seeds a state first: godot ... -s tools/capture_state.gd -- <scene> <out> [ceremony|selected]
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	root.get_node("GameState").call("new_run", 5)
	var st: CampaignState = root.get_node("GameState").get("state")
	if args.size() > 2 and args[2] == "ceremony":
		st.creatures[0].wins = 4
		VerdictSim.queue_ceremony(st, st.creatures[0], 9, "verdict")
		st.hall_of_bones.append({"name": "", "species_id": "creature.ash_hound", "epitaph": "It fought.", "week": 2, "cause": "age"})
	change_scene_to_file(args[0])
	for i: int in 8:
		await process_frame
	if args.size() > 2 and args[2] == "selected":
		var scene: Node = current_scene
		scene.call("_select", st.creatures[0].id)
		for i: int in 4:
			await process_frame
	root.get_viewport().get_texture().get_image().save_png(args[1])
	print("saved ", args[1])
	quit()
