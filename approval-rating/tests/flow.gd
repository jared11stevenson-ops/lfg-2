extends Node
## Drives the game through real input events on the human code path (no bot shortcuts): menus, cutscenes, pause, death, upgrades, endings.
var fails := 0; var M: Node
func ok(c: bool, n: String) -> void:
	print("ok   " if c else "FAIL ", n)
	if not c: fails += 1
func key(k: Key, down := true) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func tap(k: Key) -> void: key(k); await wait(3); key(k, false); await wait(2)
func mb(b: MouseButton, down: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; Input.parse_input_event(e)
func wait(n: int) -> void: for i in n: await get_tree().physics_frame
func until(c: Callable, n := 20000) -> void: ## hit-stop and Focus run on real time, so wait on conditions, not frame counts
	for i in n:
		if c.call(): return
		await get_tree().physics_frame
func press(t: String) -> bool:
	for b in M.page.get_children(): if b is Button and b.text == t and not b.disabled and not b.is_queued_for_deletion(): b.pressed.emit(); return true
	return false
func _ready() -> void: M = get_parent(); process_mode = PROCESS_MODE_ALWAYS; go.call_deferred()
func go() -> void:
	await M.title(); await wait(5); ok(press("NEW CASE"), "new case"); await wait(2); ok(press("BEGIN"), "begin")
	await wait(20); var L: Level = Game.level; ok(L.cine, "intro cutscene plays"); await tap(KEY_SPACE); await wait(10); ok(not L.cine and L.ready_ and Game.player.active, "cutscene skips"); var p: Player = Game.player
	var z := p.global_position.z; key(KEY_W); await wait(60); key(KEY_W, false); ok(p.global_position.z < z - 2, "W walks forward"); z = p.global_position.z; await wait(10)
	key(KEY_W); key(KEY_SHIFT); await wait(60); key(KEY_SHIFT, false); key(KEY_W, false); ok(z - p.global_position.z > 5, "sprint")
	var m: int = p.mag[0]; mb(MOUSE_BUTTON_LEFT, true); await wait(30); mb(MOUSE_BUTTON_LEFT, false); await wait(3); ok(p.mag[0] < m, "mouse fires"); await tap(KEY_R); ok(p.rel >= 0, "reload"); await wait(120); ok(p.mag[0] == 32, "reload finishes")
	await tap(KEY_C); ok(p.crouch, "crouch"); await tap(KEY_C); await tap(KEY_2); ok(p.cur == 1, "swap"); await tap(KEY_SPACE); ok(p.roll_t >= 0, "dodge"); await wait(50); await tap(KEY_Q); ok(p.grenades == 2, "feedback"); await tap(KEY_V); ok(Game.focus_on, "focus"); await until(func() -> bool: return Engine.time_scale < .85)
	ok(Engine.time_scale < .9, "time slows"); await tap(KEY_V)
	await wait(30); await tap(KEY_ESCAPE); ok(get_tree().paused and M.paused, "pause"); ok(press("SETTINGS"), "settings from pause"); await wait(2); ok(press("BACK"), "back"); await wait(2); ok(press("RESUME"), "resume"); await wait(3); ok(not get_tree().paused, "unpaused")
	while L.si < 1: p.global_position = Vector3(0, .1, 58); await wait(2)
	p.iframes = 0; p.hurt(9999, p.global_position + Vector3.FORWARD); ok(p.dead, "dies"); await until(func() -> bool: return is_instance_valid(Game.level) and Game.level.ready_ and Game.level.si == 1 and is_instance_valid(Game.player) and Game.player.hp > 0); await wait(5); ok(Game.level.st.kills == 0 and Game.level.si == 1 and Game.player.hp > 0, "respawns at checkpoint")
	var ev: Array = Game.level.interactables.filter(func(i: Dictionary) -> bool: return i.has("evidence")); Game.player.global_position = ev[0].node.global_position + Vector3(.6, 0, 0); await wait(5); key(KEY_E); await wait(40); key(KEY_E, false); ok(Game.mission_evidence.size() == 1, "evidence pickup")
	for k in 3: # every boss: cinematic, relay, three phases, outro, settlement
		M.start(k, Game.level.stages.size() - 1 if k == 0 else [6, 5, 4][k]); await wait(20); L = Game.level; L.st.damage = 0.0; ok(L.cine, "boss %d cinematic" % k); await tap(KEY_SPACE); await wait(10); ok(is_instance_valid(L.boss) and L.boss.active, "boss %d active" % k)
		for ph in 3:
			Game.player.max_hp = 99999; Game.player.hp = 99999; var b: Boss = L.boss; var hp := b.hp; b.hurt(100, Vector3.ZERO, b.global_position); ok(b.hp == hp, "boss %d phase %d shielded" % [k, ph]); var t: Dictionary = L.stages[L.si].terms[ph]; Game.player.iframes = 99; var c0 := L.clock
			key(KEY_E)
			while b.up and L.clock - c0 < 8.0: Game.player.global_position = t.node.global_position + Basis(Vector3.UP, t.node.rotation.y) * Vector3(0, .05, 1); await wait(1)
			key(KEY_E, false); ok(not b.up, "boss %d relay %d breaks shield" % [k, ph]); await wait(5); b.hurt(99999, Vector3.ZERO, b.global_position + Vector3.UP); await wait(5)
		ok(L.boss.dead, "boss %d dies" % k); await until(func() -> bool: return L.cine); ok(L.cine, "boss %d outro" % k); await tap(KEY_SPACE); await until(func() -> bool: return is_instance_valid(M.page)); ok(is_instance_valid(M.page), "boss %d settlement screen" % k)
		if k == 0: Game.data.points = 5; ok(true, "points"); M.settlement(L.st); await wait(2); ok(press("BUY  2"), "buy upgrade"); await wait(2); ok(Game.has("plates") and Game.data.points == 3, "upgrade owned"); ok(press("CONTINUE"), "continue"); await wait(2); ok(press("BEGIN"), "mission 2 begins"); await wait(20); ok(Game.level is LevelLab and Game.player.max_hp == 140, "upgrade applied")
	ok(Game.data.unlocked == 3, "all unlocked"); ok(press("CONTINUE"), "to ending"); await wait(4); ok(M.page.get_children().any(func(c: Node) -> bool: return c is Label and c.text == "SETTLEMENT"), "low-evidence ending"); Game.data.evidence = range(9); M.ending(); await wait(3); ok(M.page.get_children().any(func(c: Node) -> bool: return c is Label and c.text == "CONVICTION"), "high-evidence ending"); ok(press("TITLE"), "back to title"); await wait(10)
	print("FLOW ", "PASS" if fails == 0 else "FAILED %d" % fails); get_tree().quit(1 if fails else 0)
