extends Node
## Checks every music/ambience loop really wraps in Godot: start 0.4 s before the end,
## wait, and expect the player to still be playing near the start of the file.
var main

func _ready() -> void:
	var keys: Array = []
	for k in ["mus_title", "mus_refuge", "mus_pines", "mus_crypt", "mus_flesh", "mus_site", "mus_barrow", "mus_parish",
			"mus_combat", "mus_boss", "amb_forest", "amb_cave", "amb_flesh", "amb_campfire", "amb_site"]:
		keys.append(k)
	var players := {}
	for k in keys:
		var s: AudioStream = Sfx._music_stream(k)
		if s == null:
			print("[loop_test] MISSING ", k)
			continue
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		p.play(s.get_length() - 0.4)
		players[k] = p
	await get_tree().create_timer(1.2).timeout
	var ok := true
	for k in players:
		var p: AudioStreamPlayer = players[k]
		var pos := p.get_playback_position()
		var good := p.playing and pos < 1.2
		ok = ok and good
		print("[loop_test] %-14s len %6.2f playing %s pos %.2f %s" % [k, p.stream.get_length(), p.playing, pos, "OK" if good else "FAIL"])
	print("[loop_test] ", "ALL LOOPS OK" if ok else "LOOP FAILURES")
	for k in players: players[k].stop()
	get_tree().quit()
