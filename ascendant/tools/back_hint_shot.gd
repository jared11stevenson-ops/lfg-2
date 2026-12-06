extends SceneTree
## Screenshot of the title with the "Press back again to exit" hint: tools/shot.sh res://tools/back_hint_shot.gd out.png -- (phone look: --touch)
func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000: await process_frame
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 600: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
