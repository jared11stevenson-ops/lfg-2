extends SceneTree
func _initialize():
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 60)
	for i in 8: await process_frame
	var n := 0
	for c in ps.critters:
		var o: Critter = c
		if o != ps.player and o.sp == ps.player.sp:
			o.position = ps.player.position + Vector2(90 + n * 20, 20); o.energy = 1.0; o.mate_cd = 0.0; o.age_s = maxf(o.age_s, 200.0); n += 1
	for i in 6: await process_frame
	print("cands ", ps.mate_candidates(ps.player).size(), " kind ", ps.player.kind)
	root.get_viewport().get_texture().get_image().save_png("res://captures/mate.png")
	quit()
