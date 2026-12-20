extends Node
## Positional audio check (run with --write-movie, then mixcheck.py): music/ambience muted,
## the same sound at 0 m (t=3), 30 m behind (t=6), 12 m to the camera's right (t=9), left (t=12).
var main

func _ready() -> void:
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	main.go_run(Game.gen_roads()[0])
	await get_tree().create_timer(1.0).timeout
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Ambience"), true)
	Sfx.set_process(false)
	for e in get_tree().get_nodes_in_group("enemies"): e.queue_free()
	await get_tree().create_timer(2.0).timeout
	var p = Game.player
	var cam: Camera3D = get_viewport().get_camera_3d()
	var right: Vector3 = cam.global_transform.basis.x
	var back: Vector3 = cam.global_transform.basis.z
	var tests = [Vector3.ZERO, back * 30.0, right * 12.0, -right * 12.0]
	for off in tests:
		Sfx.play_id_at("bell_small", p.global_position + off, 0.0, 1.0, 0.0)
		print("[pos_test] played at offset ", off)
		await get_tree().create_timer(3.0).timeout
	get_tree().quit()
