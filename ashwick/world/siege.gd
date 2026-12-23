class_name Siege extends RefCounted
## A night siege. Stage 0: the field and the wall, with whatever the player built there. Stage 1: the wall is down and Ashwick stands or falls in the square.
## About three in five attackers ignore the hero and go for the wood (see Crowd.step). Defenses and people carry over from Game.s.town.
const COLS := 9; const ROWS := 3; const WALL_Z := -12.6
var run: Run; var stage := 0; var share := 3; var stop := 1.5; var plan := {}; var defs: Array = []; var solid: Array = []; var folk: Array = []; var lost: Array = []; var unit := 10.0; var t_end := 90.0; var hot := Vector3.INF; var hot_t := 0.0; var heat := PackedFloat32Array(); var wallk := 1.0; var said := 100.0; var elite_at := 0; var falling := false
static func spot(k: String) -> Vector3: ## where a slot is on the field
	if k.begins_with("w"): return Vector3([0.0, -9.0, 9.0, -18.0, 18.0][int(k.substr(1))], 0, -15.6)
	var a := k.split(","); return Vector3((int(a[0]) - 4) * 5.0, 0, [-7.6, -1.6, 4.4][int(a[1])])
func setup(r: Run) -> void:
	run = r; plan = TownSim.siege_plan(); t_end = plan.time; elite_at = plan.elite; heat.resize(COLS); wallk = 1.0 / (1.0 + 0.35 * TownSim.lvl("walls")) * (1.0 - TownSim.safety() / 200.0); run.wall = 100.0; for i in COLS: solid.append([])
	for k: String in Game.s.town.defs: _raise(k, Game.s.town.defs[k])
	for v in TownSim.ppl(): if v.post != "" and (v.post.begins_with("w") or Game.s.town.defs.has(v.post)): _stand(v, spot(v.post), v.post)
	for s in folk: for o in defs: if o.key == s.key: o.man = s
func _raise(k: String, d: Dictionary) -> void:
	var T: Dictionary = Db.t.defenses[d.k]; var p := spot(k); var n := Models.inst(T.model); run.add_child(n); n.position = p; n.scale = Vector3.ONE * (0.92 + 0.08 * d.lv); var mx: float = T.hp * [1.0, 1.6, 2.4][int(d.lv) - 1]; var o := {"key": k, "k": d.k, "lv": int(d.lv), "max": mx, "hp": mx * maxf(0.15, d.hp), "p": p, "n": n, "cd": randf() * 2, "on": 0.0, "man": {}, "dead": false}; defs.append(o)
	if T.block: solid[int(k.split(",")[0])].append(o); for q in ([-1.6, 0.0, 1.6] if d.k == "barricade" else [0.0]): run.forest.block(p.x + q, p.z, 0.95)
func _stand(v: Dictionary, p: Vector3, k: String) -> void:
	var a := Actor.new(); run.add_child(a); a.setup("villager%d" % (int(v.look) % 4), 1.0); a.param("tint", Color.from_hsv(v.tint, 0.12, 1.0)); a.weapon("w_bow"); var on: bool = k.begins_with("w"); if k != "" and not on: p += Vector3(1.5 if Game.s.town.defs[k].k != "ballista" else 0.0, 0, -2.0)
	folk.append({"v": v, "a": a, "p": p, "y": 1.9 if on else 0.0, "key": k, "hp": 100.0, "cd": randf() * 2, "grit": TownSim.grit(v), "back": false}); a.position = p + Vector3(0, 1.9 if on else 0.0, 0); a.rotation.y = 0.0
func edge() -> Vector3: ## where they come from
	if stage > 0: var a := randf() * TAU; return Vector3(cos(a), 0, sin(a)) * randf_range(24, 31)
	return Vector3(randf_range(-23, 23), 0, randf_range(19, 31))
func aim(x: float, z: float) -> Vector3: ## what this one is walking toward
	if stage > 0: return Vector3.ZERO
	var c := clampi(roundi(x / 5.0) + 4, 0, COLS - 1); var b := Vector3(clampf(x, -26, 26), 0, WALL_Z)
	for o in solid[c]: if o.p.z < z + 0.4 and o.p.z > b.z: b = Vector3(clampf(x, o.p.x - 1.7, o.p.x + 1.7), 0, o.p.z)
	return b
func gnaw(x: float, z: float, m: float, i: int) -> void:
	if stage > 0: run.wall -= m * 0.24; return
	var c := clampi(roundi(x / 5.0) + 4, 0, COLS - 1); heat[c] += m
	for o in solid[c]:
		if absf(o.p.z - z) < 2.6: _wear(o, m); if o.k == "barricade": run.crowd.hurt(i, unit * 0.16 * o.lv, 0, 1.5); return
		if o.dead: return
	if z < WALL_Z + 9.5: run.wall -= m * 0.085 * wallk
func _wear(o: Dictionary, m: float) -> void:
	if o.dead: return
	o.hp -= m; if o.hp > 0: return
	o.dead = true; o.hp = 0.0; run.fx.burst(o.p + Vector3.UP, Color(0.6, 0.45, 0.3), 20, 9); Sfx.play("boom", -8); run.fx.add_shake(0.25); run.hud.toast("%s broken" % Db.t.defenses[o.k].name, Color("ff9a6a")); o.n.visible = false; for a in solid: a.erase(o)
	for q in ([-1.6, 0.0, 1.6] if o.k == "barricade" else [0.0]): run.forest.unblock(o.p.x + q, o.p.z)
func tick(d: float) -> void:
	var t := run.time; unit = 26.0 * run.crowd.hpmul; run.timer = maxf(0, t_end - t); run.meter = clampf(1.0 - run.timer / t_end, 0, 1); run.crowd.hpmul = run.hp0 * (1.0 + minf(1.2, run.kills / 500.0))
	var want := lerpf(45, plan.want, minf(1, t / 45.0)) * (1.0 if stage == 0 else 0.62); run.spawn_acc += d * float(plan.rate); while run.spawn_acc > 1: run.spawn_acc -= 1; if run.crowd.alive < want: run._spawn()
	if run.kills >= elite_at: elite_at += int(plan.elite); run._elite()
	for o in defs: if not o.dead: _work(o, d)
	for i in range(folk.size() - 1, -1, -1): _fight(folk[i], d)
	if stage == 0 and TownSim.lvl("watchtower") > 0 and int(t * 60) % maxi(12, 66 - TownSim.lvl("watchtower") * 14) == 0: var j := randi() % maxi(1, run.crowd.n); if run.crowd.st[j] == 1: var p := run.crowd.pos(j); run.fx.beam(p, 0.2, 6, Color(1, 0.8, 0.4), 0.25); run.hit_area(p, 2.0, unit * 0.8, {"kb": 4, "proc": true, "quiet": true})
	hot_t -= d; if hot_t <= 0: hot_t = 1.0; for i in COLS: heat[i] *= 0.6
	hot = Vector3.INF
	if stage == 0: hot = _worst()
	if run.wall < said - 25: said = floorf(run.wall / 25.0) * 25.0 + 0.01; run.say(("The wall is giving way" if stage == 0 else "They are at the well") if run.wall > 0 else run.msg); Sfx.play("drum", 2); if stage > 0: _taken()
	if run.hero.dead: return
	if run.wall <= 0:
		if stage == 0: breach(false)
		else: run._end({"win": false})
	elif t >= t_end: run.phase = Run.P.DONE; run.crowd.flee = true; run.say("Dawn" if stage > 0 else "The wall held"); Sfx.play("bell"); run.later(4.0, func(): run._end({"win": true}))
func _worst() -> Vector3:
	var b := 0; for i in COLS: if heat[i] > heat[b]: b = i
	return Vector3((b - 4) * 5.0, 0, WALL_Z + 2) if heat[b] > 9.0 else Vector3.INF
func _work(o: Dictionary, d: float) -> void:
	o.cd -= d; var L: float = o.lv; var manned: bool = not o.man.is_empty()
	match o.k:
		"barricade": if manned: o.hp = minf(o.max, o.hp + 1.2 * o.man.grit * d)
		"pit": if o.cd <= 0: o.cd = 0.5; _wear(o, run.hit_area(o.p, 2.2, unit * 0.3 * (1 + 0.35 * L), {"kb": 0.2, "proc": true, "quiet": true, "st": {"freeze": 0.8}}) * 0.16)
		"salt": if o.cd <= 0: o.cd = 0.5; var c := run.crowd; var k := c.near(o.p.x, o.p.z, 2.9, run.buf); var ids := run.buf.slice(0, k); for j in ids: c.status(j, "freeze", 1.1); c.hurt(j, unit * (0.34 if c.types[c.ty[j]].get("demon", 0) else 0.07) * L)
		"trench":
			if o.on > 0:
				o.on -= d; if int(o.on * 14) != int((o.on + d) * 14): run.fx.burst(o.p + Vector3(randf_range(-2.1, 2.1), 0.2, randf_range(-0.5, 0.5)), Color(1, 0.45, 0.12), 4, 6)
				if o.cd <= 0: o.cd = 0.45; run.hit_area(o.p, 2.7, unit * 0.42 * (1 + 0.3 * L), {"kb": 0.5, "proc": true, "quiet": true, "st": {"burn": 2.0}}); if o.on <= 0: o.cd = 13.0 - 2.0 * L - (3.0 if manned else 0.0)
			elif o.cd <= 0: o.cd = 0.3; if run.crowd.near(o.p.x, o.p.z, 2.6, run.buf) >= 5: o.on = 4.0 + L; o.cd = 0.0; _wear(o, 5.0); Sfx.play("fire", -4); run.fx.pool(o.p, 2.6, Color(1, 0.4, 0.1), 4.0 + L)
		"ballista": if o.cd <= 0: o.cd = _bolt(o, L, manned)
	if o.k == "salt" and o.cd == 0.5: _wear(o, 0.1)
func _bolt(o: Dictionary, L: float, manned: bool) -> float:
	var g: Vector3 = _near(o.p, 30.0); if g == Vector3.INF: return 0.4
	var v: Vector3 = (g - o.p).normalized(); o.n.rotation.y = atan2(v.x, v.z); Sfx.play("arrow", -2, 0.1); run.shots.append({"p": o.p + Vector3(0, 1.2, 0), "v": v * 36, "r": 0.85, "life": 0.95, "dmg": unit * (1.5 + 0.6 * L), "pierce": 5 + 3 * int(L), "hit": {}, "o": {"kb": 7, "proc": true}, "col": Color(1, 0.85, 0.5)})
	return (2.5 - 0.3 * L) / maxf(0.5, o.man.grit) if manned else 7.0
func _near(p: Vector3, r: float) -> Vector3:
	var best := Vector3.INF; var bd := r * r
	for f in run.foes: if not f.dead and f.pos.distance_squared_to(p) < bd: bd = f.pos.distance_squared_to(p); best = f.pos
	if best != Vector3.INF: return best
	var c := run.crowd; for i in c.n: if c.st[i] == 1: var dx := c.px[i] - p.x; var dz := c.pz[i] - p.z; var q := dx * dx + dz * dz; if q < bd: bd = q; best = Vector3(c.px[i], 0, c.pz[i])
	return best
func _fight(s: Dictionary, d: float) -> void:
	s.a.tick(d); if s.back: s.p.z -= 4.0 * d; s.a.position = s.p; s.a.rotation.y = PI; s.a.move(true, 1.3); if s.p.z < -13.5: s.a.queue_free(); folk.erase(s)
	if s.back: return
	s.cd -= d; if s.cd <= 0:
		var g: Vector3 = _near(s.p, 21.0 if s.y > 0 else 15.0); s.cd = 0.5
		if g != Vector3.INF: var v: Vector3 = (g - s.p).normalized(); s.a.rotation.y = atan2(v.x, v.z); s.a.act("shoot", 0.5); s.cd = randf_range(1.2, 1.7); run.shots.append({"p": s.p + Vector3(0, 1.2, 0), "v": v * 26, "r": 0.4, "life": 0.8, "dmg": unit * 0.62 * s.grit, "pierce": 0, "hit": {}, "o": {"kb": 2, "proc": true}, "col": Color(0.85, 0.9, 1)})
	var n := run.crowd.near(s.p.x, s.p.z, 1.7, run.buf) if s.y == 0 else (4 if run.wall < 35 and randf() < 0.25 else 0); s.hp -= n * 2.4 * d
	if s.hp <= 0: _dies(s); return
	if stage == 0 and s.y == 0 and s.hp < 45 and not s.has("held"): s.held = true; if randf() < 0.7: s.back = true; run.hud.toast("%s falls back" % s.v.name, Color("e8d8a0")); for o in defs: if is_same(o.man, s): o.man = {}
func _dies(s: Dictionary) -> void:
	folk.erase(s); lost.append(s.v); run.hud.toast("%s is dead" % s.v.name, Color("ff6a5a")); run.fx.burst(s.p + Vector3.UP, Color(0.6, 0.05, 0.05), 14, 7); s.a.act("death", 1.2); s.a.busy = 99; run.later(3.0, s.a.queue_free); Sfx.play("die", -2)
	for o in defs: if is_same(o.man, s): o.man = {}
func _taken() -> void: if folk.size() > 1: _dies(folk.pick_random()) # every quarter of the square costs somebody
func breach(down: bool) -> void: ## the wall is lost. Everyone who can still stand falls back to the well
	if stage > 0 or run.over: return
	stage = 1; share = 2; stop = 2.4; said = 100.0; hot = Vector3.INF; run.wall = 100.0; run.fader = 1.0; run.crowd.clear_all(); for f in run.foes: f.dead = true; f.queue_free()
	run.foes.clear(); run.drops_home(); run.shots.clear(); run.eshots.clear(); run.hazards.clear(); run.waves.clear(); run.zones.clear(); run.hero.lock = null; for o in defs: o.n.queue_free()
	keep(); defs.clear(); for a in solid: a.clear()
	for s in folk: s.a.queue_free()
	folk.clear(); t_end = run.time + clampf(t_end - run.time, 45.0, 60.0); var old := run.forest; var b: Dictionary = run.biome.duplicate(true); b.ground = "town"; b.path = "57493a"; b.c0 = "20241e"; b.c1 = "39402f"; b.fog = "4a3028"; b.sun = "ff9a6a"; run.forest = Forest.new(); run.remove_child(old); old.queue_free(); run.add_child(run.forest); run.forest.build(b, 77, "square")
	var h := run.hero; h.pos = Vector3(0, 0, 4.5); h.kb = Vector3.ZERO; run.cam_p = h.pos; h.dead = false; h.ac.busy = 0; h.ac.play("idle"); h.hp = maxf(h.hp, h.st.max_hp * (0.55 if down else 0.7)); h.iframe = 2.5; h.ult = 100.0; run.omens.due += 1
	var P := TownSim.ppl().filter(func(v): return not v in lost); P.sort_custom(func(x, y): return TownSim.grit(x) > TownSim.grit(y)); for i in mini(P.size(), 9): var a := i * TAU / mini(P.size(), 9) + 0.5; _stand(P[i], Vector3(cos(a), 0, sin(a)) * 3.4, "")
	run.say("The wall is down. Hold the square"); Sfx.play("bell", 4); Sfx.play("horn", 0); Game.buzz(200, 1.0); for i in 30: run._spawn()
func keep() -> void: ## the state of the field goes home with everyone else
	for o in defs: var d := TownSim.def_at(o.key); if not d.is_empty(): d.hp = clampf(o.hp / o.max, 0.0, 1.0)
