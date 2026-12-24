extends SceneTree
# CPU cost of one fight frame, headless: godot --headless -s tests/bench.gd
func _init() -> void: _go.call_deferred()
func _go() -> void:
	var f: Node3D = load("res://src/view/fight.gd").new(); root.add_child(f); var D: GDScript = load("res://src/core/data.gd")
	f.start(D.REGIONS[0], {"species": "goliarch", "level": 8, "gear": {}}, {"species": "vespyr", "level": 8, "gear": {}}, "A", "B", {"mode": "demo", "seed": 3}); f.phase = "fight"; f.set_process(false); f.set_physics_process(false)
	var s := 0; var v := 0; var r := 0; var n := 1200
	for i in n:
		var t := Time.get_ticks_usec(); f.sim.step([f.brains[0].think(f.sim), f.brains[1].think(f.sim)]); f.sim.events.clear(); var t2 := Time.get_ticks_usec(); f._sync(.0167); var t3 := Time.get_ticks_usec(); f._camera(.0167); s += t2 - t; v += t3 - t2
		if f.sim.over: n = i + 1; break
	var t4 := Time.get_ticks_usec(); for i in 200: f.rigs[0].animate(.0167)
	r = Time.get_ticks_usec() - t4
	print("bench: sim+ai %.2f ms, view sync %.2f ms (one rig %.2f ms) over %d frames" % [s / 1000.0 / n, v / 1000.0 / n, r / 200000.0, n]); quit()
