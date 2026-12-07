extends SceneTree
func _initialize() -> void:
	for ticks in [120, 320, 800]:
		var t0 := Time.get_ticks_msec()
		var s := EcoSim.new(); s.generate(7)
		var t1 := Time.get_ticks_msec()
		while s.tick < ticks or s.stepping:
			if not s.stepping: s.step_begin()
			s.step_slice(8000)
		print("ticks=%d generate=%d ms stepping=%d ms total=%d ms" % [ticks, t1 - t0, Time.get_ticks_msec() - t1, Time.get_ticks_msec() - t0])
	quit()
