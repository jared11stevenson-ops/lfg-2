extends Node
## Pooled sound effects and crossfading music.
var pool: Array[AudioStreamPlayer] = []; var ix := 0; var lib := {}; var last := {}; var mus: Array[AudioStreamPlayer] = []; var cur := ""; var side := 0
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -0.8; AudioServer.add_bus_effect(0, lim) # 300 hits at once must not clip
	for i in 14: var p := AudioStreamPlayer.new(); add_child(p); pool.append(p)
	for i in 2: var p := AudioStreamPlayer.new(); add_child(p); mus.append(p)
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
	cur = n; side = 1 - side; var a := mus[side]; var b := mus[1 - side]; var s := _get_stream(n)
	if s is AudioStreamOggVorbis: s.loop = true
	a.stream = s; a.volume_db = -60.0; if s: a.play()
	var tw := create_tween().set_parallel(); tw.tween_property(a, "volume_db", mvol(), fade); tw.tween_property(b, "volume_db", -60.0, fade * 1.3); tw.chain().tween_callback(func(): if b.volume_db < -50.0: b.stop())
func mvol() -> float: return linear_to_db(maxf(0.001, Game.setting("music", 0.7))) - 5.0
func refresh() -> void: mus[side].volume_db = mvol()
