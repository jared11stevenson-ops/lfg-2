extends Node
## v0.7 Ashwick town district screenshots (townart). Usage (user args after --):
##   --tool=res://tools/shot_town.gd [--w=entry,square,chapel,inn,mill,graveyard,school,folk,folk2,gate,top] [--q=0|1|2]
## Saves /tmp/town_<name>.png. "gate" is the refuge's east gate with the Town Road (day).
var main
var t: Town
var cam: Camera3D

func _ready() -> void:
	var which: Array = ["entry", "square", "clock", "chapel", "inn", "mill", "graveyard", "school", "folk", "folk2", "gate"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w="): which = Array(a.substr(4).split(","))
		if a.begins_with("--q="): Props.force_quality = int(a.substr(4))
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	for sid in Data.survivors: Game.rescue(sid)
	for b in Data.buildings: Game.profile.buildings[b] = 2
	var town_shots = which.filter(func(w): return w != "gate")
	if not town_shots.is_empty():
		main._clear_world()
		t = Town.new()
		main.add_child(t)
		main.world = t
		t.build()
		await _settle(1.2)
		for w in town_shots: await _shoot(w)
	if "gate" in which:
		main.go_refuge(false)
		await _settle(1.0)
		var r = Game.world
		var p = Game.player
		p.global_position = Vector3(13.0, 0.1, -2.0); p.yaw = -PI / 2 - 0.15
		await _settle(1.0)
		_view(Vector3(9.0, 4.6, 6.5), Vector3(24.0, 1.6, 1.5), 60.0)
		await _save("gate")
		_view(Vector3(15.5, 2.3, 4.2), Vector3(30.0, 2.2, 2.8), 56.0)
		await _save("gate2")
	get_tree().quit()

func _settle(sec: float = 0.6) -> void:
	await get_tree().create_timer(sec).timeout

func _view(pos: Vector3, at: Vector3, fov: float = 60.0) -> void:
	if cam == null or not is_instance_valid(cam) or not cam.is_inside_tree():
		cam = Camera3D.new(); cam.far = 220.0
		Game.world.add_child(cam)
	cam.fov = fov
	cam.global_position = pos
	cam.look_at(at, Vector3.UP)
	cam.make_current()

func _player_at(pos: Vector3, yaw: float) -> void:
	var p = Game.player
	p.global_position = pos; p.yaw = yaw

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/town_%s.png" % name)
	print("saved /tmp/town_%s.png" % name)

func _shoot(w: String) -> void:
	match w:
		"entry":   # the gameplay camera as you walk in under the arch
			if cam: cam.clear_current(false)
			_player_at(Vector3(0, 0.1, 36.0), 0.0)
			Game.player.cam.make_current()
			await _settle(1.2)
		"square":
			_player_at(Vector3(1.5, 0.1, 9.0), 0.0)
			_view(Vector3(9.0, 7.5, 22.0), Vector3(0.0, 3.5, -10.0), 58.0)
		"chapel":
			_player_at(Vector3(12.0, 0.1, -2.0), -PI / 2)
			_view(Vector3(4.0, 5.0, 8.0), Vector3(24.0, 5.0, -5.0), 62.0)
		"inn":
			_player_at(Vector3(-13.0, 0.1, 3.0), PI / 2)
			_view(Vector3(-8.0, 3.2, -5.0), Vector3(-21.0, 3.0, 2.5), 62.0)
		"mill":
			_player_at(Vector3(-17.0, 0.1, -22.0), PI / 2)
			_view(Vector3(-13.0, 4.2, -29.0), Vector3(-27.0, 2.0, -34.5), 62.0)
		"graveyard":
			_player_at(Vector3(24.0, 0.1, -10.5), 0.0)
			_view(Vector3(15.0, 6.0, -9.5), Vector3(28.0, 0.0, -24.0), 62.0)
		"school":
			_player_at(Vector3(6.0, 0.1, 22.0), -PI / 2)
			_view(Vector3(1.0, 3.8, 28.0), Vector3(16.0, 2.2, 21.0), 60.0)
		"folk":    # townsfolk close-up: the widow at the fountain and the boy at the clock
			_view(Vector3(-1.4, 1.7, 0.4), Vector3(-3.5, 1.35, 1.6), 46.0)
		"folk2":   # a line-up of all eight, brought together for the shot
			var ids: Array = t.npcs.keys()
			for i in ids.size():
				var rig: Node3D = t.npcs[ids[i]]
				rig.position = Vector3(-5.6 + i * 1.6, 0, 26.0)
				rig.rotation.y = PI
			Game.player.global_position = Vector3(0, 0.1, 16.0)
			_view(Vector3(0.0, 1.6, 31.5), Vector3(0.0, 1.1, 26.0), 56.0)
			await _settle(0.4)
		"clock":
			_player_at(Vector3(2.0, 0.1, -8.0), 0.0)
			_view(Vector3(6.0, 3.0, -4.0), Vector3(0.0, 9.0, -15.0), 60.0)
		"top":
			_view(Vector3(0, 95, 30), Vector3(0, 0, 0), 60.0)
	await _settle(0.5)
	await _save(w)
	print("  %s: draw calls %d, primitives %d, objects %d" % [w, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
