class_name Company
## Who walks with the hero: one survivor, one beast, and the wild things that might become one (data/aids.json, data/beasts.json).
static var out := false ## true while a companion is on the road, so their help counts in Game.stats()
var run: Run; var v := {}; var ma := {}; var aid := {}; var b := {}; var ba := {}; var riding := false; var cd := 0.0; var post_cd := 8.0; var wild: Foe = null; var calm_t := 0.0; var fate := ""; var bfate := ""; var downs := 0; var was := -1; var tr_t := 0.0; var fresh: Array = []; var lines: Array = []
# --- the roster
static func t() -> Dictionary: return Game.s.town
static func able(p: Dictionary) -> bool: return not p.is_empty() and p.health > 25 and not p.sick and p.get("hurt", 0) <= 0 and p.tired < 90
static func why(p: Dictionary) -> String: return "sick" if p.sick else ("hurt" if p.get("hurt", 0) > 0 or p.health <= 25 else ("worn out" if p.tired >= 90 else ""))
static func mate() -> Dictionary:
	for p in TownSim.ppl(): if p.id is int and p.id == int(t().mate) and able(p): return p
	return {}
static func aid_of(p: Dictionary) -> Dictionary: return Promises.blend(Db.t.aids.get(Db.t.survivor_skills.get(p.get("skill", ""), {}).get("job", ""), Db.t.aids.guard), p)
func reaid() -> void: if not v.is_empty() and not ma.is_empty(): aid = aid_of(v)
static func beast(id := -1) -> Dictionary:
	for q in t().beasts: if int(q.id) == (int(t().beast) if id < 0 else id) and (id >= 0 or q.hurt <= 0): return q
	return {}
static func room() -> int: return [1, 2, 4, 6][TownSim.lvl("kennel")]
static func grown(q: Dictionary) -> float: return 1.0 + 0.1 * (int(q.lv) - 1)
static func dress(a: Actor, k: Dictionary, mul := 1.0) -> void: a.model.scale = Vector3(1, k.get("squat", 1.0), 1) * k.scale * mul; if k.has("tint"): a.param("tint", Color(k.tint))
static func bonus() -> Array: ## what they are worth to the hero's own numbers
	var o := []; var q := beast(); if not q.is_empty(): o.append(Db.t.beasts[q.kind].stats)
	var p := mate(); if out and not p.is_empty() and aid_of(p).has("stats"): o.append(aid_of(p).stats)
	return o
static func day() -> void: ## the kennel's share of the day
	for q in t().beasts.duplicate():
		var k: Dictionary = Db.t.beasts[q.kind]; q.hurt = maxi(0, int(q.hurt) - 1); var eats := int(k.eat)
		if Game.res("food") >= eats: Game.add("food", -eats); q.fed = minf(100, q.fed + 40)
		else:
			q.fed -= 34; TownSim.log_("%s went hungry." % q.name, true)
			if q.fed <= 0: t().beasts.erase(q); TownSim.log_("%s slipped its rope in the night and did not look back." % q.name, true); TownSim.mood(-1.5)
	for p in TownSim.ppl(): p.erase("away"); if p.get("hurt", 0) > 0: p.hurt = int(p.hurt) - 1; if p.hurt <= 0: p.erase("hurt"); TownSim.log_("%s is on their feet again." % p.name)
# --- on the road
func setup(r: Run) -> void:
	run = r; out = run.mode != "siege"; b = beast()
	if out: v = mate()
	if not v.is_empty():
		aid = aid_of(v); var n := Actor.new(); run.allies.add_child(n); n.setup("villager%d" % (int(v.look) % 4), 1.06); n.param("tint", Color.from_hsv(v.tint, 0.12, 1.0)); n.weapon(aid.weapon); var wed: bool = int(t().house.spouse) == int(v.id); var g := TownSim.grit(v) * (1.5 if wed else 1.0) * (1.0 + 0.08 * TownSim.rank(v, "guard")); var p := run.hero.pos + Vector3(2.2, 0, 1)
		ma = run.allies.fighter("mate", n, p, {"t": 1e9, "hp": run.hero.st.max_hp * aid.hp * (1.4 if wed else 1.0), "m": aid.m * clampf(g, 0.6, 2.2), "spd": 7.2, "r": 2.8, "rate": 0.75, "seek": 9.0 if not aid.has("shoot") else 13.0, "shoot": aid.has("shoot"), "col": Color(0.6, 1, 0.75), "down": 0.0, "help": 0.0, "name": v.name.split(" ")[0]})
	if not b.is_empty(): _join(run.hero.pos + Vector3(-2.4, 0, 1))
	refresh(true)
func refresh(full := false) -> void: var h := run.hero; var f: float = h.hp / h.st.max_hp; h.st = Game.stats(); h.hp = h.st.max_hp * (1.0 if full else f)
func _join(p: Vector3) -> void:
	var k: Dictionary = Db.t.beasts[b.kind]; var n := Actor.new(); run.allies.add_child(n); n.setup(k.model); dress(n, k, 1.0 + 0.012 * int(b.lv)); if k.has("glow"): run.fx.ring(p, 4, Color(k.glow), 0.6)
	ba = run.allies.fighter("beast", n, p, {"t": 1e9, "hp": run.hero.st.max_hp * k.hp * grown(b), "m": k.m * grown(b) * (0.7 if b.fed < 40 else 1.0), "spd": k.spd, "r": 2.6 * k.scale, "rate": 0.8, "seek": 11.0, "col": Color(k.get("glow", "ffd8a0")), "lead": 4.2, "down": 0.0, "help": 0.0, "name": b.name})
func has(k: String) -> bool: return not ma.is_empty() and ma.down <= 0 and aid.has(k)
func extra_time() -> float: return float(aid.time) if has("time") else 0.0
func take(k: String, n: int) -> int: ## more hands, more home
	var m := 1.0; if ma.is_empty(): return n
	if k == "food": m += aid.get("food", 0.0)
	if k in ["seeds", "herbs"]: m += aid.get("grow", 0.0)
	return ceili(n * (m + aid.get("carry", 0.0)))
func step(a: Dictionary, d: float, buf: PackedInt32Array) -> void: ## called for the companion and the beast in place of the usual ally rules
	var h := run.hero; var is_b: bool = a.k == "beast"
	if a.down > 0:
		a.n.tick(d); a.down -= d; var near: bool = h.pos.distance_to(a.p) < 2.8 and not h.dead; a.help = a.help + d if near else maxf(0, a.help - d * 0.5); if near and int(a.help * 6) != int((a.help - d) * 6): run.fx.burst(a.p + Vector3.UP * 0.6, Color(0.6, 1, 0.75), 3, 4)
		if a.help >= 2.0: a.down = 0; a.help = 0; a.hp = a.max * 0.5; a.n.busy = 0; a.n.play("idle"); run.fx.ring(a.p, 3, Color(0.6, 1, 0.75), 0.5); run.hud.toast("%s is up" % a.name, Color("7fe0a0")); Sfx.play("holy", -6)
		elif a.down <= 0:
			if is_b: bfate = "hurt"; run.say("%s limps away" % a.name)
			else: fate = "dead"; run.say("%s is gone" % a.name)
			a.n.queue_free(); run.allies.L.erase(a); if is_b: ba = {}
			else: ma = {}
			refresh()
		return
	if a.hp <= 0:
		if is_b and riding: ride()
		downs += 0 if is_b else 1; a.down = 20.0; a.help = 0; a.n.act("death", 1.0); a.n.busy = 99; run.say("%s is down. Stand by them" % a.name); Sfx.play("die", 0); Game.buzz(90, 0.8); return
	if run.near_n < 3 and run.foes.is_empty(): a.hp = minf(a.max, a.hp + a.max * 0.04 * d)
	if is_b and riding: a.p = h.pos; a.n.tick(d); a.n.position = h.pos; a.n.rotation.y = h.yaw; a.yaw = h.yaw; a.n.move(h.vel.length() > 0.8, h.vel.length() / 6.0); return
	run.allies._fight(a, d, buf); run.allies.blockers.append(a.p); run.allies.bl.append(a)
func tick(d: float) -> void:
	var h := run.hero; cd -= d; post_cd -= d
	if run.phase != was:
		if has("meal") and run.phase in [Run.P.LOOT, Run.P.BOSS]: h.hp = minf(h.st.max_hp, h.hp + h.st.max_hp * aid.meal); run.hud.toast("%s has something hot for you" % ma.name, Color("e8b070")); Sfx.play("pickup", 0)
		was = run.phase
	if has("heal") and cd <= 0 and h.hp < h.st.max_hp * 0.75 and not h.dead: cd = aid.every; h.hp = minf(h.st.max_hp, h.hp + h.st.max_hp * aid.heal); ma.n.act("cast", 0.6); run.fx.ring(h.pos, 2.4, Color(0.5, 1, 0.6), 0.5); run.fx.burst(h.pos + Vector3.UP, Color(0.5, 1, 0.6), 8, 4); Sfx.play("holy", -10)
	if has("ward") and cd <= 0 and h.hp < h.st.max_hp * 0.4 and not h.dead: cd = aid.every; h.shield = maxf(h.shield, h.st.max_hp * aid.ward); ma.n.act("cast", 0.6); run.fx.ring(h.pos, 3, Color(1, 0.9, 0.6), 0.6); Sfx.play("holy", -4); run.hud.toast("%s prays over you" % ma.name, Color("ffe0a0"))
	if has("post") and post_cd <= 0 and run.crowd.alive + run.foes.size() > 3: post_cd = aid.post; run.allies.turret(ma.p, {"dur": 16.0, "rate": 0.4, "r": 15.0, "col": "6ab0ff"}, h.power() * 0.7, 0); ma.n.act("cast", 0.5)
	if riding: tr_t -= d; if tr_t <= 0 and h.vel.length() > 4: tr_t = 0.22; if run.hit_area(h.pos + h.vel.normalized(), 2.1, h.power() * 0.35 * ba.m, {"kb": 7, "quiet": true, "proc": true}) > 0: Sfx.play("hoof", -4)
	if wild:
		if not is_instance_valid(wild) or wild.dead: wild = null
		elif wild.has_meta("calm"):
			calm_t -= d; if int(calm_t * 3) != int((calm_t + d) * 3): run.fx.ring(wild.pos, 2.6, Color(0.6, 1, 0.75), 0.35)
			if calm_t <= 0: run.say("It slips away"); for i in 3: run.drops.append({"p": wild.pos, "k": "food", "n": 4, "t": 0.0})
			if calm_t <= 0: scatter()
func scatter() -> void:
	if wild and is_instance_valid(wild): wild.dead = true; run.fx.burst(wild.pos + Vector3.UP, Color(0.5, 0.5, 0.5), 16, 6); wild.queue_free()
	wild = null
# --- taming
static func pick(bid: String) -> String:
	var ks: Array = Db.t.beasts.keys().filter(func(k): return Db.t.beasts[k].biome == bid); var tot := 0.0; for k in ks: tot += Db.t.beasts[k].weight
	var x := randf() * tot; for k in ks: x -= Db.t.beasts[k].weight; if x <= 0: return k
	return ks[0]
func rouse(p: Vector3, kind := "") -> bool:
	if wild: return false
	if t().beasts.size() >= room(): run.say("No room for another beast" if TownSim.lvl("kennel") > 0 else "You need a kennel for another"); return false
	if kind == "": kind = pick(run.bid)
	wild = run._foe("b_" + kind, p + Vector3(0, 0, 2.5)); run.foes.append(wild); wild.intro = 1.2; run.say(Db.t.beasts[kind].name); Sfx.play("growl", 4); run.fx.add_shake(0.5); run.hero.lock = null; return true
func calm(f: Foe) -> void: ## worn down: it stops, and waits to see what you are
	if f.has_meta("calm"): return
	f.set_meta("calm", true); f.hp = f.max_hp * 0.2; f.cur = {}; f.dash = 0; f.burn = 0; f.bleed = 0; f.ac.moving = false; f.ac.busy = 0; f.ac.play("idle"); calm_t = 12.0; run.say("It is wavering. Go to it"); run.slow = 0.4; run.fx.ring(f.pos, 6, Color(0.6, 1, 0.75), 0.7); Sfx.play("perfect", 0)
func can_pay() -> bool: return run.loot.res.get("food", 0) >= 8 or Game.res("food") >= 8
func tame() -> void:
	if wild == null: return
	if not can_pay(): run.say("It wants 8 food"); return
	if run.loot.res.get("food", 0) >= 8: run.loot.res.food -= 8
	else: Game.add("food", -8)
	var kind: String = wild.d.beast; var used: Array = t().beasts.map(func(q): return q.name); var nm: Array = Db.t.house.names.filter(func(n): return not n in used); var q := {"id": Game._uid(), "kind": kind, "name": nm.pick_random() if nm.size() > 0 else "Nameless", "lv": 1, "xp": 0.0, "fed": 100.0, "hurt": 0}; t().beasts.append(q); fresh.append(q)
	var p := wild.pos; wild.dead = true; wild.queue_free(); wild = null; run.fx.beam(p, 1.6, 10, Color(0.6, 1, 0.75), 1.0); run.fx.ring(p, 7, Color(0.6, 1, 0.75), 0.8); Sfx.play("holy", 2); Game.buzz(120, 0.9); run.say("%s is yours" % q.name)
	if ba.is_empty(): b = q; bfate = ""; t().beast = q.id; _join(p); refresh()
	else: lines.append("%s, %s, found its own way to the kennel." % [q.name, Db.t.beasts[kind].name.to_lower()])
# --- riding
func can_ride() -> bool: return not ba.is_empty() and ba.down <= 0 and int(Db.t.beasts[b.kind].ride) == 1 and run.hero.mech != "charge" and not run.hero.dead
func ride() -> void:
	var h := run.hero; if not riding and (not can_ride() or h.pos.distance_to(ba.p) > 16): return
	riding = not riding; h.mounted = riding; h.ac.seat(riding); var k: Dictionary = Db.t.beasts[b.kind]; h.ac.position.y = 1.27 * k.scale * k.get("squat", 1.0) - 0.98 if riding else 0.0; h.ac.rotation.x = 0; run.fx.ring(h.pos, 3, Color(1, 0.85, 0.5), 0.4); Sfx.play("hoof", 2)
# --- home again
func finish(r: Dictionary) -> Array:
	out = false; var away: bool = run.mode == "forest"; if riding: ride()
	if not v.is_empty():
		if fate == "dead": TownSim.kill(v, "did not come home from the road."); t().mate = 0; lines.append("%s died out there. The town will want to know why." % v.name)
		else:
			House.warm(v, 9 if r.get("win", false) else 4); v.tired = clampf(v.tired + 14, 0, 100); if away: v.away = true
			TownSim.learn(v, "guard", 1.5); var hit: bool = downs > 0 or r.get("dead", false)
			if hit: v.hurt = 3 if r.get("dead", false) else 2; v.health = minf(v.health, 45); v.fear = clampf(v.fear + 20, 0, 100); lines.append("%s came home hurt, and needs %s." % [v.name, "a day" if v.hurt <= 2 else "%d days" % (int(v.hurt) - 1)])
			else: v.sanity = minf(100, v.sanity + 5); lines.append("%s walked home beside you. You know each other better now." % v.name)
			if aid.has("lore") and r.get("win", false): var l := Game.unlock_lore("relic"); if l != "": run.loot.lore.append(l)
	if not b.is_empty() and b in t().beasts:
		if bfate == "hurt": b.hurt = 3; lines.append("%s crawled home on its own. It needs a few days." % b.name)
		var up := 0; b.xp += run.kills * 0.12 + run.elites * 4 + (30 if r.get("boss", false) else 0); while int(b.lv) < 10 and b.xp >= 40 + 25 * int(b.lv): b.xp -= 40 + 25 * int(b.lv); b.lv = int(b.lv) + 1; up += 1
		if up > 0: lines.append("%s has grown: level %d." % [b.name, b.lv])
	for q in fresh: lines.append("%s the %s belongs to Ashwick now." % [q.name, Db.t.beasts[q.kind].name])
	return lines
