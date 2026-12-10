extends SceneTree
## The one launch frame of a new world, by phase (what main._launch does after the world exists): load the baked world, Scenario.apply,
## PlayScene.start_from_sim, start_ascent (life mode), the first autosave. Headless, so drawing is not counted.
##   tools/gslot.sh $GODOT --headless --path . -s res://tools/launch_cost.gd -- --touch
func _initialize() -> void:
	var t := Time.get_ticks_usec(); var out: Array = []
	var s := StoryStart.load_baked(7, 120)
	out.append("load_baked %d ms" % ((Time.get_ticks_usec() - t) / 1000)); t = Time.get_ticks_usec()
	Scenario.apply(s, "origins", "vole")
	out.append("scenario %d ms" % ((Time.get_ticks_usec() - t) / 1000)); t = Time.get_ticks_usec()
	var play := PlayScene.new(); root.add_child(play); play.start_from_sim(s, "vole")
	out.append("start_from_sim %d ms" % ((Time.get_ticks_usec() - t) / 1000)); t = Time.get_ticks_usec()
	if is_instance_valid(play.player): play.start_ascent("vole", true)
	out.append("start_ascent %d ms" % ((Time.get_ticks_usec() - t) / 1000)); t = Time.get_ticks_usec()
	SaveGame.write("autosave", play)
	out.append("autosave %d ms" % ((Time.get_ticks_usec() - t) / 1000)); t = Time.get_ticks_usec()
	await process_frame
	out.append("first frame %d ms" % ((Time.get_ticks_usec() - t) / 1000))
	print("launch-cost: ", ", ".join(out))
	quit()
