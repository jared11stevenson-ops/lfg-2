extends SceneTree
func _initialize():
	var t := Time.get_ticks_msec()
	var s := EcoSim.new(); s.generate(7)
	print("generate ms ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
	for i in 70: s.step()
	print("70 steps ms ", Time.get_ticks_msec() - t); t = Time.get_ticks_msec()
	var ps := PlayScene.new(); ps.autoplay_input = false; root.add_child(ps); ps.start_from_sim(s, "", true)
	print("start_from_sim ms ", Time.get_ticks_msec() - t)
	quit()
