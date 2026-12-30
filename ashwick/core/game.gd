extends Node
## Save state, items, hero stats and progression.
const SAVE := "user://ashwick.save"; const V := 8; const CAP := 30
const SLOTS := ["weapon", "head", "chest", "hands", "legs", "feet", "trinket", "relic"]
var s := {}; var run_cfg := {}; var last_run := {}; var save_path := SAVE; var rng := RandomNumberGenerator.new()
func _ready() -> void: rng.randomize(); if not load_game(): new_game()
func setting(k: String, d: Variant) -> Variant: return s.get("settings", {}).get(k, d)
func new_game() -> void:
	var keep: Dictionary = s.get("settings", {}); s = {"v": V, "cls": "", "heroes": {}, "inv": [], "uid": 1, "res": {"food": 30, "water": 20, "wood": 40, "stone": 30, "iron": 6, "cloth": 6, "herbs": 4, "seeds": 6, "gold": 50}, "codex": {}, "settings": keep, "seen": "", "stats": {"runs": 0, "kills": 0, "deaths": 0, "bosses": 0}, "town": TownSim.fresh()}
func pick_class(c: String) -> void:
	s.cls = c
	if not s.heroes.has(c):
		s.heroes[c] = {"level": 1, "xp": 0, "nodes": {}, "path": -1, "equip": {}}; var w: String = Db.t.classes[c].weapons[0]; var it := make_weapon(w, 0, 1); s.heroes[c].equip.weapon = it
	save()
func fall() -> Dictionary: ## the town is overrun: everything goes but the Codex (and the phone's own settings). Returns what there was
	unlock_lore("fall"); var o := {"day": int(s.town.day), "souls": s.town.survivors.map(func(v): return v.name), "cls": s.cls, "level": int(hero().level), "won": int(s.town.won), "codex": s.codex.size()}; var keep := {"codex": s.codex, "seen": s.seen, "scenes": s.get("scenes", {}), "fell": int(s.get("fell", 0)) + 1}
	new_game(); s.merge(keep, true); save(); save(); return o # twice, so the backup copy forgets as well
func hero() -> Dictionary: return s.heroes.get(s.cls, {})
func cls() -> Dictionary: return Db.t.classes[s.cls]
# --- save. Older versions are upgraded one step at a time; unknown keys are always kept.
func save() -> void:
	s.v = V; s.saved = Time.get_unix_time_from_system(); var f := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if f == null: push_error("Save failed: %s" % FileAccess.get_open_error()); return
	f.store_string(JSON.stringify(s)); f.close()
	if FileAccess.file_exists(save_path): DirAccess.copy_absolute(save_path, save_path + ".bak")
	DirAccess.rename_absolute(save_path + ".tmp", save_path)
func load_game() -> bool:
	for p in [save_path, save_path + ".bak"]:
		if not FileAccess.file_exists(p): continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		if d is Dictionary and d.has("v"): s = migrate(d); return true
	return false
func migrate(d: Dictionary) -> Dictionary:
	if d.v < 2: d.codex = d.get("codex", {}); d.stats = d.get("stats", {"runs": 0, "kills": 0, "deaths": 0, "bosses": 0}); d.v = 2
	if d.v < 3: d.town = d.get("town", TownSim.fresh()); d.town.rivals = d.town.get("rivals", []); d.v = 3
	if d.v < 4: # 1.4 rebuilt the trees: hand every spent point back
		for c in d.get("heroes", {}): if not d.heroes[c].get("nodes", []).is_empty(): d.refund = true
		for c in d.get("heroes", {}): d.heroes[c].nodes = {}
		d.v = 4
	if d.v < 5: # 1.5: a siege is now announced, and losing one is final. Nobody loads into one unwarned.
		if d.town.get("siege", false): d.town.siege = false; d.town.siege_day = int(d.town.day) + 2; d.town.last_siege = int(d.town.day)
		d.v = 5
	if d.v < 7: # 2.2 rewrote every tree: hand every spent point back, keep the Path
		for c in d.get("heroes", {}):
			if not d.heroes[c].get("nodes", {}).is_empty(): d.refund = true
			d.heroes[c].nodes = {}
		d.v = 7
	if d.v < 8: # 2.3: fighting styles replace the plain nodes. Points back, Path kept
		for c in d.get("heroes", {}):
			if not d.heroes[c].get("nodes", {}).is_empty(): d.refund = true
			d.heroes[c].nodes = {}; d.heroes[c].stance = -1
		d.v = 8
	d.v = V # 1.7 only adds: a house, beasts and a companion, filled in below
	for k in ["heroes", "res", "settings"]: if not d.has(k): d[k] = {}
	var f := TownSim.fresh(); for k in f: if not d.town.has(k): d.town[k] = f[k]
	for k in f: if f[k] is int: d.town[k] = int(d.town[k]) # JSON hands every number back as a float
	for k in d.town.buildings: d.town.buildings[k] = int(d.town.buildings[k])
	for k in TownSim.fresh().house: if not d.town.house.has(k): d.town.house[k] = TownSim.fresh().house[k]
	for k in ["lv", "spouse", "guest"]: d.town.house[k] = int(d.town.house[k])
	d.town.house.trophies = d.town.house.trophies.filter(func(k): return Db.t.house.trophies.has(k)); d.town.house.owned = d.town.house.owned.filter(func(k): return Db.t.house.items.has(k))
	for k in d.town.house.items.keys(): if not Db.t.house.items.has(d.town.house.items[k]): d.town.house.items.erase(k)
	d.town.beasts = d.town.beasts.filter(func(q): return Db.t.beasts.has(q.kind)); for q in d.town.beasts: for k in ["id", "lv", "hurt"]: q[k] = int(q[k])
	for k in d.town.defs: d.town.defs[k].lv = int(d.town.defs[k].lv)
	for v in d.town.survivors: v.id = int(v.id) if v.get("id") is float else v.get("id"); v.look = int(v.get("look", 0))
	for c in d.heroes: d.heroes[c].level = int(d.heroes[c].get("level", 1)); d.heroes[c].path = int(d.heroes[c].get("path", -1)); d.heroes[c].stance = int(d.heroes[c].get("stance", -1))
	for v in d.town.survivors + d.town.rivals.map(func(r): return r.leader): for k in {"tired": 20.0, "fear": 10.0, "craft": {}, "shift": "day", "post": ""}: if not v.has(k): v[k] = {"tired": 20.0, "fear": 10.0, "craft": {}, "shift": "day", "post": ""}[k]
	for k in d.town.defs.keys(): if not Db.t.defenses.has(d.town.defs[k].k): d.town.defs.erase(k)
	d.town.duties = d.town.duties.filter(func(c): return Db.t.duties.has(c.id))
	if not Db.t.town_events.has(d.town.get("pending", {}).get("id", "")): d.town.erase("pending")
	var all: Array = d.get("inv", []).duplicate(); if not d.town.house.stand.is_empty(): all.append(d.town.house.stand)
	for c in d.heroes: all.append_array(d.heroes[c].get("equip", {}).values())
	for it in all:
		for k in it.get("traits", {}).keys():
			if Db.t.traits.has(k): continue
			if k == "xp": it.traits["lore"] = it.traits[k] # a bonus that was misnamed before 1.4
			it.traits.erase(k)
	for c in d.heroes: # drop references to content that no longer exists
		for n in d.heroes[c].nodes.keys(): if not Db.t.trees.mastery.has(n) and not Db.t.trees.get(c, {}).has(n): d.heroes[c].nodes.erase(n)
	return d
# --- resources
func res(k: String) -> int: return int(s.res.get(k, 0))
func cap(k: String) -> int: return 99999 if k in ["gold", "medicine"] or k in ["pale_wool", "mire_heart", "cinder_antler"] else [100, 200, 400, 800][TownSim.lvl("storehouse")]
func add(k: String, n: int) -> void: s.res[k] = clampi(res(k) + n, 0, maxi(cap(k), res(k)))
func can(c: Dictionary) -> bool:
	for k in c: if res(k) < c[k]: return false
	return true
func pay(c: Dictionary) -> bool:
	if not can(c): return false
	for k in c: s.res[k] = res(k) - int(c[k])
	return true
func cost_str(c: Dictionary) -> String: return "  ".join(c.keys().map(func(k): return "%d %s" % [c[k], Db.g("resources", k).get("name", k)]))
# --- items
func roll_rarity(luck := 0.0, minimum := 0) -> int:
	var r := rng.randf() / (1.0 + luck); var q := 0
	for th in [0.42, 0.16, 0.05, 0.012, 0.003]: if r < th: q += 1
	return maxi(q, minimum)
func _traits(r: int) -> Dictionary:
	var o := {}; var ks: Array = Db.t.traits.keys()
	while o.size() < int(Db.t.rarity[str(r)].traits): add_trait(o, ks[rng.randi() % ks.size()], r)
	return o
func add_trait(o: Dictionary, k: String, r: int) -> void:
	var tr: Dictionary = Db.t.traits[k]; var v := lerpf(tr.min, tr.max, clampf(rng.randf() * 0.5 + r * 0.1, 0, 1)); o[k] = roundf(v) if k == "multi" else snappedf(v, 0.01)
func _uid() -> int: s.uid = int(s.get("uid", 1)) + 1; return s.uid
func make_weapon(b: String, r: int, lv: int) -> Dictionary:
	var w: Dictionary = Db.t.weapons[b]; return {"uid": _uid(), "slot": "weapon", "base": b, "rar": r, "lvl": lv, "up": 0, "name": _name(w.name, r), "stats": {"wdmg": snappedf(w.dmg * (1 + 0.09 * (lv - 1)) * lerpf(1, Db.t.rarity[str(r)].mult, 0.55), 0.1)}, "traits": _traits(r)}
func make_armor(slot: String, r: int, lv: int, set_id := "") -> Dictionary:
	var a: Dictionary = Db.t.armor[slot]; var v: float = a.base * Db.t.rarity[str(r)].mult * (1 + 0.04 * (lv - 1)); var it := {"uid": _uid(), "slot": slot, "base": slot, "rar": r, "lvl": lv, "up": 0, "stats": {a.stat: snappedf(v, 0.01)}, "traits": _traits(r), "set": set_id}
	it.stats["armor"] = snappedf(it.stats.get("armor", 0.0) + 2 + r + lv * 0.2, 0.1); var bn: String = a.names[rng.randi() % a.names.size()]; it.name = "%s %s" % [Db.t.sets[set_id].name, bn] if set_id != "" else _name(bn, r); return it
func _name(b: String, r: int) -> String:
	var pre := ["Worn", "Sturdy", "Moonlit", "Bell-marked", "Gate-forged", "Ninety-ninth"]; return "%s %s" % [pre[mini(r, 5)], b]
func make_item(lv: int, r: int, c := "") -> Dictionary: ## c = class whose gear should be favoured
	if rng.randf() < 0.32 or (c != "" and rng.randf() < 0.2):
		var ws: Array = Db.t.classes[c if c != "" else s.cls].weapons; return make_weapon(ws[0] if c != "" and rng.randf() < 0.6 else ws[rng.randi() % ws.size()], r, lv)
	var sid := ""
	if r >= 2 and rng.randf() < (0.9 if c != "" else 0.3):
		var ss: Array = Db.t.sets.keys().filter(func(k): return Db.t.sets[k].cls == c if c != "" else Db.t.sets[k].cls in ["", s.cls]); if ss.size() > 0: sid = ss[rng.randi() % ss.size()]
	return make_armor(SLOTS[1 + rng.randi() % 7], r, lv, sid)
func make_unique(id: String, lv: int) -> Dictionary: var u: Dictionary = Db.t.items[id]; return {"uid": _uid(), "slot": u.slot, "base": u.get("base", u.slot), "rar": int(u.rarity), "lvl": lv, "up": 0, "name": u.name, "stats": u.stats.duplicate(), "traits": u.traits.duplicate(), "set": u.get("set", ""), "unique": id}
func give(it: Dictionary) -> void:
	s.inv.append(it)
	if s.inv.size() > 120: # salvage the weakest rather than lose the newest
		s.inv.sort_custom(func(a, b): return power(a) > power(b)); salvage(s.inv.back())
func buzz(ms: int, amp := 0.5) -> void: ## haptics, phones only, never more than 12 a second
	var now := Time.get_ticks_msec(); if now < _bz or not OS.has_feature("mobile") or not setting("buzz", true): return
	_bz = now + 80; Input.vibrate_handheld(ms, amp)
var _bz := 0
func wear_best() -> int: ## fill every slot with the strongest item this class can use
	var n := 0; for sl in SLOTS:
		var e = hero().equip.get(sl); var best = null; var bp: float = power(e) if e else -1.0
		for it in s.inv: if it.slot == sl and (sl != "weapon" or it.base in cls().weapons) and power(it) > bp: best = it; bp = power(it)
		if best: equip(best); n += 1
	return n
func fits(it: Dictionary) -> bool: return it.slot != "weapon" or it.base in cls().weapons
func stats_with(it: Dictionary) -> Dictionary: ## the hero's numbers if they were wearing it
	var e: Dictionary = hero().equip; var old = e.get(it.slot); e[it.slot] = it; var o := stats(); if old: e[it.slot] = old
	else: e.erase(it.slot)
	return o
func power(it: Dictionary) -> float: return (1 + it.rar) * 10 + it.lvl * 3 + it.up * 6 + it.traits.size() * 4
func salvage(it: Dictionary) -> void: s.inv.erase(it); add("iron", 1 + int(it.rar)); add("gold", 4 + int(it.rar) * 8)
func equip(it: Dictionary) -> void:
	if not it in s.inv or it.slot == "weapon" and not it.base in cls().weapons: return
	var e: Dictionary = hero().equip; if e.has(it.slot): s.inv.append(e[it.slot])
	e[it.slot] = it; s.inv.erase(it); save()
func trait_text(k: String, v: float) -> String: var tr: Dictionary = Db.t.traits[k]; return "%s: +%s %s" % [tr.name, ("%d%%" % roundi(v * 100)) if tr.pct else str(snappedf(v, 0.1)), tr.desc]
func item_text(it: Dictionary) -> String:
	var o := "[color=#%s]%s%s[/color]\n%s, level %d\n" % [Db.t.rarity[str(int(it.rar))].col, it.name, " +%d" % it.up if it.up > 0 else "", Db.t.rarity[str(int(it.rar))].name + " " + it.slot, it.lvl]
	for k in it.stats: var v: float = it.stats[k] * (1 + 0.08 * it.up); o += "\n%s" % ("Weapon damage %.1f" % v if k == "wdmg" else "%s %s" % [stat_name(k), ("+%.0f" % v) if k in ["armor", "regen"] else "+%.0f%%" % (v * 100)])
	if it.has("boon"): o += "\n[color=#%s]%s[/color]" % [Db.t.boons[it.boon].col, Db.t.boons[it.boon].desc]
	for k in it.traits: o += "\n[color=#c8b88a]%s[/color]" % trait_text(k, it.traits[k])
	if it.get("set", "") != "": var st: Dictionary = Db.t.sets[it.set]; o += "\n\n[color=#8ab4ff]%s set[/color]\n2: %s\n4: %s" % [st.name, st.two_desc, st.four_desc]
	if it.has("unique"): o += "\n\n[i]%s[/i]" % Db.g("items", it.unique).get("flavor", "")
	return o
func stat_name(k: String) -> String: return {"hp": "Health", "dmg": "Damage", "armor": "Armor", "speed": "Speed", "crit": "Crit", "cdr": "Cooldown reduction"}.get(k, k.capitalize())
# --- stats
func stats() -> Dictionary:
	var c := cls(); var h := hero(); var o := {"crit": 0.06, "critd": 0.6, "flags": {}, "wdmg": 8.0}
	var put := func(d: Dictionary, m := 1.0): for k in d: o[k] = o.get(k, 0.0) + d[k] * m
	var sc := {}
	for sl in h.equip:
		var it: Dictionary = h.equip[sl]; if it.has("boon"): o.flags["boon_" + it.boon] = true
		for k in it.stats:
			if k == "wdmg": o.wdmg = it.stats[k] * (1 + 0.08 * it.up)
			else: put.call({k: it.stats[k]}, 1 + 0.08 * it.up)
		for k in it.traits: if Db.t.traits.has(k): put.call({Db.t.traits[k].stat: it.traits[k]})
		if it.get("set", "") != "": sc[it.set] = sc.get(it.set, 0) + 1
	for k in sc:
		if not Db.t.sets.has(k): continue
		if sc[k] >= 2: put.call(Db.t.sets[k].two)
		if sc[k] >= 4: put.call(Db.t.sets[k].four)
	for n in h.nodes:
		var nd: Dictionary = Db.t.trees[s.cls].get(n, Db.t.trees.mastery.get(n, {})); put.call(nd.get("stats", {}), float(h.nodes[n])); if nd.get("flag", "") != "": o.flags[nd.flag] = true
	if h.path >= 0: var p: Dictionary = c.paths[h.path]; put.call(p.stats); o.flags[p.flag] = true
	for q in House.bonus(): put.call(q[0], q[1])
	for q in Company.bonus() + Promises.bonus() + Leaders.bonus() + Souls.bonus(): put.call(q)
	var lv: int = h.level; o.max_hp = (c.hp + 11.0 * lv) * (1 + o.get("hp", 0.0)); o.power = (c.dmg + o.wdmg) * (1 + 0.07 * (lv - 1)) * (1 + o.get("dmg", 0.0)); o.move = c.speed * (1 + minf(o.get("speed", 0.0), 0.5)); o.armor_t = c.armor + o.get("armor", 0.0); o.res_cap = c.res.max + o.get("res_max", 0.0)
	return o
func xp_need(l: int) -> int: return int(90 + 55 * l + 14 * l * l)
func gain_xp(n: float) -> int:
	var h := hero(); if h.level >= CAP: return 0
	h.xp += n * (1 + 0.1 * TownSim.lvl("archive")); var up := 0
	while h.level < CAP and h.xp >= xp_need(h.level): h.xp -= xp_need(h.level); h.level += 1; up += 1
	return up
func rank(n: String) -> int: return int(hero().nodes.get(n, 0))
func spent() -> int: return hero().nodes.values().reduce(func(a, b): return a + int(b), 0)
func pool(c := "") -> Array: ## every skill a hero can carry, by track: three, the Ultimate, three more, the other Ultimate
	var d: Dictionary = Db.t.classes[c if c != "" else s.cls]; return d.skills + [d.ult] + d.get("more", []) + ([d.ult2] if d.has("ult2") else [])
const OPENS := {5: 4, 6: 8, 7: 12, 8: 14}
func kit() -> Array: ## the four tracks being carried, in button order; anything odd in an old save falls back to the first four
	var k: Array = hero().get("kit", [1, 2, 3, 4]).map(func(x): return int(x)); var n := pool().size(); var u := {}; for x in k: u[x] = 1
	if k.size() != 4 or u.size() != 4 or k.any(func(x): return x < 1 or x > n or int(hero().level) < int(OPENS.get(x, 1))) or not k[3] in [4, 8] or k.slice(0, 3).any(func(x): return x in [4, 8]): return [1, 2, 3, 4]
	return k
func carry(slot: int, track: int) -> bool: ## put a skill on a button. If it is already on another, the two change places
	if int(hero().level) < int(OPENS.get(track, 1)) or (slot == 3) != (track in [4, 8]): return false
	var k := kit(); var was := k.find(track); if was >= 0: k[was] = k[slot]
	k[slot] = track; hero().kit = k; save(); return true
func points() -> int: var h := hero(); return (int(h.level) - 1) * 2 + int(h.level) / 5 + int(s.town.level) - 1 - spent()
func why_not(tree: String, n: String) -> String: ## what stands between the hero and the next rank, or "" if nothing does
	var T: Dictionary = Db.t.trees[tree]; var nd: Dictionary = T[n]; var r := rank(n); var lv := int(nd.get("lv", 1)) + int(nd.get("step", 0)) * r
	if r >= int(nd.get("ranks", 1)): return "Mastered"
	if nd.get("no", "") != "" and rank(nd.no) > 0: return "Shut off by %s" % T[nd.no].name
	if nd.has("path") and hero().path != int(nd.path) - 1: return "Needs the Path of %s" % cls().paths[int(nd.path) - 1].name
	if nd.req != "" and rank(nd.req) < 1: return "Needs %s first" % T[nd.req].name
	if hero().level < lv: return "Opens at level %d" % lv
	return "" if points() > 0 else "No points left"
func learn(tree: String, n: String) -> bool:
	if why_not(tree, n) != "": return false
	hero().nodes[n] = rank(n) + 1
	if Db.t.trees[tree][n].has("style") and hero().get("stance", -1) < 0: hero().stance = int(n[1])
	save(); return true
func swap(tree: String, n: String) -> bool: ## trade one side of a fork for the other, and whatever was built on it
	var T: Dictionary = Db.t.trees[tree]; var o: String = T[n].no; if rank(o) < 1 or not pay(SWAP): return false
	var N: Dictionary = hero().nodes; N.erase(o); N[n] = 1
	for d in T: if T[d].req == o and N.has(d): N.erase(d); for e in T: if T[e].req == n and T[e].get("what", "") == "deep": N[e] = 1
	save(); return true
const SWAP := {"gold": 25}
func respec_cost() -> Dictionary: return {"gold": 20 + 3 * spent(), "herbs": 3}
func respec() -> bool:
	if hero().nodes.is_empty() or not pay(respec_cost()): return false
	hero().nodes = {}; hero().path = -1; hero().stance = -1; save(); return true
func unlock_lore(src: String, boss := "") -> String:
	var ks: Array = Db.t.lore.keys().filter(func(k): return not s.codex.has(k) and Db.t.lore[k].src == src and (boss == "" or Db.t.lore[k].get("boss", boss) == boss)); if ks.is_empty(): return ""
	var k: String = ks[rng.randi() % ks.size()] if src != "relic" else ks[rng.randi() % mini(4, ks.size())]; s.codex[k] = int(s.town.day); return k
func equip_ok() -> bool: return hero().equip.has("weapon") and stats().power > 0
