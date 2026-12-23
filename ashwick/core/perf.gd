class_name Perf
## Frame-rate log for real devices. One line a second during runs, kept in memory; summaries of the last three runs go in the save. Nothing leaves the phone unless the player copies it.
static var rows: Array = []; static var acc := 0.0; static var n := 0; static var worst := 0.0
static var cpu := 0.0; static var gpu := 0.0; static var vp: RID
static func begin() -> void: vp = Engine.get_main_loop().root.get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true); cpu = 0; gpu = 0; rows.clear(); acc = 0; n = 0; worst = 0
static func frame(d: float, alive: int, scale: float, phase: int) -> void:
	gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp); cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0; acc += d; n += 1; worst = maxf(worst, d)
	if acc >= 1.0: rows.append([n / acc, worst * 1000.0, alive, scale, phase, cpu / n, gpu / n]); cpu = 0; gpu = 0; acc = 0; n = 0; worst = 0
static func summary(cfg: Dictionary) -> Dictionary:
	if rows.size() < 10: return {}
	var f := rows.map(func(r): return r[0]); f.sort(); var big := rows.filter(func(r): return r[2] >= 200); var o := {"road": "%s %s" % [cfg.get("biome", ""), cfg.get("mode", "forest")], "gfx": int(Game.setting("gfx", 1)), "secs": rows.size(), "rt": "on" if Air.ray() else ("turned off to keep up" if Air.tired else "off"), "avg": snappedf(f.reduce(func(a, b): return a + b, 0.0) / f.size(), 0.1), "low": snappedf(f[int(f.size() * 0.05)], 0.1), "u55": roundi(100.0 * f.filter(func(v): return v < 55).size() / f.size()), "u30": roundi(100.0 * f.filter(func(v): return v < 30).size() / f.size()), "spike": roundi(rows.map(func(r): return r[1]).max()), "peak": int(rows.map(func(r): return r[2]).max()), "res": roundi(100 * rows.map(func(r): return r[3]).min())}
	for q in [["cpu", 5], ["gpu", 6]]: var v := rows.map(func(r): return r[q[1]]); v.sort(); o[q[0]] = snappedf(v[int(v.size() * 0.95)], 0.1)
	if big.size() > 0: o.crowd = snappedf(big.map(func(r): return r[0]).reduce(func(a, b): return a + b, 0.0) / big.size(), 0.1)
	return o
static func keep(cfg: Dictionary) -> void:
	var o := summary(cfg); if o.is_empty(): return
	var L: Array = Game.s.get("perf", []); L.push_front(o); Game.s.perf = L.slice(0, 3)
static func report() -> String:
	var w := DisplayServer.window_get_size(); var o := "Ashwick %s performance\n%s, Android/OS %s\n%s, %d x %d\n" % [Db.version(), OS.get_model_name(), OS.get_version(), RenderingServer.get_video_adapter_name(), w.x, w.y]
	for r in Game.s.get("perf", []): o += "\n%s, %s graphics, %d s\naverage %s fps, slowest 5%% %s fps\nunder 55 fps %d%% of the time, under 30 fps %d%%\nworst single frame %d ms, resolution dropped to %d%%\nmost enemies %d%s\n" % [r.road, ["Low", "Medium", "High"][int(r.gfx)], r.secs, r.avg, r.low, r.u55, r.u30, r.spike, r.res, r.peak, ", with 200 or more: %s fps" % r.crowd if r.has("crowd") else ""] + ("work per frame in the busiest moments: processor %s ms, graphics %s ms (16.7 is the limit)\n" % [r.cpu, r.gpu] if r.has("cpu") else "")
	if not Game.s.get("perf", []).is_empty(): o += "\nray tracing: " + str(Game.s.perf[0].get("rt", "not recorded")) + "\n"
	return o if not Game.s.get("perf", []).is_empty() else o + "\nNo runs measured yet. Walk one road, then come back."
