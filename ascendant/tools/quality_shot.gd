extends SceneTree
## Plays the real scene for ~20 s on this (slow, software-GL) machine so the frame-rate tier engages by itself; prints the tier and saves a screenshot with the toast.
func _initialize() -> void:
	Touch.active = true
	var s := EcoSim.new(); s.generate(5)
	for i in 60: s.step()
	Scenario.apply(s, "origins", "rook")
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_from_sim(s, "rook")
	var t0 := Time.get_ticks_msec(); var tier_at := -1
	while Time.get_ticks_msec() - t0 < 22000:
		await process_frame
		if Quality.tier > 0 and tier_at < 0:
			tier_at = Time.get_ticks_msec() - t0; print("tier %d reached after %.1f s at %d fps" % [Quality.tier, tier_at / 1000.0, Engine.get_frames_per_second()])
			for i in 8: await process_frame
			root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	print("final tier %d (%s), max_fps %d, safe_mode %s" % [Quality.tier, Quality.label(), Engine.max_fps, str(Settings.safe_mode)])
	Quality.set_tier(0); Engine.max_fps = 0
	quit()
