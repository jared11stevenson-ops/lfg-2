extends SceneTree
## Capture the HUD (with the objective tracker) and the end-of-run card. godot --path . -s res://tools/end_shot.gd
func _initialize():
	var ps := PlayScene.new()
	ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 60)
	var t := 0.0
	while t < 4.0:
		await process_frame
		t += 1.0 / 20.0
	root.get_viewport().get_texture().get_image().save_png("res://captures/hud_objectives.png")
	var layer := CanvasLayer.new(); layer.layer = 60; root.add_child(layer)
	var es := EndScreen.new()
	var sc := Legacy.score(ps.sim, ps.player_sp, ps.generation)
	sc["parts"]["Ages climbed"] = 200; sc["parts"]["Wonders raised"] = 240; sc["parts"]["Reached orbit"] = 400; sc["total"] = 840
	sc["oracle"] = Oracle.summary([[500, 0.08], [700, 0.31], [900, 0.52], [1100, 0.44]])
	es.setup({"victory": true, "title": "FIRST TO THE STARS", "text": "Kell Weave are the first of all peoples to reach orbit."}, sc)
	layer.add_child(es)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/end_screen.png")
	quit()
