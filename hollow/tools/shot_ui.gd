extends Node
## UI screenshot pass: title, class select, refuge HUD (touch), combat, boss, panels -> /tmp/ui_*.png
## usage: godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_ui.gd [--shots=title,hud]
var main

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/ui_%s.png" % name)
	print("SHOT ", name)

func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout

func _ensure_touch() -> void:
	if not Game.touch:
		Game.touch = true
		var tc = TouchControls.new(); tc.main = main; main.add_child(tc)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(110.0, true).timeout.connect(func(): print("SHOT TIMEOUT"); get_tree().quit())
	var want = ["title", "class", "refuge", "combat", "boss", "inv", "tree", "skills", "roads", "station"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): want = Array(a.substr(8).split(","))
	if "title" in want:
		main.show_title(); await _wait(1.6); await _shot("title")
	if "class" in want:
		Game.new_profile(); main.show_class_select(false); await _wait(1.6); await _shot("class")
	if want.any(func(x): return x in ["refuge", "inv", "tree", "skills", "roads", "station", "codex", "pause", "prompt"]):
		Game.new_profile(); Game.new_character("nazarite", "Ezra of Ashwick", false)
		Game.profile.silver = 420
		for m in Game.profile.mats: Game.profile.mats[m] = 12
		for sid in Data.survivors: Game.rescue(sid) if Game.has_method("rescue") else null
		for i in 9: Game.add_item(Items.generate(8, Game.rng, ["rare", "magic", "normal"][i % 3]), false)
		Game.ch().points = 6
		_ensure_touch()
		main.go_refuge(false)
		await _wait(2.0)
		if "refuge" in want:
			Game.msg("Hob raised the Watchtower to tier II.", Color(0.6, 1, 0.7))
			Game.msg("Learned Pillars Down", Color(1, 0.9, 0.5))
			await _wait(0.4); await _shot("refuge")
		if "inv" in want:
			main.open_inventory(); await _wait(0.3)
			var c = Game.ch()
			if not c.bag.is_empty(): main.cur_sel = c.bag[0]; main.sel_loc = "bag"; main._inv_refresh()
			await _wait(0.3); await _shot("inv"); main._close_panel()
		if "tree" in want:
			main.open_tree(); await _wait(0.5); await _shot("tree"); main._close_panel()
		if "skills" in want:
			main.open_skills(); await _wait(0.4); await _shot("skills"); main._close_panel()
		if "roads" in want:
			main.open_roads(); await _wait(0.4); await _shot("roads"); main._close_panel()
		if "prompt" in want:
			var p: Player = Game.player
			for n in get_tree().get_nodes_in_group("interactables"):
				if n.kind == "milepost":
					p.global_position = n.global_position + Vector3(0, 0.2, 1.6); p.yaw = 0.0
			await _wait(0.8); await _shot("prompt")
		if "codex" in want:
			for id in Data.codex_order.slice(0, 3): Game.profile.codex.append(id)
			main.open_codex(); await _wait(0.4); await _shot("codex"); main._close_panel()
		if "pause" in want:
			main._pause_menu(); await _wait(0.4); await _shot("pause"); main._close_panel()
		if "station" in want:
			var sid = Data.survivors.keys()[0]
			for k in Data.survivors:
				if Data.survivors[k].service == "forge": sid = k
			main.open_station(sid); await _wait(0.4); await _shot("station"); main._close_panel()
	if "touchtest" in want:
		_ensure_touch()
		Game.new_profile(); Game.new_character("nazarite", "T", false)
		main.go_refuge(false); await _wait(1.0)
		var tc: TouchControls = null
		for ch in main.get_children(): if ch is TouchControls: tc = ch
		tc._layout()
		var ev = InputEventScreenTouch.new(); ev.index = 0; ev.pressed = true; ev.position = tc.stick_rest
		Input.parse_input_event(ev); await get_tree().process_frame
		var dr = InputEventScreenDrag.new(); dr.index = 0; dr.position = tc.stick_rest + Vector2(0, -140); dr.relative = Vector2(0, -140)
		Input.parse_input_event(dr); await get_tree().process_frame
		print("TOUCH move_fwd=", Input.get_action_strength("move_fwd"))
		var sk = InputEventScreenTouch.new(); sk.index = 1; sk.pressed = true; sk.position = tc.btns[0][1]
		Input.parse_input_event(sk); await get_tree().process_frame
		print("TOUCH skill1=", Input.is_action_pressed("skill1"))
		await _wait(0.4)
		var up = InputEventScreenTouch.new(); up.index = 1; up.pressed = false; up.position = tc.btns[0][1]
		Input.parse_input_event(up)
		var up0 = InputEventScreenTouch.new(); up0.index = 0; up0.pressed = false; up0.position = tc.stick_rest
		Input.parse_input_event(up0); await get_tree().process_frame
		print("TOUCH released move=", Input.get_action_strength("move_fwd"), " skill1=", Input.is_action_pressed("skill1"))
		var mb = InputEventScreenTouch.new(); mb.index = 2; mb.pressed = true; mb.position = tc.menu[tc.menu.size() - 1][1]
		print("TOUCH menu action=", tc.menu[tc.menu.size() - 1][0])
		Input.parse_input_event(mb); await get_tree().process_frame; await get_tree().process_frame
		print("TOUCH panel_open=", main.panel != null)
		await _shot("touchtest")
		main._close_panel()
	if "desk" in want:
		Game.new_profile(); Game.new_character("prophet", "Ione of Ashwick", false)
		main.go_run(Game.gen_roads()[0])
		await _wait(1.5)
		Game.player.cd[1] = 2.0
		Game.msg("The fog thickens.", Color(0.7, 0.6, 1.0))
		await _wait(0.3); await _shot("desk")
	if "intro" in want:
		_ensure_touch()
		Game.new_profile(); Game.new_character("nazarite", "Ezra of Ashwick", false)
		main.go_refuge(true); await _wait(1.5); await _shot("intro"); main._close_panel()
	if "combat" in want or "boss" in want or "feel" in want:
		Game.new_profile(); Game.new_character("exorcist", "Mara of Ashwick", false)
		_ensure_touch()
		main.go_run(Game.gen_roads()[1])
		await _wait(1.0)
		var p: Player = Game.player
		if "combat" in want:
			var best = null; var bd = 1e9
			for e in get_tree().get_nodes_in_group("enemies"):
				if e is Boss: continue
				var d = e.global_position.distance_to(p.global_position)
				if d < bd: bd = d; best = e
			if best:
				p.global_position = best.global_position + Vector3(0, 0.2, 4.0); p.yaw = 0.0
				best.aware = false
			await _wait(0.8)
			Game.run.dread = 58.0
			p.hp = p.max_hp * 0.27
			p.cd[2] = 3.0; p.cd[3] = 0.6
			p.add_buff("blessing", 12.0, [], [], Color(1, 0.85, 0.4)) if p.has_method("add_buff") else null
			if best:
				best.take_hit({"src": p, "dmg": {"phys": 14.0}, "crit": false})
				await _wait(0.12)
				best.take_hit({"src": p, "dmg": {"fire": 48.0}, "crit": true})
				await _wait(0.1)
				best.take_hit({"src": p, "dmg": {"holy": 9.0}, "crit": false})
			await _wait(0.16)
			await _shot("combat")
		if "feel" in want:
			var tgt = null
			for e in get_tree().get_nodes_in_group("enemies"):
				if e is Boss or not e.alive: continue
				if tgt == null or e.global_position.distance_to(p.global_position) < tgt.global_position.distance_to(p.global_position): tgt = e
			if tgt:
				tgt.revive_chance = 0.0
				tgt.take_hit({"src": p, "dmg": {"fire": 99999.0}, "crit": true})
			await _wait(1.85)
			await _shot("dissolve")
			p.hp = p.max_hp
			p._start_dodge(Vector3(1, 0, 0))
			await _wait(0.16)
			await _shot("feel")
		if "boss" in want and Game.world is Dungeon and Game.player and is_instance_valid(Game.player):
			p = Game.player
			var d: Dungeon = Game.world
			var b = d.boss
			if b:
				p.hp = p.max_hp
				p.global_position = b.global_position + Vector3(0, 0.3, 9.0); p.yaw = 0.0
				b.activate()
				await _wait(1.2)
				b.hp = b.max_hp * 0.52
				await _wait(1.0)
				await _shot("boss")
	if "died" in want:
		main._on_run_done({"ok": false, "hardcore": false, "lost_items": 3, "lost_silver": 42, "kills": 7, "silver": 0, "items": 0, "mats": {}})
		await _wait(1.2); await _shot("died")
	if "returned" in want:
		main._on_run_done({"ok": true, "kills": 23, "silver": 140, "items": 4, "mats": {"iron": 3, "salt": 1}})
		await _wait(1.2); await _shot("returned")
	get_tree().quit()
