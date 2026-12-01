extends SceneTree
## How long does building a whole age of music take (worker thread, full rate)? godot --headless --path . -s res://tools/music_time.gd
func _initialize():
	for era in [0, 3, 6]:
		var t0 := Time.get_ticks_msec()
		var d := Synth.Bank.build_layers(era)
		var bytes := 0
		for k in d: bytes += (d[k] as AudioStreamWAV).data.size()
		print("age %d: %d layers, %.1f s of audio each, built in %d ms, %.1f MB" % [era, d.size(), float(Music.loop_samples(era)) / Music.SR, Time.get_ticks_msec() - t0, bytes / 1048576.0])
	quit()
