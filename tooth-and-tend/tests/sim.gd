extends Node
# godot --headless --path . res://tests/sim.tscn -- <matches> <seed>
# Plays computer-vs-computer matches and checks that no value goes bad, plus that a fight always ends.
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var n := int(a[0]) if a.size() else 20; seed(int(a[1]) if a.size() > 1 else 1); Store.path = "user://test.json"; Store.prefs.sfx = false; Store.prefs.vib = false
	var K := Data.SPECIES.keys(); var win := {}; var played := {}; var bad := 0; var stuck := 0; var secs := 0.0; var rounds := 0; var sides := [0, 0]; var acts := {}; var t0 := Time.get_ticks_msec()
	for i in n:
		var p: String = K[randi() % 6]; var q: String = K[randi() % 6]; var F := Fight.new(); add_child(F); F.setup({"a": {"key": p, "name": p, "lv": 5}, "b": {"key": q, "name": q, "lv": 5}, "cpu": [true, true], "skill": randf()}); var res := [-1]; F.ended.connect(func(s: int) -> void: res[0] = s); var k := 0
		while res[0] < 0 and k < 60 * 60 * 5:
			k += 1; F.step(); if k % 4 == 0: for f in F.f: f.pose(4 / 60.0)
			if F.slow < 1 and F.phase != "ko": F.slow = 1
			for f in F.f:
				acts[f.mname] = acts.get(f.mname, 0) + 1
				if not is_finite(f.x + f.y + f.vx + f.vy + f.hp + f.grd + f.fury) or absf(f.x) > 8.61 or f.hp > f.vmax or not f.beast.wp[4].is_finite(): bad += 1; if bad < 5: print("BAD ", f.name, " ", f.state, " ", f.mname, " x", f.x, " y", f.y, " hp", f.hp)
			if k % 30 == 0: F.fx.update(.5)
		if res[0] < 0: stuck += 1; print("STUCK ", F.phase, " ", F.f[0].state, " ", F.f[1].state)
		else: sides[res[0]] += 1; if p != q: win[[p, q][res[0]]] = win.get([p, q][res[0]], 0) + 1
		if p != q: for z in [p, q]: played[z] = played.get(z, 0) + 1
		secs += k / 60.0; rounds += F.round_n; F.free()
	var rate := {}; for z in played: rate[z] = "%d/%d" % [win.get(z, 0), played[z]]
	print("matches %d bad %d stuck %d avg %.0fs rounds %.1f sides %s wins %s in %.0fs real" % [n, bad, stuck, secs / n, rounds / float(n), sides, rate, (Time.get_ticks_msec() - t0) / 1000.0]); print("moves used ", acts.keys()); get_tree().quit(1 if bad or stuck else 0)
