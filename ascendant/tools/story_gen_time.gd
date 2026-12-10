extends SceneTree
## Story-opening scout: time to a playable world by phase. Prints the cost of generate(), of each stretch of pre-history ticks,
## of saving / loading a pre-baked checkpoint, and of the tiny "starter" world (generate + 20 ticks).
## tools/gslot.sh $GODOT --headless --path . -s res://tools/story_gen_time.gd -- [seed=7] [ticks=120] [out=/tmp/x.ckpt]
func _initialize() -> void:
	var a := {"seed": "7", "ticks": "120", "out": "user://story_young.ckpt"}
	for u in OS.get_cmdline_user_args():
		var kv := u.split("=")
		if kv.size() == 2: a[kv[0]] = kv[1]
	var ticks := int(a["ticks"])
	var t0 := Time.get_ticks_msec()
	var s := EcoSim.new(); s.generate(int(a["seed"]))
	var t1 := Time.get_ticks_msec()
	var marks := {}
	while s.tick < ticks or s.stepping:
		if not s.stepping: s.step_begin()
		s.step_slice(8000)
		if not s.stepping and s.tick % 20 == 0: marks[s.tick] = Time.get_ticks_msec() - t1
	print("generate=%d ms  cumulative step ms by tick %s" % [t1 - t0, marks])
	var t2 := Time.get_ticks_msec()
	s.save_checkpoint(a["out"])
	var t3 := Time.get_ticks_msec()
	var s2 := EcoSim.new(); var ok := s2.load_checkpoint(a["out"])
	var t4 := Time.get_ticks_msec()
	print("checkpoint save=%d ms load=%d ms ok=%s bytes=%d tick=%d" % [t3 - t2, t4 - t3, ok, FileAccess.get_file_as_bytes(a["out"]).size(), s2.tick])
	var t5 := Time.get_ticks_msec()
	var s3 := EcoSim.new(); s3.generate(int(a["seed"]))
	for i in 20: s3.step()
	print("starter world generate+20 ticks=%d ms" % (Time.get_ticks_msec() - t5))
	quit()
