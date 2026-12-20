extends Node
## v0.5 Night Siege world-art screenshots (nightart). Usage (user args after --):
##   --tool=res://tools/shot_siege.gd [--w=dusk,night,wards,knocker,dawn,top] [--q=0|1|2]
## Saves /tmp/siege_<name>.png. The refuge is fully grown (every survivor, wall tier 2: three gates).
var main
var r: Refuge
var cam: Camera3D

func _ready() -> void:
	var which = ["dusk", "night", "wards", "knocker", "dawn", "top"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w="): which = a.substr(4).split(",")
		if a.begins_with("--q="): Props.force_quality = int(a.substr(4))
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	for sid in Data.survivors: Game.rescue(sid)
	for b in Data.buildings: Game.profile.buildings[b] = 2
	main.go_refuge(false)
	await get_tree().create_timer(0.8).timeout
	r = Game.world
	for w in which:
		await _shoot(w)
	get_tree().quit()

func _settle(sec: float = 0.6) -> void:
	await get_tree().create_timer(sec).timeout

func _view(pos: Vector3, at: Vector3, fov: float = 62.0) -> void:
	if cam == null:
		cam = Camera3D.new(); cam.far = 200.0
		r.add_child(cam)
	cam.fov = fov
	cam.global_position = pos
	cam.look_at(at, Vector3.UP)
	cam.make_current()

func _player_view(pos: Vector3, yaw: float) -> void:
	if cam: cam.clear_current(false)
	var p = Game.player
	p.global_position = pos; p.yaw = yaw
	p.cam.make_current()

func _posts_now() -> void:
	for n in r.npcs: n.rig.position = n.home

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/siege_%s.png" % name)
	print("saved /tmp/siege_%s.png" % name)

func _knocker() -> Node3D:
	var def: Dictionary = Data.bosses.get("knocker", {}).get("model", {}).duplicate()
	def["id"] = "knocker"
	var rig = Models.build(def)
	r.add_child(rig)
	return rig

func _shoot(w: String) -> void:
	match w:
		"dusk":
			# the bell rings as you come home: warm low light, the gates' torches not yet lit
			r.set_time_of_day(0.4)
			r.ring_bell()
			_player_view(Vector3(1.5, 0.1, 13.5), 0.55)
			await _settle(0.9)
			await _save("dusk")
		"night":
			r.set_time_of_day(1.0)
			_posts_now()
			var segs = r.palisade_segments()
			# the east gate battered, a run beside it smashed open, another clawed
			if segs.size() == 34:
				segs[0].set_damage(0.5); segs[1].set_damage(1.0); segs[33].set_damage(0.6)
			_view(Vector3(11.0, 3.2, 6.5), Vector3(22.5, 1.2, 0.5), 64.0)
			await _settle(0.8)
			await _save("night")
		"wards":
			r.set_time_of_day(0.85)
			_posts_now()
			r.place_ward("salt", 0)
			r.place_ward("caltrops", 1)
			r.place_ward("brazier", 2)
			r.place_ward("salt", 3)
			r.place_ward("brazier", 14)
			r.show_ward_spots(true)
			_view(Vector3(9.5, 4.0, 6.0), Vector3(17.5, 0.3, -0.5), 60.0)
			await _settle(0.8)
			await _save("wards")
		"knocker":
			r.set_time_of_day(1.0)
			_posts_now()
			r.show_ward_spots(false)
			var k = _knocker()
			k.global_position = Vector3(-24.2, 0, 3.4)
			k.rotation.y = -PI / 2   # facing in over the wall, toward the hearth
			_view(Vector3(-10.5, 1.8, 1.5), Vector3(-23.0, 4.6, -1.8), 60.0)
			await _settle(0.8)
			await _save("knocker")
			k.queue_free()
		"knocker_close":
			r.set_time_of_day(1.0)
			var k2 = _knocker()
			k2.global_position = Vector3(1.0, 0, 13.0)
			k2.rotation.y = PI + 0.3
			_view(Vector3(2.0, 3.6, 21.5), Vector3(1.0, 4.2, 13.0), 56.0)
			await _settle(0.8)
			await _save("knocker_close")
			k2.queue_free()
		"dawn":
			r.set_time_of_day(1.0)
			await _settle(0.1)
			for k in 8:
				r.set_time_of_day(1.0 - (k + 1) * 0.08)   # coming back down: the dawn palette
			r.clear_wards()
			_view(Vector3(11.5, 2.4, 7.5), Vector3(22.0, 1.2, 0.0), 64.0)
			await _settle(0.9)
			await _save("dawn")
		"top":
			r.set_time_of_day(1.0)
			_posts_now()
			r.show_ward_spots(true)
			_view(Vector3(0, 33.0, 27.0), Vector3(0, 0, 1.5), 52.0)   # the siege's build-mode camera
			await _settle(0.8)
			await _save("top")
		"day":
			r.set_time_of_day(0.0)
			_player_view(Vector3(1.5, 0.1, 13.5), 0.55)
			await _settle(0.8)
			await _save("day")
