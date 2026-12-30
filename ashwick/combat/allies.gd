class_name Allies extends Node3D
## Spirits, posts, traps and spectral riders.
var run: Run; var L: Array = []; var blockers := PackedVector3Array(); var bl: Array = []
func count(k := "") -> int: return L.filter(func(a): return a.k in ["sheep", "dog"] or a.k == "call" and run.hero.mech == "flock" if k == "" else a.k == k).size()
func _ghost(m: String, p: Vector3, col: Color, sc := 1.0) -> Actor: var a := Actor.new(); add_child(a); a.setup(m, sc); a.param("ghost", 0.8); a.param("tint", col); a.position = p; return a
func summon(k: String, dur: float, mult: float) -> void:
	if count() >= 12: return
	var p := run.hero.pos + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5)); L.append({"k": k, "p": p, "t": dur, "hp": run.hero.st.max_hp * (0.7 if k == "sheep" else 1.0), "m": mult, "cd": 0.0, "n": _ghost(k, p, Color(0.55, 0.75, 1), 0.8 if k == "sheep" else 0.95), "a": randf() * TAU}); run.fx.beam(p, 0.7, 5, Color(0.5, 0.7, 1), 0.4)
func bind(id: String, p: Vector3, dur: float, mult: float, sk: int, lesser := false, boom := []) -> void: ## an elite in Solomon's service
	var mine := L.filter(func(a): return a.k == "bound" and not a.lesser); if not lesser and mine.size() >= (3 if run.hero.flag("more_seals") else 2): mine[0].t = 0
	if lesser and L.filter(func(a): return a.k == "bound" and a.lesser).size() >= 6: return
	var d: Dictionary = Db.t.enemies[id]; var sc: float = d.scale * (0.72 if lesser else 0.95); var n := _ghost(d.model, p, Color(1, 0.75, 0.35) if not lesser else Color(0.75, 0.45, 1), sc); n.param("ghost", 0.35 if not lesser else 0.7); if d.get("weapon", "") != "": n.weapon(d.weapon)
	fighter("bound", n, p, {"t": dur, "hp": run.hero.st.max_hp * (1.6 if not lesser else 0.8), "m": mult, "spd": maxf(6.0, d.speed * 1.4), "r": 3.4 * sc / 1.3, "rate": 1.0, "seek": 11.0, "skill": sk, "lesser": lesser, "boom": boom, "col": Color(1, 0.75, 0.35)})
	run.fx.beam(p, 1.2, 9, Color(1, 0.75, 0.35), 0.6); run.fx.ring(p, 4, Color(1, 0.75, 0.35), 0.5)
func call_up(s: Dictionary, p: Vector3, plus: float, sk: int, o: Dictionary) -> void: ## something from a form: rams, boars, a demon out of a brass vessel
	var mine := L.filter(func(a): return a.k == "call" and a.skill == sk); if mine.size() >= int(s.n) * 2: mine[0].t = 0
	var big: float = s.get("scale", 1.0); var col := Color(s.col); var n := _ghost(s.model, p, col, big); n.param("ghost", 0.75 if s.has("ghost") or run.hero.mech == "flock" else 0.25); if s.has("weapon"): n.weapon(s.weapon)
	var a := fighter("call", n, p, {"t": float(s.dur), "hp": run.hero.st.max_hp * s.get("hp", 1.0), "m": s.mult * (1.0 + plus), "spd": s.get("spd", 8.0), "r": s.get("r", 3.0), "rate": s.get("rate", 1.0), "seek": s.get("seek", 12.0), "skill": sk, "col": col, "o": o.merged({"kb": s.get("kb", 5)}, true), "boom": s.get("boom", []), "lead": 3.0 + big}); if s.has("shoot"): a.shoot = true
	run.fx.beam(p, 0.7 * big, 8, col, 0.6); run.fx.ring(p, 2.5 * big, col, 0.5)
func fighter(k: String, n: Actor, p: Vector3, o: Dictionary) -> Dictionary: ## anything that walks with the hero and hits things
	var a := {"k": k, "p": p, "n": n, "cd": randf() * 0.5, "a": randf() * TAU, "max": o.hp, "yaw": 0.0}.merged(o); L.append(a); return a
func struck(p: Vector3, r: float, v: float) -> void: ## an elite's blow lands on whoever is standing there
	for a in L: if a.has("spd") and a.hp > 0 and not (a.k == "beast" and run.co.riding) and a.p.distance_to(p) < r: a.hp -= v * 0.7; a.n.hit_flash(Color(1, 0.2, 0.15))
func _fight(a: Dictionary, d: float, buf: PackedInt32Array) -> void:
	var h := run.hero; a.cd -= d; a.n.tick(d); a.a += d * 0.25; var tp := Vector3.INF; var bd: float = a.seek; var big := false
	for f in run.foes: if not f.dead and f.intro <= 0 and not f.d.has("ward") and not f.has_meta("calm"): var l: float = f.pos.distance_to(a.p) - 2.0; if l < bd: bd = l; tp = f.pos; big = true
	if not big: var k := run.crowd.near(a.p.x, a.p.z, a.seek, buf); for q in mini(k, 40): var p := run.crowd.pos(buf[q]); var l := p.distance_to(a.p); if l < bd and run.crowd.poss[buf[q]] <= 0: bd = l; tp = p
	if a.p.distance_to(h.pos) > 14.0: tp = Vector3.INF
	if a.p.distance_to(h.pos) > 30.0: a.p = h.pos + Vector3(2, 0, 1)
	var sh: bool = a.get("shoot", false); var reach: float = 11.0 if sh else a.r + (1.2 if big else 0.0); var goal: Vector3 = tp if tp != Vector3.INF else h.pos + Vector3(cos(a.a), 0, sin(a.a) if a.get("lead", 3.4) < 4.4 else -absf(sin(a.a))) * a.get("lead", 3.4); var to: Vector3 = goal - a.p; to.y = 0; var l := to.length(); var stop: float = reach * 0.75 if tp != Vector3.INF else 0.8; var go := l > stop
	if sh and tp != Vector3.INF and l < 5.0: to = -to; go = true
	if go: a.p += to.normalized() * minf(l * 4.0, a.spd) * d; var q := run.forest.push(a.p.x, a.p.z, 0.4, true); a.p = Vector3(q.x, 0, q.y)
	if l > 0.3: a.yaw = lerp_angle(a.yaw, atan2(goal.x - a.p.x, goal.z - a.p.z), minf(1, d * 9))
	a.n.move(go, a.spd / 5.6); a.n.position = a.p + Vector3.UP * run.forest.high(a.p.x, a.p.z); a.n.rotation.y = a.yaw
	if a.cd <= 0 and tp != Vector3.INF and l < reach + 0.4:
		a.cd = a.rate; var v: float = h.power() * a.m
		if sh: a.n.act("shoot", 0.4); var dir: Vector3 = (tp - a.p).normalized(); run.shots.append({"p": a.p + Vector3(0, 1.1, 0), "v": dir * 30, "r": 0.7, "life": 0.6, "dmg": v, "pierce": 2, "hit": {}, "o": a.get("o", {"kb": 3}), "col": a.col})
		else: a.n.act(["atk1", "atk2", "heavy"].pick_random(), 0.5); run.fx.slash(a.p, a.yaw, a.r, 1.4, a.col, 0.22); run.hit_area(a.p, a.r, v, {"kb": 5, "yaw": a.yaw, "half": 1.4, "launch": 4.0 if a.has("lesser") else 0.0, "st": {}}.merged(a.get("o", {}), true))
func turret(p: Vector3, s: Dictionary, dmg: float, k: int) -> void:
	var cap := 4 if run.hero.flag("twin_turret") else 2; var ts := L.filter(func(a): return a.k == "turret"); if ts.size() >= cap: ts[0].t = 0
	var n := Models.inst("w_crossbow"); add_child(n); n.position = p + Vector3(0, 1.3, 0); n.scale = Vector3.ONE * 2.2; var b := Models.inst("fence"); n.add_child(b); b.scale = Vector3(0.12, 0.45, 0.5); b.position.y = -0.58; L.append({"k": "turret", "p": p, "t": float(s.dur), "cd": 0.0, "n": n, "rate": s.rate, "dmg": dmg, "r": s.r, "br": s.get("br", 0.7), "pierce": int(s.get("pierce", 1)), "o": Skills.opts(run.hero, s, k)}); run.fx.ring(p, 2, Color(s.col))
func trap(p: Vector3, s: Dictionary, dmg: float, o: Dictionary, r: float, k := 0) -> void: var n := Models.inst("iron"); add_child(n); n.position = p; n.scale = Vector3.ONE * 0.7; L.append({"k": "trap", "p": p, "t": float(s.dur), "n": n, "dmg": dmg, "o": o, "r": r, "col": Color(s.col), "arm": 0.4, "s": s, "sk": k})
func rider(i: int, dir: Vector3, w: float, dmg: float, o: Dictionary, col: Color) -> void:
	var cs := [Color(1, 1, 1), Color(1, 0.25, 0.2), Color(0.45, 0.45, 0.6), Color(0.6, 1, 0.6)]; var a := i * PI / 2 + atan2(dir.x, dir.z); var d := Vector3(sin(a), 0, cos(a)); var side := Vector3(d.z, 0, -d.x); var p := run.hero.pos - d * 19 + side * 1.5; var n := _ghost("horseman", p, cs[i % 4], 1.5); n.weapon("w_lance"); n.rotation.y = a; n.move(true, 1.4); L.append({"k": "rider", "p": p, "v": d * 24, "t": 1.7, "n": n, "w": w, "dmg": dmg, "o": o.merged({"launch": 8.0, "once": {}}), "col": cs[i % 4], "cd": 0.0})
func bite(b: int, v: float) -> void: if b < bl.size(): bl[b].hp -= v * (0.3 if bl[b].has("spd") else 1.0)
func tick(d: float) -> void:
	var h := run.hero; blockers.clear(); bl.clear(); var buf := PackedInt32Array()
	for i in range(L.size() - 1, -1, -1):
		if i >= L.size(): continue
		var a: Dictionary = L[i]; a.t -= d
		if a.k in ["mate", "beast"]: run.co.step(a, d, buf); continue
		if a.t <= 0 or a.get("hp", 1.0) <= 0:
			if a.k in ["sheep", "dog"]: run.fx.burst(a.p + Vector3.UP, Color(0.6, 0.8, 1), 12, 6); if h.flag("sheep_boom"): run.fx.ring(a.p, 4, Color(0.6, 0.8, 1)); run.hit_area(a.p, 4, h.power() * 1.6, {"kb": 8, "proc": true})
			if a.k in ["sheep", "dog"] or a.k == "call" and h.mech == "flock": h.craft.fire("fade", a.p)
			if a.get("boom", []): run.fx.ring(a.p, a.boom[0], a.col, 0.5); run.fx.burst(a.p + Vector3.UP, a.col, 20, 10); run.fx.add_shake(0.4); Sfx.play("boom", -4); run.hit_area(a.p, a.boom[0], h.power() * a.boom[1], {"kb": 9, "launch": 6.0, "proc": true})
			a.n.queue_free(); L.remove_at(i); continue
		match a.k:
			"sheep", "dog":
				a.cd -= d; a.n.tick(d); var goal: Vector3; var k := run.crowd.near(a.p.x, a.p.z, 7.0 if a.k == "dog" else 2.2, buf); var near := Vector3.INF
				for q in mini(k, 12): var p := run.crowd.pos(buf[q]); if p.distance_squared_to(a.p) < near.distance_squared_to(a.p): near = p
				for f in run.foes: if not f.dead and f.pos.distance_to(a.p) < 8 and (near == Vector3.INF or a.k == "dog"): near = f.pos
				a.a += d * 0.6; goal = near if a.k == "dog" and near != Vector3.INF and a.p.distance_to(h.pos) < 13 else h.pos + Vector3(cos(a.a), 0, sin(a.a)) * 3.2
				var to: Vector3 = goal - a.p; var l := to.length(); if l > 0.9: a.p += to / l * minf(l * 4, 9.0 if a.k == "dog" else 6.5) * d; a.n.rotation.y = lerp_angle(a.n.rotation.y, atan2(to.x, to.z), d * 9)
				a.n.move(l > 1.2, 1.3); a.n.position = a.p
				if a.cd <= 0 and near != Vector3.INF and near.distance_to(a.p) < 2.6: a.cd = 0.7; a.n.act("atk1", 0.35); run.hit_area(a.p, 2.3, h.power() * a.m, {"kb": 5, "st": Skills.opts(h, h.craft.all[1 if a.k == "dog" else 0], 0).st})
				if a.k == "sheep": blockers.append(a.p); bl.append(a)
			"bound", "call": _fight(a, d, buf); blockers.append(a.p); bl.append(a)
			"turret":
				a.cd -= d
				if a.cd <= 0: a.cd = a.rate; _turret_fire(a, buf)
			"trap": a.arm -= d; if a.arm <= 0 and (run.crowd.near(a.p.x, a.p.z, 1.3, buf) > 0 or run.foes.any(func(f): return not f.dead and f.pos.distance_to(a.p) < 2)): run.fx.ring(a.p, a.r, a.col); run.fx.burst(a.p, a.col, 14, 9); (run.crowd_pull(a.p, a.s.drag) if a.s.has("drag") else null); run.hit_area(a.p, a.r, a.dmg, a.o); Sfx.play("hit0", 0); a.t = 0; if a.s.has("end"): Skills.sub(h, a.s.end, a.sk, a.p)
			"rider": a.p += a.v * d; a.n.position = a.p; a.n.tick(d); a.cd -= d; if a.cd <= 0: a.cd = 0.06; run.hit_area(a.p, a.w, a.dmg, a.o); run.fx.burst(a.p, a.col, 4, 7); run.fx.add_shake(0.35)
func _turret_fire(a: Dictionary, buf: PackedInt32Array) -> void:
	var t := Vector3.INF
	for f in run.foes: if not f.dead and f.pos.distance_to(a.p) < a.r: t = f.pos
	if t == Vector3.INF:
		var k := run.crowd.near(a.p.x, a.p.z, a.r, buf)
		for q in k: var p := run.crowd.pos(buf[q]); if p.distance_squared_to(a.p) < t.distance_squared_to(a.p): t = p
	if t == Vector3.INF: return
	var v: Vector3 = (t - a.p).normalized(); a.n.rotation.y = atan2(v.x, v.z); Sfx.play("arrow", -10); run.shots.append({"p": a.p + Vector3(0, 1.1, 0), "v": v * 30, "r": a.br, "life": 0.7, "dmg": a.dmg, "pierce": maxi(a.pierce, 5 if run.hero.flag("twin_turret") else 1), "hit": {}, "o": a.o, "col": Color(0.6, 0.8, 1)})
