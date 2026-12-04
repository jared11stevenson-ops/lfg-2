class_name Synth
extends RefCounted
## Procedural sound: every effect is synthesized at startup from oscillators + filtered noise.
const SR := 22050
static var cache: Dictionary = {}

static func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = SR; w.stereo = false
	var b := PackedByteArray(); b.resize(samples.size() * 2)
	for i in samples.size():
		b.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_begin = 0; w.loop_end = samples.size()
	return w

static func _env(t: float, a: float, d: float) -> float:
	return minf(t / maxf(a, 0.0001), 1.0) * exp(-t / maxf(d, 0.0001))

static func make(kind: String) -> AudioStreamWAV:
	if cache.has(kind): return cache[kind]
	var rng := RandomNumberGenerator.new(); rng.seed = hash(kind)
	var n := int(SR * 0.4); var out := PackedFloat32Array()
	var loop := false
	match kind:
		"bite":
			n = int(SR * 0.16); out.resize(n); var lp := 0.0
			for i in n:
				var t := float(i) / SR; lp = lerpf(lp, rng.randf_range(-1, 1), 0.35)
				out[i] = (lp * 0.8 + sin(TAU * 140.0 * t) * 0.5) * _env(t, 0.002, 0.045)
		"hit":
			n = int(SR * 0.22); out.resize(n)
			for i in n:
				var t := float(i) / SR
				out[i] = (sin(TAU * (90.0 - 40.0 * t) * t) * 0.9 + rng.randf_range(-0.3, 0.3)) * _env(t, 0.001, 0.07)
		"swing":
			n = int(SR * 0.18); out.resize(n); var lp2 := 0.0
			for i in n:
				var t := float(i) / SR; lp2 = lerpf(lp2, rng.randf_range(-1, 1), 0.12 + t * 1.5)
				out[i] = lp2 * 0.6 * sin(PI * t / 0.18)
		"step":
			n = int(SR * 0.08); out.resize(n); var lp3 := 0.0
			for i in n:
				var t := float(i) / SR; lp3 = lerpf(lp3, rng.randf_range(-1, 1), 0.2)
				out[i] = lp3 * 0.35 * _env(t, 0.002, 0.02)
		"chirp":
			n = int(SR * 0.25); out.resize(n)
			for i in n:
				var t := float(i) / SR
				var f := 2400.0 + 1400.0 * sin(t * 40.0) + 600.0 * t * 10.0
				out[i] = sin(TAU * f * t) * 0.3 * _env(t, 0.01, 0.08)
		"chime":
			n = int(SR * 0.9); out.resize(n)
			for i in n:
				var t := float(i) / SR
				out[i] = (sin(TAU * 659.0 * t) + 0.6 * sin(TAU * 988.0 * t) + 0.35 * sin(TAU * 1318.0 * t)) * 0.22 * _env(t, 0.005, 0.28)
		"click":
			n = int(SR * 0.05); out.resize(n)
			for i in n:
				var t := float(i) / SR
				out[i] = sin(TAU * 900.0 * t) * 0.3 * _env(t, 0.001, 0.012)
		"death":
			n = int(SR * 0.9); out.resize(n)
			for i in n:
				var t := float(i) / SR
				out[i] = (sin(TAU * (220.0 - 150.0 * t) * t) * 0.5 + sin(TAU * (110.0 - 60.0 * t) * t) * 0.4) * _env(t, 0.01, 0.35)
		"wind":
			loop = true; n = SR * 4; out.resize(n); var lp4 := 0.0
			for i in n:
				var t := float(i) / SR; lp4 = lerpf(lp4, rng.randf_range(-1, 1), 0.04)
				var swell := 0.6 + 0.4 * sin(TAU * t / 4.0)       # period divides loop: seamless
				out[i] = lp4 * 0.55 * swell
		"water":
			loop = true; n = SR * 4; out.resize(n); var lp5 := 0.0
			for i in n:
				var t := float(i) / SR; lp5 = lerpf(lp5, rng.randf_range(-1, 1), 0.09)
				out[i] = lp5 * 0.4 * (0.7 + 0.3 * sin(TAU * t * 2.0 / 4.0 * 3.0))
		_:
			out.resize(n)
	var w := _wav(out, loop)
	cache[kind] = w
	return w

## Voice pool owned by a scene; 2D-positioned one-shots + looping beds.
class Bank extends Node:
	var voices: Array = []
	var beds: Dictionary = {}
	func _ready() -> void:
		if Touch.level >= 2: return          # careful mode: no audio objects at all
		for i in 12:
			var p := AudioStreamPlayer.new(); add_child(p); voices.append(p)
		for k in ["wind", "water"]:
			var p := AudioStreamPlayer.new(); p.stream = Synth.make(k); p.volume_db = -80.0; add_child(p); p.play(); beds[k] = p
	func play(kind: String, vol: float = 1.0, pitch: float = 1.0) -> void:
		if voices.is_empty(): return
		var v: AudioStreamPlayer = null
		for p in voices: if not p.playing: v = p; break
		if v == null: return
		v.stream = Synth.make(kind); v.pitch_scale = pitch * randf_range(0.93, 1.07)
		v.volume_db = linear_to_db(clampf(vol * Settings.sfx, 0.0001, 1.0)); v.play()
	# ---- music: layered procedural loops (core/music.gd), built on a worker thread and cross-faded in when an age changes
	var m_sets: Array = [{}, {}]          # two sets of layer players: one sounding, one fading
	var m_active := -1
	var m_era := -1
	var m_building := -1
	var m_thread: Thread = null
	var m_vol := {}                       # layer -> current linear volume (active set)

	static func build_layers(era: int) -> Dictionary:
		var out := {}
		for k in Music.LAYERS:
			if int(Music.FIRST_ERA[k]) <= era: out[k] = Synth._wav(Music.layer(k, era), true)
		return out

	func _exit_tree() -> void:
		if m_thread != null:
			m_thread.wait_to_finish(); m_thread = null

	func _ensure_music_players() -> void:
		if not m_sets[0].is_empty(): return
		for si in 2:
			for k in Music.LAYERS:
				var p := AudioStreamPlayer.new(); p.volume_db = -80.0; add_child(p); m_sets[si][k] = p

	## Call every frame: era = the player's people's age (0 before a people exists), danger 0..1.
	func update_music(dt: float, era: int, danger: float) -> void:
		if Settings.safe_mode or voices.is_empty(): return          # no worker thread and no looping layers in safe mode
		_ensure_music_players()
		if m_thread != null and not m_thread.is_alive():
			var res: Dictionary = m_thread.wait_to_finish(); m_thread = null
			var ns := 0 if m_active != 0 else 1
			for k in Music.LAYERS:
				var p: AudioStreamPlayer = m_sets[ns][k]
				if res.has(k): p.stream = res[k]; p.volume_db = -80.0
			for k in res: m_sets[ns][k].play()          # all layers start together so they stay in sync
			m_active = ns; m_era = m_building; m_building = -1
			m_vol = {}
		if m_thread == null and era != m_era and Settings.music > 0.001:
			m_building = era
			m_thread = Thread.new(); m_thread.start(Callable(Bank, "build_layers").bind(era))
		var master := Settings.music
		var target := {"pad": 0.55, "bass": 0.5, "pulse": 0.38, "arp": 0.32, "choir": 0.4, "tension": clampf(danger, 0.0, 1.0) * 0.7}
		for si in 2:
			for k in Music.LAYERS:
				var p: AudioStreamPlayer = m_sets[si][k]
				if not p.playing: continue
				var want := 0.0
				if si == m_active and p.stream != null: want = float(target[k]) * master
				var cur: float = float(m_vol.get("%d_%s" % [si, k], 0.0))
				cur = move_toward(cur, want, dt * (0.25 if si == m_active else 0.4))        # slow fades: ages blend into each other
				m_vol["%d_%s" % [si, k]] = cur
				p.volume_db = linear_to_db(maxf(cur, 0.0001))
				if si != m_active and cur <= 0.0002: p.stop()

	func play_stinger(kind: String, vol: float = 0.8) -> void:
		var v: AudioStreamPlayer = null
		for p in voices: if not p.playing: v = p; break
		if v == null: return
		if not Synth.cache.has("st_" + kind): Synth.cache["st_" + kind] = Synth._wav(Music.stinger(kind))
		v.stream = Synth.cache["st_" + kind]; v.pitch_scale = 1.0
		v.volume_db = linear_to_db(clampf(vol * Settings.sfx, 0.0001, 1.0)); v.play()

	func set_beds(wind: float, water: float) -> void:
		if beds.is_empty(): return
		beds["wind"].volume_db = linear_to_db(clampf(wind * Settings.music, 0.0001, 1.0))
		beds["water"].volume_db = linear_to_db(clampf(water * Settings.music, 0.0001, 1.0))
