extends SceneTree
## Capture the People panel of a not-yet-awake aquatic animal with evolutionary routes. godot --path . -s res://tools/evo_shot.gd
func _initialize():
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "minnow", 60)
	for i in 6: await process_frame
	var sp: Dictionary = ps.sim.species[ps.player_sp]
	sp["innov"] = {"shoal_minds": 450.0, "mouth_tools": 240.0, "fin_grip": 60.0}; sp["unlocked"] = ["shoal_minds"]
	Innovations.recompute_caps(sp)
	ps.show_people = true
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/evo_routes.png")
	quit()
