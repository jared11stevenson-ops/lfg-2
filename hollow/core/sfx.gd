extends Node
## Audio director.
## Plays the offline-synthesised banks in res://art/audio (made by tools/audio/gen_audio.py):
## SFX with variations and per-play pitch jitter (2D pool + positional 3D pool), music with
## crossfades driven by game state (title / refuge / biome woods / combat / boss, death and
## extraction stings), ambience layers per area, footsteps and creature vocals.
## Buses Master/Music/SFX/Ambience are created in code; Sfx.set_volume(bus, linear) is persisted.
## Every legacy call (play, play_at, start_drone, stop_drone) keeps working; if a file is missing
## the old live synth for that id is built on demand.

const RATE := 22050
const DIR := "res://art/audio/"
const CFG := "user://audio.cfg"
const BUSES := ["Music", "SFX", "Ambience"]
## per-area room reverb on the World bus (3D sounds, footsteps, combat): [room_size, damping, wet]
const ROOM := {"refuge": [0.35, 0.6, 0.05], "pines": [0.45, 0.7, 0.06], "crypt": [0.8, 0.35, 0.16],
	"flesh": [0.45, 0.9, 0.08], "site": [0.7, 0.3, 0.14], "barrow": [0.75, 0.45, 0.14], "parish": [0.6, 0.45, 0.1],
	"town": [0.55, 0.5, 0.1], "orchard": [0.4, 0.7, 0.05], "mill": [0.85, 0.3, 0.18]}

## id -> number of variants (1 = single file "<id>.ogg", n = "<id>_1..n.ogg")
const SFX_FILES := {
	"step_dirt": 4, "step_stone": 4, "step_flesh": 3,
	"swing_blade": 3, "swing_blunt": 3,
	"hit_flesh": 4, "hit_blunt": 3, "hit_bone": 3, "hit_armor": 3, "crit": 3, "block": 3,
	"shot": 2, "proj_release": 3,
	"cast_fire": 2, "hit_fire": 2, "cast_holy": 2, "hit_holy": 2, "cast_frost": 2, "hit_frost": 2,
	"cast_void": 2, "hit_void": 2, "cast_lightning": 2, "hit_lightning": 2, "cast_poison": 2, "hit_poison": 2,
	"dodge": 3, "flask_life": 2, "flask_spirit": 2, "coin": 3, "pickup_item": 2, "pickup_mat": 2,
	"pickup_orb": 1, "loot_magic": 1, "loot_rare": 1, "loot_unique": 1, "chest_open": 2, "levelup": 1,
	"ui_click": 2, "ui_hover": 1, "ui_open": 1, "ui_close": 1,
	"telegraph": 2, "slam": 2, "enemy_death": 3, "hurt": 3, "player_death": 1,
	"zombie_groan": 3, "zombie_attack": 2, "wolf_snarl": 3, "wolf_howl": 2, "vampire_hiss": 2,
	"demon_roar": 2, "banshee_wail": 2, "harpy_screech": 2, "anomaly_glitch": 3, "static_burst": 2,
	"bat_flutter": 2, "rat_squeak": 3, "boss_roar": 3,
	"dread_rise": 1, "extract_hum": 1, "bell": 1, "bell_small": 1, "heartbeat": 1, "paper": 2,
	"siege_bell": 1, "knock": 3, "wave_horn": 2, "dawn_bell": 1,   # v0.5 Night Siege
	"mastery_rank": 1, "branch_pick": 1, "relic_equip": 1, "fissure": 2, "echo": 2, "orbit": 1, "arc": 2,   # v0.6 relics + masteries
	"town_bell": 1, "mill_creak": 3, "door_knock_none": 2, "clock_tick": 1,   # v0.7 Ashwick proper
	"grasp": 2, "splash": 3, "wade_step": 4, "sluice": 1, "wheel_groan": 2, "shears": 3,   # v0.8 Deeper Woods
	"harvest_rasp": 3, "drowned_gurgle": 3,
	# v0.9 Kindred (kinart): companion kits, then each survivor's bark / effort grunt / pain
	"kin_bandage": 1, "kin_barricade": 1, "kin_bow": 2, "kin_broth": 1, "kin_downed": 1, "kin_hammer": 2, "kin_hex": 1, "kin_jar": 1,
	"kin_ladle": 2, "kin_lamp": 2, "kin_lookout": 1, "kin_mallet": 2, "kin_mark": 1, "kin_notes": 1, "kin_pie": 1, "kin_rankup": 1,
	"kin_revive": 1, "kin_salt": 2, "kin_salts": 1, "kin_scalpel": 2, "kin_shieldwall": 1, "kin_shotgun": 1, "kin_snare": 1, "kin_temper": 1,
	"kin_trap": 1, "kin_triage": 1, "kin_tuning": 1, "kin_volley": 1, "kin_whisper": 1,
	"kin_blacksmith_bark": 3, "kin_blacksmith_grunt": 3, "kin_blacksmith_hurt": 2, "kin_carpenter_bark": 3, "kin_carpenter_grunt": 3,
	"kin_carpenter_hurt": 2, "kin_cook_bark": 3, "kin_cook_grunt": 3, "kin_cook_hurt": 2, "kin_occultist_bark": 3, "kin_occultist_grunt": 3,
	"kin_occultist_hurt": 2, "kin_physician_bark": 3, "kin_physician_grunt": 3, "kin_physician_hurt": 2, "kin_quartermaster_bark": 3,
	"kin_quartermaster_grunt": 3, "kin_quartermaster_hurt": 2, "kin_researcher_bark": 3, "kin_researcher_grunt": 3, "kin_researcher_hurt": 2,
	"kin_scout_bark": 3, "kin_scout_grunt": 3, "kin_scout_hurt": 2,
}
## per-biome: [music, [ambience layers], footstep surface]
const BIOME := {
	"pines": ["mus_pines", ["amb_forest"], "dirt"],
	"crypt": ["mus_crypt", ["amb_cave"], "stone"],
	"flesh": ["mus_flesh", ["amb_flesh"], "flesh"],
	"site": ["mus_site", ["amb_site", "amb_cave"], "stone"],
	"barrow": ["mus_barrow", ["amb_forest", "amb_cave"], "dirt"],
	"parish": ["mus_parish", ["amb_forest"], "stone"],
	"orchard": ["mus_orchard", ["amb_orchard"], "dirt"],   # v0.8
	"mill": ["mus_mill", ["amb_mill"], "stone"],
}
## music/ambience base levels (dB, before bus volume)
const MUSIC_DB := {"mus_title": 0.0, "mus_refuge": 0.0, "mus_combat": -3.5, "mus_combat_2": -3.5, "mus_boss": -3.5,
	"mus_pines": 1.5, "mus_crypt": 1.5, "mus_flesh": 1.0, "mus_site": 1.5, "mus_barrow": 1.5, "mus_parish": 1.5,
	"sting_death": 0.0, "sting_victory": 0.0, "sting_rescue": -1.0, "sting_boss_defeat": 0.0,
	"mus_siege": -2.0, "mus_knocker": -2.0, "mus_town": 0.5,
	"mus_orchard": 1.5, "mus_mill": 1.5, "mus_orchardist": -3.5, "mus_millwife": -3.5,
	"mus_dawn": 0.5, "mus_ending": 0.0}   # v1.0 the Dawn Road, and the ending + credits cue
const AMB_DB := {"amb_forest": -4.0, "amb_cave": -2.0, "amb_flesh": -4.0, "amb_campfire": -3.0, "amb_site": -5.0,
	"amb_night_refuge": -3.0, "amb_town": -3.0, "amb_orchard": -4.0, "amb_mill": -3.0}

var bank := {}            # legacy synth streams (built lazily, fallback only)
var pool: Array[AudioStreamPlayer] = []
var pool3d: Array[AudioStreamPlayer3D] = []
var drone: AudioStreamPlayer
var music_vol := 0.0      # dB offset applied to music players
var sfx_vol := -1.5       # dB offset applied to every sfx
var muted := false
var rng := RandomNumberGenerator.new()

var streams := {}         # id -> Array[AudioStream]
var _enabled := true
var _vol := {"Master": 1.0, "Music": 0.85, "SFX": 1.0, "Ambience": 0.85}
var _last := {}           # id -> msec of last start
var _mus: Array[AudioStreamPlayer] = []
var _mus_cur := 0
var _mus_key := ""
var _mus_pos := {}        # key -> playback position to resume woods beds
var _mcache := {}
var _sting: AudioStreamPlayer
var _amb := {}            # id -> AudioStreamPlayer
var _drone_on := false
var _combat_t := -100.0
var _hurt_t := -100.0
var _dread_marks := {}
var _extract_p: AudioStreamPlayer
var _last_extract := -1.0
var _step_acc := 0.0
var _vocal_t := 3.0
var _think_t := 0.0
var _now := 0.0
var _dead := false
var _music_lock_t := 0.0  # seconds during which the state machine leaves music alone (stings)
var _hover_t := 0.0
var _combat_n := 0
var _room_key := ""
var _surv_n := -1
var _notes_n := -1
var _boss_dead := false
var _ui_open := false
var _muffle := 0.0       # 0..1 low-pass on Music/Ambience (pause menu, low life)
var _hb_t := 0.0
var _lp_fx: Array = []   # [bus index, effect index]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.seed = 7
	_setup_buses()
	_load_cfg()
	for i in 20:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		pool.append(p)
	for i in 16:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "World"
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.unit_size = 7.0
		p3.max_distance = 48.0
		p3.max_db = 3.0
		p3.panning_strength = 1.5
		p3.attenuation_filter_cutoff_hz = 7000.0
		p3.attenuation_filter_db = -10.0
		p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p3)
		pool3d.append(p3)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = -80.0
		add_child(m)
		_mus.append(m)
	_sting = AudioStreamPlayer.new()
	_sting.bus = "Music"
	add_child(_sting)
	_extract_p = AudioStreamPlayer.new()
	_extract_p.bus = "SFX"
	add_child(_extract_p)
	drone = AudioStreamPlayer.new()
	drone.bus = "Music"
	add_child(drone)
	if DisplayServer.get_name() == "headless":
		_enabled = false
		return
	if not DisplayServer.is_touchscreen_available():
		get_tree().node_added.connect(_on_node_added)
	for id in SFX_FILES:
		var arr: Array = []
		var nvar: int = SFX_FILES[id]
		for v in nvar:
			var base: String = DIR + "sfx/" + (id if nvar == 1 else "%s_%d" % [id, v + 1])
			for ext in [".wav", ".ogg"]:   # short frequent sounds ship as PCM, the rest as Vorbis
				if ResourceLoader.exists(base + ext):
					arr.append(load(base + ext))
					break
		if not arr.is_empty():
			streams[id] = arr

func _exit_tree() -> void:
	# stop every playback and drop the streams before shutdown so the audio server releases them
	var all: Array = []
	all.append_array(pool)
	all.append_array(pool3d)
	all.append_array(_mus)
	all.append_array(_amb.values())
	for c in get_children():
		if c is AudioStreamPlayer and not c in all: all.append(c)   # fading ambience players
	all.append_array([_sting, _extract_p, drone])
	for p in all:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	streams.clear()
	_mcache.clear()
	bank.clear()

# ------------------------------------------------------------------ buses / options
func _setup_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	if ClassDB.class_exists("AudioEffectHardLimiter"):
		var mi := AudioServer.get_bus_index("Master")
		var has := false
		for e in AudioServer.get_bus_effect_count(mi):
			if AudioServer.get_bus_effect(mi, e).get_class() == "AudioEffectHardLimiter": has = true
		if not has:
			var lim = ClassDB.instantiate("AudioEffectHardLimiter")
			lim.set("ceiling_db", -0.5)
			AudioServer.add_bus_effect(mi, lim)
	# World bus: in-world sounds (everything but UI/pickup chimes) get the area's room reverb
	if AudioServer.get_bus_index("World") == -1:
		AudioServer.add_bus()
		var wi := AudioServer.bus_count - 1
		AudioServer.set_bus_name(wi, "World")
		AudioServer.set_bus_send(wi, "SFX")
		var rv := AudioEffectReverb.new()
		rv.predelay_msec = 12.0
		rv.room_size = 0.4
		rv.damping = 0.6
		rv.spread = 0.8
		rv.dry = 1.0
		rv.wet = 0.06
		rv.hipass = 0.15
		AudioServer.add_bus_effect(wi, rv)
	# low-pass used to muffle music/ambience behind menus and at low life
	for b in ["Music", "Ambience"]:
		var bi := AudioServer.get_bus_index(b)
		var lpf := AudioEffectLowPassFilter.new()
		lpf.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(bi, lpf)
		var ei := AudioServer.get_bus_effect_count(bi) - 1
		AudioServer.set_bus_effect_enabled(bi, ei, false)
		_lp_fx.append([bi, ei])

## Options hook: bus = "Master" | "Music" | "SFX" | "Ambience", v = linear 0..1. Saved to user://audio.cfg.
func set_volume(bus: String, v: float) -> void:
	_vol[bus] = clampf(v, 0.0, 1.0)
	_apply_bus(bus)
	_save_cfg()

func get_volume(bus: String) -> float:
	return _vol.get(bus, 1.0)

func set_muted(m: bool) -> void:
	muted = m
	_apply_bus("Master")
	_save_cfg()

func _save_cfg() -> void:
	var c := ConfigFile.new()
	for k in _vol: c.set_value("volume", k, _vol[k])
	c.set_value("volume", "muted", muted)
	c.save(CFG)

func _apply_bus(bus: String) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0: return
	var v: float = _vol.get(bus, 1.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001 or (bus == "Master" and muted))

func _load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		for k in _vol: _vol[k] = float(c.get_value("volume", k, _vol[k]))
		muted = bool(c.get_value("volume", "muted", false))
	for k in _vol: _apply_bus(k)

# ------------------------------------------------------------------ core playback
func has_sound(id: String) -> bool:
	return streams.has(id)

func _pick(id: String) -> AudioStream:
	var arr: Array = streams.get(id, [])
	if arr.is_empty(): return null
	if arr.size() == 1: return arr[0]
	var last: int = _last.get(id + "#v", -1)
	var i := rng.randi() % arr.size()
	if i == last: i = (i + 1) % arr.size()   # never the same variation twice in a row
	_last[id + "#v"] = i
	return arr[i]

func _rate_ok(key: String, gap_ms: int = 35) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(key, -100000)) < gap_ms: return false
	_last[key] = now
	return true

func _free_player() -> AudioStreamPlayer:
	var oldest: AudioStreamPlayer = null
	var ot := INF
	for p in pool:
		if not p.playing: return p
		var st: float = p.get_meta("t", 0.0)
		if st < ot: ot = st; oldest = p
	return oldest

func _free_player3d() -> AudioStreamPlayer3D:
	var oldest: AudioStreamPlayer3D = null
	var ot := INF
	for p in pool3d:
		if not p.playing: return p
		var st: float = p.get_meta("t", 0.0)
		if st < ot: ot = st; oldest = p
	return oldest

## Play by new id (see SFX_FILES), non-positional. Pitch jittered by +-jitter.
func play_id(id: String, vol_db: float = 0.0, pitch: float = 1.0, jitter: float = 0.06) -> void:
	if muted or not _enabled: return
	var s := _pick(id)
	if s == null: return
	var p := _free_player()
	p.stream = s
	p.bus = "SFX" if _is_dry(id) else "World"
	p.volume_db = vol_db + sfx_vol
	p.pitch_scale = maxf(0.05, pitch * (1.0 + rng.randf_range(-jitter, jitter)))
	p.set_meta("t", _now)
	p.play()

func _is_dry(id: String) -> bool:
	return id.begins_with("ui_") or id.begins_with("loot_") or id.begins_with("pickup") or id in ["coin", "levelup", "heartbeat", "dread_rise", "flask_life", "flask_spirit", "mastery_rank", "branch_pick", "relic_equip"]

## Set the World-bus room reverb for an area key (see ROOM).
func _room(key: String) -> void:
	if _room_key == key: return
	_room_key = key
	var wi := AudioServer.get_bus_index("World")
	if wi < 0 or AudioServer.get_bus_effect_count(wi) == 0: return
	var rv = AudioServer.get_bus_effect(wi, 0)
	if not (rv is AudioEffectReverb): return
	var r: Array = ROOM.get(key, ROOM["pines"])
	rv.room_size = r[0]
	rv.damping = r[1]
	rv.wet = r[2]

## Play by new id at a world position (3D, attenuated and panned from the camera).
func play_id_at(id: String, pos: Vector3, vol_db: float = 0.0, pitch: float = 1.0, jitter: float = 0.06) -> void:
	if muted or not _enabled: return
	var s := _pick(id)
	if s == null: return
	var p := _free_player3d()
	p.stream = s
	p.global_position = pos
	p.volume_db = vol_db + sfx_vol
	p.pitch_scale = maxf(0.05, pitch * (1.0 + rng.randf_range(-jitter, jitter)))
	p.set_meta("t", _now)
	p.play()

## Legacy pitch args were tuned for the old synth; soften them for the authored files.
func _soft(p: float) -> float:
	return 1.0 + (p - 1.0) * 0.35

func play(sound: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or not _enabled: return
	if streams.has(sound) and not _LEGACY_MAPPED.has(sound):
		if _rate_ok(sound): play_id(sound, vol_db, pitch)
		return
	var m := _map_2d(sound, vol_db, pitch)
	if m.is_empty() or not streams.has(m[0]):
		_play_legacy(sound, vol_db, pitch)
		return
	if not _rate_ok(m[0]): return
	play_id(m[0], m[1], m[2])
	if m.size() > 3:
		for extra in m[3]:
			if streams.has(extra[0]): play_id(extra[0], extra[1], extra[2])

func play_at(sound: String, pos: Vector3, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or not _enabled: return
	if not is_instance_valid(Game.player): return
	var d = Game.player.global_position.distance_to(pos)
	if d > 46.0: return
	var m := _map_3d(sound, pos, vol_db, pitch)
	if m.is_empty() or not streams.has(m[0]):
		_play_legacy(sound, vol_db - d * 0.7, pitch)
		return
	if not _rate_ok(m[0] + "@%d" % int(pos.x * 3.0 + pos.z * 7.0), 30): return
	play_id_at(m[0], pos, m[1], m[2])
	if m.size() > 3:
		for extra in m[3]:
			if streams.has(extra[0]) and _rate_ok(extra[0], 90): play_id_at(extra[0], pos, extra[1], extra[2])

# ------------------------------------------------------------------ legacy id mapping
const _LEGACY_MAPPED := {"swing": 1, "hit": 1, "crit": 1, "hurt": 1, "shot": 1, "sling": 1, "fire": 1, "zap": 1,
	"holy": 1, "void": 1, "slam": 1, "pickup": 1, "loot_rare": 1, "levelup": 1, "click": 1, "bell": 1,
	"roar": 1, "howl": 1, "scream": 1, "telegraph": 1, "dodge": 1, "block": 1, "death": 1, "door": 1}

func _weapon_blunt() -> bool:
	var p = Game.player
	if not is_instance_valid(p) or not p.has_method("weapon_tags"): return false
	var t: Array = p.weapon_tags()
	for k in ["heavy", "club", "maul", "mace", "staff", "cross"]:
		if k in t: return true
	return false

func _map_2d(s: String, v: float, p: float) -> Array:
	match s:
		"swing": return ["swing_blunt" if _weapon_blunt() else "swing_blade", v, p]
		"hit": return ["hit_blunt" if _weapon_blunt() else "hit_flesh", v, p]
		"crit": return ["crit", v, p]
		"hurt":
			_hurt_t = _now
			return ["hurt", v + 2.0, 1.0, [["hit_blunt", v - 6.0, 1.0]]]
		"shot": return ["shot", v - 2.0, 1.0]
		"sling": return ["proj_release", v, 1.0]
		"fire": return ["cast_fire", v, 1.0]
		"zap": return ["cast_lightning", v, 1.0]
		"holy": return ["cast_holy", v - 2.0, 1.0]
		"void": return ["cast_void", v, 1.0]
		"slam":
			if is_equal_approx(v, -8.0): return ["hit_armor", -4.0, 0.9]   # forge hammer (main.gd)
			return ["slam", v, _soft(p)]
		"pickup":
			if is_equal_approx(p, 0.7) and is_equal_approx(v, 0.0): return ["flask_life", -2.0, 1.0]
			if is_equal_approx(p, 1.3) and is_equal_approx(v, 0.0): return ["flask_spirit", -2.0, 1.0]
			if is_equal_approx(v, -8.0): return ["coin", -6.0, 1.0]
			if is_equal_approx(p, 0.8): return ["pickup_mat", -4.0, 1.0]
			if is_equal_approx(p, 1.4): return ["pickup_orb", -4.0, 1.0]
			return ["pickup_item", v, 1.0]
		"loot_rare":
			if v < -1.0: return ["loot_magic", -2.0, 1.0, [["pickup_item", -6.0, 1.0]]]
			return ["loot_unique", -1.0, 1.0]
		"levelup": return ["levelup", v - 1.0, 1.0]
		"click": return ["ui_click", v, 1.0]
		"bell": return ["bell", v - 1.0, 1.0]
		"roar":
			if is_equal_approx(v, -6.0): return ["demon_roar", -4.0, _soft(p)]
			return ["boss_roar", v, _soft(p)]
		"howl": return ["wolf_howl", v - 2.0, _soft(p)]
		"scream": return ["banshee_wail", v - 2.0, _soft(p), [["static_burst", v - 9.0, 1.0]]]
		"telegraph": return ["telegraph", v, 1.0]
		"dodge": return ["dodge", v - 1.0, 1.0]
		"block": return ["block", v, 1.0]
		"death":
			_on_player_death()
			return ["player_death", v, 1.0]
		"door": return ["chest_open", v - 2.0, 1.0]
		"loot_normal": return ["pickup_item", v, 1.0]
		"loot_set": return ["loot_unique", v - 1.0, 1.0]
	return []

func _enemy_at(pos: Vector3, r: float = 0.9) -> Node:
	var best: Node = null
	var bd := r
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e): continue
		var d: float = e.global_position.distance_to(pos)
		if d < bd: bd = d; best = e
	return best

func _fam(e: Node) -> String:
	if e == null: return ""
	var d = e.get("def")
	return str(d.get("family", "")) if d is Dictionary else ""

func _tags(e: Node) -> Array:
	if e == null: return []
	var t = e.get("tags")
	return t if t is Array else []

## Creature voice: [id, pitch]. aggressive = attacking/alerted.
func _vocal(e: Node, aggressive: bool) -> Array:
	if e == null: return []
	if e is Boss: return ["boss_roar", 1.0]
	if e.get("disguised") == true and not aggressive: return []   # a mimic must not give itself away
	var fam := _fam(e)
	var tg := _tags(e)
	var cid: String = str(e.get("cid"))
	match fam:
		"zombie": return ["zombie_attack" if aggressive and rng.randf() < 0.5 else "zombie_groan", 0.85 if "bloater" in cid else 1.0]
		"beast": return ["rat_squeak", 1.0]
		"vampire":
			if "flying" in tg: return ["bat_flutter", 1.0]
			return ["vampire_hiss", 0.9 if "elite" in tg else 1.0]
		"werewolf":
			if not aggressive and rng.randf() < 0.25: return ["wolf_howl", 1.0]
			return ["wolf_snarl", 0.85 if "lycan" in tg else 1.05]
		"demon":
			if "flesh" in tg: return ["zombie_groan", 0.7]
			return ["demon_roar", 1.25 if "imp" in cid else 1.0]
		"myth":
			if "spirit" in tg: return ["banshee_wail", 1.0]
			if "flying" in tg: return ["harpy_screech", 1.0]
			if "gorgon" in tg: return ["vampire_hiss", 0.75]
			if "stalker" in tg: return ["wolf_snarl", 0.75]
			return ["zombie_groan", 0.8]
		"harvest": return ["harvest_rasp", 0.8 if "orchard" in tg and cid == "grasper" else 1.0]   # v0.8
		"drowned": return ["drowned_gurgle", 0.75 if "beast" in tg else 1.0]
		"anomaly":
			if "construct" in tg and not aggressive: return []
			return ["static_burst" if rng.randf() < 0.35 else "anomaly_glitch", 1.0]
	return []

func _material(e: Node) -> String:
	var tg := _tags(e)
	if "construct" in tg or "vessel" in tg: return "hit_armor"
	if "incorporeal" in tg or "spirit" in tg: return "hit_void"
	if "undead" in tg and not "rot" in tg: return "hit_bone"
	return "hit_blunt" if _weapon_blunt() else "hit_flesh"

const _ELEM_HIT := {"fire": "hit_fire", "light": "hit_lightning", "holy": "hit_holy", "void": "hit_void"}

func _map_3d(s: String, pos: Vector3, v: float, p: float) -> Array:
	var e := _enemy_at(pos)
	match s:
		"hit", "crit":
			var mat := _material(e)
			var extra: Array = []
			if e and "rot" in _tags(e) and rng.randf() < 0.4: extra.append(["hit_bone", v - 6.0, 1.0])
			var dt = e.get("last_dmg_type") if e else null
			if dt != null and _ELEM_HIT.has(dt): extra.append([_ELEM_HIT[dt], v - 7.0, 1.0])
			var st = e.get("statuses") if e else null
			if st is Dictionary and rng.randf() < 0.35:
				if st.has("chill"): extra.append(["hit_frost", v - 8.0, 1.0])
				elif st.has("poison"): extra.append(["hit_poison", v - 8.0, 1.0])
			if s == "crit":
				return ["crit", v + 1.0, 1.0, [[mat, v - 3.0, 1.0]] + extra]
			return [mat, v, 1.0, extra]
		"roar", "scream", "howl":
			var vc := _vocal(e, true)
			if vc.is_empty():
				return ["wolf_howl" if s == "howl" else ("boss_roar" if s == "roar" else "banshee_wail"), v, 1.0]
			return [vc[0], v, vc[1]]
		"death":
			var vc2 := _vocal(e, true)
			var ex: Array = []
			if not vc2.is_empty() and rng.randf() < 0.7: ex.append([vc2[0], v - 5.0, vc2[1] * 0.8])
			return ["enemy_death", v, 1.0, ex]
		"swing":
			var vc3 := _vocal(e, true)
			var ex3: Array = []
			if not vc3.is_empty() and rng.randf() < 0.35: ex3.append([vc3[0], v - 4.0, vc3[1]])
			return ["swing_blunt", v, 0.9, ex3]
		"shot":
			match _fam(e):
				"demon": return ["cast_fire", v, 1.0]
				"vampire": return ["cast_void", v, 1.0]
				"anomaly": return ["cast_lightning", v, 1.0]
				"myth": return ["cast_frost", v, 1.0]
			return ["proj_release", v, 0.9]
		"void": return ["cast_void", v, 1.0]
		"slam": return ["slam", v, 1.0]
		"dodge": return ["dodge", v - 2.0, 1.0]
		"telegraph": return ["telegraph", v - 2.0, 1.0]
		"fire": return ["cast_fire", v, 1.0]
		"holy": return ["cast_holy", v, 1.0]
		"zap": return ["cast_lightning", v, 1.0]
		"bell": return ["bell_small", v, 1.0]
		"death_player": return []
	if streams.has(s) and not _LEGACY_MAPPED.has(s): return [s, v, p]
	if s == "hurt": return []
	return _map_2d(s, v, p)

# ------------------------------------------------------------------ drone API (now: music director)
func start_drone(freq_shift: float = 1.0) -> void:
	_drone_on = true
	_dead = false
	_dread_marks = {}
	_combat_t = -100.0
	_music_lock_t = 0.0
	_surv_n = -1
	_notes_n = -1
	_boss_dead = false
	_mus_pos.clear()
	for k in _mcache:
		if _mcache[k] is AudioStreamSynchronized: _mcache[k].set_sync_stream_volume(1, -60.0)
	if not _enabled: return
	if not _has_music():
		var ds = _legacy_stream("drone")   # fallback: the old procedural drone
		if ds == null: return
		drone.stream = ds
		drone.volume_db = -14.0
		drone.pitch_scale = freq_shift
		drone.play()
		return
	_update_state(true)

func stop_drone() -> void:
	drone.stop()
	var was := _drone_on
	_drone_on = false
	if not _enabled: return
	_stop_extract()
	var w = Game.world
	if was and w is Dungeon and w.finished and is_instance_valid(Game.player) and Game.player.alive and not _dead:
		_play_sting("sting_victory")
	_set_music("", 2.5)
	_set_amb([], 2.5)

func _has_music() -> bool:
	return ResourceLoader.exists(DIR + "music/mus_refuge.ogg")

## Adaptive stems: these beds carry a second, sample-locked layer that the director fades in.
const LAYERS := {"mus_refuge": "mus_refuge_hope", "mus_pines": "mus_pines_dread", "mus_crypt": "mus_crypt_dread",
	"mus_flesh": "mus_flesh_dread", "mus_site": "mus_site_dread", "mus_barrow": "mus_barrow_dread",
	"mus_parish": "mus_parish_dread", "mus_orchard": "mus_orchard_dread", "mus_mill": "mus_mill_dread"}

func _load_ogg(key: String) -> AudioStream:
	var folder := "amb/" if key.begins_with("amb_") else "music/"
	var path := DIR + folder + key + ".ogg"
	if not ResourceLoader.exists(path): return null
	var s = load(path)
	if s is AudioStreamOggVorbis:
		s.loop = not key.begins_with("sting_")
	return s

func _music_stream(key: String) -> AudioStream:
	if _mcache.has(key): return _mcache[key]
	var s := _load_ogg(key)
	if s != null and LAYERS.has(key) and ClassDB.class_exists("AudioStreamSynchronized"):
		var layer := _load_ogg(LAYERS[key])
		if layer != null:
			var sync := AudioStreamSynchronized.new()
			sync.stream_count = 2
			sync.set_sync_stream(0, s)
			sync.set_sync_stream_volume(0, 0.0)
			sync.set_sync_stream(1, layer)
			sync.set_sync_stream_volume(1, -60.0)
			s = sync
	_mcache[key] = s
	return s

## Set the adaptive layer of the current bed (dB, smoothed).
func _layer_to(target_db: float) -> void:
	var st = _mcache.get(_mus_key)
	if not (st is AudioStreamSynchronized): return
	var cur: float = st.get_sync_stream_volume(1)
	st.set_sync_stream_volume(1, move_toward(cur, target_db, 1.5))

func _set_music(key: String, fade: float = 2.5, pitch: float = 1.0) -> void:
	if key == _mus_key:
		var cur := _mus[_mus_cur]
		if cur.playing: cur.pitch_scale = move_toward(cur.pitch_scale, pitch, 0.004)
		return
	var old := _mus[_mus_cur]
	if _mus_key != "" and old.playing and not _mus_key.begins_with("mus_combat") and _mus_key != "mus_boss":
		_mus_pos[_mus_key] = old.get_playback_position()
	if old.playing:
		var t := create_tween()
		t.tween_property(old, "volume_db", -60.0, fade)
		t.tween_callback(old.stop)
	_mus_key = key
	if key == "": return
	var s := _music_stream(key)
	if s == null: return
	_mus_cur = 1 - _mus_cur
	var p := _mus[_mus_cur]
	p.stop()
	p.stream = s
	p.pitch_scale = pitch
	p.volume_db = -50.0
	var target: float = MUSIC_DB.get(key, 0.0) + music_vol
	p.play(_mus_pos.get(key, 0.0))
	var tw := create_tween()
	tw.tween_property(p, "volume_db", target, fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## Play a music sting. lock: hold the music state machine (death/victory); otherwise the bed ducks under it.
func _play_sting(key: String, lock: bool = true) -> void:
	var s := _music_stream(key)
	if s == null: return
	_sting.stream = s
	_sting.volume_db = MUSIC_DB.get(key, 0.0) + music_vol
	_sting.play()
	var ln := s.get_length()
	if lock:
		_music_lock_t = ln * 0.8 if ln > 0.0 else 5.0
		return
	var cur := _mus[_mus_cur]
	if cur.playing:
		var base := cur.volume_db
		var t := create_tween()
		t.tween_property(cur, "volume_db", base - 10.0, 0.4)
		t.tween_interval(maxf(1.0, ln * 0.55))
		t.tween_property(cur, "volume_db", base, 2.5)

func _set_amb(keys: Array, fade: float = 3.0) -> void:
	for k in _amb.keys():
		if k not in keys:
			var p: AudioStreamPlayer = _amb[k]
			_amb.erase(k)
			var t := create_tween()
			t.tween_property(p, "volume_db", -60.0, fade)
			t.tween_callback(p.queue_free)
	for k in keys:
		if _amb.has(k): continue
		var s := _music_stream(k)
		if s == null: continue
		var p := AudioStreamPlayer.new()
		p.bus = "Ambience"
		p.stream = s
		p.volume_db = -50.0
		add_child(p)
		p.play(rng.randf() * maxf(0.0, s.get_length() - 1.0))
		_amb[k] = p
		var tw := create_tween()
		tw.tween_property(p, "volume_db", AMB_DB.get(k, -4.0), fade)

func _on_player_death() -> void:
	if _dead: return
	_dead = true
	_set_music("", 0.6)
	_set_amb([], 4.0)
	_stop_extract()
	_play_sting("sting_death")

## Currently playing music key ("" when silent), for debugging/tests.
func current_music() -> String:
	return _mus_key

# ------------------------------------------------------------------ state machine
func _process(dt: float) -> void:
	_now += dt
	if not _enabled: return
	_music_lock_t = maxf(0.0, _music_lock_t - dt)
	_footsteps(dt)
	_ui_and_muffle(dt)
	_think_t -= dt
	if _think_t <= 0.0:
		_think_t = 0.25
		_update_state(false)
	_vocals(dt)

func _update_state(force: bool) -> void:
	if not _has_music(): return
	var w = Game.world
	if w == null or not is_instance_valid(w):
		if _music_lock_t <= 0.0:
			_dead = false
			_set_music("mus_title", 3.0)
			_set_amb([], 2.0)
		return
	if not _drone_on or _dead or _music_lock_t > 0.0:
		return
	if w is Refuge:
		_room("refuge")
		# v0.5 Night Siege: the night has its own music and ambience
		var nk := _night_music(w)
		var night_amb: bool = nk != "" or float(w.get("tod")) > 0.5
		if nk != "":
			if nk == "-": _set_music("", 2.0)   # dusk: the bell alone, the refuge's music falls silent
			else: _set_music(nk, 2.5)
			_set_amb(["amb_night_refuge", "amb_campfire"], 3.0)
			return
		_set_music("mus_refuge", 3.0)
		_set_amb(["amb_night_refuge", "amb_campfire"] if night_amb else ["amb_campfire", "amb_forest"], 3.0)
		# the refuge's music grows warmer with every rescued survivor
		var ns := 0
		if Game.profile is Dictionary and Game.profile.get("survivors") is Array:
			ns = Game.profile.survivors.size()
		_layer_to([-60.0, -14.0, -9.0, -5.0, -2.0, 0.0][mini(ns, 5)])
		return
	if w is Town:
		# v0.7 Ashwick proper: the run-down waltz, empty streets, the stream far off
		_room("town")
		_set_music("mus_town", 3.0)
		_set_amb(["amb_town"], 3.0)
		return
	if not (w is Dungeon): return
	var biome: String = str(w.road.get("biome", "pines")) if w.road is Dictionary else "pines"
	var cfg: Array = BIOME.get(biome, BIOME["pines"])
	_room(biome)
	var p = Game.player
	if not is_instance_valid(p): return
	var ppos: Vector3 = p.global_position
	var score := 0.0
	var boss_on := false
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not e.alive or e.team != "enemy": continue
		var d: float = e.global_position.distance_to(ppos)
		if e is Boss:
			if e.active and d < 45.0: boss_on = true
			continue
		if not e.aware or d > 24.0: continue
		var tg := _tags(e)
		if "boss_like" in tg and d < 30.0: boss_on = true
		score += 2.0 if "elite" in tg else 1.0
	if _now - _hurt_t < 3.0: score += 1.0
	if score >= 2.0: _combat_t = _now
	# moments: survivor freed, note read, boss slain
	var sv: int = Game.profile.get("survivors", []).size() if Game.profile is Dictionary else 0
	if _surv_n >= 0 and sv > _surv_n: _play_sting("sting_rescue", false)
	_surv_n = sv
	var nn: int = int(Game.run.get("notes", 0))
	if _notes_n >= 0 and nn > _notes_n: play_id("paper", -2.0)
	_notes_n = nn
	var bd: bool = bool(Game.run.get("boss_dead", false))
	if bd and not _boss_dead:
		_set_music("", 1.2)   # the boss theme falls away under one great toll, then the woods return
		_play_sting("sting_boss_defeat", true)
		_boss_dead = true
		return
	_boss_dead = bd
	var dread: float = float(Game.run.get("dread", 0.0))
	for mark in [40.0, 70.0, 100.0]:
		if dread >= mark and not _dread_marks.has(mark):
			_dread_marks[mark] = true
			if not force: play_id("dread_rise", -3.0 if mark < 100.0 else 0.0, 1.0, 0.0)
	if boss_on and not w.finished:
		_set_music(_boss_music(w), 1.2)
	elif _now - _combat_t < 8.0:
		if not _mus_key.begins_with("mus_combat"):
			_combat_n += 1   # alternate the two combat themes between encounters
		var ck := "mus_combat_2" if _combat_n % 2 == 0 and ResourceLoader.exists(DIR + "music/mus_combat_2.ogg") else "mus_combat"
		_set_music(ck, 1.5)
	else:
		# rising dread slowly detunes the woods bed downward (up to -5%)
		var pitch := 1.0 - clampf((dread - 50.0) / 50.0, 0.0, 1.0) * 0.05
		_set_music(cfg[0], 3.5, pitch)
		# dread layer: silent at 0 dread, full (+8 dB over its stem level) at 100
		var dk := clampf(dread / 100.0, 0.0, 1.0)
		_layer_to(-60.0 if dk < 0.05 else lerpf(-22.0, 8.0, pow(dk, 0.8)))
	_set_amb(cfg[1], 3.0)
	var ex: float = float(w.extract_t)
	if ex >= 0.0 and _last_extract < 0.0:
		if streams.has("extract_hum"):
			_extract_p.stream = _pick("extract_hum")
			_extract_p.volume_db = -2.0 + sfx_vol
			_extract_p.play()
	elif ex < 0.0 and _last_extract >= 0.0 and not w.finished:
		_stop_extract()
	_last_extract = ex

## v0.8: a boss with its own theme (art/audio/music/mus_<boss id>.ogg) plays it; every other boss shares mus_boss.
func _boss_music(w) -> String:
	var b = w.get("boss")
	if b != null and is_instance_valid(b):
		var k := "mus_" + str(b.get("cid"))
		if MUSIC_DB.has(k) and ResourceLoader.exists(DIR + "music/" + k + ".ogg"): return k
	return "mus_boss"

## v0.5: which bed the refuge's night wants. Refuge.night_music ("siege" / "knocker") wins when set; otherwise it
## follows the live Siege: silence at dusk, the siege loop through prep and waves, The Knocker's theme while it
## walks, and back to the refuge's own music at dawn. "" = no night music, "-" = silence.
func _night_music(w) -> String:
	var forced := str(w.get("night_music")) if w.get("night_music") != null else ""
	if forced != "":
		var fk := "mus_" + forced
		return fk if ResourceLoader.exists(DIR + "music/" + fk + ".ogg") else "mus_combat"
	var sc = Siege.current
	if sc == null or not is_instance_valid(sc) or not sc.busy(): return ""
	var ph := str(sc.get("phase"))
	if ph == "dusk": return "-"
	if ph in ["prep", "wave", "lull"]:
		var b = sc.get("boss")
		var key := "mus_knocker" if (b != null and is_instance_valid(b) and b.get("alive")) else "mus_siege"
		return key if ResourceLoader.exists(DIR + "music/" + key + ".ogg") else "mus_combat"
	return ""

## v0.5: the siege helper's one-call way to force a night bed ("siege", "knocker" or "" to follow the siege).
func set_night_music(key: String) -> void:
	var w = Game.world
	if w is Refuge: w.night_music = key

func _stop_extract() -> void:
	if _extract_p and _extract_p.playing:
		var t := create_tween()
		t.tween_property(_extract_p, "volume_db", -60.0, 0.4)
		t.tween_callback(_extract_p.stop)
	_last_extract = -1.0

# ------------------------------------------------------------------ footsteps and creature voices
func _surface() -> String:
	var w = Game.world
	if w is Dungeon and float(w.get("water_y")) > 0.08: return "wade"   # v0.8 Drowned Mill: sloshing through the flood
	if w is Dungeon and w.road is Dictionary:
		return BIOME.get(str(w.road.get("biome", "pines")), BIOME["pines"])[2]
	if w is Town: return "stone"
	return "dirt"

func _footsteps(dt: float) -> void:
	var p = Game.player
	if not is_instance_valid(p) or not p.alive or Game.world == null: return
	if get_tree().paused or Game.paused_ui or not p.is_on_floor(): return
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	if v < 0.8:
		_step_acc = 0.6
		return
	_step_acc += dt * v / 1.7
	if _step_acc >= 1.0:
		_step_acc -= 1.0
		var sf := _surface()
		var id := "wade_step" if sf == "wade" else "step_" + sf
		if streams.has(id):
			play_id(id, -10.0 + clampf(v - 4.0, 0.0, 3.0), 1.0, 0.08)

func _vocals(dt: float) -> void:
	if not (Game.world is Dungeon) or _dead or get_tree().paused: return
	_vocal_t -= dt
	if _vocal_t > 0.0: return
	_vocal_t = rng.randf_range(2.5, 5.5)
	var p = Game.player
	if not is_instance_valid(p): return
	var cands: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not e.alive or e.team != "enemy" or e is Boss: continue
		if e.global_position.distance_to(p.global_position) < 24.0:
			cands.append(e)
	if cands.is_empty(): return
	var e = cands[rng.randi() % cands.size()]
	var vc := _vocal(e, e.aware)
	if vc.is_empty(): return
	play_id_at(vc[0], e.global_position + Vector3(0, 1.2, 0), -3.0 if e.aware else -8.0, vc[1])

func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		n.mouse_entered.connect(func(): ui("hover"))

func _ui_and_muffle(dt: float) -> void:
	# panel open/close whoosh, from Game.paused_ui transitions (no wiring needed)
	if Game.paused_ui != _ui_open:
		_ui_open = Game.paused_ui
		ui("open" if _ui_open else "close")
	var p = Game.player
	var low := false
	if is_instance_valid(p) and p.alive and Game.world != null and p.max_hp > 0.0:
		low = p.hp / p.max_hp < 0.3
	var target := 0.0
	if get_tree().paused or Game.paused_ui: target = 1.0
	elif low: target = 0.55
	_muffle = move_toward(_muffle, target, dt * 2.5)
	for pair in _lp_fx:
		var on := _muffle > 0.01
		if AudioServer.is_bus_effect_enabled(pair[0], pair[1]) != on:
			AudioServer.set_bus_effect_enabled(pair[0], pair[1], on)
		if on:
			var fx: AudioEffectLowPassFilter = AudioServer.get_bus_effect(pair[0], pair[1])
			fx.cutoff_hz = lerpf(18000.0, 700.0, pow(_muffle, 0.5))
	# low-life heartbeat
	if low and not _dead:
		_hb_t -= dt
		if _hb_t <= 0.0:
			_hb_t = lerpf(0.65, 1.0, clampf(p.hp / p.max_hp / 0.3, 0.0, 1.0))
			play_id("heartbeat", -4.0, 1.0, 0.0)
	else:
		_hb_t = 0.0

## UI helper for the lead to wire: kind = "hover" | "open" | "close" | "click".
func ui(kind: String) -> void:
	match kind:
		"hover":
			if _now - _hover_t < 0.06: return
			_hover_t = _now
			play_id("ui_hover", 0.0, 1.0, 0.03)
		"open": play_id("ui_open", 0.0, 1.0, 0.03)
		"close": play_id("ui_close", 0.0, 1.0, 0.03)
		_: play_id("ui_click", 0.0, 1.0, 0.03)

# ------------------------------------------------------------------ legacy synth fallback
func _play_legacy(sound: String, vol_db: float, pitch: float) -> void:
	var s = _legacy_stream(sound)
	if s == null: return
	var p := _free_player()
	p.stream = s
	p.volume_db = vol_db + sfx_vol
	p.pitch_scale = pitch * (0.94 + rng.randf() * 0.12)
	p.set_meta("t", _now)
	p.play()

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

func _legacy_stream(id: String) -> AudioStream:
	if bank.has(id): return bank[id]
	if not _enabled: return null
	var lp = [0.0]
	var s: AudioStream = null
	match id:
		"swing": s = _mk(0.18, func(t, p): lp[0] = lp[0] * 0.7 + _noise() * 0.3; return lp[0] * sin(p * PI) * 0.8)
		"hit": s = _mk(0.16, func(t, p): return (_noise() * 0.6 + sin(t * 140.0 * TAU) * 0.6) * exp(-p * 7.0))
		"crit": s = _mk(0.28, func(t, p): return (_noise() * 0.5 + sin(t * 220.0 * TAU * (1.0 - p * 0.4)) * 0.7 + sin(t * 1800.0) * 0.2) * exp(-p * 5.0))
		"hurt": s = _mk(0.26, func(t, p): return (sin(t * 90.0 * TAU * (1.0 - p * 0.5)) * 0.8 + _noise() * 0.3) * exp(-p * 4.0))
		"shot": s = _mk(0.25, func(t, p): return (_noise() * exp(-p * 10.0) * 0.9 + sin(t * 70.0 * TAU) * exp(-p * 6.0) * 0.5))
		"sling": s = _mk(0.14, func(t, p): return sin(t * (500.0 + 900.0 * p) * TAU) * 0.25 * (1.0 - p))
		"fire": s = _mk(0.5, func(t, p): lp[0] = lp[0] * 0.85 + _noise() * 0.15; return lp[0] * 2.0 * sin(p * PI) * 0.9)
		"zap": s = _mk(0.3, func(t, p): return (sin(t * 1200.0 * TAU * (1.0 + sin(t * 70.0))) * 0.4 + _noise() * 0.3) * exp(-p * 6.0))
		"holy": s = _mk(0.7, func(t, p): return (sin(t * 523.0 * TAU) + sin(t * 784.0 * TAU) * 0.6 + sin(t * 1046.0 * TAU) * 0.3) * 0.22 * sin(p * PI))
		"void": s = _mk(0.6, func(t, p): return (sin(t * 70.0 * TAU + sin(t * 9.0) * 4.0) * 0.7 + _noise() * 0.12) * sin(p * PI) * 0.8)
		"slam": s = _mk(0.5, func(t, p): return (sin(t * 55.0 * TAU * (1.0 - p * 0.5)) * 0.9 + _noise() * 0.5) * exp(-p * 5.5))
		"pickup": s = _mk(0.15, func(t, p): return sin(t * (900.0 + 700.0 * p) * TAU) * 0.3 * (1.0 - p))
		"loot_rare": s = _mk(0.5, func(t, p): return (sin(t * 660.0 * TAU) + sin(t * 990.0 * TAU)) * 0.2 * exp(-p * 3.0))
		"levelup": s = _mk(1.0, func(t, p): return (sin(t * 392.0 * TAU) + sin(t * 523.0 * TAU) * (1.0 if p > 0.25 else 0.0) + sin(t * 659.0 * TAU) * (1.0 if p > 0.5 else 0.0)) * 0.2 * (1.0 - p))
		"click": s = _mk(0.05, func(t, p): return sin(t * 1400.0 * TAU) * 0.25 * (1.0 - p))
		"bell": s = _mk(1.8, func(t, p): return (sin(t * 220.0 * TAU) + sin(t * 553.0 * TAU) * 0.5 + sin(t * 912.0 * TAU) * 0.3) * 0.3 * exp(-p * 4.0))
		"roar": s = _mk(1.0, func(t, p): lp[0] = lp[0] * 0.9 + _noise() * 0.1; return (lp[0] * 3.0 + sin(t * 60.0 * TAU * (1.0 + p * 0.3)) * 0.5) * sin(p * PI) * 0.8)
		"howl": s = _mk(1.4, func(t, p): return sin(t * (300.0 + 220.0 * sin(p * PI)) * TAU + sin(t * 6.0) * 3.0) * 0.4 * sin(p * PI))
		"scream": s = _mk(0.8, func(t, p): return (sin(t * (900.0 + 400.0 * sin(t * 12.0)) * TAU) * 0.3 + _noise() * 0.25) * sin(p * PI))
		"telegraph": s = _mk(0.18, func(t, p): return sin(t * 180.0 * TAU) * 0.25 * (1.0 - p))
		"dodge": s = _mk(0.2, func(t, p): lp[0] = lp[0] * 0.5 + _noise() * 0.5; return lp[0] * 0.5 * (1.0 - p))
		"block": s = _mk(0.2, func(t, p): return (sin(t * 330.0 * TAU) * 0.6 + _noise() * 0.5) * exp(-p * 8.0))
		"death": s = _mk(0.5, func(t, p): return (sin(t * 100.0 * TAU * (1.0 - p * 0.6)) * 0.6 + _noise() * 0.3) * exp(-p * 3.0))
		"door": s = _mk(0.5, func(t, p): return sin(t * 60.0 * TAU) * 0.5 * exp(-p * 4.0))
		"drone": s = _mk(6.0, func(t, p): return (sin(t * 55.0 * TAU) * 0.35 + sin(t * 82.5 * TAU + sin(t * 0.3) * 2.0) * 0.25 + sin(t * 110.3 * TAU) * 0.12 * (0.5 + 0.5 * sin(t * 0.7))) * 0.7, true)
	if s != null: bank[id] = s
	return s
