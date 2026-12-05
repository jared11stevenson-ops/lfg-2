extends SceneTree
## Screenshots of the AAA layer: gameplay overlay (phone view) and the Hall.
func _initialize():
	Settings.safe_mode = true
	Profile.reset_for_tests("user://shot_profile.dat")
	root.content_scale_size = Vector2i(1024, 576)
	Touch.active = true
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 60)
	Touch.active = true
	for i in 20: await process_frame
	ps.feel.combo = 6; ps.feel.combo_t = 2.0; ps.feel.hurt_flash = 0.7; ps.feel.hurt_dir = 0.5
	ps.player.energy = 0.15
	ps.toasts.add("Achievement: First Blood  (+15 marks)", "gold", 30.0); ps.toasts.add("+1 stone  (have 3)", "info", 30.0)
	ps.banners.add("The Age of Stone begins", "gold", 30.0)
	ps.wevents.current = "storm"; ps.wevents.t_left = 20.0
	ps.show_minimap = true
	ps.feel.combo = 6; ps.feel.combo_t = 5.0; ps.feel.hurt_flash = 1.0; ps.feel.hurt_dir = 0.5
	for i in 2: await process_frame
	ps.feel.combo = 6; ps.feel.combo_t = 5.0; ps.feel.hurt_flash = 1.0
	root.get_viewport().get_texture().get_image().save_png("res://captures/aaa_play.png")
	ps.wevents.current = ""; ps.banners.items.clear()
	Profile.add_marks(40)
	ps.do_action("hall"); ps.hall.tab = 2
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/aaa_hall.png")
	quit()
