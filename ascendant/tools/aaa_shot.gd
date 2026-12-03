extends SceneTree
func _initialize():
	Settings.safe_mode = false
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 60)
	ps.umwelt.guard_enabled = false
	for i in 10: await process_frame
	ps.umwelt.on = false
	var shots := [["noon_bloom", 0.25, 1], ["dusk_harvest", 0.5, 2], ["night_bloom", 0.75, 1], ["frost_noon", 0.25, 3]]
	for s in shots:
		ps.grading.phase = s[1]; ps.sim.tick = (int(ps.sim.tick) / 4) * 4 + s[2]
		for i in 90: ps.grading.phase = s[1]; await process_frame
		root.get_viewport().get_texture().get_image().save_png("res://captures/aaa_%s.png" % s[0])
	ps.grading.phase = 0.25
	var other: Critter = null
	for c in ps.critters:
		if c != ps.player and is_instance_valid(c): other = c; break
	other.position = ps.player.position + Vector2(60, 0)
	other.take_hit(9.0, ps.player, Vector2.ZERO)
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/aaa_impact.png")
	ps.player.take_hit(8.0, other, Vector2.ZERO)
	for i in 2: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/aaa_hurt.png")
	quit()
