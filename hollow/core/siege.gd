class_name Siege
extends Node
## v0.5 Night Siege: every few roads (from chapter III) the dark comes to the refuge.
## Owns every rule: cadence and persistence (profile.siege), dusk -> prep -> waves -> dawn, spawning through the
## same Enemy/Boss classes the woods use, enemy targeting (palisade -> survivors -> hearth, the player when close),
## wards (salt / caltrops / brazier), survivor help by building, rewards and loss penalties.
## The world side (time of day, gates, palisade damage looks, ward props) comes from Refuge's contract API;
## every call has a fallback so the rules run on any refuge.

signal phase_changed(phase: String)
signal wave_started(i: int)
signal ended(won: bool)

const DATA_PATH := "res://data/siege.json"
const UNHOLY := ["undead", "vampire", "demon", "rot"]
const SHADES := ["spirit", "incorporeal", "darkness", "entity"]

static var current: Siege = null      # the live siege (HUD, Sfx, story and tests read it)
static var _data: Dictionary = {}

var refuge: Node3D
var main: Node
var hud: Control = null
var phase := "dusk"          # dusk | prep | wave | lull | dawn | done
var phase_t := 0.0           # time left in a timed phase (prep, lull, dusk)
var wave := 0                # 1-based once the first wave starts
var waves := 4
var boss_night := false
var night_no := 1            # which siege this is (1-based)
var level := 1
var tier := 1
var won := false
var lost_reason := ""
var rng := RandomNumberGenerator.new()
var autoplay := false        # tests: no dialogue, prep ends at once if asked

var gates: Array = []        # Vector3 per gate
var gate_segs: Array = []    # per gate: Array of SiegeTarget (palisade) guarding it
var segs: Array = []         # every palisade SiegeTarget
var survivors: Array = []    # SiegeTarget per survivor
var hearth: SiegeTarget = null
var spots: Array = []        # Vector3 ward spots
var wards: Array = []        # {kind, idx, pos, node, radius, free}
var enemies: Array = []      # live wave creatures
var boss: Boss = null
var queue: Array = []        # pending spawns this wave: [cid, gate, elite]
var spawn_t := 0.0
var tower_t := 0.0
var tick_t := 0.0
var cam: Camera3D = null
var fortified := false
var tally := {"kills": 0, "silver": 0, "mats": {}, "item": {}, "marks": 0, "xp": 0.0, "lost_mats": {}, "shaken": ""}
var _fallback_wards: Array = []
var _tod := 0.0
var _tod_goal := 0.0
var _npc_saved: Array = []
var _dialogue_wait := false

# ====================================================================== static: data, persistence, cadence
static func data() -> Dictionary:
	if _data.is_empty():
		var f = FileAccess.open(DATA_PATH, FileAccess.READ)
		if f:
			var p = JSON.parse_string(f.get_as_text())
			if typeof(p) == TYPE_DICTIONARY: _data = p
	return _data

## profile.siege with safe defaults (old saves have none).
static func state() -> Dictionary:
	var p = Game.profile
	if p.is_empty(): return {}
	var s = p.get("siege")
	if typeof(s) != TYPE_DICTIONARY:
		s = {}
		p["siege"] = s
	for k in ["count", "wins", "marks", "rank"]:
		s[k] = int(s.get(k, 0))
	s["next_in"] = int(s.get("next_in", int(data().get("every", 3))))
	if typeof(s.get("shaken")) != TYPE_STRING: s["shaken"] = ""
	s["shaken_roads"] = int(s.get("shaken_roads", 0))
	return s

static func chapter_ok() -> bool:
	var st = Game.profile.get("story", {})
	return typeof(st) == TYPE_DICTIONARY and int(st.get("ch", 0)) >= int(data().get("from_chapter", 2))

## True when the next arrival at the refuge is a siege night.
static func due() -> bool:
	if Game.profile.is_empty() or Game.profile.get("char", {}).is_empty(): return false
	if Game.autotest: return false
	return chapter_ok() and int(state().next_in) <= 0

## Called once per finished road (extract or death). Counts down to the next night; a shaken survivor recovers.
static func on_road_done(_summary: Dictionary) -> void:
	if Game.profile.is_empty(): return
	var s = state()
	if s.shaken != "":
		s.shaken_roads = int(s.shaken_roads) - 1
		if s.shaken_roads <= 0: s.shaken = ""; s.shaken_roads = 0
	if chapter_ok(): s.next_in = maxi(0, int(s.next_in) - 1)

static func is_boss_night(count_done: int) -> bool:
	var every: int = int(data().get("boss_every", 3))
	return (count_done + 1) % every == 0

static func is_shaken(sid: String) -> bool:
	return not Game.profile.is_empty() and state().get("shaken", "") == sid

static func ward_def(kind: String) -> Dictionary:
	return data().get("wards", {}).get(kind, {})

## Start a night at the given refuge. main is the scene-flow node (for the HUD layer and the story).
static func begin(r: Node3D, m: Node, test: bool = false) -> Siege:
	if current != null and is_instance_valid(current): current.queue_free()
	var s := Siege.new()
	s.refuge = r; s.main = m; s.autoplay = test
	r.add_child(s)
	s._start()
	return s

# ====================================================================== setup
func _start() -> void:
	current = self
	add_to_group("siege")
	rng.randomize()
	var st = state()
	night_no = int(st.count) + 1
	boss_night = is_boss_night(int(st.count))
	var d = data()
	waves = int(d.get("boss_waves", 5)) if boss_night else int(d.get("waves", 4))
	tier = clampi(int(Game.profile.get("tier_max", 1)), 1, 12)
	var plv: int = int(Game.ch().get("level", 1)) if not Game.profile.char.is_empty() else 1
	# the night comes at your level, capped a little over the woods you have reached
	level = clampi(plv, 1, maxi(1, Data.area_level(tier, int(Game.profile.get("cycle", 0))) + 2))
	_build_targets()
	_build_spots()
	if hud == null and main and main.get("ui"):
		hud = SiegeHud.new(); hud.siege = self
		main.ui.add_child(hud)
	_set_phase("dusk", float(d.get("dusk_time", 5.0)))
	_tod_goal = 0.55
	_call("ring_bell")
	Sfx.play("siege_bell") if Sfx.has_sound("siege_bell") else Sfx.play("bell", 0, 0.6)
	Game.msg("The bell rings. Night is coming to the refuge.", Color(1, 0.75, 0.45))
	if Game.player and is_instance_valid(Game.player):
		Game.player.died.connect(_on_player_died)
	_dialogue_wait = false
	if not autoplay:
		var story = main.get("story") if main else null
		if story and not story.silent():
			var key = "siege_first" if int(st.count) == 0 else ("siege_boss" if boss_night and not story.seen("siege_boss") else "")
			var lines: Array = d.get("lines", {}).get("first" if key == "siege_first" else "boss", [])
			if key != "" and not story.seen(key) and not lines.is_empty():
				_dialogue_wait = true
				story.play_lines(key, lines, func(): _dialogue_wait = false)

func _call(m: String, args: Array = []):
	if refuge and refuge.has_method(m): return refuge.callv(m, args)
	return null

func _build_targets() -> void:
	var d = data()
	var hp_s = Data.hp_scale(level)
	var hpd: Dictionary = d.get("hp", {})
	# gates
	var gp = _call("gate_points")
	gates = []
	if gp is Array and not gp.is_empty():
		for g in gp: gates.append(Vector3(g.x, 0, g.z))
	else:
		var n = 3 if Game.btier("wall") >= 2 else 2
		var angs = [-PI / 2, PI * 0.12, PI * 0.88] if n == 3 else [-PI * 0.3, -PI * 0.7]
		var r: float = d.get("gate_fallback_r", 24.0)
		for a in angs: gates.append(Vector3(cos(a), 0, sin(a)) * r)
	# palisade segments -> breakable targets
	segs = []
	gate_segs = []
	for i in gates.size(): gate_segs.append([])
	var ps = _call("palisade_segments")
	if ps is Array:
		for node in ps:
			if not (node is Node3D) or not is_instance_valid(node): continue
			var t := _target("palisade", node.global_position, float(hpd.get("palisade", 240)) * hp_s, 1.5)
			t.node = node
			var f0 = node.get("hp_frac")
			if f0 != null and float(f0) < 1.0:
				t.hp = t.max_hp * maxf(float(f0), 0.0)
				if t.hp <= 0.0: t.broken = true; t.alive = false; t.remove_from_group("team_player")
			segs.append(t)
		# each gate is guarded by its gate segment (or, on a refuge without gates, the two segments nearest it)
		for gi in gates.size():
			var gs = segs.filter(func(t): return t.node.get("is_gate") == true and t.global_position.distance_to(gates[gi]) < 10.0)
			if not gs.is_empty():
				gs.sort_custom(func(a, b): return a.global_position.distance_to(gates[gi]) < b.global_position.distance_to(gates[gi]))
				gate_segs[gi].append(gs[0]); gs[0].gate = gi
				continue
			var srt = segs.duplicate()
			srt.sort_custom(func(a, b): return a.global_position.distance_to(gates[gi]) < b.global_position.distance_to(gates[gi]))
			for k in mini(2, srt.size()):
				if srt[k].global_position.distance_to(gates[gi]) < 9.0:
					gate_segs[gi].append(srt[k]); srt[k].gate = gi
	# hearth
	var hpnt = _call("hearth_point")
	var hp_pos: Vector3 = hpnt if hpnt is Vector3 else Vector3(0, 0, 3)
	hearth = _target("hearth", hp_pos, float(hpd.get("hearth", 1100)) * hp_s, 1.6)
	# survivors at their posts
	survivors = []
	var posts = _call("post_points")
	if typeof(posts) != TYPE_DICTIONARY: posts = _fallback_posts()
	for sid in Game.profile.survivors:
		if not posts.has(sid): continue
		var pos: Vector3 = posts[sid]
		var t2 := _target("survivor", pos, float(hpd.get("survivor", 200)) * hp_s, 0.7)
		t2.sid = sid
		t2.rig_ref = _survivor_rig(sid, pos)
		survivors.append(t2)

func _target(kind: String, pos: Vector3, hp: float, r: float) -> SiegeTarget:
	var t := SiegeTarget.new()
	refuge.add_child(t)
	t.setup(self, kind, pos, hp, r)
	return t

func _fallback_posts() -> Dictionary:
	var out := {}
	var lay = refuge.get("layout")
	for sid in Game.profile.survivors:
		var b: String = Data.survivors[sid].building
		var pos: Vector3 = lay.get(b, Vector3(-3, 0, 6)) if typeof(lay) == TYPE_DICTIONARY else Vector3(-3, 0, 6)
		if sid == "quartermaster": pos = Vector3(3, 0, -1)
		else: pos += (Vector3(0, 0, 3) - pos).normalized() * 3.4
		out[sid] = pos
	return out

## Find the refuge NPC rig for a survivor (by "sid" when the refuge records it, else the one nearest its post)
## and stand it at the post for the night. Returns the rig (or null).
func _survivor_rig(sid: String, post: Vector3) -> Node3D:
	var npcs = refuge.get("npcs")
	if typeof(npcs) != TYPE_ARRAY: return null
	var best = null; var bd = 1e9
	for n in npcs:
		if typeof(n) != TYPE_DICTIONARY or not is_instance_valid(n.get("rig")): continue
		if str(n.get("sid", "")) == sid: best = n; break
		if n.has("sid"): continue
		var d = (n.rig.position - post).length()
		if d < bd and d < 7.0: bd = d; best = n
	if best == null: return null
	_npc_saved.append([best, best.home])
	if not refuge.has_method("man_posts"):
		# the refuge walks them to their posts itself when it can; otherwise stand them there
		best.home = post
		best.rig.position = post
	return best.rig

func npc_of(rig: Node3D):
	for pr in _npc_saved:
		if typeof(pr[0]) == TYPE_DICTIONARY and pr[0].get("rig") == rig: return pr[0]
	return null

func _build_spots() -> void:
	spots = []
	var ws = _call("ward_spots")
	if ws is Array and not ws.is_empty():
		for p in ws: spots.append(Vector3(p.x, 0, p.z))
		return
	# fallback: three spots inside each gate, a ring near the hearth
	for g in gates:
		var a = atan2(g.z, g.x)
		for k in [-0.16, 0.0, 0.16]:
			spots.append(Vector3(cos(a + k), 0, sin(a + k)) * (18.5 if k == 0.0 else 19.5))
	for i in 5:
		var a2 = TAU * i / 5.0 + 0.3
		spots.append(hearth.global_position + Vector3(cos(a2), 0, sin(a2)) * 6.0)

# ====================================================================== phases
func _set_phase(p: String, t: float = 0.0) -> void:
	phase = p
	phase_t = t
	phase_changed.emit(p)
	match p:
		"prep": _enter_prep()
		"wave": _enter_wave()
		"lull": _enter_lull()
		"dawn": _enter_dawn()

func busy() -> bool:
	return phase != "done"

func in_prep() -> bool:
	return phase == "prep"

func _physics_process(dt: float) -> void:
	if phase == "done": return
	# time of day eases toward its goal
	if absf(_tod - _tod_goal) > 0.001:
		_tod = move_toward(_tod, _tod_goal, dt * 0.12)
		_call("set_time_of_day", [_tod])
	match phase:
		"dusk":
			if _dialogue_wait: return
			phase_t -= dt
			if phase_t <= 0.0: _set_phase("prep", float(data().get("prep_time", 60.0)))
		"prep":
			if main and main.get("panel") == null and not autoplay: Game.paused_ui = true
			phase_t -= dt
			if phase_t <= 0.0: ready_up()
		"wave":
			_spawn_tick(dt)
			_combat_tick(dt)
			_straggler_tick(dt)
			if queue.is_empty():
				enemies = enemies.filter(func(e): return is_instance_valid(e) and e.alive)
				if enemies.is_empty() and (boss == null or not is_instance_valid(boss) or not boss.alive):
					if wave >= waves: _finish(true)
					else: _set_phase("lull", float(data().get("lull_time", 9.0)))
		"lull":
			_combat_tick(dt)
			phase_t -= dt
			if phase_t <= 0.0: _next_wave()
		"dawn":
			pass

# ---------------------------------------------------------------- prep (build mode)
func _enter_prep() -> void:
	_tod_goal = 0.6   # dusk light holds while the wards go down: the board has to read from above
	_call("show_ward_spots", [true])
	_music("siege")
	# Kitchen: a meal for the night
	var kt = Game.btier("kitchen") if Game.has_survivor("cook") and not is_shaken("cook") else 0
	if kt > 0 and Game.player and is_instance_valid(Game.player):
		Game.player.add_buff("siege_meal", 3600.0, [["dmg", "more", 6.0 + 4.0 * kt], ["life", "inc", 5.0 * kt]], [], Color(1, 0.7, 0.4))
		Game.msg("Brother Ambrose feeds the watch: +%d%% damage, +%d%% life tonight." % [int(6 + 4 * kt), 5 * kt], Color(1, 0.85, 0.6))
	# Forge: caltrops laid for free on the spots nearest the gates
	var ft = Game.btier("forge") if Game.has_survivor("blacksmith") and not is_shaken("blacksmith") else 0
	if ft > 0:
		var order = range(spots.size())
		order.sort_custom(func(a, b): return _gate_dist(spots[a]) < _gate_dist(spots[b]))
		var n = 0
		for i in order:
			if n >= ft: break
			if ward_at(i).is_empty():
				_place(i, "caltrops", true); n += 1
		if n > 0: Game.msg("Osric has laid %d caltrop field%s at the gates." % [n, "s" if n > 1 else ""], Color(0.8, 0.85, 0.9))
	if not autoplay: _prep_camera(true)

## Refuge plays mus_<key> while its night_music is set ("" = the usual refuge sound).
func _music(key: String) -> void:
	if refuge and "night_music" in refuge: refuge.night_music = key

func _gate_dist(p: Vector3) -> float:
	var b = 1e9
	for g in gates: b = minf(b, p.distance_to(g))
	return b

func _prep_camera(on: bool) -> void:
	if on:
		if cam == null:
			cam = Camera3D.new(); cam.fov = 52.0
			refuge.add_child(cam)
		var c = hearth.global_position if hearth else Vector3.ZERO
		cam.global_position = c + Vector3(0, 33.0, 24.0)
		cam.look_at(c + Vector3(0, 0, -1.5), Vector3.UP)
		cam.make_current()
		Game.paused_ui = true
	else:
		if cam: cam.queue_free(); cam = null
		Game.paused_ui = false
		if Game.player and is_instance_valid(Game.player) and Game.player.cam: Game.player.cam.make_current()

## Can the player afford a ward of this kind right now?
func can_place(kind: String) -> bool:
	var wd = ward_def(kind)
	return not wd.is_empty() and Game.can_afford(wd.get("cost", {}))

func ward_at(idx: int) -> Dictionary:
	for w in wards:
		if w.idx == idx: return w
	return {}

## Player action (prep): pay and place a ward at spot idx. Returns true on success.
func place_ward(idx: int, kind: String) -> bool:
	if phase != "prep" or idx < 0 or idx >= spots.size() or not ward_at(idx).is_empty(): return false
	var wd = ward_def(kind)
	if wd.is_empty() or not Game.spend(wd.get("cost", {})): return false
	_place(idx, kind, false)
	Sfx.play("click")
	return true

## Player action (prep): take a ward back (refunds what it cost; free ones just go).
func remove_ward(idx: int) -> bool:
	if phase != "prep": return false
	var w = ward_at(idx)
	if w.is_empty(): return false
	if not w.free: Game.add_mats(_mats_only(ward_def(w.kind).get("cost", {})))
	_drop_ward(w)
	return true

func _mats_only(c: Dictionary) -> Dictionary:
	var o = {}
	for k in c:
		if k != "silver": o[k] = c[k]
	return o

func _place(idx: int, kind: String, free: bool) -> void:
	var wd = ward_def(kind)
	var node = _call("place_ward", [kind, idx])
	if not (node is Node3D): node = _fallback_ward(kind, spots[idx])
	var r: float = float(wd.get("radius", 2.5))
	# an invisible anchor only The Knocker hunts (not on the player's team, so the waves ignore it)
	var anchor := _target("ward", spots[idx], 1e6, 0.8)
	anchor.remove_from_group("team_player")
	wards.append({"kind": kind, "idx": idx, "pos": spots[idx], "node": node, "radius": r, "free": free, "anchor": anchor})
	Fx.ring(spots[idx], r, Color.html(wd.get("color", "#ffffff")), 0.5)

func _drop_ward(w: Dictionary) -> void:
	wards.erase(w)
	if is_instance_valid(w.get("anchor")): w.anchor.queue_free()
	if w.node is Node3D and is_instance_valid(w.node): w.node.queue_free()

func _fallback_ward(kind: String, pos: Vector3) -> Node3D:
	var n = Node3D.new(); refuge.add_child(n); n.global_position = pos
	var wd = ward_def(kind)
	var col = Color.html(wd.get("color", "#ffffff"))
	var m = MeshInstance3D.new(); var cy = CylinderMesh.new()
	var r: float = float(wd.get("radius", 2.5)) * (0.25 if kind == "brazier" else 0.9)
	cy.top_radius = r; cy.bottom_radius = r; cy.height = 0.06 if kind != "brazier" else 1.0
	m.mesh = cy; m.material_override = Models.mat(col, 0.6, 1.5 if kind == "brazier" else 0.4)
	m.position.y = cy.height * 0.5
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(m)
	if kind == "brazier":
		var l = OmniLight3D.new(); l.light_color = Color(1, 0.65, 0.3); l.light_energy = 2.0; l.omni_range = float(wd.get("radius", 6.5)); l.position.y = 1.6
		n.add_child(l)
	_fallback_wards.append(n)
	return n

## READY (or the prep timer ran out): close build mode and ring the first wave in.
func ready_up() -> void:
	if phase != "prep": return
	_prep_camera(false)
	_call("show_ward_spots", [false])
	_next_wave()

# ---------------------------------------------------------------- waves
func _next_wave() -> void:
	wave += 1
	_set_phase("wave")

func _enter_wave() -> void:
	_tod_goal = 1.0
	queue = _build_wave(wave)
	spawn_t = 1.5
	if Sfx.has_sound("wave_horn"): Sfx.play("wave_horn")
	else: Sfx.play("roar", -4, 0.6)
	var last = wave == waves
	if last and boss_night: _music("knocker")
	var txt = "WAVE %d" % wave if not (last and boss_night) else "THE KNOCKER"
	Game.msg(txt + (" — the last before dawn" if last and not boss_night else ""), Color(1, 0.55, 0.4))
	wave_started.emit(wave)

## Wave composition: a point budget (creature hp / 40) filled from the tier's pool; the last wave adds an elite;
## a boss night's last wave is The Knocker with a small escort.
func _build_wave(i: int) -> Array:
	var d = data()
	var b: Dictionary = d.get("budget", {})
	var st = state()
	var budget: float = float(b.get("base", 6.0)) + float(b.get("per_wave", 3.0)) * (i - 1) + float(b.get("per_tier", 1.5)) * (tier - 1) + float(b.get("per_rank", 1.0)) * int(st.rank)
	if boss_night: budget *= float(b.get("boss_night", 0.85))
	var pool: Dictionary = _tiered(d.get("pools", []), {}) as Dictionary
	var out: Array = []
	var knocker_wave = boss_night and i == waves
	if knocker_wave:
		out.append(["knocker", 0, true])
		budget *= 0.6
	elif i == waves or (i >= 3 and rng.randf() < 0.35):
		var el: Array = _tiered(d.get("elites", []), []) as Array
		if not el.is_empty(): out.append([el[rng.randi() % el.size()], -1, true])
	var guard = 0
	while budget > 0.3 and guard < 80:
		guard += 1
		var cid = _pick(pool)
		if not Data.creatures.has(cid): continue
		out.append([cid, -1, false])
		budget -= maxf(0.45, float(Data.creatures[cid].hp) / 40.0)
	# spread across the gates in small packs (so a gate gets a few at a time)
	var g = rng.randi() % maxi(1, gates.size())
	var n = 0
	for e in out:
		if e[1] == -1: e[1] = g
		n += 1
		if n % 3 == 0: g = (g + 1) % maxi(1, gates.size())
	return out

## Creatures that hang outside the wall without getting anywhere (stuck in the treeline, a ranged one with no line)
## are drawn in through their gate, so a wave always reaches the fire.
var _strag := {}
var _strag_t := 0.0
func _straggler_tick(dt: float) -> void:
	_strag_t -= dt
	if _strag_t > 0.0: return
	_strag_t = 1.0
	for e in enemies:
		if not is_instance_valid(e) or not e.alive: continue
		var id = e.get_instance_id()
		var rec = _strag.get(id, [e.global_position, 0.0, 0.0])
		var busy_hitting = is_instance_valid(e.target) and e.target is SiegeTarget and e.target.alive and e.dist_to(e.target) < e.target.radius + 3.0
		if e.global_position.distance_to(rec[0]) > 1.0 or e.state == "windup" or busy_hitting:
			rec = [e.global_position, 0.0, rec[2]]
		else:
			rec[1] += 1.0
		var outside = Vector2(e.global_position.x, e.global_position.z).length() > 22.0
		if outside: rec[2] += 1.0
		_strag[id] = rec
		var breached = gate_breached(e.siege_gate)
		var limit = 8.0 if breached else 20.0
		# idle outside, or loitering outside long after its gate opened (a skirmisher strafing in the trees)
		if outside and (rec[1] > limit or (breached and rec[2] > 40.0) or rec[2] > 90.0):
			var g: Vector3 = gates[clampi(e.siege_gate, 0, gates.size() - 1)]
			e.global_position = g.normalized() * 19.5 + Vector3(0, 0.1, 0)
			Fx.burst(e.global_position + Vector3(0, 1, 0), Color(0.2, 0.15, 0.2), 10, 2.5)
			_strag[id] = [e.global_position, 0.0, 0.0]

func _tiered(list: Array, dflt):
	var best = dflt
	for row in list:
		if int(row.get("tier", 1)) <= tier: best = row.c
	return best

func _pick(pool: Dictionary) -> String:
	var tot = 0.0
	for k in pool: tot += float(pool[k])
	var r = rng.randf() * tot
	for k in pool:
		r -= float(pool[k])
		if r <= 0.0: return k
	return pool.keys()[0] if not pool.is_empty() else "shambler"

func _spawn_tick(dt: float) -> void:
	if queue.is_empty(): return
	spawn_t -= dt
	if spawn_t > 0.0: return
	var gap: Array = data().get("spawn_gap", [0.7, 1.4])
	spawn_t = rng.randf_range(float(gap[0]), float(gap[1]))
	var e = queue.pop_front()
	spawn(e[0], e[1], e[2])

## Spawn one creature at a gate (also used by tests). Returns the Enemy (or Boss).
func spawn(cid: String, gi: int, elite: bool = false) -> Enemy:
	gi = clampi(gi, 0, maxi(0, gates.size() - 1))
	var g: Vector3 = gates[gi] if not gates.is_empty() else Vector3(0, 0, -24)
	var side = Vector3(g.z, 0, -g.x).normalized()
	var pos = g + side * rng.randf_range(-2.0, 2.0) + g.normalized() * rng.randf_range(0.0, 1.0)
	var e: Enemy
	if cid == "knocker" and Data.bosses.has("knocker"):
		var b := Boss.new()
		refuge.add_child(b)
		b.siege = self
		b.siege_gate = gi
		b.setup_boss("knocker", level + 2, pos)
		b.max_hp *= 1.15 + 0.12 * tier   # Boss._tier_scaling reads the (empty) run as tier 1; the night sets its own
		b.hp = b.max_hp
		b.activate()
		boss = b
		e = b
		Fx.pillar(pos, 1.4, Color(0.6, 0.6, 0.7), 0.8)
	else:
		e = Enemy.new()
		refuge.add_child(e)
		e.siege = self
		e.siege_gate = gi
		e.setup(cid, level, "enemy", pos)
		if elite and not ("elite" in e.tags):
			var mods: Array = Data.mods.get("elite", {}).keys()
			if not mods.is_empty(): e.make_elite([mods[rng.randi() % mods.size()]])
	e.aware = true
	e.home = hearth.global_position if hearth else Vector3.ZERO
	e.died.connect(_on_enemy_died)
	enemies.append(e)
	Fx.burst(pos + Vector3(0, 1, 0), Color(0.2, 0.15, 0.2), 10, 2.5)
	return e

# ---------------------------------------------------------------- targeting
## The siege's answer to "what do I attack?" for a wave creature. Player when close or after being hit,
## else the palisade at its gate, then the nearest standing survivor, then the hearth.
func pick_target(e: Enemy) -> Actor:
	var p: Player = Game.player
	var outside_wall = Vector2(e.global_position.x, e.global_position.z).length() > 21.6
	if p and is_instance_valid(p) and p.alive and not (outside_wall and e.dist_to(p) > 4.0):
		# (outside the wall a creature can't get at you: it goes for the wall, not for a stand-off through it)
		var dp = e.dist_to(p)
		var near_r = 5.5 if not (e is Boss) else 8.0
		if e.def.get("move", "") in ["keep_distance", "flit"]: near_r = 9.0
		if dp < near_r or (e.siege_aggro > 0.0 and dp < 16.0): return p
	if e is Boss and not wards.is_empty():
		# The Knocker walks the wards and knocks them out one by one
		var w = nearest_ward(e.global_position)
		if is_instance_valid(w.get("anchor")): return w.anchor
	if e.siege_gate >= 0 and e.siege_gate < gate_segs.size():
		var outside = Vector2(e.global_position.x, e.global_position.z).length() > 21.6
		if outside:
			var best: SiegeTarget = null; var bd = 1e9
			for s in gate_segs[e.siege_gate]:
				if s.alive:
					var d = e.dist_to(s)
					if d < bd: bd = d; best = s
			if best and not gate_breached(e.siege_gate): return best
	var bs: SiegeTarget = null; var bsd = 1e9
	for s in survivors:
		if s.alive:
			var d2 = e.dist_to(s)
			if d2 < bsd and d2 < 14.0: bsd = d2; bs = s
	if bs: return bs
	if hearth and hearth.alive: return hearth
	return p if p and p.alive else null

## A gate is breached once any of its guard segments is down (or it has none: no palisade).
func gate_breached(gi: int) -> bool:
	if gi < 0 or gi >= gate_segs.size(): return true
	if gate_segs[gi].is_empty(): return true
	for s in gate_segs[gi]:
		if not s.alive: return true
	return false

## Lit ground: inside a brazier's light or near the hearth fire. The Knocker can only be hurt here.
func is_lit(pos: Vector3) -> bool:
	if hearth and Vector2(pos.x - hearth.global_position.x, pos.z - hearth.global_position.z).length() < 6.5: return true
	for w in wards:
		if w.kind == "brazier" and Vector2(pos.x - w.pos.x, pos.z - w.pos.z).length() < w.radius: return true
	return false

## The Knocker's knock: breaks the nearest ward within reach and cracks palisade nearby.
func knock_at(pos: Vector3, reach: float = 5.5) -> String:
	if Sfx.has_sound("knock"): Sfx.play_at("knock", pos, 2.0)
	else: Sfx.play_at("slam", pos, 0, 0.5)
	Fx.ring(pos, reach, Color(0.75, 0.75, 0.85), 0.6)
	Fx.shake(0.25)
	var best = {}; var bd = reach
	for w in wards:
		var d = Vector2(pos.x - w.pos.x, pos.z - w.pos.z).length()
		if d < bd: bd = d; best = w
	var broke = ""
	if not best.is_empty():
		broke = best.kind
		Fx.burst(best.pos + Vector3(0, 0.5, 0), Color(0.8, 0.8, 0.9), 18, 4)
		_drop_ward(best)
		Game.msg("A knock — the %s breaks." % ward_def(broke).get("name", "ward").to_lower(), Color(0.8, 0.8, 0.95))
	for s in segs:
		if s.alive and s.global_position.distance_to(pos) < reach + 1.0:
			s.take_hit({"dmg": {"phys": s.max_hp * 0.22}, "src": boss})
	return broke

func nearest_ward(pos: Vector3) -> Dictionary:
	var best = {}; var bd = 1e9
	for w in wards:
		var d = pos.distance_to(w.pos)
		if d < bd: bd = d; best = w
	return best

# ---------------------------------------------------------------- combat-time rules
func _combat_tick(dt: float) -> void:
	tick_t -= dt
	if tick_t <= 0.0:
		tick_t = 0.25
		_ward_tick(0.25)
	_tower_tick(dt)

func _ward_tick(step: float) -> void:
	var d = data()
	var ct = Game.btier("circle") if Game.has_survivor("occultist") and not is_shaken("occultist") else 0
	var salt_mult = 1.0 + 0.5 * ct
	var sd: Array = d.get("salt_dps", [3.0, 1.1]); var cd: Array = d.get("caltrop_dps", [2.0, 0.8])
	var salt_dps = (float(sd[0]) + float(sd[1]) * level) * salt_mult
	var cal_dps = float(cd[0]) + float(cd[1]) * level
	for e in enemies:
		if not is_instance_valid(e) or not e.alive: continue
		var slow = 1.0
		for w in wards:
			var dd = Vector2(e.global_position.x - w.pos.x, e.global_position.z - w.pos.z).length()
			if dd > w.radius + e.radius: continue
			match w.kind:
				"salt":
					if _has_any(e.tags, UNHOLY):
						slow = minf(slow, 0.5)
						e.apply_status("burn", 1.0, salt_dps)
				"caltrops":
					if not ("flying" in e.tags) and not (e is Boss):
						slow = minf(slow, 0.7)
						e.apply_status("bleed", 1.5, cal_dps)
				"brazier":
					if _has_any(e.tags, SHADES) and not e.statuses.has("fear") and rng.randf() < 0.35:
						e.apply_status("fear", 1.4)
		e.ward_slow = slow
		e.siege_aggro = maxf(0.0, e.siege_aggro - step)

static func _has_any(a: Array, b: Array) -> bool:
	for x in b:
		if x in a: return true
	return false

## The Watchtower shoots: a bolt from the tower top at the creature nearest the hearth within range.
func _tower_tick(dt: float) -> void:
	if not Game.has_survivor("scout") or is_shaken("scout"): return
	var tt = Game.btier("tower")
	if tt <= 0: return
	var td: Dictionary = data().get("tower", {})
	tower_t -= dt
	if tower_t > 0.0: return
	tower_t = float(td.get("cd", 2.1)) / (1.0 + 0.35 * (tt - 1))
	var lay = refuge.get("layout")
	var base: Vector3 = lay.get("tower", Vector3(7, 0, 13)) if typeof(lay) == TYPE_DICTIONARY else Vector3(7, 0, 13)
	var top = base + Vector3(0, 7.5, 0)
	var rg: float = float(td.get("range", 24.0))
	var best: Enemy = null; var bd = 1e9
	for e in enemies:
		if not is_instance_valid(e) or not e.alive: continue
		if base.distance_to(e.global_position) > rg: continue
		var dh = e.global_position.distance_to(hearth.global_position) if hearth else 0.0
		if dh < bd: bd = dh; best = e
	if best == null: return
	var dmg = (float(td.get("dmg", 7.0)) + float(td.get("per_level", 1.8)) * level) * (1.0 + 0.4 * (tt - 1))
	Fx.beam(top, best.global_position + Vector3(0, 1.0, 0), Color(1, 0.85, 0.5), 0.18, 0.05)
	Sfx.play_at("shot", top, -8, 0.8)
	best.take_hit({"dmg": {"phys": dmg}, "src": null, "tags": ["tower"]})

# ---------------------------------------------------------------- lull: the infirmary tends the wounded
func _enter_lull() -> void:
	_tod_goal = 0.85
	# a breath at the fire: some life back and a flask or two refilled from the lodge stores
	var ld: Dictionary = data().get("lull", {})
	var pl = Game.player
	if pl and is_instance_valid(pl) and pl.alive:
		pl.heal(pl.max_hp * float(ld.get("player", 0.3)))
		pl.flask_charges = mini(pl.flask_max, pl.flask_charges + int(ld.get("flasks", 2)))
	var inf = Game.btier("infirmary") if Game.has_survivor("physician") and not is_shaken("physician") else 0
	var id: Dictionary = data().get("infirmary", {})
	if inf > 0:
		var k = 1.0 + 0.5 * (inf - 1)
		if hearth and hearth.alive: hearth.heal(hearth.max_hp * float(id.get("hearth", 0.08)) * k)
		for s in survivors:
			if not s.alive: s.revive(float(id.get("survivor", 0.5)) * k)
			else: s.heal(s.max_hp * 0.5 * k)
		var p = Game.player
		if p and is_instance_valid(p) and p.alive: p.heal(p.max_hp * float(id.get("player", 0.25)) * k)
		Game.msg("Dr. Brandt tends the wounded between waves.", Color(0.7, 1, 0.75))
	# Workshop: Hob and whoever can lift a plank patch the gates
	var wt = Game.btier("workshop") if Game.has_survivor("carpenter") and not is_shaken("carpenter") else 0
	if wt > 0:
		var fixed = 0
		for gl in gate_segs:
			for sgm in gl:
				if not is_instance_valid(sgm): continue
				var share = 0.3 + 0.15 * wt
				if not sgm.alive: sgm.revive(share); fixed += 1
				elif sgm.hp < sgm.max_hp: sgm.heal(sgm.max_hp * share); fixed += 1
		if fixed > 0: Game.msg("Hob patches the gates.", Color(0.85, 0.75, 0.55))
	Game.msg("A lull. Wave %d of %d is coming." % [wave + 1, waves], Color(0.9, 0.85, 0.7))

## Marks buy the hearth a stronger fire for this night (once).
func fortify() -> bool:
	var f: Dictionary = data().get("fortify", {})
	var cost = int(f.get("marks", 2))
	var st = state()
	if fortified or int(st.marks) < cost or hearth == null: return false
	st.marks = int(st.marks) - cost
	fortified = true
	var add = hearth.max_hp * float(f.get("hearth", 0.35))
	hearth.max_hp += add; hearth.hp += add
	Fx.ring(hearth.global_position, 4.0, Color(1, 0.7, 0.3), 0.6)
	Game.msg("The hearth is banked high: it will burn longer tonight.", Color(1, 0.8, 0.5))
	return true

# ---------------------------------------------------------------- targets taking damage
func on_target_down(t: SiegeTarget) -> void:
	match t.kind:
		"palisade":
			if t.gate >= 0: Game.msg("The palisade is breached!", Color(1, 0.45, 0.35))
			Sfx.play_at("slam", t.global_position, 0, 0.7)
		"survivor":
			Game.msg("%s is down!" % str(Data.survivors[t.sid].name).split(" ")[0], Color(1, 0.6, 0.4))
		"hearth":
			lost_reason = "hearth"
			_finish(false)

func _on_player_died(_a) -> void:
	if phase in ["dawn", "done"]: return
	lost_reason = "player"
	_finish(false)

func _on_enemy_died(e) -> void:
	if phase in ["dawn", "done"]: return
	tally.kills += 1
	var xp_k: float = float(data().get("rewards", {}).get("xp_mult", 0.75))
	var xp = float(e.xp_value) * xp_k * (1.0 + 0.04 * (e.level - int(Game.ch().get("level", 1))))
	tally.xp += xp
	Game.grant_xp(xp)
	if rng.randf() < 0.08 and Game.world == refuge: Loot.drop(e.global_position, "orb", 1)
	if e is Boss:
		# kept out of profile.bosses: the story counts woods lords there
		state()["knocker"] = int(state().get("knocker", 0)) + 1
		Game.msg("The knocking stops.", Color(1, 0.9, 0.7))

# ---------------------------------------------------------------- dawn
func _finish(win: bool) -> void:
	if phase in ["dawn", "done"]: return
	won = win
	queue.clear()
	_set_phase("dawn")

func _enter_dawn() -> void:
	_tod_goal = 0.0
	_music("")
	_call("show_ward_spots", [false])
	if cam: _prep_camera(false)
	var st = state()
	st.count = int(st.count) + 1
	st.next_in = int(data().get("every", 3))
	var d = data()
	var rw: Dictionary = d.get("rewards", {})
	if won:
		st.wins = int(st.wins) + 1
		st.rank = int(st.wins) / 3
		var sv: Array = rw.get("silver", [45, 9])
		var silver = int((float(sv[0]) + float(sv[1]) * level) * (1.5 if boss_night else 1.0))
		Game.profile.silver += silver
		tally.silver = silver
		var mats = {}
		var pool = ["timber", "iron", "salt", "cloth"]
		if tier >= 2: pool.append("ichor")
		if tier >= 3: pool.append("residue")
		for k in int(rw.get("mats", 3)) + (2 if boss_night else 0):
			var m = pool[rng.randi() % pool.size()]
			mats[m] = mats.get(m, 0) + 2 + rng.randi() % (2 + tier)
		Game.add_mats(mats)
		tally.mats = mats
		var mk = int(rw.get("boss_marks", 2)) if boss_night else int(rw.get("marks", 1))
		st.marks = int(st.marks) + mk
		tally.marks = mk
		if boss_night:
			var it = Items.random_unique(level + 3, rng) if rng.randf() < 0.3 else {}
			if it.is_empty(): it = Items.generate(level + 3, rng, "rare")
			if not Game.add_item(it, false):
				Game.profile.stash.append(it)
			tally.item = it
		Sfx.play("dawn_bell") if Sfx.has_sound("dawn_bell") else Sfx.play("bell", 0, 1.2)
	else:
		var share: float = float(d.get("loss", {}).get("mat_share", 0.25))
		var lost = {}
		for k in Game.profile.mats:
			var n = int(floor(int(Game.profile.mats[k]) * share))
			if n > 0:
				Game.profile.mats[k] = int(Game.profile.mats[k]) - n
				lost[k] = n
		tally.lost_mats = lost
		var cands = Game.profile.survivors.filter(func(s): return s != "quartermaster")
		if not cands.is_empty():
			var sid = cands[rng.randi() % cands.size()]
			st.shaken = sid; st.shaken_roads = 1
			tally.shaken = sid
		Sfx.play("bell", -4, 0.7)
	# the night's creatures fade with the light
	for e in enemies:
		if is_instance_valid(e) and e.alive:
			Fx.burst(e.global_position + Vector3(0, 1, 0), Color(0.25, 0.2, 0.25), 8, 2)
			e.queue_free()
	enemies.clear()
	if Game.player and is_instance_valid(Game.player):
		Game.player.buffs = Game.player.buffs.filter(func(b): return b.id != "siege_meal")
		if Game.player.alive: Game.player.recalc()
	ended.emit(won)
	Game.save_game()

func dawn_line() -> String:
	var ls: Array = data().get("lines", {}).get("dawn_win" if won else "dawn_loss", [])
	return ls[(night_no * 7) % ls.size()] if not ls.is_empty() else ""

## Called by the HUD's Continue (or tests) after dawn: clear the night away. If the player fell, the refuge
## is rebuilt fresh (a new body by the fire, as after a road).
func close() -> void:
	if phase == "done": return
	var player_dead = Game.player == null or not is_instance_valid(Game.player) or not Game.player.alive
	phase = "done"
	_call("clear_wards")
	for w in wards:
		if w.node is Node3D and is_instance_valid(w.node): w.node.queue_free()
		if is_instance_valid(w.get("anchor")): w.anchor.queue_free()
	wards.clear()
	for n in _fallback_wards:
		if is_instance_valid(n): n.queue_free()
	for t in segs + survivors + [hearth]:
		if t and is_instance_valid(t): t.queue_free()
	for pr in _npc_saved:
		if typeof(pr[0]) == TYPE_DICTIONARY:
			pr[0].home = pr[1]; pr[0].t = 0.0; pr[0].erase("_down_home")
	for s in survivors:
		if is_instance_valid(s) and s.rig_ref and is_instance_valid(s.rig_ref): s.rig_ref.rotation.x = 0.0
	_call("set_time_of_day", [0.0])
	Game.paused_ui = false
	if hud and is_instance_valid(hud): hud.queue_free()
	if current == self: current = null
	queue_free()
	if player_dead and main and main.has_method("go_refuge"):
		main.call_deferred("go_refuge")

func _exit_tree() -> void:
	if current == self: current = null
	if cam and is_instance_valid(cam): Game.paused_ui = false

# ---------------------------------------------------------------- HUD queries
func gate_frac(gi: int) -> float:
	if gi < 0 or gi >= gate_segs.size() or gate_segs[gi].is_empty(): return 0.0
	var f = 1.0
	for s in gate_segs[gi]: f = minf(f, s.hp / maxf(1.0, s.max_hp) if s.alive else 0.0)
	return f

func alive_count() -> int:
	var n = 0
	for e in enemies:
		if is_instance_valid(e) and e.alive: n += 1
	return n + queue.size()
