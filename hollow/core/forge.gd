class_name Forge
extends RefCounted
## v1.0.2 depth: Osric's deeper forge work. Rules only (the panel is ui/forge_ui.gd).
##  - Reforge one affix: pay, Osric offers three rerolls of that one line, keep one (or the old line). The offer is
##    stored on the item (`forge_offer`) so a paid reroll survives closing the panel or quitting.
##  - Sockets: knock a socket into a weapon or armour piece (two-handers and chests take two, everything else one).
##  - Relic shards (data/shards.json): small drops kept in the bag (kind "shard"), set into a socket for a
##    build-defining bonus (Items.all_mods reads them); pry one out again for a fee.
## Costs scale with item level and with how often an item has been worked, so this is a mid-to-late sink.
## Item fields (all optional, old saves need nothing): sockets:int, shards:Array[String ("" = empty)], rf:int, forge_offer.

const SHARDS_PATH := "res://data/shards.json"
const MIN_TIER := 2   # forge tier for affix reforging and sockets (tier I keeps the old crafts)
static var _defs := {}

# ------------------------------------------------------------------ shard data
static func defs() -> Dictionary:
	if _defs.is_empty():
		var f = FileAccess.open(SHARDS_PATH, FileAccess.READ)
		if f:
			var js = JSON.parse_string(f.get_as_text())
			if js is Dictionary:
				for k in js:
					if not str(k).begins_with("_"): _defs[k] = js[k]
	return _defs

static func shard_def(id: String) -> Dictionary:
	return defs().get(id, {})

static func shard_color(id: String) -> Color:
	return Color.html(str(shard_def(id).get("color", "#c9a45a")))

static func make_shard(id: String) -> Dictionary:
	var d := shard_def(id)
	return {"uid": Items.new_uid(), "kind": "shard", "id": id, "name": str(d.get("name", id)), "rarity": "magic", "ilvl": 1, "value": 60}

## A weighted random shard that can drop on a road of this tier.
static func random_shard(rng: RandomNumberGenerator, tier: int = 99) -> Dictionary:
	var pool: Array = []
	var total := 0.0
	for k in defs():
		if int(defs()[k].get("tier", 1)) <= tier:
			pool.append(k); total += float(defs()[k].get("w", 5))
	if pool.is_empty(): return {}
	var r := rng.randf() * total
	for k in pool:
		r -= float(defs()[k].get("w", 5))
		if r <= 0.0: return make_shard(k)
	return make_shard(pool[0])

static func is_shard(it) -> bool:
	return typeof(it) == TYPE_DICTIONARY and str(it.get("kind", "")) == "shard"

## Stat mods of the shards set in this item (Items.all_mods appends them).
static func shard_mods(it: Dictionary) -> Array:
	var out: Array = []
	for sid in it.get("shards", []):
		if str(sid) == "": continue
		for m in shard_def(str(sid)).get("mods", []):
			out.append([m[0], m[1], float(m[2])])
	return out

static func shard_text(id: String) -> String:
	var d := shard_def(id)
	return "[color=#%s]%s[/color]: %s" % [shard_color(id).to_html(false), d.get("name", id), d.get("desc", "")]

# ------------------------------------------------------------------ sockets
static func max_sockets(it: Dictionary) -> int:
	if not Items.is_gear(it): return 0
	match str(it.get("slot", "")):
		"weapon": return 2 if int(it.get("hands", 1)) == 2 else 1
		"chest": return 2
		"offhand", "head", "hands", "feet", "amulet", "ring", "ring1", "ring2": return 1
	return 0

static func sockets(it: Dictionary) -> int:
	return int(it.get("sockets", 0))

static func socket_cost(it: Dictionary) -> Dictionary:
	var lv: int = int(it.get("ilvl", 1))
	if sockets(it) == 0:
		return {"iron": 14 + lv / 3, "salt": 3, "silver": 150 + lv * 5}
	return {"iron": 30 + lv / 2, "residue": 4, "ichor": 3, "silver": 420 + lv * 10}

## "" when a socket can be added, else the reason.
static func can_socket(it: Dictionary) -> String:
	if Game.btier("forge") < MIN_TIER: return "Needs the Forge at tier II."
	if max_sockets(it) == 0: return "This cannot take a socket."
	if sockets(it) >= max_sockets(it): return "No room for another socket."
	return ""

static func add_socket(it: Dictionary) -> String:
	var why := can_socket(it)
	if why != "": return why
	if not Game.spend(socket_cost(it)): return "Cannot afford."
	it["sockets"] = sockets(it) + 1
	var arr: Array = it.get("shards", [])
	while arr.size() < int(it.sockets): arr.append("")
	it["shards"] = arr
	Items.finalize(it)   # worth more now
	return ""

static func free_socket(it: Dictionary) -> int:
	var arr: Array = it.get("shards", [])
	for i in sockets(it):
		if i >= arr.size() or str(arr[i]) == "": return i
	return -1

## Set a shard (bag item) into the first free socket. Setting is cheap; prying it out again is not.
const SET_COST := {"silver": 20}
static func set_shard(it: Dictionary, shard: Dictionary) -> String:
	if not is_shard(shard): return "That is not a shard."
	var i := free_socket(it)
	if i < 0: return "No empty socket."
	if not Game.spend(SET_COST): return "Cannot afford."
	var arr: Array = it.get("shards", [])
	while arr.size() < sockets(it): arr.append("")
	arr[i] = str(shard.id)
	it["shards"] = arr
	Game.remove_item(shard)
	_refresh()
	return ""

static func pry_cost(it: Dictionary) -> Dictionary:
	return {"silver": 60 + int(it.get("ilvl", 1)) * 2, "salt": 1}

## Pry the shard at `i` back into the bag (needs a free bag slot).
static func pry_shard(it: Dictionary, i: int) -> String:
	var arr: Array = it.get("shards", [])
	if i < 0 or i >= arr.size() or str(arr[i]) == "": return "Nothing set there."
	if Game.bag().size() >= Game.bag_cap(): return "Bag is full."
	if not Game.spend(pry_cost(it)): return "Cannot afford."
	var sid := str(arr[i])
	arr[i] = ""
	Game.add_item(make_shard(sid), false)
	_refresh()
	return ""

# ------------------------------------------------------------------ reforge one affix
static func can_reforge(it: Dictionary) -> String:
	if Game.btier("forge") < MIN_TIER: return "Needs the Forge at tier II."
	if not Items.is_gear(it) or not (str(it.get("rarity", "")) in ["magic", "rare"]): return "Only magic and rare items have lines to rework."
	if it.get("mods", []).is_empty(): return "No affixes to rework."
	return ""

## Each rework of the same item costs half again as much (it.rf counts them).
static func reforge_cost(it: Dictionary) -> Dictionary:
	var lv: int = int(it.get("ilvl", 1))
	var k := 1.0 + 0.5 * float(int(it.get("rf", 0)))
	return {"residue": int(ceil((2 + lv / 20) * k)), "ichor": int(ceil(1 * k)), "silver": int((60 + lv * 3) * k)}

## Pay and roll three replacements for affix `idx`; they wait on the item until one is taken.
static func reforge_affix(it: Dictionary, idx: int, rng: RandomNumberGenerator) -> String:
	var why := can_reforge(it)
	if why != "": return why
	if idx < 0 or idx >= it.mods.size(): return "No such line."
	if it.has("forge_offer"): return "Choose from the offer first."
	if not Game.spend(reforge_cost(it)): return "Cannot afford."
	it["forge_offer"] = {"idx": idx, "opts": roll_options(it, idx, rng)}
	it["rf"] = int(it.get("rf", 0)) + 1
	return ""

## Three distinct affixes of the same kind (prefix / suffix) that the item could carry in place of line `idx`.
static func roll_options(it: Dictionary, idx: int, rng: RandomNumberGenerator) -> Array:
	var old: Dictionary = it.mods[idx]
	var probe := it.duplicate()
	var rest: Array = it.mods.duplicate(); rest.remove_at(idx)
	probe["mods"] = rest
	var cand: Array = Items.eligible_affixes(probe, str(old.t))
	cand = cand.filter(func(a): return a.id != old.aff)
	var out: Array = []
	var guard := 0
	while out.size() < 3 and not cand.is_empty() and guard < 40:
		guard += 1
		var total := 0.0
		for a in cand: total += float(a.w)
		var r := rng.randf() * total
		var pick: Dictionary = cand[0]
		for a in cand:
			r -= float(a.w)
			if r <= 0.0: pick = a; break
		out.append(Items.roll_affix(it, pick, rng))
		cand.erase(pick)
	# an item whose pool is nearly empty still gets three: fresh rolls of its old line
	var def := {}
	for d in Data.items.affixes:
		if d.id == old.aff: def = d
	while out.size() < 3 and not def.is_empty():
		out.append(Items.roll_affix(it, def, rng))
	return out

## Take option `k` of the waiting offer (-1 keeps the old line). Returns false when there is no offer.
static func take_offer(it: Dictionary, k: int) -> bool:
	var off = it.get("forge_offer")
	if typeof(off) != TYPE_DICTIONARY: return false
	var idx := int(off.get("idx", -1))
	var opts: Array = off.get("opts", [])
	if k >= 0 and k < opts.size() and idx >= 0 and idx < it.mods.size():
		var nm: Dictionary = opts[k].duplicate(true)
		it.mods[idx] = nm
		if str(it.get("rarity", "")) == "magic" and it.has("basename"): it.name = it.basename
		Items.finalize(it)
	it.erase("forge_offer")
	_refresh()
	return true

static func _refresh() -> void:
	if Game.player and is_instance_valid(Game.player) and Game.player.has_method("recalc"): Game.player.recalc()
	Game.bag_changed.emit()

# ------------------------------------------------------------------ on the road: shard drops, the salt line
## Called once per road (from Wayside.populate): shards drop from elites and bosses; the salt-line shard works.
static func road_begin(d: Node) -> void:
	var w := RoadWatch.new(); w.name = "ForgeWatch"; w.dun = d
	d.add_child(w)

## Chance a slain foe drops a shard: rare from the rank and file, likelier from elites, often from bosses.
static func drop_chance(e: Node, tier: int) -> float:
	if e.get("is_boss"): return 0.35 + 0.05 * mini(tier, 6)
	if "elite" in e.get("tags"): return 0.05 + 0.01 * mini(tier, 6)
	return 0.003 + 0.0006 * mini(tier, 6)

class RoadWatch extends Node:
	var dun: Node
	var rng := RandomNumberGenerator.new()
	var _rolling := false
	var _roll_from := Vector3.ZERO
	var lines: Array = []   # {a, b, t, mi}
	var _tick := 0.0

	func _ready() -> void:
		rng.seed = int(Game.run.get("road", {}).get("seed", 1)) ^ 0x5A17
		dun.child_entered_tree.connect(_on_child)
		for c in dun.get_children(): _on_child(c)

	func _on_child(n: Node) -> void:
		if n is Actor and str(n.get("team")) == "enemy" and not n.died.is_connected(_on_died):
			n.died.connect(_on_died)

	func _on_died(e) -> void:
		if Game.run.is_empty() or not is_instance_valid(e) or str(e.get("team")) != "enemy": return
		var tier := int(Game.run.get("road", {}).get("tier", 1))
		if rng.randf() < Forge.drop_chance(e, tier):
			var s := Forge.random_shard(rng, tier)
			if not s.is_empty(): Loot.drop(e.global_position, "item", s)

	func _physics_process(dt: float) -> void:
		var p = Game.player
		if p == null or not is_instance_valid(p) or not p.alive: return
		if p.stats.flag("salt_line"):
			var rolling: bool = float(p.dodge_t) > 0.0
			if rolling and not _rolling: _roll_from = p.global_position
			elif not rolling and _rolling: _lay(_roll_from, p.global_position, p)
			_rolling = rolling
		if lines.is_empty(): return
		_tick += dt
		var hit := _tick >= 0.25
		if hit: _tick = 0.0
		for ln in lines:
			ln.t -= dt
			if hit and ln.t > 0.0: _burn(ln, p)
			if ln.t <= 0.6 and is_instance_valid(ln.mi): ln.mi.scale.y = maxf(0.01, ln.t / 0.6)
		for ln in lines.filter(func(x): return x.t <= 0.0):
			if is_instance_valid(ln.mi): ln.mi.queue_free()
		lines = lines.filter(func(x): return x.t > 0.0)

	func _lay(a: Vector3, b: Vector3, p) -> void:
		if a.distance_to(b) < 0.5: b = a + Vector3(-sin(p.yaw), 0, -cos(p.yaw)) * 2.5
		var mid := (a + b) * 0.5
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new(); bx.size = Vector3(0.38, 0.05, a.distance_to(b) + 0.6)
		mi.mesh = bx
		mi.material_override = Models.mat(Color(0.95, 0.93, 0.86), 0.9, 0.9)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dun.add_child(mi)
		mi.global_position = Vector3(mid.x, 0.04, mid.z)
		var d := b - a
		mi.rotation.y = atan2(d.x, d.z)
		lines.append({"a": a, "b": b, "t": 5.0, "mi": mi})
		while lines.size() > 4:
			var old = lines.pop_front()
			if is_instance_valid(old.mi): old.mi.queue_free()

	func _burn(ln: Dictionary, p) -> void:
		var a: Vector3 = ln.a; var b: Vector3 = ln.b
		var tm = {"dmg": {"holy": 9.0 * Data.dmg_scale(int(p.level))}, "status": {"chill": [1.0, 1.5]}, "tags": ["spell", "holy", "aoe"], "skill": "", "stun": 0.0, "cull": 0.0, "crit_bonus": 0.0, "src": p, "leech": 0.0}
		for f in Skills.foes_in_radius(p, (a + b) * 0.5, a.distance_to(b) * 0.5 + 1.0):
			var q: Vector3 = f.global_position
			var ab := Vector2(b.x - a.x, b.z - a.z); var aq := Vector2(q.x - a.x, q.z - a.z)
			var t := clampf(aq.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			if (aq - ab * t).length() <= 0.9 + float(f.radius) * 0.5:
				Skills.deliver(p, tm, f, 0.0)
