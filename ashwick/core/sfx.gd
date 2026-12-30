extends Node
## Pooled sound effects and crossfading music.
var pool: Array[AudioStreamPlayer] = []; var ix := 0; var lib := {}; var last := {}; var mus: Array[AudioStreamPlayer] = []; var cur := ""; var side := 0
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -0.8; AudioServer.add_bus_effect(0, lim) # 300 hits at once must not clip
	for i in 14: var p := AudioStreamPlayer.new(); add_child(p); pool.append(p)
	for i in 2: var p := AudioStreamPlayer.new(); add_child(p); mus.append(p)
var heat_v := 0.0; var sync: AudioStreamSynchronized = null
func _layers(n: String) -> AudioStream: ## m_x.ogg plus m_x_2 and m_x_3 become one stream whose layers follow heat()
	if not ResourceLoader.exists("res://assets/audio/%s_2.ogg" % n): return null
	if not lib.has(n + "#"):
		var y := AudioStreamSynchronized.new(); y.stream_count = 3
		for i in 3: var q := _get_stream(n if i == 0 else "%s_%d" % [n, i + 1]) as AudioStreamOggVorbis; q.loop = true; y.set_sync_stream(i, q)
		lib[n + "#"] = y
	return lib[n + "#"]
func heat(v: float, d := 1.0) -> void: ## 0 drums, 0.5 strings, 1 everything
	heat_v = lerpf(heat_v, clampf(v, 0, 1), minf(1, d)); if sync == null: return
	sync.set_sync_stream_volume(1, linear_to_db(maxf(0.0001, smoothstep(0.12, 0.45, heat_v)))); sync.set_sync_stream_volume(2, linear_to_db(maxf(0.0001, smoothstep(0.5, 0.9, heat_v))))
func _get_stream(n: String) -> AudioStream:
	if not lib.has(n): var p := "res://assets/audio/%s.ogg" % n; lib[n] = load(p) if ResourceLoader.exists(p) else null
	return lib[n]
func play(n: String, vol := 0.0, vary := 0.12, gap := 45) -> void:
	var now := Time.get_ticks_msec()
	if now - last.get(n, -999) < gap: return
	last[n] = now; var s := _get_stream(n)
	if s == null: return
	var p := pool[ix]; ix = (ix + 1) % pool.size(); p.stream = s; p.pitch_scale = randf_range(1.0 - vary, 1.0 + vary); p.volume_db = vol + linear_to_db(maxf(0.001, Game.setting("sfx", 0.9))); p.play()
func hit() -> void: play("hit%d" % (randi() % 3), -4.0, 0.18, 35)
func music(n: String, fade := 1.6) -> void:
	if n == cur: return
	cur = n; side = 1 - side; var a := mus[side]; var b := mus[1 - side]; var s := _layers(n); sync = s as AudioStreamSynchronized; heat_v = 0.0; heat(0.0); if s == null: s = _get_stream(n)
	if s is AudioStreamOggVorbis: s.loop = true
	a.stream = s; a.volume_db = -60.0; if s: a.play()
	var tw := create_tween().set_parallel(); tw.tween_property(a, "volume_db", mvol(), fade); tw.tween_property(b, "volume_db", -60.0, fade * 1.3); tw.chain().tween_callback(func(): if b.volume_db < -50.0: b.stop())
var low := 0.0
func mvol() -> float: return linear_to_db(maxf(0.001, Game.setting("music", 0.7))) - 5.0 - low
func duck(on: bool) -> void: ## the music gets out of the way of a voice
	low = 11.0 if on else 0.0; create_tween().tween_property(mus[side], "volume_db", mvol(), 0.8)
func refresh() -> void: mus[side].volume_db = mvol()
