extends "res://tests/test_case.gd"
## Procedural music: structure and sanity (we cannot listen in CI, so test what can be measured).

func _stats(a: PackedFloat32Array) -> Dictionary:
	var peak := 0.0; var bad := 0; var sum_sq := 0.0
	for v in a:
		if is_nan(v) or is_inf(v): bad += 1
		peak = maxf(peak, absf(v)); sum_sq += v * v
	return {"peak": peak, "bad": bad, "rms": sqrt(sum_sq / maxf(a.size(), 1))}

func test_every_age_has_a_complete_chord_loop() -> void:
	check(Music.ERAS.size() == Civ.ERA_NAMES.size(), "one musical setting per age")
	var last_bpm := 0
	for i in Music.ERAS.size():
		var e: Dictionary = Music.ERAS[i]
		check(e["prog"].size() == 4 and e["root"] > 30.0 and e["bpm"] >= last_bpm, "age %d: 4 chords, a key, and a tempo that never slows" % i)
		last_bpm = e["bpm"]
		check(Music.loop_samples(i) == int(round(16.0 * 60.0 / float(e["bpm"]) * Music.SR)), "age %d loop is 16 beats" % i)

func test_layers_are_in_sync_bounded_and_seamless() -> void:
	# quarter-rate synthesis keeps the test fast; structure is identical
	for era in [0, 3, 6]:
		var n_expected := Music.loop_samples(era) / 4
		for k in Music.LAYERS:
			var a := Music.layer(k, era, 4)
			var st := _stats(a)
			check(a.size() == n_expected, "%s/%d has the loop length" % [k, era])
			check(st["bad"] == 0 and st["peak"] <= 1.0 and st["peak"] > 0.01, "%s/%d is finite, within range, and audible (peak %.2f)" % [k, era, st["peak"]])
			check(absf(a[0]) < 0.05 and absf(a[a.size() - 1]) < 0.05, "%s/%d fades at the seam (no click)" % [k, era])

func test_layers_appear_with_age_and_sum_stays_safe() -> void:
	check(Music.FIRST_ERA["pad"] == 0 and Music.FIRST_ERA["bass"] == 1 and Music.FIRST_ERA["pulse"] == 3 and Music.FIRST_ERA["arp"] == 4 and Music.FIRST_ERA["choir"] == 5, "the music thickens as the people climbs")
	var era := 6
	var mix := PackedFloat32Array(); mix.resize(Music.loop_samples(era) / 4)
	var targets := {"pad": 0.55, "bass": 0.5, "pulse": 0.38, "arp": 0.32, "choir": 0.4, "tension": 0.7}
	for k in Music.LAYERS:
		var a := Music.layer(k, era, 4)
		for i in mix.size(): mix[i] += a[i] * float(targets[k])
	check(_stats(mix)["peak"] < 1.5, "all layers together stay within a mixable level (peak %.2f)" % _stats(mix)["peak"])

func test_stingers_exist_and_are_sane() -> void:
	for kind in ["era", "offer", "wonder", "orbit", "deal", "refused", "defeat"]:
		var a := Music.stinger(kind)
		var st := _stats(a)
		check(a.size() > Music.SR / 4 and st["bad"] == 0 and st["peak"] <= 1.0 and st["peak"] > 0.05, "%s stinger is a real, bounded sound" % kind)
