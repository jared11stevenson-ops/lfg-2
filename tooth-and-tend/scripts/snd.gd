extends Node
# Sound effects from a small voice pool, plus two-layer music that follows the intensity of the scene.
var lib := {}
var pool: Array[AudioStreamPlayer] = []
var turn := 0
var mus := {}
var mode := "home"
var heat := 0.0
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for i in 14: var p := AudioStreamPlayer.new(); add_child(p); pool.append(p)
	for n in ["ui", "ok", "no", "coin", "whoosh", "light", "heavy", "block", "parry", "land", "quake", "ko", "bell", "eat", "sip", "scrub", "heal", "pop", "sad", "level", "gong", "charge", "growl", "growl2", "roar", "howl"]: lib[n] = load("res://assets/audio/%s.ogg" % n)
	for n in ["fight_low", "fight_high", "home_day", "home_night"]:
		var p := AudioStreamPlayer.new(); var st: AudioStreamOggVorbis = load("res://assets/audio/music_%s.ogg" % n); st.loop = true; p.stream = st; p.volume_db = -60; add_child(p); mus[n] = p
func play(n: String, vol := 1.0, pitch := 1.0) -> void:
	if not Store.prefs.sfx or not lib.has(n): return
	turn = (turn + 1) % pool.size(); var p := pool[turn]; p.stream = lib[n]; p.volume_db = linear_to_db(vol * .8); p.pitch_scale = pitch * randf_range(.95, 1.05); p.play()
func voice(v: float, dur := .8, vol := .6, howl := false) -> void:
	var n := "howl" if howl and dur > .8 else "roar" if dur > 1.1 else "growl" if dur > .55 else "growl2"
	play(n, clampf(vol * 1.4, 0, 1.2), v / {"howl": 1.1, "roar": .85, "growl": 1.0, "growl2": 1.1}[n])
func _process(dt: float) -> void:
	for n in mus:
		var p: AudioStreamPlayer = mus[n]; var on: bool = n.begins_with(mode) and Store.prefs.music; var hi: bool = n.ends_with("high") or n.ends_with("night"); var h := clampf(heat, 0, 1)
		var want := (sqrt(h if hi else 1 - h) if on else 0.0) * .5; var c := move_toward(db_to_linear(p.volume_db), want, dt * .7)
		p.volume_db = linear_to_db(maxf(c, .001))
		if on and not p.playing: for q in mus: if mus[q].playing and q.begins_with(mode): p.play(mus[q].get_playback_position()); break
		if on and not p.playing: p.play()
		elif not on and c <= .002 and p.playing: p.stop()
