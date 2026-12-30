extends Node
## Autoload "Game": the profile, its rules (capture, spoils, permadeath) and crash-safe saving.
signal changed
const VERSION := 1; const MAX_ROSTER := 12
var path := "user://carapace.save"; var p := {}; var cfg := {"music": .8, "sfx": .9, "haptics": true, "shake": true, "assist": true, "numbers": true, "gfx": "auto", "gov": 0, "lefty": false, "hud": 1.0, "safe": false, "ease": false}; var rng := RandomNumberGenerator.new()

func _ready() -> void: rng.randomize(); load_game()
func fresh() -> Dictionary: return {"v": VERSION, "next": 1, "amber": 60, "roster": [], "active": -1, "stash": [], "beaten": [], "taken": {}, "graves": [], "hunts": 0, "bouts": 0, "wins": 0, "pending": {}, "worn": {}, "linked": {}, "seen": {}, "circuit": 0, "night": {}, "best": {}, "tally": {}, "daily": {}, "feats": [], "codex": {}, "cfg": cfg}

# ---- persistence: write to temp, keep one backup, so a kill mid-write never costs the roster
func save() -> void:
	p.cfg = cfg; var tmp := path + ".tmp"; var f := FileAccess.open(tmp, FileAccess.WRITE); if f == null: push_error("save failed: %s" % error_string(FileAccess.get_open_error())); return
	f.store_string(JSON.stringify(p)); f.close()
	if FileAccess.file_exists(path): DirAccess.copy_absolute(path, path + ".bak")
	DirAccess.rename_absolute(tmp, path); changed.emit()
func _read(q: String) -> Dictionary:
	if not FileAccess.file_exists(q): return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(q)); return _ints(d) if d is Dictionary and d.has("roster") else {}
func load_game() -> void:
	var d := _read(path); if d.is_empty(): d = _read(path + ".bak")
	p = fresh(); for k in d: p[k] = d[k]
	for k in p.cfg: cfg[k] = p.cfg[k]
	if not d.is_empty() and not d.has("codex"):   # a den from before the ledger: credit what it plainly shows
		p.tally.wins = p.wins; for b in p.roster: b.noted = true; note(b.species, "linked")
		for id in p.beaten: note(Data.rival(id).species, "beaten")
func _ints(v: Variant) -> Variant:   # JSON turns ints into floats; ids and levels must stay ints
	if v is Dictionary:
		for k in v: v[k] = _ints(v[k])
	elif v is Array:
		for i in v.size(): v[i] = _ints(v[i])
	elif v is float and v == floorf(v) and absf(v) < 1e15: return int(v)
	return v
func wipe() -> void: var c := cfg.duplicate(); p = fresh(); cfg = c; save()

# ---- bugs
func new_bug(species: String, level: int, grade := 0) -> Dictionary:
	var used: Array = (p.roster + residents()).map(func(b): return b.name); var names: Array = Data.BUG_NAMES.filter(func(n): return n not in used)
	if names.is_empty(): names = Data.BUG_NAMES
	var id: int = p.next; p.next += 1
	return {"id": id, "species": species, "name": names[rng.randi() % names.size()], "level": level, "xp": 0, "grade": grade, "gear": {}, "wins": 0, "tint": _tint()}
func _tint() -> String: var c := Color.from_hsv(rng.randf(), rng.randf_range(0, .16), 1.0); return c.to_html(false)
func bug(id: int) -> Dictionary:
	for b in p.roster: if b.id == id: return b
	return {}
func active() -> Dictionary:
	var b := bug(p.active); if b.is_empty() and p.roster.size(): p.active = p.roster[0].id; b = p.roster[0]
	return b
func add_bug(b: Dictionary) -> bool:
	if p.roster.size() >= MAX_ROSTER: return false
	if not b.has("noted"): b.noted = true; note(b.species, "linked")   # counted once in its life, however often it changes hands
	p.roster.append(b); if p.active < 0 or bug(p.active).is_empty(): p.active = b.id
	return true
func morph_luck() -> float: return 0.0 if p.hunts == 0 else (.0625 if int(p.get("dry", 0)) < 6 else .5)   # a long dry spell ends
func release(id: int) -> void: var b := bug(id); _strip(b); p.roster.erase(b); p.amber += 15 + b.level * 4; if p.active == id: p.active = p.roster[0].id if p.roster.size() else -1
func _strip(b: Dictionary) -> void:
	for s in b.gear: p.stash.append(b.gear[s])
	b.gear = {}
func xp_need(lv: int) -> int: return 40 + lv * 22
func molt(b: Dictionary, k: String) -> bool:
	if Data.molts_due(b) <= 0 or k not in Data.molt_choice(b): return false
	b.molts = b.get("molts", []) + [k]; bump("molt"); save(); return true
func give_xp(b: Dictionary, amt: int) -> int:
	var ups := 0; b.xp += amt
	while b.level < Data.MAX_LEVEL and b.xp >= xp_need(b.level): b.xp -= xp_need(b.level); b.level += 1; ups += 1
	return ups

## Feeding: amber for a level, up to the strongest thing you have raised or beaten. Brings a fresh catch up to the veterans.
func feed_cap() -> int:
	var m: int = p.best.get("giant", 0)
	for b in p.roster + residents(): m = maxi(m, b.level)
	return mini(m, Data.MAX_LEVEL)
func feed_cost(b: Dictionary) -> int: return 60 + b.level * 20
func feed(b: Dictionary) -> bool:
	if b.level >= feed_cap() or p.amber < feed_cost(b): return false
	p.amber -= feed_cost(b); b.level += 1; save(); return true
# ---- habitats: room beyond the den, where bugs train while others fight
func hab(i: int) -> Dictionary:
	if not p.has("habitats"): p.habitats = {}
	if not p.habitats.has(str(i)): p.habitats[str(i)] = {"bugs": [], "level": 0, "last": -1}
	return p.habitats[str(i)]
func hab_open(i: int) -> bool: return unlocked_region(i) or p.get("habitats", {}).has(str(i))   # stays open when a new circuit shuts the gates
func hab_room(i: int) -> int: return Data.HAB_ROOM + int(hab(i).level)
func hab_used(i: int) -> int: return hab(i).bugs.size() + int(hab(i).has("egg"))   # an egg keeps a nest to itself
# ---- broods
func can_brood(i: int) -> String:   # "" when it can go ahead, or why not
	if hab(i).has("egg"): return "One egg at a time."
	if hab(i).bugs.filter(func(b): return b.level >= Data.EGG_LEVEL).size() < 2: return "Needs two residents of level %d or more." % Data.EGG_LEVEL
	if hab_used(i) >= hab_room(i): return "Needs a free nest."
	return "" if p.amber >= Data.EGG_COST else "Needs %d amber." % Data.EGG_COST
func brood_level(a: Dictionary, b: Dictionary) -> int: return maxi(1, roundi((a.level + b.level) * .38))
## Everything about the young one is settled when the egg is laid, so there is nothing to gain by quitting and trying again.
func brood(i: int, ia: int, ib: int) -> bool:
	if can_brood(i) != "" or ia == ib: return false
	var two: Array = hab(i).bugs.filter(func(x): return x.id in [ia, ib] and x.level >= Data.EGG_LEVEL); if two.size() < 2: return false
	if rng.randf() < .5: two.reverse()
	var a: Dictionary = two[0]; var b: Dictionary = two[1]; var k := new_bug(a.species, brood_level(a, b), maxi(int(a.get("grade", 0)), int(b.get("grade", 0)))); p.amber -= Data.EGG_COST
	if a.species != b.species: k.blood = b.species
	if a.species == b.species or rng.randf() < .30: k.grade = mini(2, k.grade + 1)   # a pure line always comes out stronger
	var ms: Array = two.filter(func(x): return x.has("morph")); if ms.size() and rng.randf() < .5: k.morph = ms[0].morph
	elif rng.randf() < .12: k.morph = Data.MORPHS.keys()[rng.randi() % Data.MORPHS.size()]
	var tr := {}; for t in Data.TRAIN: var n := (int(a.get("trained", {}).get(t, 0)) + int(b.get("trained", {}).get(t, 0))) / 3; if n: tr[t] = n
	if tr.size(): k.trained = tr
	k.of = [a.name, b.name]; hab(i).egg = {"left": Data.EGG_DAYS, "kid": k}; save(); return true
func egg_ready(i: int) -> bool: return hab(i).has("egg") and int(hab(i).egg.left) <= 0
func hatch(i: int) -> Dictionary:
	if not egg_ready(i): return {}
	var k: Dictionary = hab(i).egg.kid; hab(i).erase("egg"); _house(k, i); bump("hatch"); note(k.species, "linked"); save(); return k
func residents() -> Array:
	var o := []; for k in p.get("habitats", {}): o.append_array(p.habitats[k].bugs)
	return o
func home_of(species: String) -> int:   # the region it is most often found in
	var best := 0; var n := 0; for i in Data.REGIONS.size(): var w: int = Data.REGIONS[i].wild.get(species, 0); if w > n: n = w; best = i
	return best
func at_home(b: Dictionary, i: int) -> bool: return Data.REGIONS[i].wild.has(b.species)
func points(b: Dictionary) -> int:
	var n := 0; for k in b.get("trained", {}): n += int(b.trained[k])
	return n
func can_train(b: Dictionary, k: String) -> bool: return points(b) < Data.TRAIN_ALL and int(b.get("trained", {}).get(k, 0)) < Data.TRAIN_EACH
func best_task(b: Dictionary, i: int) -> String:   # what this place teaches best, or whatever is still open
	var want: String = Data.HABITATS[i].stat; if can_train(b, want): return want
	for k in Data.TRAIN: if can_train(b, k): return k
	return ""
func train_rate(b: Dictionary, i: int) -> float:   # share of a point a day
	var k: String = b.get("task", ""); if k == "" or not can_train(b, k): return 0.0
	return .4 * (1.0 + (.30 * int(hab(i).level) if Data.HABITATS[i].stat == k else 0.0)) * (1.5 if at_home(b, i) else 1.0)
func settle_in(b: Dictionary, i: int) -> bool:   # den -> habitat. The last bug, and one in the middle of a bout, stay put.
	if not hab_open(i) or hab_used(i) >= hab_room(i) or p.roster.size() < 2 or b not in p.roster or p.pending.get("bug", -9) == b.id or b.id in p.pending.get("squad", []) or p.night.get("bug", -9) == b.id: return false
	p.roster.erase(b); _house(b, i); if p.active == b.id: p.active = p.roster[0].id
	save(); return true
func _house(b: Dictionary, i: int) -> void: hab(i).bugs.append(b); b.task = best_task(b, i); b.prog = 0.0
func call_home(b: Dictionary, i: int) -> bool:
	if p.roster.size() >= MAX_ROSTER or b not in hab(i).bugs: return false
	hab(i).bugs.erase(b); b.erase("task"); b.erase("prog"); p.roster.append(b); if bug(p.active).is_empty(): p.active = b.id
	save(); return true
func set_task(b: Dictionary, k: String) -> void: if can_train(b, k) and b.get("task", "") != k: b.task = k; b.prog = 0.0; save()
func let_go(b: Dictionary, i: int) -> void: _strip(b); hab(i).bugs.erase(b); p.amber += 15 + b.level * 4; save()
func hab_cost(i: int) -> int: return Data.HAB_COST[hab(i).level] if hab(i).level < 3 else -1
func hab_build(i: int) -> bool:
	var c := hab_cost(i); if c < 0 or p.amber < c or not hab_open(i): return false
	p.amber -= c; hab(i).level += 1; save(); return true
func full() -> bool: return p.roster.size() >= MAX_ROSTER and vacancy("") < 0
func vacancy(species: String) -> int:   # a free place, its own ground first
	var ks := range(Data.HABITATS.size()); if species != "": ks.sort_custom(func(a, b): return int(Data.REGIONS[a].wild.get(species, 0)) > int(Data.REGIONS[b].wild.get(species, 0)))
	for i in ks: if hab_open(i) and hab_used(i) < hab_room(i): return i
	return -1
func _teach(b: Dictionary, share: float) -> int:   # returns points gained
	var k: String = b.get("task", ""); if k == "" or not can_train(b, k): return 0
	var n := 0; b.prog = float(b.get("prog", 0.0)) + share
	while b.prog >= .9999 and can_train(b, k): b.prog -= 1.0; n += 1; if not b.has("trained"): b.trained = {}
	if n: b.trained[k] = int(b.trained.get(k, 0)) + n; bump("point", n)
	if not can_train(b, k): b.prog = 0.0; b.task = ""
	return n
func pass_day() -> void:   # called once for every bout, hunt and watch
	p.days = int(p.get("days", 0)) + 1; var news: Array = p.get("news", [])
	for s in p.get("habitats", {}):
		var i := int(s); if hab(i).has("egg") and int(hab(i).egg.left) > 0: hab(i).egg.left = int(hab(i).egg.left) - 1; if int(hab(i).egg.left) == 0: news.append("The egg in %s is ready to hatch" % Data.HABITATS[i].name)
		for b in hab(i).bugs:
			var k: String = b.get("task", ""); if _teach(b, train_rate(b, i)): news.append("%s trained %s in %s" % [b.name, Data.TRAIN[k].name.to_lower(), Data.HABITATS[i].name])
			if b.get("task", "") == "": var t := best_task(b, i); if t != "": b.task = t; b.prog = 0.0   # nobody idles for want of being told
			if b.level < feed_cap(): give_xp(b, 30 + feed_cap() * 9)
	p.news = news.slice(-4)
func session_ready(i: int) -> bool: return hab_open(i) and hab(i).bugs.size() > 0 and int(hab(i).last) != int(p.get("days", 0))
## A session you play yourself. shares: resident id -> part of a point it earns. One a day in each habitat.
func session(i: int, shares: Dictionary) -> Array:
	if not session_ready(i): return []
	hab(i).last = int(p.get("days", 0)); bump("session"); var o := []
	for b in hab(i).bugs.duplicate(): if shares.has(b.id): var k: String = b.get("task", ""); var n := _teach(b, shares[b.id]); o.append({"bug": b, "task": k, "share": shares[b.id], "up": n}); if b.get("task", "") == "": b.task = best_task(b, i)
	save(); return o
# ---- den works
func work(k: String) -> int: return clampi(int(p.get("works", {}).get(k, 0)), 0, 3)
func work_cost(k: String) -> int: return Data.WORK_COST[work(k)] if work(k) < 3 else -1
func build(k: String) -> bool:
	var c := work_cost(k); if c < 0 or p.amber < c: return false
	p.amber -= c; if not p.has("works"): p.works = {}
	p.works[k] = work(k) + 1; save(); return true
func arrival(level: int) -> int: return maxi(level, mini(level + work("nursery"), feed_cap()))
# ---- gear
func item(key: String, rarity: int) -> Dictionary:
	var id: int = p.next; p.next += 1; var it := {"id": id, "key": key, "rarity": rarity}; if rarity > 0: _etch(it)
	return it
func _etch(it: Dictionary) -> void: var pool: Array = Data.etch_pool(it.key).filter(func(k): return k != it.get("etch", "")); it.etch = pool[rng.randi() % pool.size()]
func etch_cost(it: Dictionary) -> int: return 0 if it.rarity == 0 else int((30 + 25 * int(it.rarity)) * (1.0 - .1 * work("forge")))
func re_etch(it: Dictionary) -> bool:
	var c := etch_cost(it); if c <= 0 or p.amber < c: return false
	p.amber -= c; _etch(it); save(); return true
func equip(b: Dictionary, it: Dictionary) -> void:
	var slot: String = Data.GEAR[it.key].slot; p.stash.erase(it); if b.gear.get(slot): p.stash.append(b.gear[slot])
	b.gear[slot] = it; save()
func unequip(b: Dictionary, slot: String) -> void: if b.gear.get(slot): p.stash.append(b.gear[slot]); b.gear.erase(slot); save()
func temper_cost(it: Dictionary) -> int: return int([70, 180, 420][it.rarity] * (1.0 - .1 * work("forge"))) if it.rarity < 3 else -1
func temper(it: Dictionary) -> bool:
	var c := temper_cost(it); if c < 0 or p.amber < c: return false
	p.amber -= c; it.rarity += 1; if not it.has("etch"): _etch(it)
	save(); return true
func scrap(it: Dictionary) -> void: p.stash.erase(it); p.amber += [18, 45, 110, 260][it.rarity]; save()

# ---- circuit
## Later circuits: every keeper is back, ten levels up, better armed and sharper. Your den, gear and records carry over.
func circuit_open() -> bool: return p.circuit < Data.CIRCUIT_NAMES.size() - 1 and "emperor" in p.beaten and p.pending.is_empty() and p.night.is_empty()
func next_circuit() -> void:
	if not circuit_open(): return
	p.circuit += 1; p.beaten = []; p.linked = {}; p.worn = {}; bump("circuits"); save()
func keeper_level(id: String) -> int: return mini(Data.MAX_LEVEL, int(Data.rival(id).level) + 10 * int(p.circuit))
func region(i: int) -> Dictionary:   # the wilds grow with the circuit
	if p.circuit == 0: return Data.REGIONS[i]
	var r: Dictionary = Data.REGIONS[i].duplicate(); r.levels = r.levels.map(func(l): return mini(Data.MAX_LEVEL - 2, l + 10 * int(p.circuit))); return r
func unlocked_region(r: int) -> bool: return r == 0 or _champ(r - 1) in p.beaten
func _champ(r: int) -> String:
	var id := ""
	for x in Data.RIVALS: if x.region == r: id = x.id
	return id
const LINKS := 2
## champions only meet keepers who know their ground: how many more bugs to link in that region
func needs_links(id: String) -> int:
	var r: int = Data.rival(id).region; return maxi(0, LINKS - int(p.linked.get(str(r), 0))) if _champ(r) == id and id not in p.beaten else 0
func linked(region: int, grade: int) -> int:   # called once per bug linked in the field; pays by link quality
	var k := str(region); p.linked[k] = int(p.linked.get(k, 0)) + 1; var pay: int = [8, 18, 34][grade] + region * 8; p.amber += pay; bump("link"); if grade == 2: bump("gold")
	return pay
func rival_open(id: String) -> bool:
	var r := Data.rival(id); if not unlocked_region(r.region): return false
	if id not in p.beaten and needs_links(id) > 0: return false
	for x in Data.RIVALS:
		if x.id == id: return true
		if x.region == r.region and x.id not in p.beaten: return false
	return false
## A rival who took one of your bugs fields it in the rematch: beat them and it can come home.
func rival_bug(id: String) -> Dictionary:
	var r := Data.rival(id); var held: Array = p.taken.get(id, [])
	if held.size(): var b: Dictionary = Data.grow(held[-1].duplicate(true)); b.stolen = true; b.level = maxi(1, maxi(b.level, keeper_level(id)) - wear(id)); return b
	var g := {}; for s in r.gear:
		g[s] = {"id": 0, "key": r.gear[s], "rarity": clampi(r.region + (1 if _champ(r.region) == id else 0) - 1 + int(p.circuit), 0, 3)}; var ep := Data.etch_pool(r.gear[s]); if g[s].rarity > 0: g[s].etch = ep[absi(hash(id + s)) % ep.size()]
	if p.circuit > 0:   # returning keepers fill two of the slots they used to leave bare
		var bare: Array = Data.SLOTS.filter(func(s): return not g.has(s)); for s in bare.slice(0, 2): var pool: Array = Data.GEAR.keys().filter(func(k): return Data.GEAR[k].slot == s and Data.GEAR[k].has("tier")); var ep := Data.etch_pool(pool[0]); g[s] = {"id": 0, "key": pool[absi(hash(id + s)) % pool.size()], "rarity": mini(3, r.region + int(p.circuit) - 1)}; if g[s].rarity > 0: g[s].etch = ep[absi(hash(s + id)) % ep.size()]
	var again: bool = id in p.beaten; return Data.grow({"id": -1, "species": r.species, "name": r.name.split(" ")[0] + "'s " + Data.SPECIES[r.species].name, "level": maxi(1, mini(Data.MAX_LEVEL, keeper_level(id) + (1 if again else 0)) - wear(id)), "xp": 0, "grade": mini(2, r.region / 2 + int(p.circuit)), "gear": g, "wins": 0})
## Every win over you costs a keeper something: a level and an edge per bout in a row, up to five. Beating them resets it.
func wear(id: String) -> int: return mini(12, int(p.get("worn", {}).get(id, 0)))
func rival_skill(id: String) -> float: return minf(.95, float(Data.rival(id).skill) + .13 * int(p.circuit)) * (1.0 - .08 * mini(8, wear(id)))
func odds(id: String) -> String:
	var k := float(Data.power(active())) / Data.power(rival_bug(id)); return "You are favoured" if k > 1.12 else ("An even match" if k > .93 else ("You are the underdog" if k > .78 else "Close to hopeless"))
func fate_of(id: String) -> String: var f: String = Data.rival(id).fate; return f if f != "coin" else ("claim" if rng.randf() < .5 else "kill")

## The bug at the rail. Unless you choose one (or none, -1), the strongest of the others goes.
func partner() -> Dictionary:
	var want: int = int(p.get("partner", 0)); if want < 0: return {}
	var rest: Array = p.roster.filter(func(b): return b.id != p.active); var best := {}
	for b in rest: if b.id == want: return b
	for b in rest: if best.is_empty() or Data.power(b) > Data.power(best): best = b
	return best
func rival_mate(id: String) -> Dictionary:   # past the first region a keeper matches you: a partner for a partner
	var r := Data.rival(id); if partner().is_empty() or (r.region == 0 and p.circuit == 0): return {}
	var pool: Array = Data.REGIONS[r.region].wild.keys() if Data.REGIONS[r.region].wild is Dictionary else Array(Data.REGIONS[r.region].wild); pool = pool.filter(func(s): return s != r.species); var s: String = pool[absi(hash(id + "mate")) % pool.size()]
	return {"id": -2, "species": s, "name": r.name.split(" ")[0] + "'s " + Data.SPECIES[s].name, "level": maxi(1, rival_bug(id).level - 1), "xp": 0, "gear": {}, "wins": 0}

func begin_bout(rid: String) -> void:   # written before the first blow, so quitting never dodges the stakes
	var b := active(); p.pending = {"rival": rid, "bug": b.id, "hp": [1.0, 1.0], "gauge": [5 * work("drums"), 0], "tick": 0, "seed": rng.randi() % 100000, "fate": fate_of(rid), "mate": partner().get("id", 0)}; save()
func checkpoint(sim: FightSim) -> void:
	if p.pending.is_empty() or sim.over: return
	p.pending.hp = [sim.f[0].hp / sim.f[0].hpmax, sim.f[1].hp / sim.f[1].hpmax]; p.pending.gauge = [sim.f[0].gauge, sim.f[1].gauge]; p.pending.horn = [sim.f[0].horn, sim.f[1].horn]; p.pending.tick = sim.tick; save()

func seal(won: bool) -> void:   # the result is on disk before the death animation: closing the app cannot undo it
	if p.pending.is_empty(): return
	p.pending.hp[1 if won else 0] = 0.0; p.pending.tick = maxi(1, p.pending.tick); save()

## Player won. verdict: claim | kill | spare. Returns what happened, for the result screen.
func win_bout(rid: String, verdict: String, kos: int, flawless: bool) -> Dictionary:
	var r := Data.rival(rid); var b := active(); var foe := rival_bug(rid); var first: bool = rid not in p.beaten; var out := {"verdict": verdict, "first": first}
	var lv := keeper_level(rid); var purse := int((40 + mini(lv, 18) * 14 + maxi(0, lv - 18) * 5) * (1.0 if first else .5)) + kos; if flawless: purse = int(purse * 1.25)
	purse = int(purse * (1.0 + .08 * work("trophies"))); if verdict == "spare": purse = int(purse * 1.6)
	if verdict == "kill": purse += 25 + lv * 6
	var held: Array = p.taken.get(rid, [])
	if foe.get("stolen", false):   # it was yours: any verdict brings it home
		var mine: Dictionary = held.pop_back(); out.home = mine; out.verdict = "home"; if place(mine) == "": p.stash.append_array(mine.gear.values()); p.amber += 100
	elif verdict == "claim":
		var g: Dictionary = foe.gear; foe.erase("stolen"); foe.id = p.next; p.next += 1; foe.name = new_bug(foe.species, 1).name; foe.level = maxi(1, foe.level - 1); foe.gear = {}; foe.molts = foe.get("molts", []).slice(0, Data.MOLT_AT.filter(func(l): return foe.level >= l).size()); foe.tint = _tint(); out.claimed = foe
		if g.has("weapon"): out.weapon = item(g.weapon.key, 0); p.stash.append(out.weapon)
		if place(foe) == "": out.erase("claimed"); purse += 120
	if held.is_empty(): p.taken.erase(rid)
	var pal: int = int(p.pending.get("mate", 0)); b.wins += 1; p.wins += 1; p.bouts += 1; bump("wins"); bump(out.verdict); out.xp = int((38 + lv * 14) * (1.0 if first else .6)); out.ups = give_xp(b, out.xp)
	for x in p.roster: if x.id != b.id and x.id != out.get("claimed", {}).get("id", -1): give_xp(x, out.xp if x.id == pal else out.xp / 2)   # the bench trains too, and a partner earns a full share
	p.worn.erase(rid)
	if first: p.beaten.append(rid)
	p.amber += purse; out.purse = purse; out.spoils = spoils(r.region, verdict == "kill"); pass_day(); p.pending = {}; p.spoils = out.spoils; save(); return out
func spoils(region: int, grafts := false) -> Array:   # pick one of three
	var o := []; var keys := []
	while o.size() < 3:
		var pool := Data.GEAR.keys().filter(func(k): var g: Dictionary = Data.GEAR[k]; return g.has("tier") and g.tier <= region + (1 if rng.randf() < .3 else 0) and k not in keys and (not grafts or o.size() > 0 or g.slot in ["crown", "dorsal", "tail"]))
		if o.size() == 1: pool = pool.filter(func(k): return Data.GEAR[k].slot == "weapon") if rng.randf() < .7 else pool
		if pool.is_empty(): pool = Data.GEAR.keys().filter(func(k): return Data.GEAR[k].has("tier") and k not in keys)
		var k: String = pool[rng.randi() % pool.size()]; keys.append(k); var x := rng.randf() + (region + 2 * int(p.circuit)) * .13; o.append(item(k, 0 if x < .62 else (1 if x < .93 else (2 if x < 1.2 else 3))))
	return o
func take_spoil(it: Dictionary) -> void: p.stash.append(it); p.erase("spoils"); save()

## Player lost. The bug leaves the roster for good (killed) or until won back (claimed, with everything it wore).
func lose_bout(rid: String) -> Dictionary:
	var fate: String = p.pending.get("fate", "claim"); var b := bug(p.pending.get("bug", p.active)); p.roster.erase(b); p.bouts += 1; var out := {"fate": fate, "bug": b}
	if fate == "claim" and not p.taken.has(rid): p.taken[rid] = []
	p.worn[rid] = int(p.worn.get(rid, 0)) + 1; for x in p.roster: give_xp(x, 12 + keeper_level(rid) * 3)
	if fate == "claim":   # they keep the bug and the weapon in its hands; the rest you cut loose
		var wp: Variant = b.gear.get("weapon"); b.gear.erase("weapon"); out.salvage = b.gear.values(); _strip(b); if wp: b.gear.weapon = wp
		p.taken[rid].append(b)
	else:
		out.salvage = b.gear.values(); var by: String = Data.rival(rid).name; p.graves.append({"name": b.name, "species": b.species, "level": b.level, "wins": b.wins, "by": by}); _strip(b)
	pass_day(); p.active = p.roster[0].id if p.roster.size() else -1; p.pending = {}; save(); return out
# ---- titans: one under each region, awake once its champion has fallen. Three of yours, one after another.
func titan_awake(i: int) -> bool: return _champ(i) in p.beaten
func titan_log(i: int) -> Dictionary: return p.get("titans", {}).get(Titans.at(i).key, {})
func titan_rest(i: int) -> int:   # days until it stirs again. A new circuit wakes them all.
	var t := titan_log(i); return 0 if t.is_empty() or int(t.circuit) != int(p.circuit) else maxi(0, Titans.REST - (int(p.get("days", 0)) - int(t.day)))
func trio() -> Array:   # who goes down, in order: your pick, or the three strongest
	var t: Array = p.get("trio", []).map(func(i): return bug(i)).filter(func(b): return not b.is_empty()); if t.size(): return t.slice(0, Titans.TEAM)
	t = p.roster.duplicate(); t.sort_custom(func(a, b): return Data.power(a) > Data.power(b)); return t.slice(0, Titans.TEAM)
func titan_odds(i: int) -> String:   # measured against a trio raised to meet it, armed as its region arms you
	var want := Data.power({"species": "stagmaw", "level": Titans.level(i, p.circuit), "gear": {"weapon": {"key": "thorn_axe", "rarity": mini(2, i)}, "plate": {"key": "bronze_plate", "rarity": mini(2, i)}}}); var k := 0.0
	for b in trio(): k += float(Data.power(b)) / want / Titans.TEAM
	return "They are ready for it" if k > 1.08 else ("An even match" if k > .90 else ("They are outmatched" if k > .70 else "Close to hopeless"))
func begin_titan(i: int) -> void:   # written before the first blow, like any bout
	var t: Array = trio().map(func(b): return b.id); p.pending = {"titan": i, "rival": "", "bug": t[0], "squad": t, "hp": [1.0, 1.0], "tick": 0, "seed": rng.randi() % 100000, "fate": "kill", "state": {}}; p.seen["titan_%d" % i] = true; save()
func titan_check(st: Dictionary) -> void:
	if p.pending.has("titan") and not p.pending.has("sealed"): p.pending.state = st; p.pending.tick = maxi(1, int(st.tick)); save()
func titan_seal(won: bool, st: Dictionary) -> void:
	if p.pending.has("titan") and not p.pending.has("sealed"): p.pending.state = st; p.pending.sealed = 1 if won else -1; save()
func has_gear(key: String) -> bool:
	if p.stash.any(func(it): return it.key == key): return true
	for b in p.roster + residents(): for s in b.gear: if b.gear[s] and b.gear[s].key == key: return true
	return false
func end_titan() -> Dictionary:   # settles a sealed bout, won or lost, whether the app lived to show it or not
	var pd: Dictionary = p.pending; var i: int = pd.titan; var T := Titans.at(i); var lv := Titans.level(i, p.circuit); var out := {"titan": i, "won": int(pd.get("sealed", -1)) > 0, "down": pd.state.get("down", [])}; p.bouts += 1; bump("leg", pd.state.get("legs", []).filter(func(x): return x <= 0).size())
	var team: Array = pd.squad.map(func(n): return bug(n)).filter(func(b): return not b.is_empty())
	if out.won:
		out.first = titan_log(i).is_empty(); if not p.has("titans"): p.titans = {}
		var fast := mini(int(titan_log(i).get("fast", 99999)), int(pd.state.get("tick", 99999))); p.titans[T.key] = {"kills": int(titan_log(i).get("kills", 0)) + 1, "day": int(p.get("days", 0)) + 1, "circuit": p.circuit, "fast": fast}; bump("titan"); bump("wins"); p.wins += 1
		out.purse = int((160 + lv * 26) * (1.0 if out.first else .6) * (1.0 + .08 * work("trophies"))); p.amber += out.purse; out.xp = 90 + lv * 26; out.ups = 0
		for b in team: b.wins += 1; out.ups += give_xp(b, out.xp)
		for b in p.roster: if b not in team: give_xp(b, out.xp / 2)
		if not has_gear(T.relic): out.relic = item(T.relic, mini(3, 1 + int(p.circuit) + int(i == 3))); p.stash.append(out.relic)
		else: out.spoils = spoils(mini(3, i + 1)); p.spoils = out.spoils
	else:
		var n: int = clampi(int(out.down[0]) if out.down.size() else int(pd.state.get("on", 0)), 0, pd.squad.size() - 1); var b := bug(pd.squad[n]); out.bug = b; out.salvage = b.get("gear", {}).values()
		if b.size(): p.graves.append({"name": b.name, "species": b.species, "level": b.level, "wins": b.wins, "by": T.name}); _strip(b); p.roster.erase(b)
		for x in p.roster: give_xp(x, 20 + lv * 5)
	pass_day(); if bug(p.active).is_empty(): p.active = p.roster[0].id if p.roster.size() else -1
	p.pending = {}; save(); return out
# ---- what you have done, ever. Bounties measure against it.
func bump(k: String, n := 1) -> void: p.tally[k] = int(p.tally.get(k, 0)) + n
func count(k: String) -> int: return int(p.tally.get(k, 0))
func note(sp: String, k: String) -> void:
	if not p.codex.has(sp): p.codex[sp] = {"linked": 0, "beaten": 0}
	p.codex[sp][k] = int(p.codex[sp].get(k, 0)) + 1
func feat_count(k: String) -> int:
	match k:
		"molts3": return int(p.roster.any(func(b): return b.get("molts", []).size() >= 3))
		"set": return int(p.roster.any(func(b): return Data.set_of(b.gear) != ""))
		"works3": return int(p.get("works", {}).values().any(func(v): return int(v) >= 3))
		"streak", "night": return int(p.best.get(k, 0))
		"housed": return residents().size()
		"prime": return int((p.roster + residents()).any(func(b): return points(b) >= Data.TRAIN_ALL))
		"species": return Data.SPECIES.keys().filter(func(s): return int(p.codex.get(s, {}).get("linked", 0)) > 0).size()
		"titans": return p.get("titans", {}).size()
		"emperor": return int("emperor" in p.beaten or count("circuits") > 0)
	return count(k)
func record(sim: FightSim, won: bool, foe: Dictionary) -> void:   # personal bests from any staked bout
	var b := p.best as Dictionary; b.run = int(b.get("run", 0)) + 1 if won else 0; b.streak = maxi(b.get("streak", 0), b.run); b.kos = maxi(b.get("kos", 0), sim.f[0].kos)
	if won: note(foe.species, "beaten"); b.fast = mini(b.get("fast", 99999), sim.tick); if foe.level > int(b.get("giant", 0)): b.giant = foe.level
	for x in p.roster: if x.wins + int(won and x.id == p.active) > int(b.get("vet", 0)): b.vet = x.wins + int(won and x.id == p.active); b.vet_name = "%s the %s" % [x.name, Data.SPECIES[x.species].name]
func today() -> String: return Time.get_date_string_from_system()
func daily(day := "") -> Array:   # a new board only when the date moves forward, so turning the clock back changes nothing
	if day == "": day = today()
	if p.daily.get("day", "") < day:
		var r := RandomNumberGenerator.new(); r.seed = hash(day) + int(p.next) % 7; var pool: Array = Data.BOUNTIES.filter(func(b): return (b.k != "watch" or night_open()) and (b.k != "leg" or titan_awake(0))); var l := []; var reg := 0
		for i in 4: if unlocked_region(i): reg = i
		while l.size() < 3:
			var b: Dictionary = pool[r.randi() % pool.size()]; pool.erase(b); var n: int = r.randi_range(b.n[0], b.n[1]); l.append({"k": b.k, "n": n, "from": count(b.k), "text": b.t % n if n != 1 else (b.t % n).trim_suffix("s"), "pay": int(b.pay * (1.0 + .35 * reg)), "paid": false})
		p.daily = {"day": day, "list": l}; save()
	return p.daily.list
func settle() -> Array:   # pays whatever has been earned since last time and says what it was
	var o := []
	for b in daily(): if not b.paid and count(b.k) - b.from >= b.n: b.paid = true; p.amber += b.pay; o.append("Bounty paid: %s. +%d amber" % [b.text, b.pay])
	for f in Data.FEATS: if f.id not in p.feats and feat_count(f.k) >= f.n: p.feats.append(f.id); p.amber += f.pay; o.append("%s: %s. +%d amber" % [f.name, f.t, f.pay])
	if o.size(): save()
	return o
# ---- the Long Night: one bug, no rest, no rescue. Whatever falls there is dead.
func night_open() -> bool: return "root" in p.beaten or p.circuit > 0
func night_begin() -> void: p.night = {"bug": active().id, "wave": 1, "hp": 1.0, "gauge": 0.0, "purse": 0, "boons": [], "offer": [], "seed": rng.randi() % 1000000}; night_arm()
func night_arm() -> void:   # the next opponent is at the gate; written down before the first blow
	var n: Dictionary = p.night; n.offer = []; p.pending = {"night": true, "rival": "", "bug": n.bug, "hp": [n.hp, 1.0], "gauge": [n.gauge, 0.0], "tick": 0, "seed": int(n.seed) + int(n.wave) * 101, "fate": "kill"}; save()
func night_bug() -> Dictionary: var b: Dictionary = bug(p.night.bug).duplicate(); b.boons = p.night.boons; return b
func night_skill() -> float: return minf(.95, .22 + .045 * p.night.wave)
func night_region() -> int: return (int(p.night.wave) - 1) / 3 % 4
func night_foe() -> Dictionary:
	var n: Dictionary = p.night; var w: int = n.wave; var r := RandomNumberGenerator.new(); r.seed = int(n.seed) + w * 7717; var ks: Array = Data.SPECIES.keys(); var sp: String = ks[r.randi() % ks.size()]; var g := {}; var rar := clampi((w - 1) / 4, 0, 3)
	var slots: Array = Data.SLOTS.duplicate(); for k in mini(7, w / 2 + 1):
		var sl: String = "weapon" if k == 0 else slots[r.randi() % slots.size()]; slots.erase(sl); var pool: Array = Data.GEAR.keys().filter(func(x): return Data.GEAR[x].slot == sl and Data.GEAR[x].has("tier")); var it := {"id": 0, "key": pool[r.randi() % pool.size()], "rarity": rar}; if rar > 0: var ep := Data.etch_pool(it.key); it.etch = ep[r.randi() % ep.size()]
		g[sl] = it
	var lv: int = clampi(bug(n.bug).level - 3 + int(w * .6), 1, Data.MAX_LEVEL); return Data.grow({"id": -9, "species": sp, "name": "%s of the %s watch" % [Data.SPECIES[sp].name, _nth(w)], "level": lv, "xp": 0, "grade": mini(2, w / 5), "gear": g, "wins": 0})
func _nth(n: int) -> String: return "%d%s" % [n, "th" if n % 100 in [11, 12, 13] else {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")]
func night_won(sim: FightSim) -> Dictionary:
	var n: Dictionary = p.night; var b := bug(n.bug); var pay: int = 24 + n.wave * 14 + sim.f[0].kos / 2; var o := {"pay": pay, "wave": n.wave, "xp": 14 + n.wave * 7}; n.purse += pay; o.ups = give_xp(b, o.xp); b.wins += 1; p.wins += 1; p.bouts += 1; bump("wins"); bump("watch")
	n.hp = minf(1.0, sim.f[0].hp / sim.f[0].hpmax + .24 + .04 * work("infirmary")); n.gauge = sim.f[0].gauge * .5; n.wave += 1; p.best.night = maxi(p.best.get("night", 0), o.wave)
	var ks: Array = Data.BOONS.keys(); for k in range(ks.size() - 1, 0, -1): var j := rng.randi() % (k + 1); var t: String = ks[k]; ks[k] = ks[j]; ks[j] = t
	n.offer = ks.slice(0, 3); if n.hp < .5 and "mend" not in n.offer: n.offer[0] = "mend"
	pass_day(); p.pending = {}; save(); return o
func night_boon(k: String) -> void:
	var n: Dictionary = p.night; if k not in n.offer: return
	if k == "mend": n.hp = minf(1.0, n.hp + .45)
	else: n.boons.append(k)
	if k == "coal": n.gauge = maxf(n.gauge, 50.0)
	n.wave = int(n.wave); night_arm()
func night_leave() -> Dictionary:   # dawn: the whole purse, plus a piece of gear for every third watch survived
	var n: Dictionary = p.night; var held: int = n.wave - 1; var o := {"purse": n.purse, "items": [], "waves": held}; var pool: Array = Data.GEAR.keys().filter(func(k): return Data.GEAR[k].has("tier"))
	for k in held / 3: o.items.append(item(pool[rng.randi() % pool.size()], clampi(k, 1, 3)))
	p.stash.append_array(o.items); p.amber += n.purse; p.night = {}; p.pending = {}; save(); return o
func night_fall() -> Dictionary:
	var n: Dictionary = p.night; var b := bug(n.bug); var half: int = n.purse / 2; p.roster.erase(b); p.bouts += 1; p.amber += half; var o := {"bug": b, "wave": n.wave, "purse": half, "salvage": b.gear.values()}
	p.graves.append({"name": b.name, "species": b.species, "level": b.level, "wins": b.wins, "by": "the Long Night"}); _strip(b); pass_day(); p.active = p.roster[0].id if p.roster.size() else -1; p.night = {}; p.pending = {}; save(); return o
## Where a new bug ends up: "den", a habitat's name, or "" when there is no room anywhere.
func place(b: Dictionary) -> String:
	if add_bug(b): return "den"
	var i := vacancy(b.species); if i < 0: return ""
	if not b.has("noted"): b.noted = true; note(b.species, "linked")
	_house(b, i); return Data.HABITATS[i].name
func capture(b: Dictionary) -> bool:
	var ok := place(b) != ""
	save(); return ok
