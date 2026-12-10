extends SceneTree
## Ascent mode bot: plays whole runs with ONLY synthetic screen touches (title buttons, the floating stick, STRIKE / DODGE, the mutation cards, the result card),
## like tools/touch_bot.gd, and prints one line per run plus a summary: time to first level-up, level-ups per minute, kills, death time, picks, frame cost.
## Usage (headless, fast: every frame is 1/20 s of game time, so a 10-minute run takes ~1-3 min of wall time; frame cost then = script + engine work without GPU):
##   tools/gslot.sh $GODOT --headless --path . --fixed-fps 20 -s tools/ascent_bot.gd -- --touch runs=6 species=stoat,weaver,porcupine auto=1
## Rendered, for screenshots (2160x1080 window, phone view), add shots=/tmp/<you>/asc and drop --headless:
##   tools/gslot.sh xvfb-run -a -s "-screen 0 2560x1200x24" $GODOT --path . --rendering-driver opengl3 --resolution 2160x1080 -s tools/ascent_bot.gd -- --touch runs=1 shots=/tmp/x/asc
var main: Node
var finger := 10
var stick_f := -1
var stick_o := Vector2(170, 420)
var args := {}
var frame_us: Array = []          # wall time of frames while 25+ foes are alive
var all_us: Array = []
var _last_us := 0

func _ev(pos: Vector2, pressed: bool, idx: int) -> void:
	var e := InputEventScreenTouch.new(); e.index = idx; e.position = root.get_final_transform() * pos; e.pressed = pressed
	Input.parse_input_event(e); Input.flush_buffered_events()
func _drag(pos: Vector2, idx: int) -> void:
	var e := InputEventScreenDrag.new(); e.index = idx; e.position = root.get_final_transform() * pos
	Input.parse_input_event(e); Input.flush_buffered_events()
func frames(n: int) -> void:
	for i in n: await process_frame
func tap(pos: Vector2) -> void:
	finger += 1
	var f := finger
	_ev(pos, true, f); await frames(3); _ev(pos, false, f); await frames(3)

func title_btn(id: String) -> Vector2:
	if main.title == null or not is_instance_valid(main.title): return Vector2(-1, -1)
	for b in main.title.btns: if b.id == id: return b.rect.get_center()
	return Vector2(-1, -1)

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a: args[a.split("=")[0]] = a.split("=")[1]
	if FileAccess.file_exists("user://running.flag"): DirAccess.remove_absolute(ProjectSettings.globalize_path("user://running.flag"))          # a parallel bot in the same slot dir must not trigger the last-run report
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(30)
	for ch in main.get_children():
		if ch is CanvasLayer and (ch as CanvasLayer).layer == 95: ch.queue_free(); TitleScreen.blocked = false
	var sp_list: Array = str(args.get("species", "stoat,weaver,porcupine")).split(",")
	var runs := int(args.get("runs", "3"))
	var auto := str(args.get("auto", "1")) == "1"
	var shots := str(args.get("shots", ""))
	var results: Array = []
	for r in runs:
		var sp: String = sp_list[r % sp_list.size()]
		var res: Dictionary = await one_run(sp, auto if str(args.get("auto", "1")) != "mix" else r % 2 == 0, shots, r)
		results.append(res)
		print("RUN %d %s" % [r, JSON.stringify(res)])
	_summary(results)
	quit()

func _wait_title() -> void:
	var t0 := Time.get_ticks_msec()
	while (main.title == null or not is_instance_valid(main.title) or main.title.mode != "title") and Time.get_ticks_msec() - t0 < 120000: await process_frame
	await frames(10)

func one_run(sp: String, auto: bool, shots: String, idx: int) -> Dictionary:
	await _wait_title()
	# pick the animal with the title's own button, then start the run: real taps
	var guard := 0
	while TitleScreen.ASCENT_SPECIES[TitleScreen.asc_idx % TitleScreen.ASCENT_SPECIES.size()] != sp and guard < 12:
		await tap(title_btn("ascent_sp")); guard += 1
	await tap(title_btn("ascent"))
	await frames(10)
	if main.title != null and is_instance_valid(main.title) and main.title.mode != "generating":
		print("NOTE the title tap did not register; pressing the button directly"); main.title._press("ascent")
	var t0 := Time.get_ticks_msec()
	while (main.play == null or not is_instance_valid(main.play) or main.play.get("ascent") == null) and Time.get_ticks_msec() - t0 < 180000: await process_frame
	if main.play == null or not is_instance_valid(main.play) or main.play.ascent == null or main.play.ascent.over: return {"error": "run did not start"}
	var play: PlayScene = main.play
	var asc: Ascent = play.ascent
	await frames(5)
	if not auto: await tap(asc.hud.target("auto"))
	var info := {"species": sp, "arch_name": str(play.sim.species[play.player.sp]["name"]) if is_instance_valid(play.player) else "?", "auto": asc.auto_attack}
	var rng := RandomNumberGenerator.new(); rng.seed = idx * 31 + 7
	finger += 1; stick_f = finger
	_ev(stick_o, true, stick_f)
	var strike_f := -1
	var shot_mid := false; var shot_card := false
	var orbit := 1.0 if idx % 2 == 0 else -1.0
	var dec_t := 0
	_last_us = Time.get_ticks_usec()
	while not asc.over and asc.t < 700.0:
		await process_frame
		var now := Time.get_ticks_usec()
		var fus := now - _last_us; _last_us = now
		if not paused:
			all_us.append(fus)
			if asc.alive_foes() >= 25: frame_us.append(fus)
		if asc.hud.mode == "cards":
			if asc.hud.open_t > 0.6:
				if shots != "" and not shot_card and asc.level >= 3: shot_card = true; await _shot(shots + "_cards.png")
				var pick := _choose(asc, rng)
				await tap(asc.hud.target("card%d" % pick))
			continue
		if not is_instance_valid(play.player): continue
		dec_t -= 1
		if dec_t > 0: continue
		dec_t = 2
		var p: Critter = play.player
		if str(args.get("tough", "0")) == "1" and asc.t < 240.0: p.hp = maxf(p.hp, p.hp_max * 0.4)          # screenshots only: keep the animal alive long enough to reach a busy wave (never in the measured runs)
		# kite: away from the nearby foes' centre, circling; toward pickups when nothing is close
		var away := Vector2.ZERO; var near := 0; var closest := 1e9
		for f in asc.foes:
			if not is_instance_valid(f["c"]): continue
			var c: Critter = f["c"]
			var d := c.position - p.position
			if d.length() < 320.0: away -= d.normalized() * (320.0 - d.length()) * (3.0 if str(f["tier"]) != "fodder" else 1.0); near += 1
			closest = minf(closest, d.length())
		var want := Vector2.ZERO
		if near > 0:
			want = away.normalized().rotated(0.9 * orbit)
			if near < 4 and p.hp / p.hp_max > 0.35: want = (_nearest(asc, p) - p.position).normalized()          # few foes and healthy: go and fight
			elif closest > 90.0 and p.hp / p.hp_max > 0.5: want = (want + (_nearest(asc, p) - p.position).normalized() * 0.8).normalized()
		elif not asc.orbs.is_empty():
			var bo: Vector2 = asc.orbs[0]["p"]
			for o in asc.orbs: if (o["p"] as Vector2).distance_to(p.position) < bo.distance_to(p.position): bo = o["p"]
			want = (bo - p.position).normalized()
		elif not asc.foes.is_empty():
			want = (_nearest(asc, p) - p.position).normalized()
		if rng.randf() < 0.02: orbit = -orbit
		_drag(stick_o + want * 80.0, stick_f)
		# manual mode: hold STRIKE while something is in reach
		if not asc.auto_attack:
			var inreach := closest < float(p.ph["L"]) * 0.62 + 40.0
			if inreach and strike_f < 0: finger += 1; strike_f = finger; _ev(play.touch.button_center("strike"), true, strike_f)
			elif not inreach and strike_f >= 0: _ev(play.touch.button_center("strike"), false, strike_f); strike_f = -1
		# dodge when hurt and crowded
		if near >= 4 and closest < 60.0 and p.stamina > 0.5 and rng.randf() < 0.25:
			finger += 1; var df := finger
			_ev(play.touch.button_center("dodge"), true, df); _ev(play.touch.button_center("dodge"), false, df)
		if shots != "" and not shot_mid and asc.alive_foes() >= 14: shot_mid = true; _shot(shots + "_mid.png")
	if strike_f >= 0: _ev(Vector2.ZERO, false, strike_f)
	_ev(stick_o, false, stick_f)
	await frames(30)
	if shots != "": _shot(shots + "_result.png")
	var lu: Array = asc.levelups
	var res := {"t": snappedf(asc.t, 0.1), "triumph": asc.triumph, "kills": asc.kills, "level": asc.level, "first_lvl": snappedf(float(lu[0]), 0.1) if not lu.is_empty() else -1.0,
		"lvl_per_min": snappedf(float(lu.size()) / maxf(asc.t / 60.0, 0.01), 0.01), "lvl_at_90": lu.filter(func(x): return float(x) <= 90.0).size(), "picks": asc.picks.map(func(pk): return pk[1]),
		"evos": asc.evolved.keys(), "bosses": asc.bosses, "max_foes": asc.max_alive_seen, "score": int(asc.result.get("score", 0)), "killer": str(asc.result.get("killer", ""))}
	res.merge(info)
	# back to the title with the result card's own button
	await frames(20)
	await tap(asc.hud.target("title"))
	await frames(20)
	if main.title == null or not is_instance_valid(main.title):
		print("NOTE the TITLE tap on the result card did not register; calling it directly"); asc.to_title()
	return res

func _nearest(asc: Ascent, p: Critter) -> Vector2:
	var best := p.position + Vector2(1, 0); var bd := 1e9
	for f in asc.foes:
		if not is_instance_valid(f["c"]): continue
		var d: float = (f["c"] as Critter).position.distance_to(p.position)
		if d < bd: bd = d; best = (f["c"] as Critter).position
	return best

## Card policy: take an evolution when offered, else prefer stacking what we have (like a player chasing an evolution), else random.
func _choose(asc: Ascent, rng: RandomNumberGenerator) -> int:
	for i in asc.cards.size(): if str(asc.cards[i]["kind"]) == "evo": return i
	for i in asc.cards.size(): if asc.owned.has(asc.cards[i]["id"]) and rng.randf() < 0.6: return i
	return rng.randi() % asc.cards.size()

func _shot(path: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("shot ", path, " ", img.get_size())

func _summary(results: Array) -> void:
	var ok := results.filter(func(r): return r.has("t"))
	if ok.is_empty(): print("SUMMARY no runs"); return
	var firsts: Array = ok.map(func(r): return float(r["first_lvl"]))
	var times: Array = ok.map(func(r): return float(r["t"]))
	var lpm: Array = ok.map(func(r): return float(r["lvl_per_min"]))
	var kills: Array = ok.map(func(r): return int(r["kills"]))
	var picks := {}
	for r in ok:
		for pk in r["picks"]: picks[pk] = int(picks.get(pk, 0)) + 1
	var by_sp := {}
	for r in ok:
		var k: String = r["species"]
		if not by_sp.has(k): by_sp[k] = []
		(by_sp[k] as Array).append("%d s%s" % [int(r["t"]), " WIN" if r["triumph"] else ""])
	times.sort(); frame_us.sort(); all_us.sort()
	print("SUMMARY runs=%d triumphs=%d" % [ok.size(), ok.filter(func(r): return r["triumph"]).size()])
	print("SUMMARY first level-up s: mean %.1f  min %.1f  max %.1f" % [_mean(firsts), firsts.min(), firsts.max()])
	print("SUMMARY level-ups per minute: mean %.2f; level-ups by 90 s: %s" % [_mean(lpm), str(ok.map(func(r): return r["lvl_at_90"]))])
	print("SUMMARY kills: mean %.1f  min %d  max %d" % [_mean(kills), kills.min(), kills.max()])
	print("SUMMARY end times (sorted): %s" % str(times.map(func(x): return int(x))))
	print("SUMMARY by species: %s" % str(by_sp))
	print("SUMMARY picks: %s" % str(picks))
	print("SUMMARY evolutions: %s" % str(ok.map(func(r): return r["evos"])))
	if not all_us.is_empty(): print("SUMMARY frame ms all: median %.2f p95 %.2f (n=%d)" % [all_us[all_us.size() / 2] / 1000.0, all_us[int(all_us.size() * 0.95)] / 1000.0, all_us.size()])
	if not frame_us.is_empty(): print("SUMMARY frame ms with 25+ foes: median %.2f p95 %.2f max %.2f (n=%d)" % [frame_us[frame_us.size() / 2] / 1000.0, frame_us[int(frame_us.size() * 0.95)] / 1000.0, frame_us[frame_us.size() - 1] / 1000.0, frame_us.size()])

func _mean(a: Array) -> float:
	var s := 0.0
	for x in a: s += float(x)
	return s / maxf(float(a.size()), 1.0)
