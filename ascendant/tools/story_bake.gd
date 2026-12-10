extends SceneTree
## Rebuild the baked starter worlds (core/story_start.gd) after a simulation change:
##   tools/gslot.sh $GODOT --headless --path . -s res://tools/story_bake.gd
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(StoryStart.DIR))
	for sd in StoryStart.SEEDS:
		var t0 := Time.get_ticks_msec()
		var p := ProjectSettings.globalize_path(StoryStart.path_for(sd))
		var ok := StoryStart.bake(sd, p)
		var t1 := Time.get_ticks_msec()
		var s := StoryStart.load_baked(sd, StoryStart.TICKS)
		print("baked seed %d ok=%s bytes=%d bake=%d ms load=%d ms %s" % [sd, ok, FileAccess.get_file_as_bytes(p).size(), t1 - t0, Time.get_ticks_msec() - t1, StoryStart.fingerprint(s) if s else "LOAD FAILED"])
	quit()
