extends Node
## v1.0 finale screenshots: the campfire title, three Dawn Road moments, the ending's frames, the credits.
## xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_finale.gd [--only=a,b]
## Saves /tmp/finale/<name>.png
var main
var out := "/tmp/finale"
var only: Array = []

func _want(n: String) -> bool:
	return only.is_empty() or n in only

func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout

func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, nm])
	print("shot ", nm)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = Array(a.substr(7).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	Game.autotest = true   # never write the player's save
	Game.touch = true
	Game.new_profile()
	Game.new_character("nazarite", "Shot", false)
	Game.profile.intro_seen = true
	for sid in Data.survivors: Game.rescue(sid)
	Game.profile.ended = true; Game.profile.cycle = 1
	Game.profile.story = {"v": 1, "ch": 8, "step": 0, "seen": main.story.data.scenes.keys(), "hints": main.story.data.hints.keys(), "walked": [], "tiers": {}, "extracts": 20, "known": Game.profile.survivors.duplicate()}
	if _want("title"):
		main.show_title()
		await _wait(3.0)
		await _shot("title")
	if _want("road_dark") or _want("road_watchers") or _want("road_field") or _want("end_a") or _want("credits_title"):
		var d: DawnRoad = main.story.start_dawn(false)
		await _wait(1.0)
		var p: Player = d.player
		p.input_enabled = false
		if _want("road_dark"):
			d.jump_to(18.0)
			await _wait(2.5)
			p.yaw += 2.75; p.pitch = -0.18
			await _wait(0.4)
			await _shot("road_dark")
		if _want("road_watchers"):
			d.jump_to(84.0)
			await _wait(3.2)
			var tg := d.tangent(84.0)
			p.yaw = atan2(-tg.x, -tg.z) + 0.7; p.pitch = -0.12
			await _wait(0.4)
			await _shot("road_watchers")
		if _want("road_field"):
			d.jump_to(124.0)
			await _wait(2.5)
			var tg2 := d.tangent(124.0)
			p.yaw = atan2(-tg2.x, -tg2.z) + 0.35; p.pitch = -0.1
			await _wait(0.4)
			await _shot("road_field")
		if _want("end_a") or _want("credits_title"):
			p.input_enabled = true
			d.jump_to(d.L - 8.5)
			await _wait(4.0)
			var e: Ending = d.ending
			if e:
				p.global_position = d.end_frame().base + Vector3(0, 0.05, 0)
				for n in [["end_a", 9.0], ["end_b", 18.5], ["end_c", 29.0], ["end_d", 44.0], ["end_e", 56.0]]:
					e.seek(n[1])
					await _wait(0.5)
					e.seek(n[1])
					await _shot(n[0])
				e._start_credits()
				await _wait(0.2)
				e.credits.seek(4.0); await _wait(0.3)
				await _shot("credits_title")
				e.credits.seek(22.0); await _wait(0.3)
				await _shot("credits_mid")
				e.credits.seek(37.5); await _wait(0.3)
				await _shot("credits_end")
	get_tree().quit()
