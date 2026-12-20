extends Node
## Fully procedural audio: every sound is synthesised at startup, no asset files.

const RATE := 22050
var bank := {}
var pool: Array[AudioStreamPlayer] = []
var drone: AudioStreamPlayer
var music_vol := -14.0
var sfx_vol := 0.0
var muted := false
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 7
	for i in 14:
		var p = AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	drone = AudioStreamPlayer.new()
	add_child(drone)
	if DisplayServer.get_name() == "headless":
		return
	_build_bank()

func _mk(dur: float, fn: Callable, loop: bool = false) -> AudioStreamWAV:
	var n = int(dur * RATE)
	var buf = PackedByteArray()
	buf.resize(n * 2)
	for i in n:
		var t = float(i) / RATE
		var v: float = clampf(fn.call(t, float(i) / n), -1.0, 1.0)
		buf.encode_s16(i * 2, int(v * 32000.0))
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = buf
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w

func _noise() -> float:
	return rng.randf() * 2.0 - 1.0

func _build_bank() -> void:
	var lp = [0.0]
	bank["swing"] = _mk(0.18, func(t, p): lp[0] = lp[0] * 0.7 + _noise() * 0.3; return lp[0] * sin(p * PI) * 0.8)
	bank["hit"] = _mk(0.16, func(t, p): return (_noise() * 0.6 + sin(t * 140.0 * TAU) * 0.6) * exp(-p * 7.0))
	bank["crit"] = _mk(0.28, func(t, p): return (_noise() * 0.5 + sin(t * 220.0 * TAU * (1.0 - p * 0.4)) * 0.7 + sin(t * 1800.0) * 0.2) * exp(-p * 5.0))
	bank["hurt"] = _mk(0.26, func(t, p): return (sin(t * 90.0 * TAU * (1.0 - p * 0.5)) * 0.8 + _noise() * 0.3) * exp(-p * 4.0))
	bank["shot"] = _mk(0.25, func(t, p): return (_noise() * exp(-p * 10.0) * 0.9 + sin(t * 70.0 * TAU) * exp(-p * 6.0) * 0.5))
	bank["sling"] = _mk(0.14, func(t, p): return sin(t * (500.0 + 900.0 * p) * TAU) * 0.25 * (1.0 - p))
	bank["fire"] = _mk(0.5, func(t, p): lp[0] = lp[0] * 0.85 + _noise() * 0.15; return lp[0] * 2.0 * sin(p * PI) * 0.9)
	bank["zap"] = _mk(0.3, func(t, p): return (sin(t * 1200.0 * TAU * (1.0 + sin(t * 70.0))) * 0.4 + _noise() * 0.3) * exp(-p * 6.0))
	bank["holy"] = _mk(0.7, func(t, p): return (sin(t * 523.0 * TAU) + sin(t * 784.0 * TAU) * 0.6 + sin(t * 1046.0 * TAU) * 0.3) * 0.22 * sin(p * PI))
	bank["void"] = _mk(0.6, func(t, p): return (sin(t * 70.0 * TAU + sin(t * 9.0) * 4.0) * 0.7 + _noise() * 0.12) * sin(p * PI) * 0.8)
	bank["slam"] = _mk(0.5, func(t, p): return (sin(t * 55.0 * TAU * (1.0 - p * 0.5)) * 0.9 + _noise() * 0.5) * exp(-p * 5.5))
	bank["pickup"] = _mk(0.15, func(t, p): return sin(t * (900.0 + 700.0 * p) * TAU) * 0.3 * (1.0 - p))
	bank["loot_rare"] = _mk(0.5, func(t, p): return (sin(t * 660.0 * TAU) + sin(t * 990.0 * TAU)) * 0.2 * exp(-p * 3.0))
	bank["levelup"] = _mk(1.0, func(t, p): return (sin(t * 392.0 * TAU) + sin(t * 523.0 * TAU) * (1.0 if p > 0.25 else 0.0) + sin(t * 659.0 * TAU) * (1.0 if p > 0.5 else 0.0)) * 0.2 * (1.0 - p))
	bank["click"] = _mk(0.05, func(t, p): return sin(t * 1400.0 * TAU) * 0.25 * (1.0 - p))
	bank["bell"] = _mk(1.8, func(t, p): return (sin(t * 220.0 * TAU) + sin(t * 553.0 * TAU) * 0.5 + sin(t * 912.0 * TAU) * 0.3) * 0.3 * exp(-p * 4.0))
	bank["roar"] = _mk(1.0, func(t, p): lp[0] = lp[0] * 0.9 + _noise() * 0.1; return (lp[0] * 3.0 + sin(t * 60.0 * TAU * (1.0 + p * 0.3)) * 0.5) * sin(p * PI) * 0.8)
	bank["howl"] = _mk(1.4, func(t, p): return sin(t * (300.0 + 220.0 * sin(p * PI)) * TAU + sin(t * 6.0) * 3.0) * 0.4 * sin(p * PI))
	bank["scream"] = _mk(0.8, func(t, p): return (sin(t * (900.0 + 400.0 * sin(t * 12.0)) * TAU) * 0.3 + _noise() * 0.25) * sin(p * PI))
	bank["telegraph"] = _mk(0.18, func(t, p): return sin(t * 180.0 * TAU) * 0.25 * (1.0 - p))
	bank["dodge"] = _mk(0.2, func(t, p): lp[0] = lp[0] * 0.5 + _noise() * 0.5; return lp[0] * 0.5 * (1.0 - p))
	bank["block"] = _mk(0.2, func(t, p): return (sin(t * 330.0 * TAU) * 0.6 + _noise() * 0.5) * exp(-p * 8.0))
	bank["death"] = _mk(0.5, func(t, p): return (sin(t * 100.0 * TAU * (1.0 - p * 0.6)) * 0.6 + _noise() * 0.3) * exp(-p * 3.0))
	bank["door"] = _mk(0.5, func(t, p): return sin(t * 60.0 * TAU) * 0.5 * exp(-p * 4.0))
	bank["drone"] = _mk(6.0, func(t, p): return (sin(t * 55.0 * TAU) * 0.35 + sin(t * 82.5 * TAU + sin(t * 0.3) * 2.0) * 0.25 + sin(t * 110.3 * TAU) * 0.12 * (0.5 + 0.5 * sin(t * 0.7))) * 0.7, true)

func play(sound: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or not bank.has(sound): return
	for p in pool:
		if not p.playing:
			p.stream = bank[sound]
			p.volume_db = vol_db + sfx_vol
			p.pitch_scale = pitch * (0.94 + rng.randf() * 0.12)
			p.play()
			return

func play_at(sound: String, pos: Vector3, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if not is_instance_valid(Game.player): return
	var d = Game.player.global_position.distance_to(pos)
	if d > 40.0: return
	play(sound, vol_db - d * 0.7, pitch)

func start_drone(freq_shift: float = 1.0) -> void:
	if not bank.has("drone"): return
	drone.stream = bank["drone"]
	drone.volume_db = music_vol
	drone.pitch_scale = freq_shift
	drone.play()

func stop_drone() -> void:
	drone.stop()
