extends Node
## Audio tour: title -> refuge -> woods -> combat -> death, printing the music state.
## Run with movie maker to capture the actual in-game mix:
##   xvfb-run -a godot --path . --resolution 640x360 --write-movie /tmp/tour.avi --fixed-fps 30 -- --tool=res://tools/audio/audio_tour.gd
## then: python3 tools/audio/mixcheck.py /tmp/tour.avi
var main
var _t := 0.0

func _log(s: String) -> void:
	print("[audio_tour %5.1fs] %s | music=%s amb=%s streams=%d" % [_t, s, Sfx.current_music(), str(Sfx._amb.keys()), Sfx.streams.size()])

func _process(dt: float) -> void:
	_t += dt

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	var missing: Array = []
	for id in Sfx.SFX_FILES:
		if not Sfx.has_sound(id): missing.append(id)
	print("[audio_tour] missing sfx ids: ", missing)
	await _wait(5.0)
	_log("title")
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	main.go_refuge(false)
	await _wait(1.0)
	var p = Game.player
	p.bot = true
	p.bot_move = Vector2(0, -1)
	await _wait(3.0)
	_log("refuge walking")
	Sfx.play("click"); Sfx.ui("open"); await _wait(0.4); Sfx.ui("close")
	p.bot_move = Vector2.ZERO
	Sfx.play("levelup")
	await _wait(3.0)
	_log("refuge")
	var roads = Game.gen_roads()
	main.go_run(roads[0])
	await _wait(1.0)
	p = Game.player
	p.bot = true
	p.bot_move = Vector2(0.3, -1).normalized()
	await _wait(5.0)
	_log("woods " + str(Game.world.road.biome))
	Sfx.play("pickup", -8); await _wait(0.3)
	Sfx.play("pickup", 0.0, 0.7); await _wait(0.6)
	Sfx.play("loot_rare", -4); await _wait(0.6)
	Sfx.play("door"); await _wait(1.0)
	# find the nearest pack, teleport next to it and fight
	var best = null; var bd = 1e9
	for e in get_tree().get_nodes_in_group("enemies"):
		var d = e.global_position.distance_to(p.global_position)
		if d < bd: bd = d; best = e
	if best:
		p.global_position = best.global_position + Vector3(0, 0.2, 5.0)
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.global_position.distance_to(best.global_position) < 14.0: e.wake(p)
	p.bot_move = Vector2(0, -1)
	for i in 16:
		p.bot_cast[0] = (i % 2 == 0)
		await _wait(0.5)
		if i == 4: Sfx._hurt_t = Sfx._now
		if i % 4 == 0: _log("fight")
	p.bot_cast[0] = false
	p.bot_move = Vector2.ZERO
	p.invuln = 99.0
	p.hp = p.max_hp * 0.2
	await _wait(3.0)
	_log("low life (heartbeat + muffle)")
	Game.paused_ui = true
	await _wait(1.5)
	_log("panel open")
	Game.paused_ui = false
	p.hp = p.max_hp
	p.invuln = 0.0
	await _wait(1.0)
	Sfx.play("hurt", -6)
	await _wait(0.5)
	Sfx.play("death")
	await _wait(0.2)
	_log("dead")
	await _wait(7.0)
	_log("after death sting")
	get_tree().quit()
