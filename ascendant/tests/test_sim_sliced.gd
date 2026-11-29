extends "res://tests/test_case.gd"
## Time-sliced stepping must give exactly the same world as blocking steps (and never exceed its budget by much).

func _digest(sim: EcoSim) -> String:
	var tot := 0.0; var demes := 0
	for r in sim.pops.size():
		for d in sim.pops[r]: tot += d["n"]; demes += 1
	return "%d|%d|%.3f|%d|%d" % [sim.tick, demes, tot, sim.civs.size(), sim.events.size()]

func test_sliced_equals_blocking() -> void:
	var a := EcoSim.new(); a.generate(21)
	var b := EcoSim.new(); b.generate(21)
	for t in 30:
		a.step()
		b.step_begin()
		var slices := 0
		while not b.step_slice(300): slices += 1
		check(slices >= 0, "slice loop ends")
	assert_eq(_digest(a), _digest(b), "30 ticks blocking vs sliced give an identical world")

func test_slices_respect_budget() -> void:
	var sim := EcoSim.new(); sim.generate(22)
	for t in 60: sim.step()
	sim.step_begin()
	var worst := 0
	var slices := 0
	while true:
		var t0 := Time.get_ticks_usec()
		var done := sim.step_slice(2500)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		slices += 1
		if done: break
	check(slices >= 3, "a tick is spread over several frames (%d slices)" % slices)
	check(worst < 40000, "no single slice takes long (worst %d us)" % worst)

func test_checkpoint_resume_matches_uninterrupted_run() -> void:
	var a := EcoSim.new(); a.generate(31)
	for t in 40: a.step()
	var path := "user://test_checkpoint.var"
	check(a.save_checkpoint(path), "checkpoint written")
	var b := EcoSim.new()
	check(b.load_checkpoint(path), "checkpoint loaded")
	for t in 25:
		a.step(); b.step()
	assert_eq(_digest(a), _digest(b), "a resumed world continues exactly like the uninterrupted one")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
