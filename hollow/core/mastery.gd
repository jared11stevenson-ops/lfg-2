class_name Mastery
extends RefCounted
## v0.6 skill masteries: per-character XP per skill, ranks 1-5 with small built-in bonuses, and at
## rank 3 and rank 5 a choice of two transforms (data/masteries.json). A transform is a bundle of
## changes to the skill's own keys plus behaviour flags that core/skills.gd acts on.
## ch.mastery = {skill_id: {"xp": float, "rank": int, "branch3": "", "branch5": ""}}

const DATA_PATH := "res://data/masteries.json"

static var _d: Dictionary = {}
static var _cache := {}
## QA/tests: how often each behaviour flag (and unique/set mechanic) actually fired.
static var fired := {}
static var _fxm := {}

static func data() -> Dictionary:
	if _d.is_empty():
		var f = FileAccess.open(DATA_PATH, FileAccess.READ)
		if f:
			var p = JSON.parse_string(f.get_as_text())
			if typeof(p) == TYPE_DICTIONARY: _d = p
	return _d

static func mark(flag: String) -> void:
	fired[flag] = int(fired.get(flag, 0)) + 1

# ------------------------------------------------------------------ state
## Old saves: characters get an empty mastery table (and an empty appearance table).
static func ensure(ch: Dictionary) -> void:
	if ch.is_empty(): return
	if typeof(ch.get("mastery")) != TYPE_DICTIONARY: ch["mastery"] = {}
	if typeof(ch.get("looks")) != TYPE_DICTIONARY: ch["looks"] = {}
	ch["mtomes"] = int(ch.get("mtomes", 0))
	for sid in ch.get("known", []):
		entry(ch, sid)
	for sid in ch.mastery.keys():
		var e = ch.mastery[sid]
		if typeof(e) != TYPE_DICTIONARY:
			ch.mastery.erase(sid); continue
		e["xp"] = float(e.get("xp", 0.0))
		e["rank"] = int(e.get("rank", 0))
		e["branch3"] = str(e.get("branch3", ""))
		e["branch5"] = str(e.get("branch5", ""))

static func entry(ch: Dictionary, sid: String) -> Dictionary:
	if typeof(ch.get("mastery")) != TYPE_DICTIONARY: ch["mastery"] = {}
	var e = ch.mastery.get(sid)
	if typeof(e) != TYPE_DICTIONARY:
		e = {"xp": 0.0, "rank": 0, "branch3": "", "branch5": ""}
		ch.mastery[sid] = e
	return e

static func thresholds() -> Array:
	return data().get("xp", [500, 1600, 3800, 7500, 14000])

static func max_rank() -> int:
	return int(data().get("max_rank", 5))

static func rank_for_xp(xp: float) -> int:
	var r = 0
	for t in thresholds():
		if xp >= float(t): r += 1
	return mini(r, max_rank())

## Progress inside the current rank, 0..1 (1 at max rank).
static func progress(e: Dictionary) -> float:
	var r: int = int(e.get("rank", 0))
	var th = thresholds()
	if r >= max_rank(): return 1.0
	var lo = 0.0 if r == 0 else float(th[r - 1])
	var hi = float(th[r])
	return clampf((float(e.get("xp", 0.0)) - lo) / maxf(hi - lo, 1.0), 0.0, 1.0)

static func options(sid: String, tier: int) -> Array:
	return data().get("skills", {}).get(sid, {}).get("r%d" % tier, [])

static func option(sid: String, tier: int, oid: String) -> Dictionary:
	for o in options(sid, tier):
		if o.id == oid: return o
	return {}

## 3 or 5 when that branch is unlocked but not chosen yet, else 0.
static func pending(ch: Dictionary, sid: String) -> int:
	var e = entry(ch, sid)
	if e.rank >= 3 and e.branch3 == "" and not options(sid, 3).is_empty(): return 3
	if e.rank >= 5 and e.branch5 == "" and not options(sid, 5).is_empty(): return 5
	return 0

static func any_pending(ch: Dictionary) -> bool:
	for sid in ch.get("known", []):
		if pending(ch, sid) > 0: return true
	return false

static func choose(ch: Dictionary, sid: String, tier: int, oid: String) -> bool:
	var e = entry(ch, sid)
	if e.rank < tier or option(sid, tier, oid).is_empty(): return false
	if e["branch%d" % tier] != "": return false
	e["branch%d" % tier] = oid
	_cache.clear()
	return true

static func respec_cost(ch: Dictionary, sid: String) -> int:
	var e = entry(ch, sid)
	var n = (1 if e.branch3 != "" else 0) + (1 if e.branch5 != "" else 0)
	return int(data().get("respec", {}).get("silver_per_rank", 60)) * maxi(int(e.rank), 1) * n

## Clears both branches (the ranks stay). Silver is charged by the caller via Game.spend.
static func respec(ch: Dictionary, sid: String) -> void:
	var e = entry(ch, sid)
	e.branch3 = ""; e.branch5 = ""
	_cache.clear()

## +1 rank (mastery tome): XP jumps to the next threshold.
static func add_rank(ch: Dictionary, sid: String) -> bool:
	var e = entry(ch, sid)
	if e.rank >= max_rank(): return false
	e.xp = maxf(float(e.xp), float(thresholds()[e.rank]))
	e.rank = rank_for_xp(e.xp)
	_cache.clear()
	return true

## XP from using a skill. `lvl` is the foe's level (area level), so deeper roads teach faster.
static func gain(p, sid: String, amount: float) -> void:
	if p == null or sid == "" or not Data.skills.has(sid): return
	var ch: Dictionary = Game.ch()
	if ch.is_empty() or not (sid in ch.get("known", [])): return
	var e = entry(ch, sid)
	if e.rank >= max_rank(): return
	e.xp = float(e.xp) + amount
	var nr = rank_for_xp(e.xp)
	if nr > e.rank:
		e.rank = nr
		_cache.clear()
		_on_rank_up(p, sid, nr)

static func _on_rank_up(p, sid: String, r: int) -> void:
	var nm: String = Data.skills[sid].name
	var col = Color.html(Data.skills[sid].get("color", "#f0d080"))
	var txt = "%s — Mastery %s" % [nm, ["", "I", "II", "III", "IV", "V"][r]]
	if r == 3 or r == 5: txt += "  ·  a form opens (Skills)"
	Game.msg(txt, Color(1.0, 0.86, 0.45))
	Sfx.play("mastery_rank", -2)
	if p is Node3D and is_instance_valid(p):
		if not fx("rank_up", [p.global_position, col]):
			Fx.ring(p.global_position, 2.6, col, 0.6)
			Fx.burst(p.global_position + Vector3(0, 1.2, 0), col, 18, 4, 0.7)
	mark("rank_up")

## Using a skill teaches a little by itself (buffs, dashes and spenders hit less often than primaries).
static func on_cast(p, sid: String, def: Dictionary) -> void:
	var lv := 1.0
	if Game.world and "area_lvl" in Game.world: lv = float(Game.world.area_lvl)
	var base: Dictionary = Data.skills.get(sid, {})
	gain(p, sid, (1.0 + float(base.get("cd", 0.0)) * 1.0 + float(base.get("cost", 0.0)) * 0.1) * (1.0 + lv * 0.08))

static func on_hit(p, tmpl: Dictionary, target, killed: bool) -> void:
	var sid: String = tmpl.get("skill", "")
	if sid == "" or tmpl.get("noxp", false): return
	var n: int = int(tmpl.get("_xph", 0))
	tmpl["_xph"] = n + 1
	var lv: float = float(target.level) if target else 1.0
	var a = (1.0 + lv * 0.08) * (1.0 if n < 4 else 0.3)
	if killed: a += 3.0 * (1.0 + lv * 0.08)
	if target and (target.is_boss or "elite" in target.tags): a *= 2.0
	gain(p, sid, a)

# ------------------------------------------------------------------ effective skill definition
static func group_of(def: Dictionary) -> String:
	match def.get("kind", ""):
		"buff", "mark": return "buff"
		"dash": return "move"
		"summon": return "summon"
	return "attack" if "attack" in def.get("tags", []) else "spell"

## The skill's definition with rank bonuses and chosen transforms applied (cached).
static func eff(sid: String, ch: Dictionary = {}) -> Dictionary:
	if ch.is_empty() and not Game.profile.is_empty(): ch = Game.profile.get("char", {})
	var base: Dictionary = Data.skills.get(sid, {})
	if base.is_empty(): return base
	var e = ch.get("mastery", {}).get(sid) if typeof(ch.get("mastery")) == TYPE_DICTIONARY else null
	if typeof(e) != TYPE_DICTIONARY or (int(e.get("rank", 0)) == 0): return base
	var key = "%s|%d|%s|%s" % [sid, int(e.rank), e.get("branch3", ""), e.get("branch5", "")]
	if _cache.has(key): return _cache[key]
	var d: Dictionary = base.duplicate(true)
	var rb: Dictionary = data().get("rank_bonus", {}).get(group_of(base), {})
	var r = float(e.rank)
	d["mmore"] = float(rb.get("dmg", 0.0)) * r
	d["marea"] = float(rb.get("area", 0.0)) * r
	if d.has("cost"): d.cost = float(d.cost) * (1.0 + float(rb.get("cost", 0.0)) * r / 100.0)
	if d.has("cd") and float(d.cd) > 0.0: d.cd = float(d.cd) * (1.0 + float(rb.get("cd", 0.0)) * r / 100.0)
	if d.has("dur"): d.dur = float(d.dur) * (1.0 + float(rb.get("dur", 0.0)) * r / 100.0)
	if d.has("dist"): d.dist = float(d.dist) * (1.0 + float(rb.get("dist", 0.0)) * r / 100.0)
	d["mflags"] = []
	d["mbranch"] = []
	for t in [3, 5]:
		var oid: String = e.get("branch%d" % t, "")
		if oid == "": continue
		var o = option(sid, t, oid)
		if o.is_empty(): continue
		apply_option(d, o)
		d.mbranch.append(oid)
	_cache[key] = d
	return d

static func apply_option(d: Dictionary, o: Dictionary) -> void:
	d["mmore"] = float(d.get("mmore", 0.0)) + float(o.get("more", 0.0))
	for k in o.get("mul", {}):
		if d.has(k) and typeof(d[k]) in [TYPE_FLOAT, TYPE_INT]:
			d[k] = float(d[k]) * float(o.mul[k])
	for k in o.get("add", {}):
		d[k] = float(d.get(k, 0.0)) + float(o.add[k])
	for k in o.get("set", {}):
		var v = o.set[k]
		if k == "status" and typeof(v) == TYPE_DICTIONARY:
			var st: Dictionary = d.status.duplicate(true) if typeof(d.get("status")) == TYPE_DICTIONARY else {}
			for s in v: st[s] = (v[s] as Array).duplicate()
			d["status"] = st
		else:
			d[k] = v.duplicate(true) if typeof(v) in [TYPE_DICTIONARY, TYPE_ARRAY] else v
	if not d.has("mflags"): d["mflags"] = []
	for f in o.get("flags", []):
		if not (f in d.mflags): d.mflags.append(f)

static func invalidate() -> void:
	_cache.clear()

# ------------------------------------------------------------------ relicart API (called only when it exists)
## Calls Fx.<name>(args) if the art helper has added it; returns whether it ran.
static func fx(name: String, args: Array):
	if _fxm.is_empty():
		var s: Script = load("res://core/fx.gd")
		for m in s.get_script_method_list(): _fxm[m.name] = true
		_fxm["_scanned"] = true
	if not _fxm.has(name): return false
	var r = (load("res://core/fx.gd") as Script).callv(name, args)
	return r if r != null else true

# ------------------------------------------------------------------ shop (Quartermaster, Siege Marks)
static func shop_items(ch: Dictionary) -> Array:
	var out: Array = []
	var cl: String = ch.get("class", "")
	var own_set = ""
	for sid in Data.items.sets:
		if Data.items.sets[sid].get("calling", "") == cl: own_set = sid
	if own_set != "":
		var S: Dictionary = Data.items.sets[own_set]
		for pid in S.pieces:
			var p: Dictionary = Data.items.set_pieces[pid]
			out.append({"id": "set:" + pid, "name": p.name, "desc": "%s piece — %s" % [S.name, Data.SLOT_NAMES.get(p.slot, p.slot)], "marks": 6, "icon": p.slot, "kind": "set"})
	out.append({"id": "tome", "name": "Mastery Tome", "desc": "+1 mastery rank for a skill of your choice (read it on the Skills panel).", "marks": 4, "icon": "codex", "kind": "tome"})
	out.append({"id": "salt", "name": "Sack of Salt", "desc": "+6 salt for wards, boons and bargains.", "marks": 2, "icon": "ring", "kind": "mat"})
	out.append({"id": "wardkit", "name": "Ward Kit", "desc": "+4 iron, +3 salt: enough for two braziers on the next night.", "marks": 3, "icon": "shield", "kind": "mat"})
	return out

static func marks() -> int:
	return int(Game.profile.get("siege", {}).get("marks", 0))

## Returns "" on success or a reason.
static func buy(ch: Dictionary, item_id: String, rng: RandomNumberGenerator) -> String:
	var it: Dictionary = {}
	for s in shop_items(ch):
		if s.id == item_id: it = s
	if it.is_empty(): return "Not sold here."
	if marks() < int(it.marks): return "Not enough Siege Marks."
	match it.kind:
		"set":
			if ch.bag.size() >= Game.bag_cap(): return "Bag is full."
			var piece = Items.make_set_piece(item_id.substr(4), rng)
			ch.bag.append(piece)
			Game.bag_changed.emit()
		"tome":
			ch["mtomes"] = int(ch.get("mtomes", 0)) + 1
		"mat":
			if item_id == "salt": Game.add_mats({"salt": 6})
			else: Game.add_mats({"iron": 4, "salt": 3})
	Game.profile.siege.marks = marks() - int(it.marks)
	mark("shop_" + it.kind)
	return ""

# ------------------------------------------------------------------ appearance (Workshop)
## Looks the character can choose for a slot: every distinct vis of gear found so far (bag, stash,
## equipped) that fits the slot.
static func look_choices(ch: Dictionary, slot: String) -> Array:
	var seen := {}
	var out: Array = []
	var pools: Array = [ch.get("bag", []), Game.profile.get("stash", [])]
	var eq: Array = []
	for s in ch.get("equip", {}): eq.append(ch.equip[s])
	pools.append(eq)
	for pool in pools:
		for it in pool:
			if typeof(it) != TYPE_DICTIONARY or it.get("kind", "gear") != "gear": continue
			var isl: String = it.get("slot", "")
			if isl == "ring" or isl == "amulet": continue
			if isl != slot: continue
			var key = look_key(it)
			if seen.has(key): continue
			seen[key] = true
			out.append({"key": key, "name": it.name, "rarity": it.rarity, "item": it, "look": look_value(it)})
	return out

## What a look stores: weapon/offhand -> vis id; armour -> "fam" or "set:<id>" or "u:<unique>".
static func look_key(it: Dictionary) -> String:
	if it.has("set"): return "set:" + str(it.set)
	if it.slot in ["weapon", "offhand"]: return str(it.get("vis", ""))
	if it.has("unique"): return "u:" + str(it.unique) + ":" + str(it.get("fam", ""))
	return "fam:" + str(it.get("fam", ""))

## The dictionary stored in ch.looks[slot]; Models.look_item reads vis / fam / set / color.
static func look_value(it: Dictionary) -> Dictionary:
	var o: Dictionary = {"name": it.get("name", "")}
	if it.slot in ["weapon", "offhand"]:
		o["vis"] = it.get("vis", "")
	else:
		if it.has("fam"): o["fam"] = it.fam
		if it.has("color"): o["color"] = it.color
	if it.has("set"): o["set"] = it.set
	return o

static func look_cost() -> Dictionary:
	return {"silver": 25, "cloth": 1}
