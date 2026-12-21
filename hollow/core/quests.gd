class_name Quests
extends RefCounted
## v0.7 side quests, townsfolk and notice-board bounties. Rules only: no nodes are kept here.
## Content: data/quests.json (quests, lore pages, landmarks, bounty tables), data/townsfolk.json (the 8 NPCs).
## State: Game.profile.quests = {active:[{id,prog,base}], done:[ids], tracked, bounties:{seed,list,refresh_in,week,base},
##   town_visits, met:[npc], seen_lm:[landmark]}. Old saves get it from ensure().
## Hooks (one line each at the call sites): Dungeon._populate -> populate(), on_enemy_killed -> on_kill(),
## on_interact("quest_item"/"quest_mark") -> on_interact(), _finish -> on_run_finish(); main: town talk,
## board, siege end. Rewards are granted exactly once (turn_in / claim_bounty guard on state).

const DATA_PATH := "res://data/quests.json"
const FOLK_PATH := "res://data/townsfolk.json"
const BOUNTY_EVERY := 7

static var data: Dictionary = {}
static var folk_data: Dictionary = {}
static var by_id: Dictionary = {}
static var _loaded := false

# ------------------------------------------------------------------ data
static func load_data() -> void:
	if _loaded: return
	_loaded = true
	data = _json(DATA_PATH)
	folk_data = _json(FOLK_PATH)
	by_id = {}
	for q in data.get("quests", []): by_id[q.id] = q
	# v0.9 Kindred: each companion's personal quest line runs on this machinery (npc = survivor id); kept out of
	# all() (the townsfolk lines) and reached through by_id / line_of(); their codex pages come along
	for kq in Kindred.quest_defs(): by_id[kq.id] = kq
	var kl: Dictionary = Kindred.data().get("lore", {})
	for id in kl:
		if not Data.codex.has(id):
			Data.codex[id] = {"id": id, "title": kl[id].title, "text": kl[id].text, "biome": "Ashwick", "kind": "lore"}
			Data.codex_order.append(id)
	# lore pages live in the codex (read in the Codex panel); quest notes only spawn while their quest is active
	for id in data.get("lore", {}):
		if Data.codex.has(id): continue
		var e: Dictionary = data.lore[id]
		Data.codex[id] = {"id": id, "title": e.title, "text": e.text, "biome": "Ashwick", "kind": "quest_note" if id.begins_with("town_note_") else "lore"}
		Data.codex_order.append(id)

static func _json(path: String) -> Dictionary:
	var f = FileAccess.open(path, FileAccess.READ)
	if f == null: return {}
	var p = JSON.parse_string(f.get_as_text())
	return p if typeof(p) == TYPE_DICTIONARY else {}

static func folk() -> Dictionary:
	load_data()
	return folk_data

static func folk_name(npc: String) -> String:
	if Data.survivors.has(npc) and not folk().has(npc): return str(Data.survivors[npc].name)   # v0.9 personal quests
	return str(folk().get(npc, {}).get("name", npc.capitalize()))

static func first_name(npc: String) -> String:
	return folk_name(npc).split(" ")[0]

static func q(id: String) -> Dictionary:
	load_data()
	return by_id.get(id, {})

static func all() -> Array:
	load_data()
	return data.get("quests", [])

static func line_of(npc: String) -> Array:
	if Data.survivors.has(npc): return Kindred.personal_quests(npc)   # v0.9 personal quests
	return all().filter(func(x): return x.npc == npc)

# ------------------------------------------------------------------ state
static func ensure(p: Dictionary = {}) -> void:
	load_data()
	if p.is_empty(): p = Game.profile
	if p.is_empty(): return
	var s = p.get("quests")
	if typeof(s) != TYPE_DICTIONARY:
		s = {}
		p["quests"] = s
	for k in ["active", "done", "met", "seen_lm"]:
		if typeof(s.get(k)) != TYPE_ARRAY: s[k] = []
	if typeof(s.get("tracked")) != TYPE_STRING: s["tracked"] = ""
	s["town_visits"] = int(s.get("town_visits", 0))
	var act: Array = []
	for e in s.active:
		if typeof(e) == TYPE_DICTIONARY and by_id.has(str(e.get("id", ""))):
			act.append({"id": str(e.id), "prog": int(e.get("prog", 0)), "base": int(e.get("base", 0))})
	s.active = act
	var b = s.get("bounties")
	if typeof(b) != TYPE_DICTIONARY:
		b = {}
		s["bounties"] = b
	b["seed"] = int(b.get("seed", 0)); b["week"] = int(b.get("week", 0))
	b["refresh_in"] = int(b.get("refresh_in", BOUNTY_EVERY))
	if not b.has("base") or int(b.base) == 0: b["base"] = int(p.get("road_seed", 0)) % 1000003 + 17
	b["base"] = int(b.base)
	if typeof(b.get("list")) != TYPE_ARRAY: b["list"] = []
	for e in b.list:
		if typeof(e) != TYPE_DICTIONARY: continue
		for k in ["prog", "n", "dread", "tier"]:
			if e.has(k): e[k] = int(e[k])
		var rw = e.get("reward", {})
		if typeof(rw) == TYPE_DICTIONARY:
			for k in rw.keys():
				if k == "mats":
					for m in rw.mats.keys(): rw.mats[m] = int(rw.mats[m])
				else: rw[k] = int(rw[k])
	if b.list.is_empty(): _refresh_bounties(p)
	if s.tracked != "" and not is_active(s.tracked, p): s.tracked = ""
	if s.tracked == "" and not s.active.is_empty(): s.tracked = s.active[0].id

static func st(p: Dictionary = {}) -> Dictionary:
	if p.is_empty(): p = Game.profile
	if typeof(p.get("quests")) != TYPE_DICTIONARY or typeof(p.quests.get("bounties")) != TYPE_DICTIONARY or not p.quests.bounties.has("base"): ensure(p)
	return p.get("quests", {})

static func entry(id: String, p: Dictionary = {}) -> Dictionary:
	for e in st(p).get("active", []):
		if e.id == id: return e
	return {}

static func is_active(id: String, p: Dictionary = {}) -> bool:
	return not entry(id, p).is_empty()

static func is_done(id: String, p: Dictionary = {}) -> bool:
	return id in st(p).get("done", [])

static func active_defs() -> Array:
	var out: Array = []
	for e in st().get("active", []): out.append(q(e.id))
	return out

static func done_defs() -> Array:
	var out: Array = []
	for id in st().get("done", []):
		if by_id.has(id): out.append(q(id))
	return out

## The next quest in this NPC's line that isn't finished (active or not), or {} when the line is done.
static func next_for(npc: String) -> Dictionary:
	for d in line_of(npc):
		if not is_done(d.id): return d
	return {}

## Why a quest can't be offered yet ("" = it can).
static func blocked(d: Dictionary) -> String:
	if d.is_empty(): return "none"
	if is_done(d.id) or is_active(d.id): return "taken"
	for o in line_of(d.npc):
		if int(o.step) < int(d.step) and not is_done(o.id): return "order"
	if int(Game.profile.get("tier_max", 1)) < int(d.get("min_tier", 1)): return "tier"
	if Kindred.quest_blocked(d) != "": return "bond"   # v0.9: personal quests open at bond rank 3
	if int(d.get("min_ch", 0)) > 0:
		var s = Game.profile.get("story", {})
		if typeof(s) == TYPE_DICTIONARY and int(s.get("ch", 0)) < int(d.min_ch): return "chapter"
	return ""

static func offer_for(npc: String) -> Dictionary:
	var d = next_for(npc)
	if d.is_empty() or blocked(d) != "": return {}
	return d

static func accept(id: String) -> bool:
	var d = q(id)
	if d.is_empty() or blocked(d) != "": return false
	var e = {"id": id, "prog": 0, "base": 0}
	if d.kind == "siege": e.base = int(Game.profile.get("siege", {}).get("wins", 0))
	st().active.append(e)
	st().tracked = id
	Game.msg("Quest: %s" % d.title, UiTheme.GOLD)
	Game.save_game()
	return true

static func track(id: String) -> void:
	if is_active(id): st().tracked = id

static func tracked_def() -> Dictionary:
	if Game.profile.is_empty(): return {}
	var t: String = st().get("tracked", "")
	return q(t) if t != "" and is_active(t) else {}

## Numbers for the log / HUD: [have, need].
static func progress(d: Dictionary) -> Array:
	var e = entry(d.id)
	var pr: int = int(e.get("prog", 0))
	match str(d.kind):
		"kill": return [mini(pr, int(d.n)), int(d.n)]
		"read":
			var n = 0
			for pg in d.pages: if pg in Game.profile.codex: n += 1
			return [n, d.pages.size()]
		"give":
			var have = 0; var need = 0
			var pc: Dictionary = Endless.price(d.cost)   # v1.0: the Ledger of Debts price, as Game.spend charges it
			for k in pc:
				need += int(pc[k])
				have += mini(int(Game.profile.silver if k == "silver" else Game.profile.mats.get(k, 0)), int(pc[k]))
			return [have, need]
		"siege":
			var won_since = str(d.get("cond", "win")) == "win" and int(Game.profile.get("siege", {}).get("wins", 0)) > int(e.get("base", 0))
			return [1 if (pr > 0 or won_since) else 0, 1]
	return [mini(pr, 1), 1]

static func is_ready(id: String) -> bool:
	var d = q(id)
	if d.is_empty() or not is_active(id): return false
	if d.kind == "give": return Game.can_afford(d.cost)
	var pg = progress(d)
	return pg[0] >= pg[1]

static func progress_text(d: Dictionary) -> String:
	if not is_active(d.id): return ""
	if is_ready(d.id): return "Return to %s" % first_name(d.npc)
	var pg = progress(d)
	match str(d.kind):
		"kill", "read", "give": return "%d / %d" % pg
		"fetch":
			if _carrying(d.id): return "Found · extract to keep it"
			return "Not yet found"
		"talk": return "Speak with %s" % first_name(str(d.to))
		"siege": return "When the dark comes to the refuge"
	return "Somewhere on the roads"

static func _carrying(id: String) -> bool:
	return not Game.run.is_empty() and id in Game.run.get("quest_items", [])

## Quests whose objective lives on the roads (for dungeon spawning and the HUD).
static func road_quests() -> Array:
	return active_defs().filter(func(d): return d.kind in ["kill", "fetch", "reach", "read"] and not is_ready(d.id) and Kindred.quest_ok(d))

# ------------------------------------------------------------------ turn-in and rewards
## Hands the quest in and grants its reward exactly once. Returns the granted reward summary ({} if nothing).
static func turn_in(id: String) -> Dictionary:
	var d = q(id)
	if d.is_empty() or is_done(id) or not is_ready(id): return {}
	if d.kind == "give":
		if not Game.spend(d.cost): return {}
	var s = st()
	s.active = s.active.filter(func(e): return e.id != id)
	s.done.append(id)
	if s.tracked == id: s.tracked = s.active[0].id if not s.active.is_empty() else ""
	var got = grant(d.get("reward", {}), "quest_" + id)
	got["title"] = d.title
	got["npc"] = d.npc
	Kindred.on_quest_turned_in(d)   # v0.9 bond XP for a personal quest step
	Sfx.play("levelup", -6)
	Game.save_game()
	return got

## Applies a reward dict ({silver, mats, tomes, unique, set, lore, xp}) and returns what was given.
static func grant(rw: Dictionary, seed_key: String = "") -> Dictionary:
	var got := {"silver": 0, "mats": {}, "tomes": 0, "items": [], "lore": "", "xp": 0}
	var p = Game.profile
	var r = RandomNumberGenerator.new()
	r.seed = hash(seed_key + str(p.get("road_seed", 0)))
	if rw.has("silver"):
		var sv = int(rw.silver) + int(rw.silver) * (int(p.get("tier_max", 1)) - 1) / 4
		p.silver = int(p.silver) + sv; got.silver = sv
	if rw.has("mats"):
		Game.add_mats(rw.mats); got.mats = rw.mats.duplicate()
	var c: Dictionary = p.get("char", {})
	if int(rw.get("tomes", 0)) > 0 and not c.is_empty():
		c["mtomes"] = int(c.get("mtomes", 0)) + int(rw.tomes); got.tomes = int(rw.tomes)
	var ilvl = Data.area_level(int(p.get("tier_max", 1)), int(p.get("cycle", 0))) + 2
	if str(rw.get("unique", "")) != "" and Data.items.uniques.has(rw.unique):
		got.items.append(Items.make_unique(rw.unique, ilvl, r))
	if str(rw.get("set", "")) != "" and Data.items.set_pieces.has(rw.set):
		got.items.append(Items.make_set_piece(rw.set, r))
	for it in got.items:
		if not c.is_empty() and not Game.add_item(it, false): p.stash.append(it)
	if str(rw.get("lore", "")) != "":
		got.lore = rw.lore
		Game.unlock_codex(rw.lore)
	if not c.is_empty():
		var xp = int(rw.get("xp", Data.xp_for_level(int(c.get("level", 1)) + 1) * 0.2))
		Game.grant_xp(xp); got.xp = xp
	Game.profile_changed.emit()
	return got

# ------------------------------------------------------------------ talking
## Lines for a talk-quest target ([] if this NPC is nobody's errand right now). Marks the errand done.
static func errand_at(npc: String) -> Array:
	for e in st().get("active", []):
		var d = q(e.id)
		if d.kind == "talk" and str(d.get("to", "")) == npc and int(e.prog) == 0:
			e.prog = 1
			Game.msg("%s — return to %s" % [d.title, first_name(d.npc)], UiTheme.GOLD)
			return d.get("talk", [])
	return []

static func has_errand_at(npc: String) -> bool:
	for e in st().get("active", []):
		var d = q(e.id)
		if d.kind == "talk" and str(d.get("to", "")) == npc and int(e.prog) == 0: return true
	return false

static func ready_for(npc: String) -> Dictionary:
	for e in st().get("active", []):
		var d = q(e.id)
		if d.npc == npc and is_ready(d.id): return d
	return {}

## "!" offer, "?" turn-in / errand, "" nothing new — for the markers over townsfolk.
static func marker_for(npc: String) -> String:
	if not ready_for(npc).is_empty() or has_errand_at(npc): return "?"
	if not npc in st().get("met", []) or not offer_for(npc).is_empty(): return "!"
	return ""

static func intro_lines(npc: String) -> Array:
	return data.get("townsfolk_lines", {}).get("intro", {}).get(npc, [])

static func idle_line(npc: String) -> String:
	var ls: Array = data.get("townsfolk_lines", {}).get("idle", {}).get(npc, ["..."])
	return str(ls[(int(st().town_visits) + int(Game.profile.get("runs", 0))) % ls.size()])

# ------------------------------------------------------------------ landmarks
static func landmark(id: String) -> Dictionary:
	load_data()
	return data.get("landmarks", {}).get(id, {})

## The text shown when the player reads a landmark; changes between visits (graveyard names, chapel candles).
static func landmark_text(id: String) -> String:
	var lm = landmark(id)
	if lm.is_empty(): return "..."
	var s = st()
	var ls: Array = lm.get("lines", ["..."])
	var v: int = int(s.town_visits)
	var t: String = str(ls[v % ls.size()])
	if "%s" in t:
		var names: Array = data.get("grave_names", ["NOBODY"])
		var r = RandomNumberGenerator.new(); r.seed = hash("grave" + str(v) + str(Game.profile.get("road_seed", 0)))
		t = t % str(names[r.randi() % names.size()])
	elif "%d" in t:
		var ch = Game.profile.get("story", {})
		var lit = clampi((int(ch.get("ch", 0)) if typeof(ch) == TYPE_DICTIONARY else 0) + 1 + int(Game.profile.get("cycle", 0)), 1, 12)
		t = t % lit
	return t

static func read_landmark(id: String) -> void:
	var s = st()
	var lm = landmark(id)
	if not id in s.seen_lm: s.seen_lm.append(id)
	if str(lm.get("lore", "")) != "": Game.unlock_codex(lm.lore)

static func on_town_visit() -> void:
	var s = st()
	s.town_visits = int(s.town_visits) + 1

# ------------------------------------------------------------------ road hooks
## Called once a dungeon is populated: quest items, marked places, quest letters, bounty elites.
static func populate(dun) -> void:
	if Game.profile.is_empty() or Game.run.is_empty(): return
	var rooms: Array = dun.gen.rooms
	var start_c: Vector3 = dun.gen.cell_to_world(dun.gen.rooms[dun.gen.start_room].c)
	var used := {}
	var placed_pages := 0
	for d in road_quests():
		match str(d.kind):
			"fetch":
				if _carrying(d.id) or int(entry(d.id).get("prog", 0)) > 0: continue
				var rm = _room(dun, str(d.get("room", "treasure")), used, start_c)
				if rm.is_empty(): continue
				_spawn_mark(dun, "quest_item", dun.gen.cell_to_world(dun.gen.random_floor_in(rm, 2)), {"qid": d.id, "name": d.item})
			"reach":
				var rm2 = _room(dun, str(d.get("room", "shrine")), used, start_c)
				if rm2.is_empty(): continue
				var pos: Vector3 = dun.gen.cell_to_world(rm2.c) + Vector3(2.4, 0, 1.6)
				pos = dun.clamp_to_floor(pos) if dun.has_method("clamp_to_floor") else pos
				_spawn_mark(dun, "quest_mark", pos, {"qid": d.id, "name": d.mark})
			"read":
				for pg in d.pages:
					if pg in Game.profile.codex or placed_pages >= 2: continue
					var rm3 = _room(dun, "lore", used, start_c)
					if rm3.is_empty(): continue
					var it = Interactable.new().setup("note", dun.gen.cell_to_world(dun.gen.random_floor_in(rm3, 2)), {"id": pg})
					_glow_mark(it, Color(0.75, 0.85, 1.0))
					placed_pages += 1
	# bounty elites roam their biome's roads
	for b in st().bounties.list:
		if b.kind != "elite" or b.done or b.claimed or str(b.biome) != str(dun.road.biome): continue
		var rm4 = _room(dun, "elite", used, start_c)
		if rm4.is_empty(): continue
		var e = dun.spawn_creature(str(b.cid), dun.gen.cell_to_world(rm4.c) + Vector3(1.5, 0, -1.5), dun.area_lvl + 2)
		if e == null: continue
		var mods: Array = Data.mods.elite.keys()
		var r = RandomNumberGenerator.new(); r.seed = hash(str(b.id))
		var picks = [mods[r.randi() % mods.size()]]
		var m2 = mods[r.randi() % mods.size()]
		if m2 != picks[0]: picks.append(m2)
		e.make_elite(picks)
		e.name_str = str(b.name)
		e.max_hp *= 1.3; e.hp = e.max_hp
		e.set_meta("bounty", b.id)
		e.home = e.global_position

## A room of that role, preferring ones not yet used this road and far from the start; any room as fallback.
static func _room(dun, role: String, used: Dictionary, start_c: Vector3) -> Dictionary:
	var best := {}; var bd := -1.0
	for pass_i in 2:
		for rm in dun.gen.rooms:
			if rm.role in ["start"] or used.has(rm.id): continue
			if pass_i == 0 and rm.role != role: continue
			if pass_i == 1 and rm.role == "boss": continue
			var d = dun.gen.cell_to_world(rm.c).distance_to(start_c)
			if d > bd: bd = d; best = rm
		if not best.is_empty(): break
	if not best.is_empty() and role != "boss": used[best.id] = true
	return best

static func _spawn_mark(dun, kind: String, pos: Vector3, d: Dictionary) -> Interactable:
	var it: Interactable = Interactable.new().setup(kind, pos, d)
	if kind == "quest_item":
		it.prompt = "Take %s" % str(d.name)
		it.radius = 2.4
		Props.add(it, "candles", Vector3(0.6, 0, 0.3), 0.4, 0.55, false)
		Models.part(it, "box", Vector3(0.42, 0.18, 0.3), Vector3(0, 0.12, 0), Color(0.36, 0.26, 0.16), {"rot": Vector3(0, 0.5, 0)})
		Models.part(it, "sphere", Vector3(0.16, 0.16, 0.16), Vector3(0, 0.36, 0), Color(1.0, 0.82, 0.4), {"emit": 4.0, "noshadow": true})
		_glow_mark(it, Color(1.0, 0.8, 0.4))
	else:
		it.prompt = "Stand beneath %s" % str(d.name) if "Hook" in str(d.name) else "Stand at %s" % str(d.name)
		it.radius = 3.0
		Props.add(it, "milepost", Vector3.ZERO, 0.6, 1.0)
		Models.part(it, "box", Vector3(0.05, 1.0, 0.05), Vector3(0.35, 1.25, 0.0), Color(0.92, 0.92, 0.88), {"emit": 1.2, "noshadow": true})
		Models.part(it, "box", Vector3(0.46, 0.05, 0.05), Vector3(0.35, 1.5, 0.0), Color(0.92, 0.92, 0.88), {"emit": 1.2, "noshadow": true})
		_glow_mark(it, Color(0.7, 0.82, 1.0))
	if "markers" in dun: dun.markers.append({"pos": pos, "kind": "quest"})
	return it

## A soft light and a bobbing diamond so quest objectives read from across a room on a phone.
static func _glow_mark(it: Node3D, col: Color) -> void:
	var l = OmniLight3D.new(); l.light_color = col; l.light_energy = 1.4; l.omni_range = 5.5; l.position.y = 1.4
	l.shadow_enabled = false
	it.add_child(l)
	var lb = Label3D.new()
	lb.text = "◆"
	lb.font = UiTheme.serif(); lb.font_size = 120; lb.pixel_size = 0.006
	lb.modulate = col.lerp(UiTheme.GOLD, 0.4); lb.outline_modulate = Color(0.1, 0.05, 0.0, 0.9); lb.outline_size = 20
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lb.no_depth_test = true; lb.shaded = false
	lb.position.y = 2.3
	lb.name = "quest_diamond"
	it.add_child(lb)
	var tw = lb.create_tween().set_loops()
	tw.tween_property(lb, "position:y", 2.5, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(lb, "position:y", 2.3, 0.9).set_trans(Tween.TRANS_SINE)

static func on_interact(it, dun) -> void:
	var qid: String = str(it.data.get("qid", ""))
	var d = q(qid)
	if d.is_empty() or not is_active(qid): it.mark_used(); return
	it.mark_used()
	var dm = it.get_node_or_null("quest_diamond")
	if dm: dm.visible = false
	if it.kind == "quest_item":
		if not Game.run.has("quest_items"): Game.run["quest_items"] = []
		if not qid in Game.run.quest_items: Game.run.quest_items.append(qid)
		Sfx.play("paper")
		Game.msg("Found: %s. Bring it home alive." % str(d.item), UiTheme.GOLD)
		var m = dun.get_tree().get_first_node_in_group("main")
		if m: m.show_text(str(d.item), "[i]%s[/i]\n\nFor %s. It is lost if you fall on this road." % [str(d.get("item_desc", "")), folk_name(d.npc)])
	else:
		entry(qid).prog = 1
		Sfx.play("holy", -6)
		Fx.ring(it.global_position, 4.0, Color(0.7, 0.82, 1.0), 0.6)
		Game.msg("%s — return to %s" % [d.title, first_name(d.npc)], UiTheme.GOLD)

static func creature_family(cid: String) -> String:
	return str(Data.creatures.get(cid, {}).get("family", ""))

static func on_kill(e) -> void:
	if Game.profile.is_empty() or Game.run.is_empty(): return
	var cid: String = str(e.cid)
	var fam = creature_family(cid)
	for en in st().active:
		var d = q(en.id)
		if d.kind != "kill" or int(en.prog) >= int(d.n): continue
		if not Kindred.quest_ok(d): continue   # v0.9: a personal quest's kills count with that companion along
		var hit = (str(d.get("creature", "")) == cid) or (str(d.get("family", "")) != "" and str(d.family) == fam)
		if not hit: continue
		en.prog = int(en.prog) + 1
		if int(en.prog) >= int(d.n): Game.msg("%s — return to %s" % [d.title, first_name(d.npc)], UiTheme.GOLD)
	if e.has_meta("bounty"):
		for b in st().bounties.list:
			if b.id == str(e.get_meta("bounty")) and not b.done:
				b.done = true
				Game.msg("Bounty: %s is dead. Claim it at the board." % b.name, UiTheme.GOLD)
				Sfx.play("bell", -6, 0.8)

## Before the run's end is booked (Game.run still set). Commits carried quest items, books bounties, ticks the week.
static func on_run_finish(ok: bool, run: Dictionary) -> void:
	if Game.profile.is_empty(): return
	var s = st()
	var carried: Array = run.get("quest_items", [])
	for qid in carried:
		var en = entry(qid)
		if en.is_empty(): continue
		if ok:
			en.prog = 1
			Game.msg("%s — return to %s" % [q(qid).title, first_name(q(qid).npc)], UiTheme.GOLD)
		else:
			Game.msg("%s was lost on the road." % str(q(qid).get("item", "It")), Color(1, 0.6, 0.5))
	s["last_road_s"] = float(run.get("elapsed", 0.0))
	var road: Dictionary = run.get("road", {})
	for b in s.bounties.list:
		if b.done or b.claimed or not ok: continue
		match str(b.kind):
			"clear":
				if run.get("boss_dead", false) and (str(b.get("mod", "")) == "" or str(b.mod) in road.get("mods", [])) and (str(b.get("biome", "")) == "" or str(b.biome) == str(road.get("biome", ""))):
					b.done = true
			"dread":
				if float(run.get("dread", 0.0)) >= float(b.dread): b.done = true
		if b.done: Game.msg("Bounty done: %s. Claim it at the board." % b.title, UiTheme.GOLD)
	tick_week()

## One road finished: count down to the next bounty week (every 7 roads).
static func tick_week(p: Dictionary = {}) -> void:
	if p.is_empty(): p = Game.profile
	var b = st(p).bounties
	b.refresh_in = int(b.refresh_in) - 1
	if b.refresh_in <= 0:
		b.week = int(b.week) + 1
		_refresh_bounties(p)

static func _refresh_bounties(p: Dictionary) -> void:
	var b = p.quests.bounties
	b.seed = bounty_seed(int(b.base), int(b.week))
	b.list = gen_bounties(int(b.seed), int(p.get("tier_max", 1)), int(p.get("cycle", 0)))
	b.refresh_in = BOUNTY_EVERY

static func bounty_seed(base: int, week: int) -> int:
	return absi(hash("bounty:%d:%d" % [base, week])) % 2147483647

## Three bounties, fully determined by (seed, tier, cycle): a named elite, a cleared road, a dread extraction.
static func gen_bounties(sd: int, tier: int, cycle: int = 0) -> Array:
	load_data()
	var bd: Dictionary = data.get("bounties", {})
	var r = RandomNumberGenerator.new(); r.seed = sd
	var avail = ["pines", "crypt"]
	if tier >= 2: avail.append("flesh")
	if tier >= 3: avail.append("site")
	if tier >= 4: avail.append("barrow")
	if tier >= 4 and Data.biomes.has("orchard"): avail.append("orchard")
	if tier >= 5 and Data.biomes.has("mill"): avail.append("mill")
	var out: Array = []
	var eps: Array = bd.get("epithets", ["Nameless"])
	var notices: Array = bd.get("notice", [""])
	var n0: int = r.randi() % maxi(notices.size(), 1)
	var scale = 1.0 + 0.35 * (tier - 1) + 0.5 * cycle
	# named elite
	var biome: String = avail[r.randi() % avail.size()]
	var pool: Array = []
	for cid in Data.biomes[biome].creatures:
		if creature_family(cid) not in ["ally", ""] and not cid in ["mimic", "bat_swarm", "carrion_rat"]: pool.append(cid)
	pool.sort()
	var cid: String = pool[r.randi() % pool.size()] if not pool.is_empty() else "shambler"
	var nm: String = str(eps[r.randi() % eps.size()])
	out.append({"id": "b%d_0" % sd, "kind": "elite", "name": nm, "cid": cid, "biome": biome, "tier": tier,
		"title": "Wanted: %s" % nm,
		"desc": "A %s that answers to %s walks the roads of %s. Kill it." % [str(Data.creatures[cid].get("name", cid)).to_lower(), nm, Data.biomes[biome].name],
		"notice": str(notices[n0 % notices.size()]),
		"reward": {"silver": int(90 * scale), "mats": {"iron": 3 + tier, "salt": 2}, "tomes": 1 if r.randf() < 0.35 else 0}, "done": false, "claimed": false})
	# cleared road (under a modifier once roads carry them)
	var mods: Array = Game.mods_for_tier(tier)
	mods.sort()
	var mod: String = mods[r.randi() % mods.size()] if tier >= 2 else ""
	var cb: String = avail[r.randi() % avail.size()]
	var ctitle = ("Clear a %s road" % Data.mods.road[mod].name) if mod != "" else ("Clear a road in %s" % Data.biomes[cb].name)
	var cdesc = ("Kill a road's master on a road marked %s and come home." % Data.mods.road[mod].name) if mod != "" else ("Kill the master of a road in %s and come home." % Data.biomes[cb].name)
	out.append({"id": "b%d_1" % sd, "kind": "clear", "mod": mod, "biome": "" if mod != "" else cb, "tier": tier, "title": ctitle, "desc": cdesc,
		"notice": str(notices[(n0 + 1) % notices.size()]),
		"reward": {"silver": int(110 * scale), "mats": {"timber": 4, "cloth": 2 + tier}}, "done": false, "claimed": false})
	# dread extraction
	var dl: Array = bd.get("dread", [40, 55, 70])
	var dv: int = int(dl[mini(r.randi() % dl.size(), clampi(tier - 1, 0, dl.size() - 1))])
	out.append({"id": "b%d_2" % sd, "kind": "dread", "dread": dv, "tier": tier, "title": "Come home heavy (dread %d)" % dv,
		"desc": "Extract from any road with dread at %d or more. Linger. Let it notice you." % dv,
		"notice": str(notices[(n0 + 2) % notices.size()]),
		"reward": {"silver": int(80 * scale), "mats": {"ichor": 1 + tier / 2, "salt": 3}, "tomes": 1 if dv >= 55 else 0}, "done": false, "claimed": false})
	return out

static func bounties() -> Array:
	return st().bounties.list

static func claim_bounty(id: String) -> Dictionary:
	for b in st().bounties.list:
		if b.id == id and b.done and not b.claimed:
			b.claimed = true
			var got = grant(b.reward, "bounty_" + id)
			got["title"] = b.title
			if Sfx.has_sound("coin"): Sfx.play("coin")
			else: Sfx.play("levelup", -8)
			Game.save_game()
			return got
	return {}

static func claimable() -> int:
	var n = 0
	for b in bounties(): if b.done and not b.claimed: n += 1
	return n

# ------------------------------------------------------------------ siege
static var _siege_wards := 0

static func on_siege_phase(sg) -> void:
	if sg != null and "wards" in sg: _siege_wards = maxi(_siege_wards, sg.wards.size())

static func on_siege_end(won: bool, sg) -> void:
	on_siege_phase(sg)
	var w = _siege_wards
	_siege_wards = 0
	if not won or Game.profile.is_empty(): return
	for en in st().active:
		var d = q(en.id)
		if d.kind != "siege" or int(en.prog) > 0: continue
		if str(d.get("cond", "win")) == "wards" and w < int(d.get("n", 1)): continue
		en.prog = 1
		Game.msg("%s — return to %s" % [d.title, first_name(d.npc)], UiTheme.GOLD)
