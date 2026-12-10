extends SceneTree
## Crash audit (docs/overhaul/crash_audit.md): boot the REAL main scene the way a phone does and measure main-thread stalls and memory in the first seconds.
## Android kills an app that does not answer input for ~5 s (ANR), and a launch that is "frozen" for seconds looks like a crash to a player.
##   tools/gslot.sh xvfb-run -a -s "-screen 0 2560x1200x24" $GODOT --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/boot_stalls.gd -- --touch [secs=8]
## Prints every frame gap over 100 ms (when, how long, which boot stage the boot ladder had written), the worst gap, and VmRSS / VmHWM at the end.
## Limits: llvmpipe (software GL) on a shared 4-core box: absolute times are NOT a phone's; compare runs with each other, not with a phone.
var t0 := 0
var last := 0
var gaps: Array = []
var secs := 8.0

func proc_kb(key: String) -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null: return -1
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with(key): return int(l.split(" ", false)[1])
	return -1

func stage() -> String:
	var c := ConfigFile.new()
	if c.load(Touch.BOOT_FILE) != OK: return "-"
	return str(c.get_value("b", "stage", "-"))

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("secs="): secs = float(a.substr(5))
	t0 = Time.get_ticks_usec(); last = t0
	print("BOOT rss at start %d MB" % (proc_kb("VmRSS:") / 1024))
	change_scene_to_file("res://main.tscn")
	process_frame.connect(_tick)
	RenderingServer.frame_pre_draw.connect(_pre_draw)

## Safe mode promises "no screen effects": count the frames that were about to be DRAWN with the Umwelt screen shader rect visible while safe mode is on.
var umwelt_frames_in_safe := 0
func _pre_draw() -> void:
	if not Settings.safe_mode or root == null: return
	for u in root.find_children("*", "Umwelt", true, false):
		if u.rect != null and u.rect.is_visible_in_tree(): umwelt_frames_in_safe += 1

func _tick() -> void:
	var now := Time.get_ticks_usec()
	var gap := now - last; last = now
	if gap > 100000: gaps.append([(now - t0) / 1000, gap / 1000, stage()])
	if now - t0 > secs * 1000000.0:
		process_frame.disconnect(_tick)
		print("BOOT safe mode %s: frames drawn with the Umwelt screen-shader rect visible: %d" % [str(Settings.safe_mode), umwelt_frames_in_safe])
		var worst := 0
		for g in gaps:
			print("BOOT gap at %6d ms: %5d ms  (stage %s)" % [g[0], g[1], g[2]]); worst = maxi(worst, int(g[1]))
		print("BOOT worst gap %d ms, %d gaps > 100 ms in %.0f s; RSS %d MB, peak RSS %d MB, static %d MB, video %d MB, stage now '%s'" % [worst, gaps.size(), secs,
			proc_kb("VmRSS:") / 1024, proc_kb("VmHWM:") / 1024, int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
			int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), stage()])
		quit()
