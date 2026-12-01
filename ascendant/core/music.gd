class_name Music
extends RefCounted
## Procedural music that grows with the player's people: a looping set of layers, all the same length so they stay in sync.
##   pad (always) - bass (from the Settled age) - pulse (Industrial) - arp (Electric) - choir (Orbital) - tension (when threatened, any age)
## Each age has its own key, tempo and chord loop, brighter and faster as the people climbs. Layers are synthesised on a worker thread and swapped in when ready.
const SR := 22050
const ERAS := [
	{"root": 55.0,    "bpm": 56, "prog": [[0, 3, 7], [-4, 0, 3], [3, 7, 10], [-2, 2, 5]]},       # Primitive: A minor, slow
	{"root": 73.42,   "bpm": 62, "prog": [[0, 3, 7], [5, 9, 12], [3, 7, 10], [-2, 2, 5]]},       # Settled: D dorian
	{"root": 65.41,   "bpm": 68, "prog": [[0, 4, 7], [-2, 2, 5], [5, 9, 12], [0, 4, 7]]},        # Engineered: C major-ish
	{"root": 82.41,   "bpm": 76, "prog": [[0, 4, 7], [5, 9, 12], [-3, 0, 4], [7, 11, 14]]},      # Industrial: E major, driving
	{"root": 73.42,   "bpm": 84, "prog": [[0, 4, 7, 11], [-2, 2, 5, 9], [3, 7, 10, 14], [5, 9, 12, 16]]},   # Electric: D major 7ths
	{"root": 87.31,   "bpm": 90, "prog": [[0, 4, 7, 11], [7, 11, 14, 18], [5, 9, 12, 16], [2, 5, 9, 12]]},  # Orbital: F lydian
	{"root": 98.0,    "bpm": 96, "prog": [[0, 4, 7, 11, 14], [5, 9, 12, 16], [7, 11, 14, 18], [0, 4, 7, 11, 16]]},   # Ascendant: G, wide
]
const LAYERS := ["pad", "bass", "pulse", "arp", "choir", "tension"]
const FIRST_ERA := {"pad": 0, "bass": 1, "pulse": 3, "arp": 4, "choir": 5, "tension": 0}

static func beat_len(era: int) -> float:
	return 60.0 / float(ERAS[clampi(era, 0, ERAS.size() - 1)]["bpm"])

static func loop_samples(era: int) -> int:
	return int(round(16.0 * beat_len(era) * SR))

static func _hz(root: float, semi: float) -> float:
	return root * pow(2.0, semi / 12.0)

## One layer of one age's loop. Everything is built from the chord loop so any subset of layers sounds consistent.
static func layer(kind: String, era: int, sr_div: int = 1) -> PackedFloat32Array:
	era = clampi(era, 0, ERAS.size() - 1)
	var e: Dictionary = ERAS[era]
	var root: float = e["root"]
	var prog: Array = e["prog"]
	var bl := beat_len(era)
	var n := loop_samples(era) / sr_div
	var sr := float(SR) / float(sr_div)
	var out := PackedFloat32Array(); out.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = hash(kind) + era
	var chord_len := 4.0 * bl
	match kind:
		"pad":
			for i in n:
				var t := float(i) / sr
				var ci := int(t / chord_len) % prog.size()
				var tc := fmod(t, chord_len)
				var env := minf(tc / (chord_len * 0.35), 1.0) * minf((chord_len - tc) / (chord_len * 0.25) + 0.0, 1.0)
				env = clampf(env, 0.0, 1.0)
				var v := 0.0
				for s in prog[ci]:
					var f := _hz(root * 2.0, float(s))
					v += sin(TAU * f * t) * 0.5 + sin(TAU * f * 1.004 * t) * 0.3
				out[i] = v / float((prog[ci] as Array).size()) * 0.34 * env
		"bass":
			for i in n:
				var t := float(i) / sr
				var ci := int(t / chord_len) % prog.size()
				var tb := fmod(t, 2.0 * bl)           # a note every two beats
				var f := _hz(root, float(prog[ci][0]))
				out[i] = (sin(TAU * f * t) * 0.8 + sin(TAU * f * 2.0 * t) * 0.18) * exp(-tb / (bl * 1.2)) * minf(tb / 0.01, 1.0) * 0.42
		"pulse":
			for i in n:
				var t := float(i) / sr
				var ci := int(t / chord_len) % prog.size()
				var step := bl * 0.5
				var ts := fmod(t, step)
				var idx := int(t / step) % (prog[ci] as Array).size()
				var f := _hz(root * 4.0, float(prog[ci][idx]))
				var sq := 1.0 if fmod(f * t, 1.0) < 0.5 else -1.0
				out[i] = sq * 0.5 * exp(-ts / (step * 0.45)) * minf(ts / 0.004, 1.0) * 0.16
		"arp":
			for i in n:
				var t := float(i) / sr
				var ci := int(t / chord_len) % prog.size()
				var step := bl * 0.25
				var ts := fmod(t, step)
				var idx := int(t / step) % (prog[ci] as Array).size()
				var f := _hz(root * 8.0, float(prog[ci][idx]))
				out[i] = (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t)) * exp(-ts / (step * 0.7)) * minf(ts / 0.003, 1.0) * 0.13
		"choir":
			for i in n:
				var t := float(i) / sr
				var ci := int(t / chord_len) % prog.size()
				var tc := fmod(t, chord_len)
				var env := clampf(minf(tc / (chord_len * 0.5), 1.0) * minf((chord_len - tc) / (chord_len * 0.4), 1.0), 0.0, 1.0)
				var v := 0.0
				for s in prog[ci]:
					var f := _hz(root * 4.0, float(s))
					v += sin(TAU * f * t) + sin(TAU * f * 1.006 * t) * 0.8 + sin(TAU * f * 0.994 * t) * 0.8 + 0.3 * sin(TAU * f * 3.0 * t)
				out[i] = v / float((prog[ci] as Array).size()) * 0.09 * env
		"tension":
			var lp := 0.0
			for i in n:
				var t := float(i) / sr
				var f := root * 0.5
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.02)
				var beat := 0.5 + 0.5 * sin(TAU * t / (4.0 * bl))          # one swell per bar
				out[i] = (sin(TAU * f * t) * 0.6 + sin(TAU * f * 1.5 * 1.01 * t) * 0.3 + lp * 0.5) * (0.4 + 0.6 * beat) * 0.34
	# a few ms of fade at the loop seam so a looped layer never clicks
	var fade := mini(int(0.01 * sr), n / 8)
	for i in fade:
		var k := float(i) / float(fade)
		out[i] *= k; out[n - 1 - i] *= k
	return out

## Short musical stingers for game moments (kind -> samples).
static func stinger(kind: String) -> PackedFloat32Array:
	var notes: Array = []       # [semitones above A3 (220 Hz), start s, length s, gain]
	match kind:
		"era": notes = [[0, 0.0, 0.5, 0.6], [4, 0.12, 0.5, 0.6], [7, 0.24, 0.5, 0.6], [12, 0.36, 1.2, 0.7]]
		"offer": notes = [[7, 0.0, 0.35, 0.6], [12, 0.18, 0.7, 0.6]]
		"wonder": notes = [[0, 0.0, 1.6, 0.5], [7, 0.0, 1.6, 0.4], [12, 0.0, 1.6, 0.4], [16, 0.15, 1.4, 0.4], [19, 0.3, 1.3, 0.4]]
		"orbit": notes = [[0, 0.0, 2.2, 0.4], [7, 0.2, 2.0, 0.4], [12, 0.4, 1.8, 0.4], [19, 0.6, 1.6, 0.4], [24, 0.8, 2.4, 0.5], [28, 1.0, 2.2, 0.4]]
		"deal": notes = [[0, 0.0, 0.25, 0.6], [5, 0.1, 0.5, 0.6]]
		"refused": notes = [[0, 0.0, 0.3, 0.6], [-3, 0.14, 0.6, 0.6]]
		"defeat": notes = [[0, 0.0, 0.9, 0.5], [-4, 0.3, 1.2, 0.5], [-9, 0.6, 1.8, 0.5]]
		_: notes = [[0, 0.0, 0.3, 0.5]]
	var total := 0.0
	for nt in notes: total = maxf(total, float(nt[1]) + float(nt[2]))
	var n := int((total + 0.3) * SR)
	var out := PackedFloat32Array(); out.resize(n)
	for nt in notes:
		var f := 220.0 * pow(2.0, float(nt[0]) / 12.0)
		var s0 := int(float(nt[1]) * SR); var len := int(float(nt[2]) * SR)
		for i in range(len):
			if s0 + i >= n: break
			var t := float(i) / SR
			var env := minf(t / 0.01, 1.0) * exp(-t / (float(nt[2]) * 0.45))
			out[s0 + i] += (sin(TAU * f * t) + 0.4 * sin(TAU * f * 2.0 * t) + 0.15 * sin(TAU * f * 3.0 * t)) * env * float(nt[3]) * 0.35
	for i in n: out[i] = clampf(out[i], -1.0, 1.0)
	return out
