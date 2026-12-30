class_name Omens extends RefCounted
## Powers for one run. Data in omens.json; class omens are drawn live from the class skill tree (any flag you do not own yet).
const MILES := {"forest": [40, 110, 200], "siege": [80, 300, 700, 1300, 2100], "raid": [40, 110, 200]}
var run: Run; var have := {}; var flags := {}; var rerolls := 1; var due := 0; var mile := 0; var picked: Array = []; var cards: Array = []; var foe_dmg := 0.0
var t := {}; var ang := 0.0; var tithe := 0; var buf := PackedInt32Array(); var crown_cd := 0.0
func rank(id: String) -> int: return have.get(id, 0)
func actr(act: String) -> int: ## rank of the active omen that drives this behaviour
	for id in have: if Db.t.omens[id].get("act", "") == act: return have[id]
	return 0
func modded(act: String) -> bool:
	for id in have: if Db.t.omens[id].get("mod", "") == act: return true
	return false
func on_kills(n: int) -> void:
	var m: Array = MILES[run.mode]
	while mile < m.size() and n >= m[mile]: mile += 1; due += 1
func open_ids(wager: int) -> Array:
	var ranged: bool = run.hero.weapon.combo[0].has("shot")
	return Db.t.omens.keys().filter(func(k): var o: Dictionary = Db.t.omens[k]; return not o.has("need") and int(o.get("wager", 0)) == wager and rank(k) < int(o.max) and (ranged or not o.has("ranged")))
func roll() -> Array: ## three different cards: a fusion if one is ready, often a class omen, sometimes a wager
	var out := []
	var fus: Array = Db.t.omens.keys().filter(func(k): var o: Dictionary = Db.t.omens[k]; return o.has("need") and rank(k) == 0 and o.need.all(func(q): return rank(q) > 0))
	if fus.size() > 0: out.append(card(fus.pick_random()))
	var T: Dictionary = Db.t.trees[Game.s.cls]
	var cl: Array = T.keys().filter(func(k): return (T[k].has("mod") and int(T[k].y) == 2 and int(k[1]) in run.hero.craft.kit and run.hero.craft.form[int(k[1]) - 1] == "") or (k.begins_with("k_") and Game.rank(k) == 0 and Game.rank(T[k].no) == 0 and not run.hero.craft.extra.has(k) and not run.hero.craft.extra.has(T[k].no)))
	if cl.size() > 0 and randf() < 0.6: var nk: String = cl.pick_random(); var n: Dictionary = T[nk]; out.append({"id": "", "node": nk, "flag": n.flag, "name": n.name, "desc": n.desc, "col": Game.cls().res.col, "kind": Game.cls().name + " omen", "rank": 0, "max": 1})
	var wg: Array = open_ids(1)
	if wg.size() > 0 and out.size() < 2 and picked.size() > 0 and randf() < 0.25: out.append(card(wg.pick_random()))
	var pool: Array = open_ids(0); pool.shuffle()
	pool.sort_custom(func(a, b): return weight(a) > weight(b))
	for k in pool: if out.size() < 3: out.append(card(k))
	out.shuffle(); return out
func weight(k: String) -> float: ## lean toward ranks of what you hold and the missing half of a fusion, without forcing it
	var w := hash("%s%d%d" % [k, picked.size(), run.salt + rerolls]) % 1000 / 1000.0
	if have.has(k): w += 0.18
	for f in Db.t.omens: var o: Dictionary = Db.t.omens[f]; if o.has("need") and k in o.need and not have.has(k) and o.need.any(func(q): return have.has(q)): w += 0.2
	return w
func card(k: String) -> Dictionary: var o: Dictionary = Db.t.omens[k]; return {"id": k, "flag": "", "name": o.name, "desc": o.desc, "col": o.col, "kind": "Fusion" if o.has("need") else ("Wager" if o.has("wager") else "Omen"), "rank": rank(k), "max": int(o.max)}
func take(c: Dictionary) -> void:
	picked.append(c.name); cards.append(c)
	if c.has("node"):
		run.hero.craft.extra[c.node] = 1; run.hero.craft.build(); if c.flag != "": flags[c.flag] = true
	else:
		var o: Dictionary = Db.t.omens[c.id]; have[c.id] = rank(c.id) + 1; foe_dmg += o.get("foe_dmg", 0.0)
		if o.has("stats"): run.hero.buffs.append({"s": o.stats, "t": INF})
		if o.get("act", "") == "hound": run.allies.summon("dog", 9999.0, 0.7)
	run.fx.ring(run.hero.pos, 7, Color(c.col), 0.7); run.fx.beam(run.hero.pos, 1.0, 11, Color(c.col), 0.8); Sfx.play("omen", 1)
func every(k: String, d: float, gap: float) -> bool:
	t[k] = t.get(k, gap * 0.5) - d
	if t[k] > 0: return false
	t[k] = gap; return true
func hit(p: Vector3, r: float, m: float, o := {}) -> int: return run.hit_area(p, r, run.hero.power() * m, {"kb": 3, "proc": true, "quiet": true}.merged(o, true))
func prey(r: float) -> Vector3: ## somebody nearby worth striking
	var h := run.hero
	if run.foes.size() > 0 and randf() < 0.4: var f: Foe = run.foes.pick_random(); if not f.dead and f.pos.distance_to(h.pos) < r: return f.pos
	var k := run.crowd.near(h.pos.x, h.pos.z, r, buf); if k > 0: return run.crowd.pos(buf[randi() % k])
	return Vector3.INF
func tick(d: float) -> void:
	if have.is_empty() or run.hero.dead: return
	var h := run.hero; var fx := run.fx; var fight: bool = run.crowd.alive + run.foes.size() > 0; crown_cd -= d
	for id in have:
		var r: int = have[id]
		match Db.t.omens[id].get("act", ""):
			"orbit":
				var n := 2 + 2 * r; var R := 3.0 * (1.7 if modded("orbit") else 1.0); ang += d * 3.4; var bite := every(id, d, 0.28)
				for i in n:
					var a := ang + i * TAU / n; var p := h.pos + Vector3(cos(a), 0, sin(a)) * R; fx.orb(p + Vector3(0, 1, 0), 0.55, Color(1, 0.92, 0.75) if not modded("orbit") else Color(0.6, 0.85, 1))
					if bite and fight: hit(p, 1.15, 0.45 + 0.08 * r, {"st": {"freeze": 1.5}} if modded("orbit") else {})
			"bolt":
				if fight and every(id, d, 1.5 / (0.6 + 0.4 * r)):
					for i in 1 + r / 2:
						var p := prey(15); if p == Vector3.INF: continue
						fx.beam(p, 0.45, 14, Color(0.6, 0.8, 1), 0.3); fx.ring(p, 2.8, Color(0.6, 0.8, 1), 0.3); fx.burst(p, Color(0.7, 0.85, 1), 6, 10, 0.3); hit(p, 2.6, 1.4 * (3.0 if modded("bolt") else 1.0), {"st": {"stun": 1.0}} if modded("bolt") else {}); Sfx.play("crit", -8)
			"frost": if fight and every(id, d, 6.0): var R := 4.5 + 1.3 * r; fx.ring(h.pos, R, Color(0.65, 0.88, 1), 0.7); fx.burst(h.pos, Color(0.7, 0.9, 1), 16, 9); hit(h.pos, R, 0.8, {"st": {"freeze": 2.6}, "kb": 1}); Sfx.play("holy", -12)
			"trail": if h.vel.length() > 2 and every(id, d, 0.34): run.zones.append({"p": h.pos, "r": 1.7, "t": 3.0, "tick": 0.5, "n": 0.0, "dmg": h.power() * (0.22 + 0.12 * r), "o": {"kb": 0, "quiet": true, "proc": true, "st": {"burn": 1.0}}, "follow": false, "col": Color(1, 0.45, 0.1), "beam": false, "weak": false, "still": true}); fx.pool(h.pos, 1.7, Color(1, 0.42, 0.08), 3.0)
			"crows":
				if fight and every(id, d, 1.5):
					var n := (1 + 2 * r) * (2 if modded("crows") else 1)
					for i in n:
						var p := prey(14); if p == Vector3.INF: break
						var v := (p - h.pos).normalized(); run.shots.append({"p": h.pos + Vector3(0, 1.6, 0), "v": v * 22, "r": 0.55, "life": 0.8, "dmg": h.power() * 0.6, "pierce": 12 if modded("crows") else 1, "hit": {}, "o": {"kb": 2, "proc": true}, "col": Color(0.55, 0.5, 0.8)})
			"aura":
				var R := (2.6 + 0.6 * r) * (1.8 if modded("aura") else 1.0)
				if every(id + "v", d, 0.5): fx.pool(h.pos, R, Color(1, 0.6, 0.2) * 0.45, 0.55)
				if fight and every(id, d, 0.5): hit(h.pos, R, (0.14 + 0.07 * r) * (3.0 if modded("aura") else 1.0), {"kb": 0, "st": {"burn": 1.5}})
			"stars":
				if fight and every(id, d, 5.2 - 1.1 * r):
					for i in 3 if modded("stars") else 1:
						var best := Vector3.INF; var bn := -1
						for q in 5: var p := prey(14); if p != Vector3.INF: var c := run.crowd.near(p.x, p.z, 3.5, run.buf2); if c > bn: bn = c; best = p
						if best == Vector3.INF: continue
						fx.tele_circle(best, 4, 0.55, Color(1, 0.75, 0.35)); run.later(0.55 + i * 0.15, func(): fx.beam(best, 1.6, 16, Color(1, 0.85, 0.55), 0.45); fx.ring(best, 5, Color(1, 0.75, 0.4), 0.5); fx.burst(best, Color(1, 0.7, 0.35), 18, 12); fx.add_shake(0.35); hit(best, 4, 2.6, {"kb": 8, "launch": 7.0}); Sfx.play("boom", -4))
			"dead":
				if fight and every(id, d, 5.0):
					var k := run.crowd.near(h.pos.x, h.pos.z, 12, buf); fx.ring(h.pos, 12, Color(0.5, 1, 0.75) * 0.5, 0.8)
					for q in mini(k, 1 + 3 * r): var i := buf[randi() % k]; run.crowd.poss[i] = 7.0; run.crowd.tgt[i] = -1
			"spears":
				if fight and every(id, d, 4.6 - 0.9 * r):
					for i in 10: var a := i * TAU / 10; var p := h.pos + Vector3(cos(a), 0, sin(a)) * 3.6; fx.beam(p, 0.22, 3.4, Color(0.85, 0.8, 0.7), 0.35)
					hit(h.pos, 4.8, 1.3, {"kb": 7, "launch": 6.0, "st": {"bleed": 3.0}}); Sfx.play("hit1", -2)
func on_kill() -> void:
	var r := actr("tithe"); var h := run.hero
	if r > 0:
		tithe += 1
		if tithe >= (15 if modded("tithe") else 40): tithe = 0; h.hp = minf(h.st.max_hp, h.hp + h.st.max_hp * (0.05 + 0.03 * r)); run.fx.ring(h.pos, 6, Color(1, 0.2, 0.2), 0.5); run.later(0.05, func(): hit(h.pos, 6, 1.4, {"kb": 8}))
	r = actr("last"); if r > 0 and h.hp < h.st.max_hp * 0.4: h.hp += h.st.max_hp * 0.006
func on_finish(p: Vector3) -> void: ## a combo finisher landed
	var r := actr("echo"); if r > 0: run.later(0.22, func(): run.fx.ring(p, 7.5, Color(0.7, 0.45, 1), 0.5); hit(p, 7.5, 0.7 + 0.45 * r, {"kb": 7}); Sfx.play("bell", -14))
func on_hurt() -> void:
	var r := actr("crown"); if r > 0 and crown_cd <= 0: crown_cd = 0.8; var h := run.hero; run.later(0.03, func(): run.fx.ring(h.pos, 5, Color(0.55, 1, 0.4), 0.4); hit(h.pos, 5, 1.0 + 0.7 * r, {"kb": 9}))
func dmg_mul() -> float: var r := actr("last"); return 1.0 + (0.2 + 0.2 * r if r > 0 and run.hero.hp < run.hero.st.max_hp * 0.4 else 0.0)
