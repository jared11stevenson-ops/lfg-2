extends Node
## Autoload "Sfx": pooled one-shots plus one crossfading music channel.
var pool: Array[AudioStreamPlayer] = []; var idx := 0; var music: AudioStreamPlayer; var amb: AudioStreamPlayer; var track := ""; var bank := {}; var last := {}; var sync: AudioStreamSynchronized; var heat := 0.0; var heat_to := 0.0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 14: var p := AudioStreamPlayer.new(); add_child(p); pool.append(p)
	music = AudioStreamPlayer.new(); add_child(music); amb = AudioStreamPlayer.new(); add_child(amb)
func stream(n: String, loop := false) -> AudioStream:
	var id := n + str(loop)
	if not bank.has(id):
		var s: AudioStreamWAV = load("res://assets/audio/%s.wav" % n); if loop: s = s.duplicate(); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate)
		bank[id] = s
	return bank[id]
func play(n: String, vol := 0.0, pitch := 1.0, jitter := .06) -> void:
	var now := Time.get_ticks_msec(); if now - int(last.get(n, -99)) < 28: return
	last[n] = now; if Game.cfg.sfx <= 0: return
	var p := pool[idx % pool.size()]; idx += 1; p.stream = stream(n); p.volume_db = vol + linear_to_db(Game.cfg.sfx); p.pitch_scale = pitch * randf_range(1 - jitter, 1 + jitter); p.play()
func play_music(n: String, vol := -9.0) -> void:
	if n == track: return
	track = n; var tw := create_tween(); tw.tween_property(music, "volume_db", -50.0, .5); tw.tween_callback(_swap.bind(n)); if n != "": tw.tween_property(music, "volume_db", vol + linear_to_db(maxf(.001, Game.cfg.music)), .7)
func _swap(n: String) -> void:   # by the time the old track has faded, something newer may have been asked for
	if n != track: return
	music.stop()
	if n != "": music.stream = bank[n] if n.begins_with("fight_") else stream(n, true); music.play()
## Fight music: two layers that never leave step. The second one rises with the bout.
func fight_music(region: String) -> void:
	var id := "fight_" + region
	for k in bank.keys(): if k.begins_with("fight_") and not k.begins_with(id): bank.erase(k)
	if not bank.has(id):
		var s := AudioStreamSynchronized.new(); s.stream_count = 2; s.set_sync_stream(0, stream(id + "_a", true)); s.set_sync_stream(1, stream(id + "_b", true)); bank[id] = s
	sync = bank[id]; heat = 0; heat_to = 0; sync.set_sync_stream_volume(1, -60.0); play_music(id)
func intensity(x: float) -> void: heat_to = clampf(x, 0, 1)
func sting(n: String) -> void: play_music(""); play(n, 0, 1.0, 0)
func _process(d: float) -> void:
	if sync == null or not track.begins_with("fight_"): return
	var was := heat; heat = move_toward(heat, heat_to, d * (.9 if heat_to > heat else .25)); if heat != was: sync.set_sync_stream_volume(1, linear_to_db(maxf(.001, heat)))
func ambience(on: bool) -> void:
	if on: amb.stream = stream("crowd", true); amb.volume_db = -20 + linear_to_db(maxf(.001, Game.cfg.sfx)); amb.play()
	else: amb.stop()
func haptic(ms: int) -> void: if Game.cfg.haptics: Input.vibrate_handheld(ms)
