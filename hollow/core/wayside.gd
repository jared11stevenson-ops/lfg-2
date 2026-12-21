class_name Wayside
extends RefCounted
## v1.0.2 depth: wayside encounters. One to three small scenes per road (more at higher tiers, never on the first
## roads or the Dawn Road): a stranger at a fire, a hanged man who speaks, a shrine that wants blood... Each offers
## two or three choices with real trade-offs; some leave consequences that outlast the road:
##  - visit:   someone turns up at the refuge after the road (a gift, a widow's thanks, a debt collected)
##  - follow:  the same thing finds you again on a later road (the wagon, open this time)
##  - debt:    the Tithe-Man comes back in N roads for what you promised, doubled
##  - carry:   a mark that starts the next road (the signed page)
## Content is data/wayside.json; the panel is ui/wayside_ui.gd. State lives in profile.wayside (old saves: ensure()).

const PATH := "res://data/wayside.json"
const TAG := "wayside"
static var _data := {}
static var last_spots: Array = []   # tests and shots: the spots placed on the current road

# ------------------------------------------------------------------ data
static func data() -> Dictionary:
	if _data.is_empty():
		var f = FileAccess.open(PATH, FileAccess.READ)
		if f:
			var js = JSON.parse_string(f.get_as_text())
			if js is Dictionary: _data = js
	return _data

static func enc(id: String) -> Dictionary: return data().get("encounters", {}).get(id, {})
static func blessing(id: String) -> Dictionary: return data().get("blessings", {}).get(id, {})
static func curse(id: String) -> Dictionary: return data().get("curses", {}).get(id, {})
static func visit_def(id: String) -> Dictionary: return data().get("visits", {}).get(id, {})

## Random-pool encounters (follow-ups excluded).
static func pool_ids() -> Array:
	var out: Array = []
	for k in data().get("encounters", {}):
		if not enc(k).get("followup", false): out.append(k)
	return out

# ------------------------------------------------------------------ state (profile.wayside)
static func ensure(profile: Dictionary = {}) -> Dictionary:
	var p: Dictionary = profile if not profile.is_empty() else Game.profile
	var s = p.get("wayside")
	if typeof(s) != TYPE_DICTIONARY:
		s = {}
		p["wayside"] = s
	if typeof(s.get("seen")) != TYPE_DICTIONARY: s["seen"] = {}
	if typeof(s.get("pending")) != TYPE_ARRAY: s["pending"] = []
	if typeof(s.get("log")) != TYPE_ARRAY: s["log"] = []
	s["met"] = int(s.get("met", 0))
	for k in s.seen: s.seen[k] = int(s.seen[k])
	for e in s.pending:
		if typeof(e) == TYPE_DICTIONARY:
			for k in ["in", "silver", "run"]:
				if e.has(k): e[k] = int(e[k])
	return s

static func st() -> Dictionary:
	return ensure(Game.profile)

static func pending(kind: String) -> Array:
	return st().pending.filter(func(e): return typeof(e) == TYPE_DICTIONARY and str(e.get("kind", "")) == kind)

static func debt_owed() -> int:
	var n := 0
	for e in pending("debt"): n += int(e.get("silver", 0))
	return n

# ------------------------------------------------------------------ placing encounters on a road (Dungeon hook)
## How many on a road of this tier: 1 up to tier 2, 1-2 at tiers 3-4, 2 from tier 5, 2-3 from tier 7.
static func count_for(tier: int, rng: RandomNumberGenerator) -> int:
	if tier <= 2: return 1
	if tier <= 4: return 1 + (1 if rng.randf() < 0.5 else 0)
	if tier <= 6: return 2
	return 2 + (1 if rng.randf() < 0.4 else 0)

## Weighted pick of `n` distinct encounters for this tier; ones met often come up less.
static func pick(rng: RandomNumberGenerator, tier: int, n: int, exclude: Array = []) -> Array:
	var seen: Dictionary = st().seen
	var cand: Array = []
	for k in pool_ids():
		var e := enc(k)
		if int(e.get("tier", 1)) > tier or k in exclude: continue
		cand.append(k)
	var out: Array = []
	while out.size() < n and not cand.is_empty():
		var total := 0.0
		var ws: Array = []
		for k in cand:
			var w := float(enc(k).get("w", 5)) / (1.0 + 0.6 * float(seen.get(k, 0)))
			ws.append(w); total += w
		var r := rng.randf() * total
		var pi := 0
		for i in cand.size():
			r -= ws[i]
			if r <= 0.0: pi = i; break
		out.append(cand[pi]); cand.remove_at(pi)
	return out

## Dungeon hook: forge watch (shard drops, salt line), consequences carried in, then the road's encounters.
static func populate(d) -> void:
	last_spots = []
	Forge.road_begin(d)
	if Game.run.is_empty() or Game.profile.is_empty(): return
	var s := st()
	var road: Dictionary = d.road
	var tier := int(road.get("tier", 1))
	var rng := RandomNumberGenerator.new(); rng.seed = int(road.get("seed", 0)) ^ 0x3A1D
	# carried marks start this road (the signed page)
	for e in pending("carry"):
		_apply_curse(d, str(e.get("id", "")), true)
		s.pending.erase(e)
	var ids: Array = []
	# follow-ups and debts that come due now
	for e in s.pending.duplicate():
		if typeof(e) != TYPE_DICTIONARY or not (str(e.get("kind", "")) in ["follow", "debt"]): continue
		e["in"] = int(e.get("in", 1)) - 1
		if int(e.in) <= 0 and ids.size() < 2:
			var fid := str(e.get("id", ""))
			if not enc(fid).is_empty() and not (fid in ids): ids.append(fid)
			if str(e.kind) == "follow": s.pending.erase(e)   # debts stay until paid or refused
	if not _wants_encounters(d): return
	var n := count_for(tier, rng)
	ids.append_array(pick(rng, tier, maxi(0, n - ids.size()), ids))
	var used: Array = []
	for id in ids:
		var pos = _spot_pos(d, rng, used)
		if pos == null: break
		var sp := Spot.new()
		sp.setup(TAG, pos, {"id": id})
		last_spots.append(sp)

## Never on the first two roads (the first hour stays clean), never on the Dawn Road or a road without rooms.
static func _wants_encounters(d) -> bool:
	if not ("gen" in d) or d.gen == null: return false
	if Data.biomes.get(str(d.road.get("biome", "")), {}).get("dawn", false): return false
	return int(Game.profile.get("runs", 0)) >= 3

## A floor spot in a quiet room (not start / boss / captive / shrine / elite), away from other interactables.
static func _spot_pos(d, rng: RandomNumberGenerator, used: Array):
	var gen = d.gen
	var rooms: Array = []
	for r in gen.rooms:
		if str(r.role) in ["fight", "lore", "treasure", "ambush"] and not (r.id in used) and int(r.r) >= 3: rooms.append(r)
	if rooms.is_empty():
		for r in gen.rooms:
			if not (str(r.role) in ["start", "boss", "captive"]) and not (r.id in used): rooms.append(r)
	# shuffle, then prefer rooms in the middle stretch of the road
	for i in range(rooms.size() - 1, 0, -1):
		var j := rng.randi_range(0, i); var t = rooms[i]; rooms[i] = rooms[j]; rooms[j] = t
	var maxd := 1
	for r in gen.rooms: maxd = maxi(maxd, mini(gen.path_dist(r.c), 999))
	rooms.sort_custom(func(a, b): return absf(float(gen.path_dist(a.c)) / maxd - 0.5) < absf(float(gen.path_dist(b.c)) / maxd - 0.5))
	for r in rooms:
		for k in 12:
			var c: Vector2i = gen.random_floor_in(r, 2) if k > 0 else r.c
			if not gen.is_floor(c.x, c.y): continue
			var ok := true
			for dx in range(-2, 3):
				for dy in range(-2, 3):
					if not gen.is_floor(c.x + dx, c.y + dy): ok = false
			if not ok: continue
			var p: Vector3 = d.clamp_to_floor(gen.cell_to_world(c))
			for n in d.get_tree().get_nodes_in_group("interactables"):
				if n is Node3D and (n as Node3D).global_position.distance_to(p) < 6.0: ok = false
			if not ok: continue
			used.append(r.id)
			return p
	return null

# ------------------------------------------------------------------ choosing
static func scale_silver(n: float, tier: int) -> int:
	return int(round(n * (1.0 + 0.35 * float(tier - 1))))

static func _tier() -> int:
	return int(Game.run.get("road", {}).get("tier", Game.profile.get("tier_max", 1)))

static func _have_silver() -> int:
	return int(Game.profile.get("silver", 0)) + int(Game.run.get("silver", 0))

static func _have_mat(k: String) -> int:
	return int(Game.profile.get("mats", {}).get(k, 0)) + int(Game.run.get("mats", {}).get(k, 0))

## "" if the choice can be taken now, else what it needs.
static func need_text(ch: Dictionary) -> String:
	var nd: Dictionary = ch.get("need", {})
	if nd.has("silver") and _have_silver() < scale_silver(float(nd.silver), _tier()):
		return "Needs %d silver" % scale_silver(float(nd.silver), _tier())
	for k in nd.get("mats", {}):
		if _have_mat(k) < int(nd.mats[k]): return "Needs %d %s" % [int(nd.mats[k]), str(Data.items.materials.get(k, {}).get("name", k)).to_lower()]
	if nd.has("flask"):
		var p = Game.player
		if p == null or not is_instance_valid(p) or int(p.flask_charges) < int(nd.flask): return "Needs a tonic charge"
	if nd.has("debt") and _have_silver() < debt_owed(): return "Needs %d silver" % debt_owed()
	return ""

## Resolve choice `ci` of encounter `id` at world position `pos`: rolls an outcome, applies its effects.
## Returns {text, lines: [[text, Color]], fight: bool}.
static func choose(id: String, ci: int, pos: Vector3, rng: RandomNumberGenerator = null) -> Dictionary:
	var e := enc(id)
	var chs: Array = e.get("choices", [])
	if ci < 0 or ci >= chs.size(): return {}
	var ch: Dictionary = chs[ci]
	if need_text(ch) != "": return {}
	if rng == null: rng = Game.rng
	var outs: Array = ch.get("outcomes", [])
	var total := 0.0
	for o in outs: total += float(o.get("w", 1))
	var r := rng.randf() * total
	var out: Dictionary = outs[0]
	for o in outs:
		r -= float(o.get("w", 1))
		if r <= 0.0: out = o; break
	var res := {"text": str(out.get("text", "")), "lines": [], "fight": false}
	for fx in out.get("fx", []): _apply(fx, pos, rng, res)
	var s := st()
	s.seen[id] = int(s.seen.get(id, 0)) + 1
	s.met = int(s.met) + 1
	s.log.append({"id": id, "choice": ci, "run": int(Game.profile.get("runs", 0))})
	while s.log.size() > 40: s.log.pop_front()
	if Game.player and is_instance_valid(Game.player): Game.player.recalc()
	return res

const GAIN := Color(0.92, 0.78, 0.45)
const GOOD := Color(0.45, 0.9, 0.7)
const LOSS := Color(1.0, 0.45, 0.4)
const LATER := Color(0.72, 0.7, 0.95)

static func _line(res: Dictionary, t: String, c: Color) -> void:
	res.lines.append([t, c])

static func _apply(fx: Dictionary, pos: Vector3, rng: RandomNumberGenerator, res: Dictionary) -> void:
	var d = Game.world
	var in_road: bool = d is Dungeon and not Game.run.is_empty()
	var p = Game.player
	var tier := _tier()
	for k in fx:
		var v = fx[k]
		match k:
			"silver":
				var n := scale_silver(float(v), tier)
				if n >= 0:
					if in_road: Game.run.silver = int(Game.run.silver) + n
					else: Game.profile.silver = int(Game.profile.silver) + n
					_line(res, "+%d silver" % n, GAIN)
				else: _take_silver(-n); _line(res, "%d silver" % n, LOSS)
			"silver_frac":
				var n2 := int(_have_silver() * absf(float(v)))
				_take_silver(n2); _line(res, "-%d silver" % n2, LOSS)
			"tithe":
				var n3 := maxi(5, int(_have_silver() * float(v)))
				_take_silver(n3); _line(res, "-%d silver (the tithe)" % n3, LOSS)
			"mats":
				for m in v:
					var a := int(v[m])
					var nm := str(Data.items.materials.get(m, {}).get("name", m))
					if a > 0:
						a += tier / 2
						if in_road: Game.run.mats[m] = int(Game.run.mats.get(m, 0)) + a
						else: Game.add_mats({m: a})
						_line(res, "+%d %s" % [a, nm], GAIN)
					else:
						_take_mat(m, -a); _line(res, "%d %s" % [a, nm], LOSS)
			"life":
				if p and is_instance_valid(p):
					var f := float(v)
					if f < 0.0:
						p.hp = maxf(1.0, p.hp - p.max_hp * -f)
						_line(res, "-%d%% life" % int(round(-f * 100.0)), LOSS)
						if in_road: Fx.burst(p.global_position + Vector3(0, 1.0, 0), Color(0.8, 0.1, 0.1), 16, 4)
			"heal":
				if p and is_instance_valid(p):
					p.hp = p.max_hp; p.spirit = p.max_spirit; p.flask_charges = p.flask_max; p.spirit_charges = p.spirit_max
					_line(res, "Life, spirit and tonics restored", GOOD)
			"flasks":
				if p and is_instance_valid(p):
					p.flask_charges = clampi(int(p.flask_charges) + int(v), 0, int(p.flask_max))
					_line(res, ("%d tonic charge" % int(v)) if int(v) < 0 else ("+%d tonic charge" % int(v)), LOSS if int(v) < 0 else GOOD)
			"dread":
				if not Game.run.is_empty():
					Game.run.dread = clampf(float(Game.run.dread) + float(v), 0.0, 110.0)
					_line(res, ("Dread +%d" % int(v)) if float(v) > 0 else ("Dread %d" % int(v)), LOSS if float(v) > 0 else GOOD)
			"item", "chest":
				var lvl := int(d.area_lvl) + 1 if in_road else maxi(1, Game.ch().get("level", 1))
				var rar := "magic" if k == "chest" else str(v)
				var hint := "chest" if k == "chest" else ""
				if rar == "ring": rar = "rare"; hint = "ring"
				if rar == "good": rar = "rare" if rng.randf() < 0.5 else "magic"
				var it := Items.generate(lvl, rng, rar, 0.0, hint)
				_give(it, pos, in_road)
				_line(res, "A find: " + str(it.name), Items.rarity_color(str(it.rarity)))
			"shard":
				for i in int(v):
					var sh := Forge.random_shard(rng, tier)
					if sh.is_empty(): continue
					_give(sh, pos, in_road)
					_line(res, "A relic shard: " + str(sh.name), Forge.shard_color(str(sh.id)))
			"codex":
				var cid := _pick_codex(d if in_road else null, rng)
				if cid != "":
					Game.unlock_codex(cid)
					_line(res, "A codex page: " + str(Data.codex[cid].title), Color(0.7, 0.8, 1))
				else: _apply({"xp": 6}, pos, rng, res)
			"xp":
				if not Game.profile.char.is_empty():
					var c = Game.ch()
					var n4 := int(Data.xp_for_level(int(c.level) + 1) * float(v) / 100.0)
					Game.grant_xp(n4)
					_line(res, "+%d experience" % n4, GOOD)
			"xp_lose":
				if not Game.profile.char.is_empty():
					var c2 = Game.ch()
					var lost := int(float(c2.xp) * float(v))
					c2.xp = int(c2.xp) - lost
					_line(res, "-%d experience" % lost, LOSS)
			"bless":
				_apply_blessing(d, str(v))
				var b := blessing(str(v))
				_line(res, "Blessing for this road: %s (%s)" % [b.get("name", v), b.get("desc", "")], GOOD)
			"curse":
				_apply_curse(d, str(v), false)
				var cu := curse(str(v))
				_line(res, "Curse for this road: %s (%s)" % [cu.get("name", v), cu.get("desc", "")], LOSS)
			"carry":
				st().pending.append({"kind": "carry", "id": str(v)})
				var cc := curse(str(v))
				_line(res, "Next road: %s (%s)" % [cc.get("name", v), cc.get("desc", "")], LATER)
			"fight":
				if in_road: _fight(d, v, pos, rng)
				res.fight = true
			"rescue":
				var sid := _rescuable(d if in_road else null)
				if sid != "":
					Game.rescue(sid)
					if in_road: Game.run.rescued = sid
					_line(res, "%s will be waiting at the refuge." % Data.survivors[sid].name, GOOD)
				else:
					for f2 in v.get("else", []): _apply(f2, pos, rng, res)
			"reveal":
				if in_road: d.reveal_all(); _line(res, "The whole road is on your map", GOOD)
			"forget_map":
				if in_road: d.explored.fill(0); _line(res, "Your map is blank", LOSS)
			"visit":
				st().pending.append({"kind": "visit", "id": str(v), "run": int(Game.profile.get("runs", 0))})
				_line(res, "Someone may come to the refuge", LATER)
			"follow":
				st().pending.append({"kind": "follow", "id": str(v.get("id", "")), "in": int(v.get("in", 2))})
				_line(res, "This is not over", LATER)
			"debt":
				var amt := scale_silver(float(v.get("silver", 80)), tier)
				st().pending.append({"kind": "debt", "id": str(v.get("id", "tithe_due")), "in": int(v.get("in", 2)), "silver": amt})
				_line(res, "You owe %d silver, due in %d roads" % [amt, int(v.get("in", 2))], LATER)
			"pay_debt":
				var owed := debt_owed()
				_take_silver(owed)
				_clear_debts()
				_line(res, "-%d silver. The debt is paid." % owed, LOSS)
			"clear_debt":
				_clear_debts()

static func _clear_debts() -> void:
	var s := st()
	s.pending = s.pending.filter(func(e): return not (typeof(e) == TYPE_DICTIONARY and str(e.get("kind", "")) == "debt"))

## Silver comes out of what you carry on this road first, then out of the refuge's purse.
static func _take_silver(n: int) -> void:
	if not Game.run.is_empty():
		var a := mini(n, int(Game.run.get("silver", 0)))
		Game.run.silver = int(Game.run.silver) - a; n -= a
	Game.profile.silver = maxi(0, int(Game.profile.silver) - n)
	Game.profile_changed.emit()

static func _take_mat(k: String, n: int) -> void:
	if not Game.run.is_empty():
		var a := mini(n, int(Game.run.mats.get(k, 0)))
		Game.run.mats[k] = int(Game.run.mats.get(k, 0)) - a; n -= a
	Game.profile.mats[k] = maxi(0, int(Game.profile.mats.get(k, 0)) - n)

## On the road a find drops at the spot; at the refuge it goes to the bag (or the stash when the bag is full).
static func _give(it: Dictionary, pos: Vector3, in_road: bool) -> void:
	if in_road:
		Loot.drop(pos + Vector3(Game.rng.randf_range(-1.0, 1.0), 0, Game.rng.randf_range(0.8, 1.6)), "item", it)
	elif not Game.add_item(it, false):
		Game.profile.stash.append(it)

static func _apply_blessing(d, id: String) -> void:
	var b := blessing(id)
	_buff(d, b, id)

static func _apply_curse(d, id: String, at_start: bool) -> void:
	var c := curse(id)
	if c.is_empty(): return
	_buff(d, c, id)
	if c.has("dread_start") and not Game.run.is_empty():
		Game.run.dread = maxf(float(Game.run.dread), float(c.dread_start))
		if at_start: Game.msg("%s: %s" % [c.get("name", id), c.get("desc", "")], Color(0.8, 0.55, 0.8))

static func _buff(d, def: Dictionary, id: String) -> void:
	if def.is_empty(): return
	if def.has("dread_rate") and not Game.run.is_empty():
		Game.run["dread_rate"] = float(Game.run.get("dread_rate", 1.0)) * float(def.dread_rate)
	var p = Game.player
	if p == null or not is_instance_valid(p) or (def.get("mods", []) as Array).is_empty() and not def.has("dread_rate"): return
	var mods: Array = []
	for m in def.get("mods", []): mods.append([m[0], m[1], float(m[2])])
	p.add_buff(str(def.get("name", id)), 9999.0, mods, [], Color.html(str(def.get("color", "#c9a45a"))))

static func _fight(d, v: Dictionary, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var cid := str(v.get("creature", ""))
	if cid == "" or not Data.creatures.has(cid): cid = d._pick_creature(d.biome.creatures)
	var n := maxi(1, int(round(float(d._pack_size(cid)) * float(v.get("n", 1.0)))))
	if cid == "doppel": n = 1
	var made: Array = []
	for i in n:
		var a := TAU * float(i) / float(n) + rng.randf() * 0.6
		var ep: Vector3 = pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(4.5, 7.0)
		var e = d.spawn_creature(cid, ep, int(d.area_lvl) + rng.randi_range(0, 1))
		e.home = pos
		e.aware = true
		e.target = Game.player
		made.append(e)
	if v.get("elite", false) and not made.is_empty() and not ("elite" in made[0].tags):
		var ks: Array = Data.mods.elite.keys()
		made[0].make_elite([ks[rng.randi() % ks.size()]])
	Sfx.play("bell", -4, 0.7)

## An un-found codex note for this wood (any wood at the refuge); "" when the book is full.
static func _pick_codex(d, rng: RandomNumberGenerator) -> String:
	var cand: Array = []
	for id in Data.codex_order:
		var e: Dictionary = Data.codex[id]
		if id in Game.profile.codex or str(e.get("kind", "")) != "note": continue
		if d == null or str(e.get("biome", "")) in ["any", str(d.biome.get("lore", "")), str(d.road.get("biome", ""))]: cand.append(id)
	if cand.is_empty():
		for id in Data.codex_order:
			if not (id in Game.profile.codex) and str(Data.codex[id].get("kind", "")) in ["note", "artifact"]: cand.append(id)
	return "" if cand.is_empty() else str(cand[rng.randi() % cand.size()])

## A survivor not yet at the refuge (one from this wood first).
static func _rescuable(d) -> String:
	var any := ""
	for sid in Data.survivors:
		if Game.has_survivor(sid): continue
		if d != null and str(Data.survivors[sid].get("biome", "")) == str(d.road.get("biome", "")): return sid
		if any == "": any = sid
	return any

# ------------------------------------------------------------------ the refuge (main.go_refuge hook)
## One visitor per return, after the road that earned it is over. Returns true when a visit was shown.
static func at_refuge(main) -> bool:
	if Game.profile.is_empty() or not Game.run.is_empty(): return false
	var vs := pending("visit")
	if vs.is_empty(): return false
	var e: Dictionary = vs[0]
	var tree: SceneTree = main.get_tree()
	tree.create_timer(2.4).timeout.connect(func(): _show_visit(main, e, 0))
	return true

static func _show_visit(main, e: Dictionary, tries: int) -> void:
	if not is_instance_valid(main) or not (main.world is Refuge): return
	var busy: bool = main.panel != null or (main.story and main.story.dialogue.active())
	if busy and tries < 20:
		main.get_tree().create_timer(1.5).timeout.connect(func(): _show_visit(main, e, tries + 1))
		return
	if busy: return
	var res := receive_visit(e)
	if res.is_empty(): return
	WaysideUi.visit(main, str(e.get("id", "")), res)

## Apply a visit's effects (and drop it from pending). Returns the result lines, {} when it was already taken.
static func receive_visit(e: Dictionary) -> Dictionary:
	var s := st()
	if not (e in s.pending): return {}
	s.pending.erase(e)
	var vd := visit_def(str(e.get("id", "")))
	var res := {"text": "", "lines": [], "fight": false}
	for fx in vd.get("fx", []): _apply(fx, Vector3.ZERO, Game.rng, res)
	Game.save_game()
	return res

# ------------------------------------------------------------------ the spot on the road
class Spot extends Interactable:
	var scene_root: Node3D
	var figure: Node3D
	var _lt: OmniLight3D

	func _build() -> void:
		var e := Wayside.enc(str(data.get("id", "")))
		prompt = str(e.get("title", "Something by the road"))
		radius = 3.2
		scene_root = Node3D.new(); add_child(scene_root)
		figure = WaysideUi.build_scene(scene_root, str(e.get("scene", "")))
		_lt = OmniLight3D.new(); _lt.light_color = Color(1.0, 0.72, 0.42); _lt.light_energy = 1.3; _lt.omni_range = 7.5; _lt.position = Vector3(0, 2.2, 0)
		_lt.shadow_enabled = false
		Props.light_fade(_lt, 30.0)
		add_child(_lt)
		_anim = null

	func use(p: Player) -> void:
		if used: return
		var m = get_tree().get_first_node_in_group("main")
		if m: WaysideUi.open(m, self)

	func resolved(fight: bool) -> void:
		used = true
		prompt = ""
		if _lt: _lt.light_energy = 0.4
		if fight and figure and is_instance_valid(figure):
			figure.visible = false
			var pair = figure.get_meta("pair") if figure.has_meta("pair") else null
			if pair is Node3D and is_instance_valid(pair): pair.visible = false

	func _process(dt: float) -> void:
		if figure and is_instance_valid(figure) and figure is Rig and figure.visible:
			(figure as Rig).tick(dt, 0.0)
			var pair = figure.get_meta("pair") if figure.has_meta("pair") else null
			if pair is Rig and is_instance_valid(pair): (pair as Rig).tick(dt, 0.0)
