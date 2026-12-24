extends SceneTree
# two ends in one process: connect, talk, then drop in every way a phone can. A crash here is a crash on Wi-Fi.
func _init() -> void: _go.call_deferred()
func _end(n: String) -> Lan:
	var r := Node.new(); r.name = n; root.add_child(r); set_multiplayer(SceneMultiplayer.new(), r.get_path()); var l := Lan.new(); l.name = "Lan"; r.add_child(l); return l
func _go() -> void:
	var a := _end("A"); var b := _end("B"); var info := {"keeper": "K", "bug": {"species": "goliarch", "level": 5, "name": "Ash"}, "seed": 4}; var st := {"met": 0, "lost": 0, "verdict": 0}; var links := 0
	for l in [a, b]: l.met.connect(func(_i): st.met += 1); l.lost.connect(func(): st.lost += 1; l.close()); l.verdict.connect(func(_v): st.verdict += 1; l.close()); l.yielded.connect(func(): l.close())
	for k in int(OS.get_cmdline_user_args()[0]):
		st.met = 0; a.close(); b.close(); if a.host(info) != OK: print("FAIL host"); quit(1); return
		b.join("127.0.0.1", info); var t := Time.get_ticks_msec(); while st.met < 2 and Time.get_ticks_msec() - t < 1500: await process_frame
		links += int(st.met == 2); var s := FightSim.new(); s.setup(Data.stats(info.bug), Data.stats(info.bug), k); for z in 3: a.send_state(s.snapshot(), []); b.send_cmd(FightSim.Cmd.new(Vector2.ONE, 1, 1))
		match k % 4:
			0: a.close()
			1: b.close()
			2: a.send_verdict("spare")
			3: a.close(); b.close()
		for z in 12: await process_frame
	print("lanstress: %d links, %s" % [links, st]); quit(0 if links > 0 else 1)
