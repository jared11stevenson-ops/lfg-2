extends SceneTree
## godot -s tools/umwelt_shot.gd -- arch=nightbat
func _initialize():
	var arch := "nightbat"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("arch="): arch = a.substr(5)
	Settings.safe_mode = false
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, arch, 60)
	ps.umwelt.guard_enabled = false
	for i in 70: await process_frame
	if ps.player: pass
	print("mode ", Umwelt.profile(ps.player.ph), " label ", ps.umwelt.label)
	root.get_viewport().get_texture().get_image().save_png("res://captures/umwelt_%s.png" % arch)
	quit()
