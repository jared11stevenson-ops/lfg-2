class_name Items
extends RefCounted
## Item generation, affix rolling, descriptions and crafting operations. Items are plain Dictionaries.

static var _uid := 0

static func rarity_color(r: String) -> Color:
	return Color.html(Data.items.rarity[r].color)

static func new_uid() -> String:
	_uid += 1
	return "i%d_%d" % [Time.get_ticks_msec(), _uid]

static func ilvl_scale(ilvl: int) -> float:
	return 0.3 + 0.7 * minf(1.0, float(ilvl) / 60.0)

static func is_gear(it: Dictionary) -> bool:
	return it.get("kind", "gear") == "gear"

# ---------------------------------------------------------------- base creation
static func make_base(base_id: String, ilvl: int, rng: RandomNumberGenerator) -> Dictionary:
	var b: Dictionary
	var it = {"uid": new_uid(), "kind": "gear", "rarity": "normal", "ilvl": ilvl, "mods": [], "q": 0}
	if base_id.contains(":"):
		var p = base_id.split(":")
		return make_armor(p[0], p[1], ilvl, rng)
	if base_id == "amulet" or base_id == "ring":
		var pool = []
		for k in Data.items.bases:
			if Data.items.bases[k].slot == base_id:
				pool.append(k)
		base_id = pool[rng.randi() % pool.size()]
	b = Data.items.bases[base_id]
	it.base = base_id
	it.slot = b.slot
	it.name = b.name
	it.wtype = b.get("wtype", "")
	it.vis = b.vis
	it.tags = b.get("tags", [])
	it.implicit = (b.get("implicit", []) as Array).duplicate(true)
	var s = 1.0 + float(ilvl) * 0.115
	if b.slot == "weapon":
		it.dmg = [roundf(b.dmg[0] * s), roundf(b.dmg[1] * s)]
		it.aps = b.aps
		it.range = b.range
		it.hands = b.hands
	elif b.slot == "offhand":
		it.armor = roundi(b.armor * (1.0 + float(ilvl) * 0.1))
	else:
		# jewellery implicits scale a little with ilvl
		for m in it.implicit:
			m[2] = roundf(m[2] * (0.8 + ilvl * 0.025) * 10.0) / 10.0
	return it

static func make_armor(slot: String, fam: String, ilvl: int, rng: RandomNumberGenerator) -> Dictionary:
	var A: Dictionary = Data.items.armor
	var f: Dictionary = A.families[fam]
	var tier = clampi(int(ilvl / 8), 0, A.prefixes.size() - 1)
	var it = {"uid": new_uid(), "kind": "gear", "rarity": "normal", "ilvl": ilvl, "mods": [], "q": 0}
	it.base = "%s:%s" % [slot, fam]
	it.slot = slot
	it.name = "%s %s" % [A.prefixes[tier], f.names[slot]]
	it.fam = fam
	it.vis = "armor_" + slot
	it.tags = ["armor", fam]
	it.color = f.color
	it.armor = roundi(f.armor * A.slotmult[slot] * (1.0 + float(ilvl) * 0.1) * 3.0)
	it.implicit = (f.implicit as Array).duplicate(true)
	return it

# ---------------------------------------------------------------- affixes
static func slot_group(it: Dictionary) -> Array:
	var s: String = it.slot
	var g = ["all"]
	match s:
		"weapon": g.append("weapon")
		"offhand": g.append("offhand")
		"head", "chest", "hands", "feet": g.append_array(["armor", s])
		"amulet", "ring1", "ring2", "ring": g.append("jewel")
	return g

static func eligible_affixes(it: Dictionary, t: String) -> Array:
	var grp = slot_group(it)
	var used = []
	for m in it.mods:
		used.append(m.get("aff", ""))
	var out = []
	for a in Data.items.affixes:
		if a.t != t or a.id in used:
			continue
		if a.get("minlvl", 0) > it.ilvl:
			continue
		var ok = false
		for sg in a.slots:
			if sg in grp:
				ok = true
		if ok:
			out.append(a)
	return out

static func roll_affix(it: Dictionary, a: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var sc = ilvl_scale(it.ilvl)
	var vals = []
	var roll = rng.randf()
	for m in a.mods:
		var lo: float = m[2]
		var hi: float = m[3]
		var top: float = lerpf(lo, hi, sc)
		var v: float = lerpf(lo, top, roll)
		if hi >= 3.0:
			v = roundf(v)
		else:
			v = roundf(v * 10.0) / 10.0
		vals.append([m[0], m[1], v])
	var tier: int = clampi(5 - int(roll * 5.0), 1, 5)
	return {"aff": a.id, "t": a.t, "n": a.n, "mods": vals, "tier": tier, "roll": roll}

static func add_random_affix(it: Dictionary, rng: RandomNumberGenerator, t: String = "") -> bool:
	var np = 0
	var ns = 0
	for m in it.mods:
		if m.t == "p": np += 1
		else: ns += 1
	var cand: Array = []
	if t == "":
		if np < 3 and (rng.randf() < 0.5 or ns >= 3):
			t = "p"
		elif ns < 3:
			t = "s"
		else:
			return false
	if (t == "p" and np >= 3) or (t == "s" and ns >= 3):
		return false
	cand = eligible_affixes(it, t)
	if cand.is_empty():
		return false
	var total = 0.0
	for a in cand: total += a.w
	var r = rng.randf() * total
	for a in cand:
		r -= a.w
		if r <= 0.0:
			it.mods.append(roll_affix(it, a, rng))
			return true
	it.mods.append(roll_affix(it, cand[0], rng))
	return true

static func roll_rarity(rng: RandomNumberGenerator, bonus: float, mf: float) -> String:
	var r = rng.randf()
	var luck = 1.0 + bonus + mf / 100.0
	if r < 0.012 * luck: return "unique"
	if r < 0.012 * luck + 0.16 * luck: return "rare"
	if r < 0.012 * luck + 0.16 * luck + 0.38 * luck: return "magic"
	return "normal"

static func generate(ilvl: int, rng: RandomNumberGenerator, rarity: String = "", mf: float = 0.0, slot_hint: String = "") -> Dictionary:
	if rarity == "":
		rarity = roll_rarity(rng, 0.0, mf)
	if rarity == "unique":
		var u = random_unique(ilvl, rng)
		if not u.is_empty():
			return u
		rarity = "rare"
	var base_id = _random_base_id(ilvl, rng, slot_hint)
	var it = make_base(base_id, ilvl, rng)
	it.rarity = rarity
	var n_aff = 0
	match rarity:
		"magic": n_aff = rng.randi_range(1, 2)
		"rare": n_aff = rng.randi_range(4, 6)
	for i in n_aff:
		add_random_affix(it, rng)
	finalize(it)
	return it

static func _random_base_id(ilvl: int, rng: RandomNumberGenerator, slot_hint: String = "") -> String:
	var slots = ["weapon", "weapon", "offhand", "head", "chest", "hands", "feet", "amulet", "ring"]
	var s: String = slot_hint if slot_hint != "" else slots[rng.randi() % slots.size()]
	if s == "ring1" or s == "ring2": s = "ring"
	if s in ["head", "chest", "hands", "feet"]:
		var fams = ["cloth", "hide", "mail", "plate"]
		return "%s:%s" % [s, fams[rng.randi() % 4]]
	if s == "amulet" or s == "ring":
		return s
	var pool = []
	for k in Data.items.bases:
		var b: Dictionary = Data.items.bases[k]
		if b.slot == s and b.get("minlvl", 0) <= ilvl + 4:
			pool.append(k)
	# smart loot: weapons lean toward what the character can actually use (ranged kits need ranged
	# weapons, of which there are only two early bases), so upgrades arrive in the first hour
	if s == "weapon" and rng.randf() < 0.55:
		var cur = _wielded_tags()
		if not cur.is_empty():
			var fit = pool.filter(func(k): return ("ranged" in Data.items.bases[k].get("tags", [])) == ("ranged" in cur))
			if not fit.is_empty(): pool = fit
	return pool[rng.randi() % pool.size()]

static func _wielded_tags() -> Array:
	if Game.profile.is_empty() or Game.profile.get("char", {}).is_empty(): return []
	var w = Game.profile.char.get("equip", {}).get("weapon")
	if w == null:
		var cl = Data.classes.get(Game.profile.char.get("class", ""), {})
		return Data.items.bases.get(cl.get("weapon", ""), {}).get("tags", [])
	return w.get("tags", [])

static func random_unique(ilvl: int, rng: RandomNumberGenerator, only_from: Array = []) -> Dictionary:
	var pool: Array = []
	for k in Data.items.uniques:
		var u: Dictionary = Data.items.uniques[k]
		if u.get("hide", false): continue
		if not only_from.is_empty() and not (k in only_from): continue
		if only_from.is_empty() and u.lvl > ilvl + 6: continue
		pool.append(k)
	if pool.is_empty():
		return {}
	return make_unique(pool[rng.randi() % pool.size()], maxi(ilvl, 1), rng)

static func make_unique(uid: String, ilvl: int, rng: RandomNumberGenerator) -> Dictionary:
	var u: Dictionary = Data.items.uniques[uid]
	var it = make_base(u.base, maxi(ilvl, u.lvl), rng)
	it.rarity = "unique"
	it.unique = uid
	it.name = u.name
	it.uniq_mods = (u.mods as Array).duplicate(true)
	# unique values scale with ilvl (80%-120% around designed value)
	var sc = 0.85 + 0.3 * minf(1.0, float(it.ilvl) / 40.0)
	for m in it.uniq_mods:
		if m[1] != "flag":
			m[2] = roundf(m[2] * sc * (0.9 + rng.randf() * 0.2) * 10.0) / 10.0
	it.fx = (u.get("fx", []) as Array).duplicate()
	if u.has("vis"): it.vis = u.vis   # v0.6 relic meshes wp_<vis> / oh_<vis>
	it.flavor = u.get("flavor", "")
	it.fxdesc = u.get("desc", "")
	finalize(it)
	return it

static func make_set_piece(pid: String, rng: RandomNumberGenerator) -> Dictionary:
	var p: Dictionary = Data.items.set_pieces[pid]
	var it = make_armor(p.slot, p.fam, p.lvl, rng)
	it.rarity = "set"
	it.name = p.name
	it.set = p.set
	it.set_piece = pid
	it.uniq_mods = (p.mods as Array).duplicate(true)
	finalize(it)
	return it

## Derive display name for magic/rare items and compute all mod arrays.
static func finalize(it: Dictionary) -> void:
	if it.rarity == "magic" and not it.mods.is_empty():
		var pre = ""
		var suf = ""
		for m in it.mods:
			if m.t == "p" and pre == "": pre = m.n
			elif m.t == "s" and suf == "": suf = m.n
		var base_name: String = it.get("basename", it.name)
		it["basename"] = base_name
		it.name = ("%s " % pre if pre != "" else "") + base_name + (" %s" % suf if suf != "" else "")
	elif it.rarity == "rare" and not it.has("rname"):
		var A = ["Gloom", "Grave", "Dread", "Cinder", "Hollow", "Vigil", "Mourn", "Rook", "Briar", "Ash", "Wick", "Tally", "Sorrow", "Wren", "Bane"]
		var B = ["clasp", "mark", "bite", "grasp", "song", "vow", "root", "knell", "thorn", "hymn", "veil", "oath", "brand"]
		var h = absi(hash(it.uid))
		it.rname = "%s%s" % [A[h % A.size()], B[(h / 7) % B.size()]]
		it["basename"] = it.name
		it.name = it.rname.capitalize() + " " + it.basename
	it.value = item_value(it)

static func item_value(it: Dictionary) -> int:
	var mult = {"normal": 1, "magic": 3, "rare": 10, "unique": 60, "set": 40}[it.rarity]
	return int((5 + it.ilvl * 2) * mult)

# ---------------------------------------------------------------- mod aggregation
static func all_mods(it: Dictionary) -> Array:
	var out: Array = []
	out.append_array(it.get("implicit", []))
	for m in it.get("mods", []):
		out.append_array(m.mods)
	out.append_array(it.get("uniq_mods", []))
	if it.has("shards"): out.append_array(Forge.shard_mods(it))   # v1.0.2 depth: relic shards set in sockets
	if it.get("armor", 0) > 0:
		var q = 1.0 + float(it.get("q", 0)) / 100.0
		out.append(["armor", "add", it.armor * q])
	return out

static func mod_text(m: Array) -> String:
	var s: String = m[0]
	var k: String = m[1]
	var v: float = m[2]
	var vs = ("%d" % v) if absf(v - roundf(v)) < 0.01 else ("%.1f" % v)
	if k == "flag":
		return s.trim_prefix("flag.").capitalize()
	var names = {
		"life": "Maximum Life", "spirit": "Maximum Spirit", "armor": "Armor", "might": "Might", "grace": "Grace", "faith": "Faith",
		"res.fire": "Fire Resistance", "res.light": "Lightning Resistance", "res.holy": "Holy Resistance", "res.void": "Void Resistance",
		"regen.life": "Life Regeneration per second", "regen.spirit": "Spirit Regeneration per second",
		"move": "Movement Speed", "aspd": "Attack and Cast Speed", "crit.chance": "Critical Chance", "crit.mult": "Critical Damage",
		"leech": "of Damage Leeched as Life", "onkill.life": "Life per Kill", "onkill.spirit": "Spirit per Kill",
		"block": "Block Chance", "thorns": "Thorns Damage", "mf": "Loot Rarity", "area": "Area of Effect", "cdr": "Cooldown Recovery",
		"proj": "Projectiles", "pierce": "Projectile Pierce", "chain": "Chains", "light": "Light Radius", "stun": "Stun Buildup", "stun.res": "Stun Resistance",
		"chance.bleed": "Chance to Bleed", "chance.burn": "Chance to Ignite", "chance.shock": "Chance to Shock", "chance.poison": "Chance to Poison",
		"chance.wither": "Chance to Wither", "chance.bind": "Chance to Bind", "chance.chill": "Chance to Chill",
		"flat.phys": "Added Physical Damage", "flat.fire": "Added Fire Damage", "flat.light": "Added Lightning Damage", "flat.holy": "Added Holy Damage", "flat.void": "Added Void Damage",
		"dmg": "Damage", "dmg.melee": "Melee Damage", "dmg.proj": "Projectile Damage", "dmg.spell": "Spell Damage", "dmg.attack": "Attack Damage", "dmg.aoe": "Area Damage",
		"dmg.fire": "Fire Damage", "dmg.light": "Lightning Damage", "dmg.holy": "Holy Damage", "dmg.void": "Void Damage", "dmg.phys": "Physical Damage",
		"dmg.dot": "Damage over Time", "dmg.firearm": "Firearm Damage", "dmg.slam": "Slam Damage", "dmg.grapple": "Grapple Damage", "dmg.trap": "Trap Damage", "dmg.taken": "Damage Taken"
	}
	var nm: String = names.get(s, s)
	var pct = ["move", "aspd", "crit.chance", "crit.mult", "leech", "block", "mf", "area", "cdr", "stun", "stun.res", "chance.bleed", "chance.burn", "chance.shock", "chance.poison", "chance.wither", "chance.bind", "chance.chill", "res.fire", "res.light", "res.holy", "res.void"]
	match k:
		"add":
			if s in pct or s.begins_with("res.") or s.begins_with("chance."):
				return "%s%s%% %s" % ["+" if v >= 0 else "", vs, nm]
			return "%s%s %s" % ["+" if v >= 0 else "", vs, nm]
		"inc":
			return "%s%s%% %s" % ["+" if v >= 0 else "", vs, nm]
		"more":
			return "%s%% %s Damage" % [vs, "more" if v >= 0 else "less"] if s.begins_with("dmg") else "%s%% %s %s" % [vs, "more" if v >= 0 else "less", nm]
	return nm

static func tooltip(it: Dictionary) -> String:
	var lines: Array[String] = []
	if it.get("kind", "gear") != "gear":
		return it.get("name", "?")
	lines.append("[b][color=#%s]%s[/color][/b]" % [rarity_color(it.rarity).to_html(false), it.name])
	var sub: String = "%s  ·  ilvl %d" % [Data.SLOT_NAMES.get(it.slot, it.slot).to_upper() if it.slot != "ring" else "RING", it.ilvl]
	if it.has("set"): sub += "  ·  Set: " + Data.items.sets[it.set].name
	lines.append("[color=#888]%s[/color]" % sub)
	if it.has("dmg"):
		var q = 1.0 + float(it.get("q", 0)) / 100.0
		lines.append("Damage %d-%d   %.2f attacks/s   Range %.1f" % [it.dmg[0] * q, it.dmg[1] * q, it.aps, it.range])
	if it.get("armor", 0) > 0:
		lines.append("Armor %d" % (it.armor * (1.0 + float(it.get("q", 0)) / 100.0)))
	if it.get("q", 0) > 0:
		lines.append("[color=#8af]Quality +%d%%[/color]" % it.q)
	for m in it.get("implicit", []):
		lines.append("[color=#aaa]%s[/color]" % mod_text(m))
	if not it.get("implicit", []).is_empty():
		lines.append("[color=#444]────────[/color]")
	for m in it.get("uniq_mods", []):
		lines.append("[color=#ffb070]%s[/color]" % mod_text(m))
	for a in it.get("mods", []):
		for m in a.mods:
			var lock = " 🔒" if a.get("lock", false) else ""
			lines.append("[color=#9ab8ff]%s[/color]%s [color=#556]T%d[/color]" % [mod_text(m), lock, a.tier])
	if it.has("fxdesc") and it.fxdesc != "":
		lines.append("[color=#e8702a]%s[/color]" % it.fxdesc)
	for i in int(it.get("sockets", 0)):   # v1.0.2 depth: sockets and the shards set in them
		var sid: String = str(it.get("shards", [])[i]) if i < it.get("shards", []).size() else ""
		lines.append(("◆ " + Forge.shard_text(sid)) if sid != "" else "[color=#776]◇ Empty socket[/color]")
	if it.has("set"):
		var S: Dictionary = Data.items.sets[it.set]
		for n in S.bonus:
			lines.append("[color=#3ddc84](%s) %s[/color]" % [n, S.bonus[n].desc])
	if it.has("flavor") and it.flavor != "":
		lines.append("[i][color=#777]\"%s\"[/color][/i]" % it.flavor)
	lines.append("[color=#665]Worth %d silver[/color]" % it.get("value", 0))
	return "\n".join(lines)

static func dps(it: Dictionary) -> float:
	if not it.has("dmg"): return 0.0
	return (it.dmg[0] + it.dmg[1]) * 0.5 * it.aps

# ---------------------------------------------------------------- crafting
## Each returns {ok, msg}. Costs handled by caller (Game.spend).
static func craft_reforge(it: Dictionary, rng: RandomNumberGenerator, keep_locked: bool = false) -> void:
	if it.rarity == "unique" or it.rarity == "set": return
	var kept = []
	if keep_locked:
		for m in it.mods:
			if m.get("lock", false): kept.append(m)
	it.mods = kept
	if it.rarity == "normal": it.rarity = "magic"
	var n = 2 if it.rarity == "magic" else rng.randi_range(4, 6)
	if it.rarity == "magic" and rng.randf() < 0.3: it.rarity = "rare"; n = rng.randi_range(4, 6)
	while it.mods.size() < n:
		if not add_random_affix(it, rng): break
	it.erase("rname")
	if it.has("basename"): it.name = it.basename
	finalize(it)

static func craft_augment(it: Dictionary, rng: RandomNumberGenerator) -> bool:
	if it.rarity == "unique" or it.rarity == "set": return false
	if it.rarity == "normal":
		it.rarity = "magic"
	var cap = 2 if it.rarity == "magic" else 6
	if it.mods.size() >= cap:
		if it.rarity == "magic" and it.mods.size() >= 2:
			it.rarity = "rare"
			cap = 6
		else:
			return false
	var ok = add_random_affix(it, rng)
	if it.rarity == "rare":
		it.erase("rname")
		if it.has("basename"): it.name = it.basename
	finalize(it)
	return ok

static func craft_divine(it: Dictionary, rng: RandomNumberGenerator) -> void:
	for a in it.mods:
		var def = {}
		for d in Data.items.affixes:
			if d.id == a.aff: def = d
		if def.is_empty(): continue
		var nr = roll_affix(it, def, rng)
		if not a.get("lock", false):
			a.mods = nr.mods
			a.tier = nr.tier
			a.roll = nr.roll
	if not it.has("uniq_mods"): return
	for m in it.uniq_mods:
		if m[1] != "flag":
			m[2] = roundf(m[2] * (0.9 + rng.randf() * 0.25) * 10.0) / 10.0

static func craft_temper(it: Dictionary) -> bool:
	if it.get("q", 0) >= 20: return false
	it.q = it.get("q", 0) + 5
	return true

static func salvage_yield(it: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var res = {"iron": 0, "cloth": 0, "salt": 0, "ichor": 0}
	var r: int = {"normal": 1, "magic": 2, "rare": 4, "unique": 8, "set": 6}[it.rarity]
	res.iron = r + rng.randi() % 3
	if it.slot in ["head", "chest", "hands", "feet"] and it.get("fam", "") == "cloth": res.cloth = r
	if rng.randf() < 0.3 * r: res.salt = 1 + r / 2
	if it.rarity in ["rare", "unique", "set"] and rng.randf() < 0.5: res.ichor = 1 + r / 4
	return res

# ---------------------------------------------------------------- non-gear items
static func make_verse(vid: String) -> Dictionary:
	var v: Dictionary = Data.verses[vid]
	return {"uid": new_uid(), "kind": "verse", "id": vid, "name": v.name, "rarity": "magic", "ilvl": 1, "value": 30}

static func random_verse(rng: RandomNumberGenerator) -> Dictionary:
	var ks: Array = Data.verses.keys()
	return make_verse(ks[rng.randi() % ks.size()])

static func make_tome(sid: String) -> Dictionary:
	return {"uid": new_uid(), "kind": "tome", "id": sid, "name": "Tome: " + Data.skills[sid].name, "rarity": "rare", "ilvl": 1, "value": 80}

static func random_tome(rng: RandomNumberGenerator, known: Array) -> Dictionary:
	var ks: Array = []
	for k in Data.skills:
		if not (k in known) and Data.skills[k].kind != "": ks.append(k)
	if ks.is_empty(): return {}
	return make_tome(ks[rng.randi() % ks.size()])

static func describe_other(it: Dictionary) -> String:
	match it.kind:
		"shard":   # v1.0.2 depth
			var sd: Dictionary = Forge.shard_def(str(it.get("id", "")))
			return "[b][color=#%s]%s[/color][/b]\n[color=#aaa]Relic shard. Set it into a socket at Osric's forge.[/color]\n%s\n[i][color=#777]%s[/color][/i]" % [Forge.shard_color(str(it.get("id", ""))).to_html(false), it.name, sd.get("desc", ""), sd.get("lore", "")]
		"verse":
			var v: Dictionary = Data.verses[it.id]
			return "[b][color=#7a9cff]%s[/color][/b]\n[color=#aaa]Support verse. Socket into a skill.[/color]\n%s\nWorks with: %s" % [it.name, v.desc, ", ".join(v.req)]
		"tome":
			var s: Dictionary = Data.skills[it.id]
			return "[b][color=#f2d04a]%s[/color][/b]\n[color=#aaa]Teaches a skill (consumed).[/color]\n%s\nTags: %s" % [it.name, s.desc, ", ".join(s.tags)]
	return it.get("name", "?")
