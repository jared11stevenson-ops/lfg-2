extends Node
## v1.0.2 depth rules test (headless):
##   godot --headless --path . -- --tool=res://tools/depth_test.gd
## Wayside encounters (data, every choice of every encounter resolves on a live road, needs, persistent visits /
## follow-ups / debts / carried marks, placement per tier, none on the first roads), the forge (sockets, shards in
## stats, set / pry, rework one line with a choice of three, costs that climb), save round trip and old-save
## migration, the encounter card and the forge tabs, and an economy probe. Prints DEPTH TEST OK or DEPTH TEST FAIL (n).
var main
var fails = 0

const FX_KEYS = ["silver", "silver_frac", "tithe", "mats", "life", "heal", "flasks", "dread", "item", "chest", "shard", "codex", "xp", "xp_lose",
	"bless", "curse", "carry", "fight", "rescue", "reveal", "forget_map", "visit", "follow", "debt", "pay_debt", "clear_debt"]
const KNOWN_FLAGS = ["salt_line", "dodge_blast", "harp_pulse", "seal_ward", "echo_kill", "last_stand", "aftershock", "pack_leader"]

func ok(cond: bool, what: String) -> void:
	if cond: print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.autotest = true   # never write the player's save
	await get_tree().process_frame
	_t_data()
	_t_shards_and_sockets()
	_t_rework()
	_t_roundtrip_and_migration()
	_t_counts()
	_t_economy()
	await _t_road()
	await _t_consequences()
	await _t_ui()
	print("DEPTH TEST %s" % ("OK" if fails == 0 else "FAIL (%d)" % fails))
	get_tree().quit()

func _fresh(cls: String = "nazarite") -> void:
	Game.new_profile()
	Game.new_character(cls, "QA", false)
	Game.run = {}

# ------------------------------------------------------------------ data
func _check_fx(where: String, fxs: Array) -> void:
	for fx in fxs:
		for k in fx:
			ok(k in FX_KEYS, "%s: fx %s known" % [where, k])
			match k:
				"bless": ok(not Wayside.blessing(str(fx[k])).is_empty(), "%s: blessing %s exists" % [where, fx[k]])
				"curse", "carry": ok(not Wayside.curse(str(fx[k])).is_empty(), "%s: curse %s exists" % [where, fx[k]])
				"visit": ok(not Wayside.visit_def(str(fx[k])).is_empty(), "%s: visit %s exists" % [where, fx[k]])
				"follow": ok(not Wayside.enc(str(fx[k].id)).is_empty(), "%s: follow-up %s exists" % [where, fx[k].id])
				"debt": ok(not Wayside.enc(str(fx[k].id)).is_empty(), "%s: debt encounter %s exists" % [where, fx[k].id])
				"mats":
					for m in fx[k]: ok(Data.items.materials.has(m), "%s: material %s" % [where, m])
				"rescue": _check_fx(where + " else", fx[k].get("else", []))
				"fight":
					var c = str(fx[k].get("creature", ""))
					if c != "": ok(Data.creatures.has(c), "%s: creature %s" % [where, c])

func _t_data() -> void:
	print("data")
	var pool = Wayside.pool_ids()
	ok(pool.size() >= 20, "20+ wayside encounters in the pool (%d)" % pool.size())
	var titles = {}
	for id in Wayside.data().encounters:
		var e = Wayside.enc(id)
		ok(str(e.get("title", "")) != "" and str(e.get("text", "")).length() > 60, "%s has a title and a scene" % id)
		titles[e.title] = true
		var chs: Array = e.get("choices", [])
		ok(chs.size() >= 2 and chs.size() <= 3, "%s offers 2-3 choices" % id)
		for ch in chs:
			ok(str(ch.get("label", "")) != "" and str(ch.get("hint", "")) != "", "%s / %s has a label and a trade-off hint" % [id, ch.get("label", "?")])
			ok(not (ch.get("outcomes", []) as Array).is_empty(), "%s / %s has outcomes" % [id, ch.label])
			for o in ch.get("outcomes", []):
				ok(str(o.get("text", "")) != "", "%s outcome text" % id)
				_check_fx(id, o.get("fx", []))
	ok(titles.size() == Wayside.data().encounters.size(), "titles are distinct")
	for vid in Wayside.data().visits:
		_check_fx("visit " + vid, Wayside.visit_def(vid).get("fx", []))
	var ds = Forge.defs()
	ok(ds.size() == 12, "12 shard kinds (%d)" % ds.size())
	for sid in ds:
		var d: Dictionary = ds[sid]
		ok(str(d.get("desc", "")) != "" and str(d.get("lore", "")) != "", "%s described" % sid)
		for m in d.mods:
			if m[1] == "flag": ok(str(m[0]).trim_prefix("flag.") in KNOWN_FLAGS, "%s flag %s is implemented" % [sid, m[0]])
			else: ok(Items.mod_text(m) != str(m[0]), "%s stat %s has a name" % [sid, m[0]])

# ------------------------------------------------------------------ forge: sockets and shards
func _t_shards_and_sockets() -> void:
	print("sockets and shards")
	_fresh()
	main.go_refuge()
	var p: Player = Game.player
	var w: Dictionary = Game.ch().equip.weapon
	ok(Forge.max_sockets(w) == (2 if int(w.get("hands", 1)) == 2 else 1), "weapon socket cap by hands")
	var chest = Items.make_armor("chest", "hide", 20, Game.rng)
	ok(Forge.max_sockets(chest) == 2 and Forge.max_sockets(Items.make_armor("feet", "hide", 20, Game.rng)) == 1, "chest takes two, boots one")
	ok(Forge.can_socket(w) != "", "tier I forge cannot cut sockets")
	Game.profile.buildings["forge"] = 2
	Game.profile.silver = 0
	ok(Forge.add_socket(w) == "Cannot afford." and Forge.sockets(w) == 0, "socket needs the price")
	Game.profile.silver = 5000; Game.profile.mats = {"timber": 99, "iron": 200, "ichor": 50, "salt": 50, "cloth": 50, "residue": 50}
	var c1 = Forge.socket_cost(w)
	ok(Forge.add_socket(w) == "" and Forge.sockets(w) == 1, "socket cut")
	if Forge.max_sockets(w) == 1: ok(Forge.add_socket(w) != "", "no second socket on a one-hander")
	Game.equip(chest, "chest")
	ok(Forge.add_socket(chest) == "", "chest socket 1")
	var c2 = Forge.socket_cost(chest)
	ok(int(c2.silver) > int(c1.silver) * 2 and c2.has("residue"), "second socket costs far more (%s)" % str(c2))
	ok(Forge.add_socket(chest) == "" and Forge.sockets(chest) == 2, "chest socket 2")
	ok(Forge.add_socket(chest) != "", "no third socket")
	# shards: drop weights by tier, set, stats, pry
	var r = RandomNumberGenerator.new(); r.seed = 7
	var seen = {}
	for i in 400: seen[Forge.random_shard(r, 1).id] = true
	ok(not seen.has("s_seal_chip") and not seen.has("s_mill_grit"), "tier-3 shards never drop on tier 1 roads")
	for i in 2000: seen[Forge.random_shard(r, 9).id] = true
	ok(seen.size() == 12, "every shard can drop deep in the woods (%d)" % seen.size())
	var salt = Forge.make_shard("s_lot_salt"); var knot = Forge.make_shard("s_wrestler")
	Game.add_item(salt, false); Game.add_item(knot, false)
	var bag0 = Game.bag().size()
	ok(Forge.set_shard(w, salt) == "", "shard set")
	ok(Game.bag().size() == bag0 - 1 and str(w.shards[0]) == "s_lot_salt", "shard left the bag for the socket")
	p.recalc()
	ok(p.stats.flag("salt_line") and p.stats.a("res.holy") >= 10.0, "socketed shard's flag and stat reach the player")
	ok(Items.tooltip(w).contains("Lot's Salt"), "tooltip names the set shard")
	ok(Forge.set_shard(w, knot) == "No empty socket.", "a full item refuses another shard")
	ok(Forge.set_shard(chest, knot) == "", "second shard into the chest")
	p.recalc()
	ok(p.stats.i("dmg.grapple") >= 40.0, "wrestler's knuckle adds grapple damage")
	var before_s = int(Game.profile.silver)
	ok(Forge.pry_shard(w, 0) == "" and str(w.shards[0]) == "" and Game.bag().filter(func(x): return Forge.is_shard(x) and x.id == "s_lot_salt").size() == 1, "prying returns the shard to the bag")
	ok(int(Game.profile.silver) < before_s, "prying costs")
	p.recalc()
	ok(not p.stats.flag("salt_line"), "pried shard no longer counts")
	ok(Items.describe_other(Forge.make_shard("s_harp_string")).contains("Harp"), "shard tooltip in the bag")
	# drop chances: bosses often, elites sometimes, the rank and file rarely
	ok(Forge.drop_chance(_fake(true, []), 3) > 0.4, "bosses drop shards often")
	ok(Forge.drop_chance(_fake(false, ["elite"]), 3) > 0.05 and Forge.drop_chance(_fake(false, []), 3) < 0.01, "elites sometimes, others rarely")
	main._clear_world()

class FakeFoe extends Node:
	var is_boss = false
	var tags: Array = []

func _fake(boss: bool, tags: Array) -> Node:
	var f = FakeFoe.new(); f.is_boss = boss; f.tags = tags
	f.queue_free()
	return f

# ------------------------------------------------------------------ forge: rework one line
func _t_rework() -> void:
	print("rework a line")
	_fresh()
	Game.profile.buildings["forge"] = 2
	Game.profile.silver = 20000; Game.profile.mats = {"timber": 99, "iron": 200, "ichor": 200, "salt": 50, "cloth": 50, "residue": 200}
	var r = RandomNumberGenerator.new(); r.seed = 11
	var it = Items.generate(30, r, "rare", 0.0, "chest")
	Game.add_item(it, false)
	var cost0 = Forge.reforge_cost(it)
	var old: Dictionary = it.mods[1].duplicate(true)
	ok(Forge.reforge_affix(it, 1, r) == "", "rework paid")
	var off: Dictionary = it.forge_offer
	ok(off.opts.size() == 3, "three options offered")
	var ids = {}
	var fresh = 0
	for o in off.opts:
		if o.aff != old.aff: ids[o.aff] = true; fresh += 1
		ok(o.t == old.t, "option %s is the same kind of line (prefix / suffix)" % o.aff)
		var others = it.mods.filter(func(m): return m != it.mods[1]).map(func(m): return m.aff)
		ok(not (o.aff in others), "option %s does not duplicate another line" % o.aff)
	ok(ids.size() == fresh and fresh >= 1, "new options are distinct (%d new, the rest fresh rolls of the old line)" % fresh)
	ok(Forge.reforge_affix(it, 0, r) != "", "a second rework waits for the first choice")
	var pick: Dictionary = off.opts[2]
	ok(Forge.take_offer(it, 2) and it.mods[1].aff == pick.aff and not it.has("forge_offer"), "taking option 3 replaces the line")
	var cost1 = Forge.reforge_cost(it)
	ok(int(cost1.silver) > int(cost0.silver) and int(cost1.residue) >= int(cost0.residue), "the next rework costs more (%s -> %s)" % [cost0, cost1])
	var keep: Dictionary = it.mods[0].duplicate(true)
	Forge.reforge_affix(it, 0, r)
	ok(Forge.take_offer(it, -1) and it.mods[0].aff == keep.aff and it.mods[0].mods == keep.mods, "keeping the old line keeps it exactly")
	var uq = Items.random_unique(30, r)
	ok(Forge.can_reforge(uq) != "", "uniques have no lines to rework")
	var mg = Items.generate(10, r, "magic")
	if not mg.mods.is_empty():
		Forge.reforge_affix(mg, 0, r); Forge.take_offer(mg, 0)
		ok(str(mg.name).contains(str(mg.get("basename", "")).split(" ")[-1]), "magic item renamed after a rework (%s)" % mg.name)

# ------------------------------------------------------------------ saves
func _t_roundtrip_and_migration() -> void:
	print("save round trip + old saves")
	_fresh()
	Game.profile.buildings["forge"] = 2
	Game.profile.silver = 5000; Game.profile.mats = {"timber": 99, "iron": 200, "ichor": 50, "salt": 50, "cloth": 50, "residue": 50}
	var w: Dictionary = Game.ch().equip.weapon
	Forge.add_socket(w)
	var sh = Forge.make_shard("s_tallow_drop"); Game.add_item(sh, false); Forge.set_shard(w, sh)
	Game.add_item(Forge.make_shard("s_ferry_coin"), false)
	var r = RandomNumberGenerator.new(); r.seed = 3
	var rare = Items.generate(20, r, "rare"); Game.add_item(rare, false); Forge.reforge_affix(rare, 0, r)
	Wayside.st().pending.append({"kind": "debt", "id": "tithe_due", "in": 2, "silver": 99})
	Wayside.st().seen["fire_stranger"] = 2
	var js = JSON.stringify(Game.profile)
	Game.profile = JSON.parse_string(js)
	Game._normalise_ints()
	Wayside.ensure(Game.profile)
	var w2: Dictionary = Game.ch().equip.weapon
	ok(Forge.sockets(w2) == 1 and str(w2.shards[0]) == "s_tallow_drop", "sockets and set shards survive a save")
	ok(Items.all_mods(w2).any(func(m): return m[0] == "mf"), "set shard still counts after load")
	ok(Game.bag().any(func(x): return Forge.is_shard(x) and x.id == "s_ferry_coin"), "bagged shard survives a save")
	var r2 = Game.bag().filter(func(x): return x.has("forge_offer"))
	ok(r2.size() == 1 and r2[0].forge_offer.opts.size() == 3, "a paid rework offer survives a save")
	if r2.size() == 1: ok(Forge.take_offer(r2[0], 1), "and can be taken after loading")
	ok(Wayside.debt_owed() == 99 and typeof(Wayside.st().pending[0].in) == TYPE_INT and Wayside.st().seen.fire_stranger == 2, "wayside state survives a save, ints restored")
	# a v1.0.1 profile: no wayside key, items with no socket fields
	var old = {"version": 1, "char": {}, "stash": [], "mats": {"timber": 1.0, "iron": 2.0}, "silver": 10.0, "buildings": {"lodge": 1.0},
		"survivors": ["quartermaster"], "codex": [], "seals": [], "bosses": {}, "tier_max": 2.0, "cycle": 0.0, "road_seed": 99.0,
		"deaths": 0.0, "runs": 5.0, "meals": [], "graveyard": [], "ended": false, "total_kills": 0.0, "intro_seen": true}
	Game.profile = old
	Game._normalise_ints()
	Wayside.ensure(Game.profile)
	var s = Game.profile.get("wayside", {})
	ok(typeof(s) == TYPE_DICTIONARY and s.pending == [] and s.seen == {} and int(s.met) == 0, "old save gets empty wayside state")
	ok(Wayside.debt_owed() == 0 and Wayside.pending("visit").is_empty(), "old save owes nothing, expects nobody")
	var plain = Items.make_base("jawbone", 5, r)
	ok(Forge.sockets(plain) == 0 and Forge.shard_mods(plain).is_empty() and Items.all_mods(plain).size() >= 1, "old items read as socketless")

# ------------------------------------------------------------------ how many per road
func _t_counts() -> void:
	print("encounters per road")
	_fresh()
	var r = RandomNumberGenerator.new(); r.seed = 5
	var tot = {1: 0.0, 3: 0.0, 5: 0.0, 8: 0.0}
	for t in tot:
		for i in 200: tot[t] += Wayside.count_for(t, r)
		tot[t] /= 200.0
	ok(tot[1] == 1.0 and tot[3] > 1.2 and tot[3] < 1.8 and tot[5] == 2.0 and tot[8] > 2.2, "1 / 1-2 / 2 / 2-3 by tier (%s)" % str(tot))
	var p1 = Wayside.pick(r, 1, 3)
	ok(p1.size() == 3 and not p1.has("clerk_page") and not p1.has("own_tracks"), "tier 1 picks skip deeper encounters")
	ok(not Wayside.pick(r, 9, 25).has("wagon_open"), "follow-ups never come up at random")
	Wayside.st().seen["fire_stranger"] = 30
	var n = 0
	for i in 300:
		if "fire_stranger" in Wayside.pick(r, 5, 1): n += 1
	ok(n < 8, "an encounter met many times comes up less (%d/300)" % n)

# ------------------------------------------------------------------ economy probe
## Expected value of each encounter's choices at a tier (silver + mats as silver-equivalent), against the forge's
## prices and a road's typical take. Encounters may tilt a road, never replace it; the forge stays a sink.
func _t_economy() -> void:
	print("economy probe")
	var rows: Array = []
	var best_sum = 0.0; var all_sum = 0.0; var n_enc = 0
	for tier in [1, 3, 5]:
		best_sum = 0.0; all_sum = 0.0; n_enc = 0
		var r = RandomNumberGenerator.new(); r.seed = 100 + tier
		for id in Wayside.pool_ids():
			if int(Wayside.enc(id).get("tier", 1)) > tier: continue
			n_enc += 1
			var best = -1e9; var sum = 0.0
			var chs: Array = Wayside.enc(id).choices
			for ci in chs.size():
				var acc = 0.0
				for k in 12:
					_fresh()
					Game.profile.silver = 400; Game.profile.mats = {"timber": 10, "iron": 10, "ichor": 5, "salt": 10, "cloth": 5, "residue": 5}
					Game.run = {"road": {"tier": tier, "seed": 1}, "silver": 0, "mats": {}, "dread": 0.0}
					var s0 = int(Game.profile.silver); var m0 = 0
					for m in Game.profile.mats: m0 += int(Game.profile.mats[m])
					var res = Wayside.choose(id, ci, Vector3.ZERO, r)
					var m1 = 0
					for m in Game.profile.mats: m1 += int(Game.profile.mats[m])
					var bag_v = 0
					for it in Game.bag(): bag_v += 0 if it == Game.ch().equip.get("weapon") else (60 if Forge.is_shard(it) else int(it.get("value", 0)) / 3)
					acc += float(int(Game.profile.silver) - s0 + int(Game.run.silver)) + float(m1 - m0) * 4.0 + float(bag_v)
				acc /= 12.0
				best = maxf(best, acc); sum += acc
			best_sum += best; all_sum += sum / float(chs.size())
		rows.append("tier %d: %d encounters, avg best choice %+.0f, avg choice %+.0f silver-equivalent" % [tier, n_enc, best_sum / n_enc, all_sum / n_enc])
		if tier == 5:
			var socket2 = int(Forge.socket_cost({"ilvl": 40, "sockets": 1, "slot": "chest"}).silver)
			ok(best_sum / n_enc < socket2 * 0.5, "a tier-5 encounter's best choice (%.0f) is well under a second socket's silver (%d)" % [best_sum / n_enc, socket2])
		ok(best_sum / n_enc < 60.0 + 45.0 * tier, "tier %d: encounters tilt a road, they don't replace it (%.0f)" % [tier, best_sum / n_enc])
	for row in rows: print("    ", row)
	_fresh()

# ------------------------------------------------------------------ live road
func _road(tier: int, biome: String = "pines") -> Dictionary:
	var road = Game.gen_roads()[0].duplicate(true)
	road.biome = biome; road.tier = tier; road.mods = []
	return road

func _t_road() -> void:
	print("live road")
	_fresh()
	Game.profile.runs = 0
	main.go_run(_road(1))
	await get_tree().process_frame
	ok(Wayside.last_spots.is_empty(), "no encounters on the first roads")
	ok(Game.world.get_node_or_null("ForgeWatch") != null, "shard drops watched from the first road")
	main._clear_world()
	_fresh()
	Game.profile.runs = 6
	Game.profile.tier_max = 6
	main.go_run(_road(6, "crypt"))
	await get_tree().process_frame
	var spots = Wayside.last_spots.filter(func(x): return is_instance_valid(x))
	ok(spots.size() == 2, "two encounters on a tier-6 road (%d)" % spots.size())
	var d: Dungeon = Game.world
	for sp in spots:
		var cell = d.gen.world_to_cell(sp.global_position)
		ok(d.gen.is_floor(cell.x, cell.y), "%s stands on the road" % sp.data.id)
		ok(sp.global_position.distance_to(d.player.global_position) > 8.0, "%s is away from the start" % sp.data.id)
		ok(sp.prompt == Wayside.enc(sp.data.id).title, "%s prompt is its title" % sp.data.id)
	# resolve every choice of every encounter on this live road
	var p: Player = Game.player
	var r = RandomNumberGenerator.new(); r.seed = 9
	Game.profile.silver = 100000; Game.profile.mats = {"timber": 99, "iron": 99, "ichor": 99, "salt": 99, "cloth": 99, "residue": 99}
	var bad = 0; var fights = 0
	var e0 = get_tree().get_nodes_in_group("enemies").size()
	for id in Wayside.data().encounters:
		for ci in Wayside.enc(id).choices.size():
			p.flask_charges = p.flask_max; p.hp = p.max_hp
			Wayside.st().pending.append({"kind": "debt", "id": "tithe_due", "in": 0, "silver": 10})
			var res = Wayside.choose(id, ci, p.global_position + Vector3(3, 0, 3), r)
			if res.is_empty() or str(res.text) == "" or res.lines.is_empty() and not str(res.text).length() > 0: bad += 1
			if res.get("fight", false): fights += 1
			ok(p.hp >= 1.0, "%s choice %d never kills outright" % [id, ci])
	ok(bad == 0, "every choice of every encounter resolves (%d bad)" % bad)
	await get_tree().process_frame
	ok(get_tree().get_nodes_in_group("enemies").size() > e0 and fights >= 8, "fight outcomes bring foes (%d fights)" % fights)
	ok(p.buffs.any(func(b): return b.id == "Blood Given") and p.buffs.any(func(b): return b.id == "Counted"), "blessings and curses ride as road buffs")
	ok(float(Game.run.get("dread_rate", 1.0)) != 1.0, "dread-rate curses and blessings change the count")
	# needs: a tonic charge
	p.flask_charges = 0
	ok(Wayside.need_text(Wayside.enc("fire_stranger").choices[0]) != "" and Wayside.choose("fire_stranger", 0, Vector3.ZERO).is_empty(), "sharing bread needs a tonic charge")
	Game.profile.silver = 0; Game.run.silver = 0
	ok(Wayside.need_text(Wayside.enc("tallow_chandler").choices[0]).begins_with("Needs"), "buying a candle needs silver")
	# the salt line shard on the road
	Game.profile.silver = 5000; Game.profile.buildings["forge"] = 2; Game.profile.mats.iron = 99; Game.profile.mats.salt = 99
	var w: Dictionary = Game.ch().equip.weapon
	Forge.add_socket(w); var sh = Forge.make_shard("s_lot_salt"); Game.add_item(sh, false); Forge.set_shard(w, sh)
	var watch = d.get_node("ForgeWatch")
	p.dodge_t = 0.3
	watch._physics_process(0.016)
	p.global_position += Vector3(2.5, 0, 0)
	p.dodge_t = 0.0
	watch._physics_process(0.016)
	ok(watch.lines.size() == 1, "dodging with Lot's Salt lays a salt line")
	var foe = d.spawn_creature("shambler", (watch.lines[0].a + watch.lines[0].b) * 0.5, 3)
	var hp0: float = foe.hp
	for i in 20: watch._physics_process(0.05)
	ok(foe.hp < hp0, "a foe on the salt line burns (%.0f -> %.0f)" % [hp0, foe.hp])
	for i in 120: watch._physics_process(0.05)
	ok(watch.lines.is_empty(), "the line fades")
	# shard drops from slain elites
	var got = 0
	for i in 60:
		var el = d.spawn_creature("shambler", p.global_position + Vector3(20, 0, 20), 3)
		el.make_elite([Data.mods.elite.keys()[0]])
		el._die(p)
	await get_tree().process_frame
	for n in d.get_children():
		if n is Loot and Forge.is_shard(n.item): got += 1
	ok(got >= 1, "slain elites drop shards (%d from 60)" % got)
	d.finished = true
	main._clear_world()

# ------------------------------------------------------------------ consequences across roads
func _t_consequences() -> void:
	print("consequences")
	_fresh()
	Game.profile.runs = 6; Game.profile.tier_max = 3
	Game.profile.silver = 300; Game.profile.mats.salt = 10
	Game.run = {"road": {"tier": 3, "seed": 1}, "silver": 0, "mats": {}, "dread": 0.0}
	Wayside.choose("locked_wagon", 2, Vector3.ZERO)          # leave it: the wagon comes back in two roads
	Wayside.choose("tithe_man", 2, Vector3.ZERO)             # promise to pay later
	Wayside.choose("fire_stranger", 1, Vector3.ZERO)         # (no visit)
	Wayside.choose("clerk_page", 0, Vector3.ZERO)            # sign it: the next road starts with dread
	Wayside.choose("salt_circle", 0, Vector3.ZERO)           # add salt: he visits the refuge
	ok(Wayside.debt_owed() > 80, "a doubled debt is on the books (%d)" % Wayside.debt_owed())
	ok(Wayside.pending("visit").size() == 1 and Wayside.pending("follow").size() == 1 and Wayside.pending("carry").size() == 1, "visit, follow-up and carried mark pending")
	Game.run = {}
	# the refuge: the man from the circle comes with iron and a shard
	var iron0 = int(Game.profile.mats.get("iron", 0)); var bag0 = Game.bag().size()
	main.go_refuge()
	await get_tree().process_frame
	ok(Wayside.pending("visit").is_empty() == false, "visit waits for the moment at the refuge")
	var e: Dictionary = Wayside.pending("visit")[0]
	var res = Wayside.receive_visit(e)
	ok(not res.is_empty() and int(Game.profile.mats.iron) > iron0 and Game.bag().size() == bag0 + 1, "the visitor brings iron and a shard")
	ok(Wayside.receive_visit(e).is_empty(), "a visit is received once")
	WaysideUi.visit(main, "salt_man", res)
	await get_tree().process_frame
	ok(main.panel != null and main.panel_title.text.begins_with("A visitor"), "the visitor card opens at the refuge")
	main._close_panel()
	main._clear_world()
	# road 1 after: carried mark starts the road, nothing due yet
	main.go_run(_road(3))
	await get_tree().process_frame
	ok(float(Game.run.dread) >= 35.0, "the signed page starts the road with dread (%.0f)" % float(Game.run.dread))
	var ids = Wayside.last_spots.map(func(x): return x.data.id)
	ok(not ("wagon_open" in ids) and not ("tithe_due" in ids), "nothing due one road on (%s)" % str(ids))
	Game.world.finished = true; main._clear_world(); Game.run = {}
	# road 2 after: the wagon and the Tithe-Man both turn up
	main.go_run(_road(3))
	await get_tree().process_frame
	ids = Wayside.last_spots.map(func(x): return x.data.id)
	ok("wagon_open" in ids and "tithe_due" in ids, "the wagon and the debt come due two roads on (%s)" % str(ids))
	ok(Wayside.pending("follow").is_empty(), "the follow-up is spent once placed")
	Game.profile.silver = 0; Game.run.silver = 0
	ok(Wayside.need_text(Wayside.enc("tithe_due").choices[0]) != "", "can't pay a debt without the silver")
	Game.profile.silver = 1000
	var owed = Wayside.debt_owed()
	Wayside.choose("tithe_due", 0, Vector3.ZERO)
	ok(Wayside.debt_owed() == 0 and int(Game.profile.silver) == 1000 - owed, "paying clears the debt")
	Game.world.finished = true; main._clear_world(); Game.run = {}

# ------------------------------------------------------------------ UI
func _t_ui() -> void:
	print("cards and forge tabs")
	_fresh()
	Game.profile.runs = 6; Game.profile.tier_max = 2
	main.go_run(_road(2))
	await get_tree().process_frame
	var sp = Wayside.last_spots[0] if not Wayside.last_spots.is_empty() else null
	ok(sp != null, "an encounter on the road")
	if sp:
		sp.use(Game.player)
		await get_tree().process_frame
		ok(main.panel != null and main.panel_title.text == Wayside.enc(sp.data.id).title, "the card opens with the encounter's title")
		var btns: Array = main.panel.find_children("*", "Button", true, false).filter(func(b): return b.custom_minimum_size.y >= 120 and not b.disabled)
		ok(btns.size() >= 1, "choice buttons are thumb-sized (%d)" % btns.size())
		if btns.size() >= 1:
			btns[btns.size() - 1].pressed.emit()
			await get_tree().process_frame
			ok(sp.used and sp.prompt == "", "the spot is spent after a choice")
			var cont: Array = main.panel.find_children("*", "Button", true, false).filter(func(b): return b.text in ["Continue", "Ready yourself"])
			ok(cont.size() == 1, "the result card has its continue button")
			if cont.size() == 1: cont[0].pressed.emit()
			await get_tree().process_frame
			ok(main.panel == null, "continue closes the card")
	Game.world.finished = true; main._clear_world(); Game.run = {}
	_fresh()
	Game.profile.survivors.append("blacksmith"); Game.profile.buildings["forge"] = 2
	Game.profile.silver = 3000; Game.profile.mats = {"timber": 99, "iron": 200, "ichor": 50, "salt": 50, "cloth": 50, "residue": 50}
	Game.add_item(Forge.make_shard("s_widow_thread"), false)
	main.go_refuge()
	await get_tree().process_frame
	main.open_station("blacksmith")
	await get_tree().process_frame
	ok(main.panel != null, "Osric's panel opens")
	var tabs: Array = main.panel.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Sockets") or b.text == "Rework a line" or b.text == "Craft")
	ok(tabs.size() == 3, "three forge tabs")
	for nm in ["Rework a line", "Sockets", "Craft"]:
		var tb: Array = main.panel.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with(nm))
		if not tb.is_empty(): tb[0].pressed.emit()
		await get_tree().process_frame
	ok(main.panel != null, "tabs switch without closing the panel")
	main.cur_sel = Game.ch().equip.weapon
	var body = main.panel.find_children("*", "VBoxContainer", true, false).filter(func(x): return x.get_parent() is VBoxContainer and x.size_flags_vertical == Control.SIZE_EXPAND_FILL)
	if not body.is_empty():
		ForgeUi.open(main, body[0], "sockets")
		await get_tree().process_frame
		var cut: Array = main.panel.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Cut a socket"))
		ok(cut.size() == 1 and not cut[0].disabled, "cut-a-socket button offered")
		if cut.size() == 1: cut[0].pressed.emit()
		await get_tree().process_frame
		ok(Forge.sockets(Game.ch().equip.weapon) == 1, "socket cut from the panel")
		var setb: Array = main.panel.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Set Widow"))
		ok(setb.size() == 1, "the carried shard can be set")
		if setb.size() == 1: setb[0].pressed.emit()
		await get_tree().process_frame
		ok(str(Game.ch().equip.weapon.shards[0]) == "s_widow_thread", "shard set from the panel")
	main._close_panel()
	main._clear_world()
