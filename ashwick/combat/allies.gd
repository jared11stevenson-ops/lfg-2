class_name Allies extends Node3D
## Spirits, posts, traps and spectral riders.
var run: Run; var L: Array = []; var blockers := PackedVector3Array(); var bl: Array = []
func count(k := "") -> int: return L.filter(func(a): return a.k in ["sheep", "dog"] if k == "" else a.k == k).size()
func _ghost(m: String, p: Vector3, col: Color, sc := 1.0) -> Actor: var a := Actor.new(); add_child(a); a.setup(m, sc); a.param("ghost", 0.8); a.param("tint", col); a.position = p; return a
func summon(k: String, dur: float, mult: float) -> void:
	if count() >= 12: return
	var p := run.hero.pos + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5)); L.append({"k": k, "p": p, "t": dur, "hp": run.hero.st.max_hp * (0.7 if k == "sheep" else 1.0), "m": mult, "cd": 0.0, "n": _ghost(k, p, Color(0.55, 0.75, 1), 0.8 if k == "sheep" else 0.95), "a": randf() * TAU}); run.fx.beam(p, 0.7, 5, Color(0.5, 0.7, 1), 0.4)
func turret(p: Vector3, s: Dictionary, dmg: float, k: int) -> void:
	var cap := 4 if run.hero.flag("twin_turret") else 2; var ts := L.filter(func(a): return a.k == "turret"); if ts.size() >= cap: ts[0].t = 0
	var n := Models.inst("w_crossbow"); add_child(n); n.position = p + Vector3(0, 1.3, 0); n.scale = Vector3.ONE * 2.2; var b := Models.inst("fence"); n.add_child(b); b.scale = Vector3(0.12, 0.45, 0.5); b.position.y = -0.58; L.append({"k": "turret", "p": p, "t": float(s.dur), "cd": 0.0, "n": n, "rate": s.rate, "dmg": dmg, "r": s.r, "o": Skills.opts(run.hero, s, k)}); run.fx.ring(p, 2, Color(s.col))
func trap(p: Vector3, s: Dictionary, dmg: float, o: Dictionary, r: float) -> void: var n := Models.inst("iron"); add_child(n); n.position = p; n.scale = Vector3.ONE * 0.7; L.append({"k": "trap", "p": p, "t": float(s.dur), "n": n, "dmg": dmg, "o": o, "r": r, "col": Color(s.col), "arm": 0.4})
func rider(i: int, dir: Vector3, w: float, dmg: float, o: Dictionary, col: Color) -> void:
	var cs := [Color(1, 1, 1), Color(1, 0.25, 0.2), Color(0.45, 0.45, 0.6), Color(0.6, 1, 0.6)]; var a := i * PI / 2 + atan2(dir.x, dir.z); var d := Vector3(sin(a), 0, cos(a)); var side := Vector3(d.z, 0, -d.x); var p := run.hero.pos - d * 19 + side * 1.5; var n := _ghost("horseman", p, cs[i % 4], 1.5); n.weapon("w_lance"); n.rotation.y = a; n.move(true, 1.4); L.append({"k": "rider", "p": p, "v": d * 24, "t": 1.7, "n": n, "w": w, "dmg": dmg, "o": o.merged({"launch": 8.0, "once": {}}), "col": cs[i % 4], "cd": 0.0})
func bite(b: int, v: float) -> void: if b < bl.size(): bl[b].hp -= v
func tick(d: float) -> void:
	var h := run.hero; blockers.clear(); bl.clear(); var buf := PackedInt32Array()
	for i in range(L.size() - 1, -1, -1):
		var a: Dictionary = L[i]; a.t -= d
		if a.t <= 0 or a.get("hp", 1.0) <= 0:
			if a.k in ["sheep", "dog"]: run.fx.burst(a.p + Vector3.UP, Color(0.6, 0.8, 1), 12, 6); if h.flag("sheep_boom"): run.fx.ring(a.p, 4, Color(0.6, 0.8, 1)); run.hit_area(a.p, 4, h.power() * 1.6, {"kb": 8, "proc": true})
			a.n.queue_free(); L.remove_at(i); continue
		match a.k:
			"sheep", "dog":
				a.cd -= d; a.n.tick(d); var goal: Vector3; var k := run.crowd.near(a.p.x, a.p.z, 7.0 if a.k == "dog" else 2.2, buf); var near := Vector3.INF
				for q in mini(k, 12): var p := run.crowd.pos(buf[q]); if p.distance_squared_to(a.p) < near.distance_squared_to(a.p): near = p
				for f in run.foes: if not f.dead and f.pos.distance_to(a.p) < 8 and (near == Vector3.INF or a.k == "dog"): near = f.pos
				a.a += d * 0.6; goal = near if a.k == "dog" and near != Vector3.INF and a.p.distance_to(h.pos) < 13 else h.pos + Vector3(cos(a.a), 0, sin(a.a)) * 3.2
				var to: Vector3 = goal - a.p; var l := to.length(); if l > 0.9: a.p += to / l * minf(l * 4, 9.0 if a.k == "dog" else 6.5) * d; a.n.rotation.y = lerp_angle(a.n.rotation.y, atan2(to.x, to.z), d * 9)
				a.n.move(l > 1.2, 1.3); a.n.position = a.p
				if a.cd <= 0 and near != Vector3.INF and near.distance_to(a.p) < 2.6: a.cd = 0.7; a.n.act("atk1", 0.35); run.hit_area(a.p, 2.3, h.power() * a.m, {"kb": 5, "skill": 2 if a.k == "dog" else 1, "st": Skills.opts(h, {}, 2 if a.k == "dog" else 1).st})
				if a.k == "sheep": blockers.append(a.p); bl.append(a)
			"turret":
				a.cd -= d
				if a.cd <= 0: a.cd = a.rate; _turret_fire(a, buf)
			"trap": a.arm -= d; if a.arm <= 0 and (run.crowd.near(a.p.x, a.p.z, 1.3, buf) > 0 or run.foes.any(func(f): return not f.dead and f.pos.distance_to(a.p) < 2)): run.fx.ring(a.p, a.r, a.col); run.fx.burst(a.p, a.col, 14, 9); run.hit_area(a.p, a.r, a.dmg, a.o); Sfx.play("hit0", 0); a.t = 0
			"rider": a.p += a.v * d; a.n.position = a.p; a.n.tick(d); a.cd -= d; if a.cd <= 0: a.cd = 0.06; run.hit_area(a.p, a.w, a.dmg, a.o); run.fx.burst(a.p, a.col, 4, 7); run.fx.add_shake(0.35)
func _turret_fire(a: Dictionary, buf: PackedInt32Array) -> void:
	var t := Vector3.INF
	for f in run.foes: if not f.dead and f.pos.distance_to(a.p) < a.r: t = f.pos
	if t == Vector3.INF:
		var k := run.crowd.near(a.p.x, a.p.z, a.r, buf)
		for q in k: var p := run.crowd.pos(buf[q]); if p.distance_squared_to(a.p) < t.distance_squared_to(a.p): t = p
	if t == Vector3.INF: return
	var v: Vector3 = (t - a.p).normalized(); a.n.rotation.y = atan2(v.x, v.z); Sfx.play("arrow", -10); run.shots.append({"p": a.p + Vector3(0, 1.1, 0), "v": v * 30, "r": 0.7, "life": 0.7, "dmg": a.dmg, "pierce": 5 if run.hero.flag("twin_turret") else 1, "hit": {}, "o": a.o, "col": Color(0.6, 0.8, 1)})
