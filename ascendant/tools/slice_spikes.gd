extends SceneTree
## How long does each time-slice really take (vs its budget)? godot --headless --path . -s res://tools/slice_spikes.gd -- seed=5 ticks=120 budget=2500
func _initialize():
	var a := {"seed": "5", "ticks": "120", "budget": "2500", "warm": "250"}
	for u in OS.get_cmdline_user_args():
		var kv := u.split("=")
		if kv.size() == 2: a[kv[0]] = kv[1]
	var sim := EcoSim.new(); sim.generate(int(a["seed"]))
	for i in int(a["warm"]): sim.step()
	Scenario.apply(sim, "seven", "rook")
	var times: Array = []
	var by_phase := {}
	for t in int(a["ticks"]):
		sim.step_begin()
		while sim.stepping:
			var ph := sim._ph
			var t0 := Time.get_ticks_usec()
			sim.step_slice(int(a["budget"]))
			var dt := Time.get_ticks_usec() - t0
			times.append(dt)
			by_phase[ph] = maxi(int(by_phase.get(ph, 0)), dt)
	times.sort()
	var n := times.size()
	print("slices %d  median %.1f ms  p99 %.1f ms  max %.1f ms  (budget %.1f ms)" % [n, times[n / 2] / 1000.0, times[int(n * 0.99)] / 1000.0, times[n - 1] / 1000.0, float(a["budget"]) / 1000.0])
	print("max slice by phase at slice start (0 regions,1 migrate,2 civs,3 interact,4 dominion,5 speciate,6 cull/record): ", by_phase)
	quit()
