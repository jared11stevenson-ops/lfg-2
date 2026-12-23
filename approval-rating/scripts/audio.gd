extends Node
## 2D/3D one-shots plus adaptive music: stealth and combat stems stay in sync and crossfade.
var st := {}; var mus := {}; var want := ""; var heat := 0.0; var amb: AudioStreamPlayer; var muted := false
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; muted = DisplayServer.get_name() == "headless"
	for b in ["Music", "Sfx"]: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 20500; AudioServer.add_bus_effect(AudioServer.get_bus_index("Sfx"), lp)
	for n in ["menu", "explore", "combat", "boss"]:
		var p := AudioStreamPlayer.new(); var s: AudioStreamOggVorbis = load("res://assets/audio/music_%s.ogg" % n); s.loop = true; p.stream = s; p.bus = "Music"; p.volume_db = -70; add_child(p); mus[n] = p
	amb = AudioStreamPlayer.new(); amb.bus = "Sfx"; add_child(amb)
func levels() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(.0001, Game.cfg.master))); AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(.0001, Game.cfg.music)))
func stream(n: String) -> AudioStream:
	if not st.has(n): st[n] = load("res://assets/audio/%s.ogg" % n)
	return st[n]
func ui(n: String, db := 0.0, pitch := 1.0) -> void:
	if muted: return
	var p := AudioStreamPlayer.new(); p.stream = stream(n); p.volume_db = db; p.pitch_scale = pitch; p.bus = "Sfx"; add_child(p); p.finished.connect(p.queue_free); p.play()
func at(n: String, pos: Vector3, db := 0.0, var_ := .07, dist := 60.0) -> void:
	if muted or Game.level == null: return
	var p := AudioStreamPlayer3D.new(); p.stream = stream(n); p.volume_db = db; p.unit_size = 9; p.max_distance = dist; p.pitch_scale = randf_range(1 - var_, 1 + var_) * lerpf(.6, 1, minf(1, Engine.time_scale)); p.bus = "Sfx"; Game.level.add_child(p); p.global_position = pos; p.finished.connect(p.queue_free); p.play()
func ambience(n: String, db := -8.0) -> void:
	if muted: return
	if n == "": amb.stop(); return
	var s: AudioStreamOggVorbis = stream(n); s.loop = true; amb.stream = s; amb.volume_db = db; amb.play()
func music(n: String) -> void:
	if muted or n == want: return
	want = n
	if n == "level": mus.explore.play(); mus.combat.play()
	elif n != "": mus[n].play()
func _process(dt: float) -> void:
	if muted: return
	var k := 1 - exp(-dt * 1.8 / maxf(.2, Engine.time_scale))
	for n in mus:
		var v := 0.0
		if want == "level": v = {"explore": 1.0 - heat * .75, "combat": heat}.get(n, 0.0)
		elif want == n: v = 1.0
		var p: AudioStreamPlayer = mus[n]; p.volume_db = linear_to_db(maxf(.0003, lerpf(db_to_linear(p.volume_db), v * .8, k)))
		if v == 0 and p.volume_db < -60 and p.playing and want != "level": p.stop()
	var lp: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index("Sfx"), 0); lp.cutoff_hz = lerpf(lp.cutoff_hz, 1400.0 if Game.focus_on else 20500.0, k * 3 if k < .3 else 1.0)
