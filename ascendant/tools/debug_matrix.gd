extends SceneTree
## Debug matrix: one run per (kind, season). Forces hits, toggles, day phases and the lite guard, and checks invariants every few frames.
## godot --headless -s res://tools/debug_matrix.gd -- species=vole,ant seed=7 frames=150
var fails := 0
var runs := 0
func _initialize():
	var args := {"species": "", "seed": "7", "frames": "150"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	for sp in str(args["species"]).split(","):
		if sp == "": continue
		for season in 4:
			await _run(sp, season, int(args["seed"]), int(args["frames"]))
	print("MATRIX runs=%d fails=%d" % [runs, fails])
	quit(1 if fails > 0 else 0)

func _bad(tag: String, msg: String) -> void:
	fails += 1; print("FAIL ", tag, ": ", msg)

func _run(sp: String, season: int, seed_: int, frames: int) -> void:
	runs += 1
	var tag := "%s/s%d" % [sp, season]
	var ps := PlayScene.new(); ps.autoplay_input = true
	root.add_child(ps)
	ps.start_new(seed_ + season, sp, 40)
	await process_frame
	ps.sim.tick = (int(ps.sim.tick) / 4) * 4 + season
	var rng := RandomNumberGenerator.new(); rng.seed = seed_ * 7 + season
	var base_nodes := 0
	for f in frames:
		ps.grading.phase = fmod(float(f) / frames + 0.25 * season, 1.0)
		if f == frames / 3: ps.umwelt.on = false
		if f == frames / 2: ps.umwelt.on = true
		if f == frames * 2 / 3: ps.umwelt.lite = true
		if f % 25 == 0 and is_instance_valid(ps.player):
			var near: Critter = null
			for c in ps.critters:
				if c != ps.player and is_instance_valid(c) and (near == null or c.position.distance_to(ps.player.position) < near.position.distance_to(ps.player.position)): near = c
			if near != null:
				near.take_hit(rng.randf_range(1.0, 12.0), ps.player, Vector2.ZERO)
				ps.player.take_hit(rng.randf_range(0.5, 6.0), near, Vector2(10, 0))
		await process_frame
		if f == 5: base_nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		if f % 10 == 0:
			if ps.shake_amt < 0.0 or ps.shake_amt > Impact.MAX_SHAKE + 0.001 or is_nan(ps.shake_amt): _bad(tag, "shake out of range %s" % ps.shake_amt)
			if ps.world.fx.sparks.size() > 240: _bad(tag, "too many sparks %d" % ps.world.fx.sparks.size())
			if is_instance_valid(ps.player):
				var pp: Vector2 = ps.player.position
				if is_nan(pp.x) or is_nan(pp.y) or absf(pp.x) > 1e6: _bad(tag, "player position broke %s" % pp)
			if not ["none", "snow", "leaves", "fireflies", "pollen"].has(ps.atmo.mode): _bad(tag, "atmosphere mode %s" % ps.atmo.mode)
			if ps.atmo.alpha < 0.0 or ps.atmo.alpha > 1.0: _bad(tag, "atmosphere alpha %s" % ps.atmo.alpha)
			if ps.grading.phase < 0.0 or ps.grading.phase >= 1.0: _bad(tag, "phase %s" % ps.grading.phase)
			var n_src: int = int(ps.umwelt.mat.get_shader_parameter("n_src"))
			if n_src < 0 or n_src > Umwelt.MAX_SRC: _bad(tag, "n_src %d" % n_src)
			var arr = ps.umwelt.mat.get_shader_parameter("src")
			if arr == null or arr.size() != Umwelt.MAX_SRC: _bad(tag, "src array size")
			var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			if base_nodes > 0 and nodes > base_nodes * 3 + 300: _bad(tag, "node growth %d -> %d" % [base_nodes, nodes])
	ps.queue_free()
	await process_frame
	print("ok ", tag)
