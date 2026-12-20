extends Node
## Story layer screenshots -> /tmp/story_*.png
## usage: godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_story.gd [--shots=refuge,dialogue,voice,banner,dungeon,flash,whisper]
var main

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/story_%s.png" % name)
	print("SHOT ", name)

func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout

func _ensure_touch() -> void:
	if not Game.touch:
		Game.touch = true
		var tc = TouchControls.new(); tc.main = main; main.add_child(tc)
		main.move_child(main.story, -1)   # keep the story layer's input ahead of the controls

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(150.0, true).timeout.connect(func(): print("SHOT TIMEOUT"); get_tree().quit())
	var want = ["refuge", "dialogue", "voice", "banner", "dungeon", "flash"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): want = Array(a.substr(8).split(","))
	var st: Story = main.story
	_ensure_touch()
	Game.new_profile(); Game.new_character("nazarite", "Ezra of Ashwick", false)
	Game.profile.runs = 2; Game.profile.intro_seen = true
	Game.profile.silver = 240
	for sid in ["blacksmith", "carpenter"]: Game.rescue(sid)
	Game.profile.erase("story"); st.ensure()
	st.mark_seen("ch3_open")
	if want.any(func(x): return x in ["refuge", "dialogue", "voice", "banner"]):
		main.go_refuge(false)
		await _wait(2.2)
		if "refuge" in want: await _shot("refuge")
		if "dialogue" in want:
			st.play("unlock_forge")
			await _wait(2.4); await _shot("dialogue")
			for i in 2:
				st.dialogue._tap(); await _wait(0.3)
			st.dialogue._tap(); await _wait(0.3)
			st.dialogue._tap(); await _wait(1.6); await _shot("dialogue_you")
			st.dialogue.idx = 99; st.dialogue._finish(); await _wait(0.3)
		if "voice" in want:
			st.play_lines("test_voice", [{"who": "voice", "text": "Come in. We kept your room."}, {"who": "ledger", "text": "Somewhere, a new name is written in your hand."}])
			await _wait(1.6); await _shot("voice")
			st.dialogue._tap(); await _wait(1.8); await _shot("narration")
			st.dialogue.idx = 99; st.dialogue._finish(); await _wait(0.3)
		if "banner" in want:
			main.hud._on_step_done(1, 1, "Bring the carpenter, Hob Tannery, home")
			await _wait(0.5); await _shot("flash")
			main.hud._on_chapter(2)
			await _wait(2.4); await _shot("banner")
	if want.any(func(x): return x in ["dungeon", "whisper", "attack"]):
		Game.profile.story.hints = []
		var roads = Game.gen_roads()
		main.go_run(roads[0])
		await _wait(4.6)
		if "dungeon" in want: await _shot("dungeon")
		if "whisper" in want:
			st.dialogue.whisper("Count the people at supper. Then count the chairs.")
			await _wait(2.2); await _shot("whisper")
		if "attack" in want:
			var p = Game.player; var best = null; var bd = 1e9
			for e in get_tree().get_nodes_in_group("enemies"):
				var d = e.global_position.distance_to(p.global_position)
				if d < bd: bd = d; best = e
			if best:
				for h in ["move", "look"]: st.mark_hint(h)
				st.hints.cur = ""; st.hints._gap = 0.0
				p.global_position = best.global_position + Vector3(0, 0.3, 6.0); p.yaw = 0.0
				await _wait(1.6); await _shot("attack")
	if "title" in want:
		Game.save_game()
		main.show_title(); await _wait(1.6); await _shot("title")
	get_tree().quit()
