extends SceneTree
# every cue the code names exists, and fight layers match to the sample. godot --headless -s tests/sound.gd
func _init() -> void: _go.call_deferred()
func _go() -> void:
	var bad := 0; var re := RegEx.create_from_string("Sfx\\.(?:play|play_music|sting)\\(\"([a-z_0-9]+)\"")
	for f in ["core/game", "ui/main", "ui/link_lane", "ui/ui", "view/fight", "view/hunt"]:
		for m in re.search_all(FileAccess.get_file_as_string("res://src/%s.gd" % f)):
			var n := m.get_string(1); if n.ends_with("_") or n == "link": continue
			if not ResourceLoader.exists("res://assets/audio/%s.wav" % n): bad += 1; print("FAIL no sound ", n)
	for k in Data.SPECIES: if not ResourceLoader.exists("res://assets/audio/voice_%s.wav" % k): bad += 1; print("FAIL no voice ", k)
	for r in Data.REGIONS:
		var a: AudioStreamWAV = load("res://assets/audio/fight_%s_a.wav" % r.key); var b: AudioStreamWAV = load("res://assets/audio/fight_%s_b.wav" % r.key)
		if absf(a.get_length() - b.get_length()) > .0001 or not a.stereo: bad += 1; print("FAIL layers differ in ", r.key)
	var s: Node = root.get_node("Sfx"); s.fight_music("amber"); await create_timer(1.0).timeout; var pb: bool = s.music.playing; s.intensity(1.0); await create_timer(1.3).timeout
	if not pb or s.heat < .99 or s.sync.get_sync_stream_volume(1) < -1: bad += 1; print("FAIL layer did not rise: playing=%s heat=%.2f" % [pb, s.heat])
	for k in ["rotwood", "ossuary"]: s.fight_music(k); await create_timer(.8).timeout; if not s.music.playing or s.music.stream != s.bank.get("fight_" + k): bad += 1; print("FAIL changing pits leaves no music in ", k)
	if s.bank.keys().any(func(k): return k.begins_with("fight_amber") or k.begins_with("fight_rotwood")): bad += 1; print("FAIL old pit music kept")
	s.fight_music("amber"); s.fight_music("gloamcap"); s.play_music("mus_den"); s.fight_music("amber"); await create_timer(1.2).timeout; if s.music.stream != s.bank.get("fight_amber") or not s.music.playing: bad += 1; print("FAIL quick changes lose the track")
	print("sound: %d failures" % bad); quit(mini(bad, 1))
