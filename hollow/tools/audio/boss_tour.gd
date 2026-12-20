extends Node
## Boss audio flow: woods -> boss theme on activation -> boss slain sting -> woods -> extraction -> victory.
## xvfb-run -a godot --path . --resolution 640x360 --write-movie /tmp/boss.avi --fixed-fps 30 -- --tool=res://tools/audio/boss_tour.gd
var main
var _t := 0.0

func _process(dt: float) -> void:
	_t += dt

func _log(s: String) -> void:
	print("[boss_tour %5.1fs] %s | music=%s" % [_t, s, Sfx.current_music()])

func _ready() -> void:
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	main.go_run(Game.gen_roads()[0])
	await get_tree().create_timer(3.0).timeout
	_log("woods")
	var d: Dungeon = Game.world
	var p: Player = Game.player
	p.invuln = 999.0
	var boss: Boss = null
	for ch in d.get_children():
		if ch is Boss: boss = ch
	if boss == null:
		print("[boss_tour] no boss"); get_tree().quit(); return
	p.global_position = boss.global_position + Vector3(6, 0, 0)
	boss.activate()
	await get_tree().create_timer(4.0).timeout
	_log("boss active")
	boss._die(p)
	await get_tree().create_timer(1.0).timeout
	_log("boss slain")
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.alive and not e is Boss: e.queue_free()
	await get_tree().create_timer(10.0).timeout
	_log("after sting")
	d._finish(true)
	await get_tree().create_timer(1.0).timeout
	_log("finished (victory sting)")
	await get_tree().create_timer(5.0).timeout
	get_tree().quit()
