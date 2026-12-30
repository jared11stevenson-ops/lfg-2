class_name Arts extends Node3D
## Skills that take time: ropes, gallows, herds, doors, things written down to be paid for later. Each belongs to one hero.
## cast() starts one; tick() runs whatever is still going. Data comes from skills.json and may be rewritten by forms.
var run: Run; var h: Hero; var L: Array = []; var guard := {}; var buf := PackedInt32Array(); var last_k0 := 0
var spot := Vector3.INF; var spot_r := 0.0; var spot_t := 0.0 ## where the crowd believes the hero to be
var echo := {}
func setup(r: Run) -> Arts: run = r; h = r.hero; return self
# --- small tools
func near(p: Vector3, r: float) -> PackedInt32Array: var b := PackedInt32Array(); var k := run.crowd.near(p.x, p.z, r, b); return b.slice(0, k)
func big_near(p: Vector3, r: float) -> Array: return run.foes.filter(func(f): return not f.dead and f.intro <= 0 and f.pos.distance_to(p) < r + f.d.radius)
func up(i: int) -> bool: return run.crowd.st[i] == 1
func boom(p: Vector3, r: float, dmg: float, a: Dictionary, x := {}) -> int:
	run.fx.ring(p, r * 1.1, a.col, 0.5); run.fx.burst(p + Vector3.UP * 0.5, a.col, 18, 10); run.fx.add_shake(0.45); Sfx.play("boom", -5); var k := run.hit_area(p, r, dmg, a.o.merged({"launch": 5.0}).merged(x, true)); run.impact(k, true); return k
func subs(v, a: Dictionary, at := Vector3.INF) -> void: ## casts that hang off this one
	if v == null: return
	for q: Dictionary in (v if v is Array else [v]): run.later(maxf(0.01, float(q.get("t", 0.0))), func(): if not h.dead: Skills.sub(h, q, a.sk, at))
func model(m: String, p: Vector3, col: Color, sc := 1.0, ghost := 0.55) -> Node3D:
	var n: Node3D
	if Db.t.classes.has(m) or m in ["sheep", "dog", "cinderhound", "golem", "demon", "boar", "horse"]: n = run.allies._ghost(m, p, col, sc); n.param("ghost", ghost); n.reparent(self)
	else: n = Models.inst(m); add_child(n); n.scale = Vector3.ONE * sc
	n.position = p; return n
func thick(r: float, far: float) -> Vector3: ## the fullest spot in reach; something large counts for a dozen
	var best := h.pos + h.target_dir() * minf(far, 6.0); var w := -1.0; var ids := near(h.pos, far)
	for q in mini(10, ids.size()): var p := run.crowd.pos(ids[randi() % ids.size()]); var v := float(run.crowd.near(p.x, p.z, r, buf)); if v > w: w = v; best = p
	for f in big_near(h.pos, far): var v := 12.0 + run.crowd.near(f.pos.x, f.pos.z, r, buf); if v > w: w = v; best = f.pos
	return best
func shove(i: int, to: Vector3) -> void: run.crowd.px[i] = to.x; run.crowd.pz[i] = to.z
func still() -> bool: return L.is_empty()
# --- beginning
func cast(s: Dictionary, k: int, c: Vector3, r: float, dmg: float, ar: float, col: Color, dir: Vector3, o: Dictionary) -> void:
	var a := {"k": s.kind, "s": s, "sk": k, "p": c, "r": r, "dmg": dmg, "ar": ar, "col": col, "dir": dir, "o": o, "t": float(s.get("dur", 1.0)), "n": 0.0, "age": 0.0, "nodes": []}; var fx := run.fx
	if s.has("start"): Skills.sub(h, s.start, k, h.pos)
	match s.kind:
		"tether":
			var ids := Array(near(h.pos, r)); ids.sort_custom(func(x, y): return run.crowd.pos(x).distance_squared_to(h.pos) < run.crowd.pos(y).distance_squared_to(h.pos)); a.ids = ids.slice(0, int(s.n)); a.fs = big_near(h.pos, r).filter(func(f): return not f.boss)
		"leap":
			a.from = h.pos; a.to = h.pos - Vector3(sin(h.yaw), 0, cos(h.yaw)) * s.dist * ar if s.has("back") else thick(r, s.dist); a.t = 0.42; a.left = int(s.get("hops", 1)); h.iframe = maxf(h.iframe, 0.5)
			if s.has("back"): var d2 := h.target_dir(); a.to = h.pos - d2 * s.dist; h.yaw = atan2(d2.x, d2.z)
		"dare": L = L.filter(func(q): return q.k != "dare"); a.k0 = run.kills; run.say("%d of them, %d seconds" % [int(s.need), int(s.dur)])
		"critters":
			a.c = []; for i in int(s.n): var v := Vector3(cos(i * TAU / s.n), 0, sin(i * TAU / s.n)); _critter(a, h.pos + v * 1.5)
		"fence":
			a.nodes = []; var m: String = s.get("model", ""); if m != "": for i in 10: var q := i * TAU / 10.0; var n := model(m, c + Vector3(cos(q), 0, sin(q)) * r, col, 1.0); n.rotation.y = -q + PI / 2; a.nodes.append(n)
			if s.has("aura") or s.has("mend"): run.zones.append(Skills._live(s, k, dir, {"p": c, "r": r, "t": float(s.dur), "tick": 9.0, "n": 9.0, "dmg": 0.0, "o": {"quiet": true}, "follow": false, "col": col, "beam": false})); run.zones[-1].erase("end")
		"muster":
			var A: Array = run.allies.L.filter(func(q): return q.k in ["sheep", "dog", "call", "beast", "bound"]); var to := thick(r, s.dist); var n := maxi(int(s.min), A.size()); if s.has("ride"): h.pos = to; h.iframe = maxf(h.iframe, 0.6)
			for i in n: run.later(0.12 + i * 0.09, func():
				var p := to + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 2.6; if i < A.size() and A[i].k != "beast": A[i].p = p
				fx.beam(p, 0.5, 6, col, 0.3); boom(p, r, dmg, a); if s.has("ward"): h.shield = maxf(h.shield, 0) + h.st.max_hp * s.ward
				if i == n - 1 and s.has("crater"): Skills.sub(h, s.crater, k, to))
			return
		"ward", "counter", "store": guard = {"k": s.kind, "a": a, "n": int(s.get("n", 1)), "bank": 0.0}; fx.ring(h.pos, 3, col, 0.5)
		"herd": _herd(a)
		"totem":
			var m := int(s.get("n", 1)); a.at = []
			for i in m: var q := i * TAU / m + PI / 4; var p: Vector3 = c + (Vector3(cos(q), 0, sin(q)) * s.rad if m > 1 else dir * 2.6); a.at.append(p); var n := model(s.model, p, col, s.get("scale", 1.0), 0.25); n.rotation.y = atan2(dir.x, dir.z); a.nodes.append(n); fx.ring(p, 3, col, 0.5); fx.beam(p, 0.6, 8, col, 0.4)
			a.i = 0
		"share", "doom":
			var ids := Array(near(h.pos, r)); ids.shuffle(); a.ids = ids.slice(0, int(s.get("n", 400))); a.fs = big_near(h.pos, r); a.k0 = run.kills; a.was = {}
			for i in a.ids: a.was[i] = run.crowd.hp[i]
			for f in a.fs: a.was[f] = f.hp
			fx.ring(h.pos, r, col, 0.8); run.hit_area(h.pos, r, dmg if s.kind == "share" else 0.0, o.merged({"mark": true, "quiet": true, "kb": 0}, true))
		"plague":
			a.sick = {}; var ids := Array(near(h.pos, r)); ids.shuffle(); for i in ids.slice(0, int(s.n)): a.sick[i] = float(s.dur)
		"stages": return
		"swap":
			var A := h.pos; var B := thick(r, s.dist); if B.distance_to(A) < 4: B = A + dir * 6.0
			var ids := near(B, r); h.pos = B; h.iframe = maxf(h.iframe, 0.5); for i in mini(ids.size(), int(s.n)): shove(ids[i], A + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.6))); if s.has("turned") and i % 2 == 0: run.crowd.poss[ids[i]] = s.turned; run.crowd.tgt[ids[i]] = -1
			for p: Vector3 in [A, B]: fx.beam(p, 0.9, 9, col, 0.5); fx.puff(p, col, 8, 1.4)
			if s.has("ward"): h.shield = maxf(h.shield, h.st.max_hp * s.ward)
			for i in (2 if s.has("late") else 1): run.later(0.3 + i, func(): boom(A, r, dmg, a))
			run.bound(h); return
		"jar": a.k0 = run.kills; a.full = 0
		"door": a.at = []; for i in int(s.n): var p: Vector3 = h.pos + dir.rotated(Vector3.UP, i * TAU / s.n) * s.fwd; a.at.append(p); var n := model(s.model, p, col, 0.8); n.rotation.y = atan2(h.pos.x - p.x, h.pos.z - p.z); a.nodes.append(n)
		"wall":
			a.p = h.pos + dir * s.dist; a.w = s.len * 0.5 * ar; var side := Vector3(dir.z, 0, -dir.x); var m := maxi(2, int(a.w * 2 / 3.0)); a.off = []
			for i in m: var q := side * lerpf(-a.w + 1.3, a.w - 1.3, i / float(m - 1)); a.off.append(q); var n := model(s.model, a.p + q, col); n.rotation.y = atan2(dir.x, dir.z); a.nodes.append(n)
		"barrage": a.left = int(s.n); a.every = s.dur / s.n
		"circuit": a.c = h.pos + dir * s.rad * ar * 0.8; a.rr = s.rad * ar; a.q = atan2(h.pos.z - a.c.z, h.pos.x - a.c.x); a.t = TAU * s.laps * a.rr / s.spd; a.w0 = a.t; a.once = {}
		"boomer": a.t = 9.0; a.c = []; for i in int(s.n): var v := dir.rotated(Vector3.UP, deg_to_rad((i - (s.n - 1) * 0.5) * s.spread / maxf(1, s.n - 1))); a.c.append({"p": h.pos, "v": v, "back": false, "once": {}, "hang": float(s.get("hang", 0.0))})
		"trail": pass
		"bait":
			a.p = h.pos + dir * s.fwd; for i in int(s.n): var q: float = i * TAU / s.n; var n := model(s.model, a.p + Vector3(cos(q), 0, sin(q)) * 1.4, col); n.rotation.y = -q - PI / 2; a.nodes.append(n)
			_draw_eyes(a.p, s.r, s.dur); fx.pool(a.p, 3.0, col, s.dur)
		"tide": a.t = 1.1 * s.waves; a.w0 = a.t; a.once = {}; a.half = 0
		"echo": echo = {"n": int(s.n), "mult": float(s.mult), "half": s.has("half"), "free": s.has("free")}; fx.ring(h.pos, 3, col, 0.6); return
		"double":
			for q in L: if q.k == "double": _gone(q)
			for i in int(s.n): a.nodes.append(model(s.model, h.pos, col, 1.0, 0.85)); a.nodes[-1].weapon(Game.hero().equip.weapon.base)
		"veil":
			_draw_eyes(h.pos, 60.0, a.t); h.buffs.append({"s": {"dmg": float(s.boost), "speed": float(s.get("quick", 0.0)), "regen": float(s.get("regen", 0.0))}, "t": a.t, "veil": 1}); a.left = int(s.n); h.ac.param("ghost", 0.75); fx.puff(h.pos + Vector3.UP, col, 10, 1.6)
			for f in run.foes: if not f.boss: f.stun = maxf(f.stun, minf(1.5, a.t * 0.5))
		"nail":
			a.f = null; a.i = -1; a.left = int(s.need); var B := big_near(h.pos, s.dist); B.sort_custom(func(x, y): return x.hp > y.hp)
			if not B.is_empty(): a.f = B[0]
			else: var ids := near(h.pos, s.dist); for i in ids: if a.i < 0 or run.crowd.hp[i] > run.crowd.hp[a.i]: a.i = i
			if a.f == null and a.i < 0: h.gain(s.cost); return
			fx.beam(_nailed(a), 0.5, 8, col, 0.5)
		"hang": _hang(a); return
	L.append(a)
	if L.size() > 40: _gone(L.pop_front())
func _draw_eyes(p: Vector3, r: float, t: float) -> void: spot = p; spot_r = r; spot_t = t
func _critter(a: Dictionary, p: Vector3) -> void:
	var s: Dictionary = a.s; a.c.append({"p": p, "g": Vector3.INF, "gt": 0.0, "hit": 0.0, "n": model(s.model, p, a.col, s.scale * 1.5, 0.0) if s.has("model") else null, "v": Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()})
func _herd(a: Dictionary) -> void: ## runners: each goes straight, once
	var s: Dictionary = a.s; a.c = []; var side := Vector3(a.dir.z, 0, -a.dir.x); var N := int(s.n); var rows := int(s.rows); var turns := 2 if s.has("both") else 1
	for q in turns: for j in rows:
		var once := {}; var t0: float = j * s.gap + q * (rows * s.gap + 0.5); var dr: Vector3 = a.dir * (1.0 if q == 0 else -1.0)
		for i in N:
			var p: Vector3; var v: Vector3
			if s.shape == "ring": var g := i * TAU / N + j * 0.4; v = -Vector3(cos(g), 0, sin(g)); p = h.pos - v * s.rad
			else: v = dr; p = h.pos - dr * (7.0 if q == 0 else s.len - 7.0) + side * lerpf(-0.5, 0.5, (i + 0.5) / N) * s.wide
			a.c.append({"p": p, "v": v * s.spd, "t0": t0, "t": (s.rad * 2.0 if s.shape == "ring" else float(s.len)) / s.spd, "once": once, "n": null, "show": s.has("model") and (i % 2 == 0 or N < 7)})
	a.t = 99.0; run.fx.add_shake(0.7)
func _hang(a: Dictionary) -> void: ## lifts whoever is worst off the ground
	var s: Dictionary = a.s; var left := int(s.n); var F := big_near(a.p, a.r); F.sort_custom(func(x, y): return x.hp > y.hp)
	for f in F.slice(0, left): left -= 1; run.fx.beam(f.pos, 0.6, 9, a.col, 0.6); run.fx.ring(f.pos, 2.4, a.col, 0.4); Sfx.play("thud2", 0); f.hurt(a.dmg); if s.has("stun") and not f.dead and not f.boss: f.stun = maxf(f.stun, s.stun)
	var ids := Array(near(a.p, a.r)); ids.sort_custom(func(x, y): return run.crowd.hp[x] > run.crowd.hp[y])
	if not s.has("big"): left = int(s.n) # one large and one small, when both are there
	for i in ids.slice(0, maxi(left, 0)): var p := run.crowd.pos(i); run.fx.beam(p, 0.4, 9, a.col, 0.6); Sfx.play("thud1", -2); run.crowd.hurt(i, a.dmg * (3.0 if not s.has("big") else 0.6), 0, 0, a.col, 11.0)
func _st(a: Dictionary, i: int) -> void: if up(i): for q: String in a.o.st: run.crowd.status(i, q, a.o.st[q], h.st.power * 0.6)
# --- while they last
func tick(d: float) -> void:
	if not echo.is_empty(): for i in 8: var q: float = i * TAU / 8 + Time.get_ticks_msec() * 0.002; run.fx.orb(h.pos + Vector3(cos(q) * 1.2, 2.3 + 0.1 * sin(q * 2), sin(q) * 1.2), 0.45, Color(1, 0.82, 0.4))
	spot_t -= d; if spot_t <= 0: spot = Vector3.INF
	for a: Dictionary in L.duplicate():
		if h.dead: _gone(a); continue
		a.t -= d; a.age += d; a.n -= d; _step(a, d)
		if a.t <= 0: _end(a); _gone(a)
	L = L.filter(func(a): return not a.has("gone"))
func _gone(a: Dictionary) -> void:
	if a.has("gone"): return
	a.gone = true; for n in a.nodes: if is_instance_valid(n): n.queue_free()
	for q in a.get("c", []) if a.get("c") is Array else []: if q.get("n") != null and is_instance_valid(q.n): q.n.queue_free()
	if a.k == "veil": h.ac.param("ghost", 0.0); h.buffs = h.buffs.filter(func(b): return not b.has("veil")); if spot_r == 60.0: spot = Vector3.INF
	if guard.get("a") == a: guard = {}
func _step(a: Dictionary, d: float) -> void:
	var s: Dictionary = a.s; var c := run.crowd; var fx := run.fx
	match a.k:
		"tether":
			a.ids = a.ids.filter(up); var pull := minf(1.0, d * 5.0); var spin: float = a.age * 7.0
			for j in a.ids.size():
				var i: int = a.ids[j]; var p := c.pos(i); var v := h.pos - p; var l := v.length()
				if s.has("flail"): var q: float = spin + j * TAU / a.ids.size(); var g: Vector3 = h.pos + Vector3(cos(q), 0, sin(q)) * (3.6 + (j % 2) * 1.3); shove(i, p.lerp(g, pull * 1.4)); c.stun[i] = 0.3
				elif l > 2.4: shove(i, p + v / l * (l - 2.4) * pull); c.stun[i] = 0.3
				fx.cord(h.pos + Vector3.UP * 1.1, c.pos(i) + Vector3.UP * (0.9 + c.py[i]), 0.07, a.col.lerp(Color(0.75, 0.6, 0.4), 0.5))
			for f in a.fs: if not f.dead: var v: Vector3 = h.pos - f.pos; var l := v.length(); if l > 3.4: f.pos += v / l * (l - 3.4) * pull * (0.9 if s.has("big") else 0.45); fx.cord(h.pos + Vector3.UP * 1.1, f.pos + Vector3.UP * 1.4, 0.13, a.col)
			if a.n <= 0: a.n = 0.13; a.i = int(a.get("i", 0)) + 1; if a.i % 3 == 0: run.hit_area(h.pos, 5.4 if s.has("flail") else 3.6, a.dmg, a.o.merged({"kb": 0, "quiet": true}, true))
		"leap":
			var f := 1.0 - clampf(a.t / 0.42, 0, 1); h.pos = a.from.lerp(a.to, f); h.vel = Vector3.ZERO; h.ac.position = h.pos + Vector3.UP * sin(f * PI) * (3.4 if not s.has("back") else 2.0)
		"dare":
			var got: int = run.kills - a.k0; if a.n <= 0: a.n = 0.5; fx.glow(h.pos, 3.0 + got * 0.2, a.col, 0.4)
			if got >= int(s.need):
				a.t = 0; a.won = true
		"critters":
			for q in a.c:
				q.gt -= d; q.hit -= d
				if q.gt <= 0 or q.g == Vector3.INF or q.p.distance_to(q.g) < 0.8:
					q.gt = 0.9; var B := big_near(q.p, 14.0); var ids := near(q.p, 14.0)
					if not B.is_empty() and (s.has("hunt") or randf() < 0.35 or ids.is_empty()): q.g = B[0].pos
					elif not ids.is_empty(): q.g = c.pos(ids[randi() % ids.size()])
					else: q.g = h.pos + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
				var w: Vector3 = (q.g - q.p); w.y = 0; q.v = q.v.lerp(w.normalized(), minf(1, d * 9)); q.p += q.v * s.spd * d * a.get("sp", 1.0)
				if q.n:
					q.n.position = q.p; q.n.rotation.y = atan2(q.v.x, q.v.z); q.n.move(true, 1.5); q.n.tick(d); fx.orb(q.p - q.v * 0.9 + Vector3(0, 0.9, 0), 1.0, a.col); fx.orb(q.p - q.v * 0.9 + Vector3(0, 0.95, 0), 0.45, Color(1, 0.9, 0.6)); if randf() < 0.25: fx.burst(q.p - q.v * 0.9 + Vector3.UP, a.col, 2, 3)
				else: # a worm: bends as it goes, and shines where it has been
					var sd := Vector3(q.v.z, 0, -q.v.x); var pv: Vector3 = q.p + Vector3.UP * 0.6; fx.orb(pv, 1.5, a.col); fx.orb(pv, 0.7, Color.WHITE)
					for e in range(1, 7): var nx: Vector3 = q.p - q.v * e * 0.42 + sd * sin(a.age * 16 - e * 1.1) * 0.35 + Vector3.UP * 0.55; fx.cord(pv, nx, 0.34 - e * 0.04, a.col); pv = nx
				if q.hit <= 0:
					q.hit = 0.16; var k0 := run.kills; run.hit_area(q.p, a.r, a.dmg, a.o.merged({"quiet": true, "proc": true, "big": float(a.o.get("big", 1.0)) * (0.35 if a.c.size() > 2 else 0.6)}, true)); fx.burst(q.p + Vector3.UP * 0.4, a.col, 2, 4)
					if s.has("split") and run.kills > k0 and a.c.size() < int(s.split): _critter(a, q.p); a.c[-1].v = q.v.rotated(Vector3.UP, 1.6); break
			if s.has("rope"): for i in range(0, a.c.size() - 1, 2): if a.c[i].p.distance_to(a.c[i + 1].p) < 13: fx.cord(a.c[i].p + Vector3.UP * 0.8, a.c[i + 1].p + Vector3.UP * 0.8, 0.09, a.col)
			if a.n <= 0:
				a.n = 0.3; if s.has("lay"): for q in a.c.slice(0, 5): Skills.sub(h, s.lay, a.sk, q.p)
				if s.has("rope"): for i in range(0, a.c.size() - 1, 2): _line(a, a.c[i].p, a.c[i + 1].p, 0.9, int(s.rope) > 1)
		"fence":
			var rr: float = a.r * (lerpf(1.0, s.shrink, clampf(a.age / s.dur, 0, 1)) if s.has("shrink") else 1.0); var hit: bool = a.n <= 0; if hit: a.n = s.tick
			for g in int(s.get("rings", 1)):
				var R := rr + g * 3.0; var cord: bool = s.side == "cords"
				for i in near(a.p, R + 1.4):
					var v: Vector3 = c.pos(i) - a.p; var l := maxf(0.05, v.length())
					if cord:
						if absf(l - R) > 0.55 and not (s.has("shrink") and l > R - 0.2): continue
						if s.has("shrink"): shove(i, a.p + v / l * minf(l, R))
						if (c.stun[i] <= 0 or hit) and not a.get("last", {}).get(i, -9.0) > a.age - 0.75:
							a.get_or_add("last", {})[i] = a.age; c.status(i, "stun", s.stun); c.tilt[i] = 1.0; c.hurt(i, a.dmg, 0, 0, a.col, 0.0); _st(a, i)
					elif s.side == "out":
						if l < R + 0.7: shove(i, a.p + v / l * minf(R + 0.75, l + d * 22)); if hit: c.hurt(i, a.dmg, v.x / l * 4, v.z / l * 4, a.col)
					elif l > R - 0.9: shove(i, a.p + v / l * (R - 0.9)); if hit: c.hurt(i, a.dmg, 0, 0, a.col)
				for f in big_near(a.p, R + 0.6):
					var v: Vector3 = f.pos - a.p; var l := maxf(0.05, v.length()); if f.boss: continue
					if s.side == "out" and l < R + 1.2: f.pos = a.p + v / l * (R + 1.2)
					elif s.side == "in" and l > R - 1.2 and l < R + 0.5: f.pos = a.p + v / l * (R - 1.2)
				if hit: for f in big_near(a.p, R + 0.6): if absf(f.pos.distance_to(a.p) - R) < 1.8: f.hurt(a.dmg); if cord and not f.boss: f.stun = maxf(f.stun, minf(0.6, s.stun))
				if cord: for i in 7: var x := i * TAU / 7 + g * 0.4; var y := x + TAU / 7; var A: Vector3 = a.p + Vector3(cos(x), 0, sin(x)) * R; var B: Vector3 = a.p + Vector3(cos(y), 0, sin(y)) * R; fx.cord(A + Vector3.UP * 0.55, B + Vector3.UP * 0.55, 0.06, a.col); fx.cord(A, A + Vector3.UP * 0.7, 0.12, Color(0.45, 0.33, 0.2))
			if s.side == "out": for q in run.eshots: if q.p.distance_to(a.p) < rr + 0.5: q.t = 0
			for i in a.nodes.size(): var q: float = i * TAU / a.nodes.size(); a.nodes[i].position = a.p + Vector3(cos(q), 0, sin(q)) * rr
		"herd":
			var alive := false
			for q in a.c:
				if q.t0 > 0:
					q.t0 -= d; alive = true; if q.t0 <= 0 and q.show: q.n = model(s.model, q.p, a.col, s.scale * 1.15, 1.7); q.n.rotation.y = atan2(q.v.x, q.v.z); if s.model == "horseman": q.n.weapon("w_lance")
				elif q.t > 0:
					q.t -= d; q.p += q.v * d; alive = true
					if q.n:
						q.n.position = q.p; q.n.move(true, 1.4); q.n.tick(d); if q.t <= 0: q.n.queue_free(); q.n = null
					elif s.has("model"): pass
					elif s.has("water"): # a wall of water: thick below, white along the top
						var w: Vector3 = Vector3(q.v.z, 0, -q.v.x).normalized() * (s.wide / s.n * 0.62); var up_: Vector3 = Vector3.UP * (0.12 * sin(a.age * 13 + q.p.x + q.p.z))
						fx.cord(q.p - w + Vector3.UP * 0.35, q.p + w + Vector3.UP * 0.35 + up_, 1.5, Color(0.03, 0.09, 0.14)); fx.cord(q.p - w + Vector3.UP * 0.95 - q.v * 0.02, q.p + w + Vector3.UP * 0.95 + up_ - q.v * 0.02, 0.8, Color(0.1, 0.26, 0.36)); fx.cord(q.p - w + Vector3.UP * 1.35, q.p + w + Vector3.UP * 1.35 + up_, 0.16, Color(0.6, 0.78, 0.85)); if randf() < 0.3: fx.burst(q.p + Vector3.UP, Color(0.8, 0.92, 1), 2, 5)
					else: for e in 3: var p: Vector3 = q.p + Vector3(q.v.z, 0, -q.v.x).normalized() * (e * 0.75 - 0.75) + Vector3.UP * (1.0 + e % 2 * 0.3); fx.cord(p - q.v * 0.075, p, 0.06, a.col); fx.orb(p, 0.3, Color.WHITE)
			if a.n <= 0:
				a.n = 0.07; for q in a.c: if q.t0 <= 0 and q.t > 0: run.hit_area(q.p, a.r, a.dmg, a.o.merged({"once": q.once, "launch": 5.0, "proc": true})); if randf() < 0.3: fx.burst(q.p + Vector3.UP * 0.4, a.col, 2, 6)
				if int(a.age * 3) != int((a.age - 0.07) * 3): fx.add_shake(0.35); Sfx.play("hoof" if s.has("model") else ("rain" if s.has("water") else "arrow"), -4)
			if not alive: a.t = 0
		"totem":
			if s.has("walk") and (s.get("mend", 0.0) == 0.0 or a.age < 1.2):
				var g: Vector3 = a.dir; var B := big_near(a.at[0], 16.0); if not B.is_empty(): g = (B[0].pos - a.at[0]).normalized()
				a.dir = a.dir.lerp(g, minf(1, d * 2)).normalized(); a.at[0] += a.dir * s.walk * d; a.nodes[0].position = a.at[0]; a.nodes[0].rotation.y = atan2(a.dir.x, a.dir.z)
			if a.nodes[0] is Actor: a.nodes[0].move(s.has("walk"), 0.6); a.nodes[0].tick(d)
			if s.has("mend") and h.pos.distance_to(a.at[0]) < 6.0: h.hp = minf(h.st.max_hp, h.hp + h.st.max_hp * s.mend * d)
			if a.n <= 0:
				a.n = s.rate; var D: Array = s.do
				if a.at.size() > 1: # pillars all speak at once; anything after the first line is said from the middle
					for p in a.at: Skills.sub(h, D[0], a.sk, p)
					for q in D.slice(1): Skills.sub(h, q, a.sk, a.p)
				elif s.has("cyc") or D[0].kind in ["hang", "pull"]: for q in D: Skills.sub(h, q, a.sk, a.at[0])
				else: Skills.sub(h, D[a.i % D.size()], a.sk, a.at[0]); a.i += 1
				if s.has("walk"): fx.add_shake(0.5); fx.puff(a.at[0], Color(0.5, 0.45, 0.38), 6, 1.4)
		"share":
			var loss := 0.0; var dead := 0
			for i in a.ids: var now := c.hp[i] if up(i) else 0.0; loss += clampf(a.was[i] - now, 0, h.st.power * 6); if not up(i): dead += 1
			for f in a.fs: loss += clampf(a.was[f] - (f.hp if is_instance_valid(f) and not f.dead else 0.0), 0, h.st.power * 6)
			a.ids = a.ids.filter(up); a.fs = a.fs.filter(func(f): return is_instance_valid(f) and not f.dead); var n: int = a.ids.size() + a.fs.size()
			if loss > 0 and n > 0:
				var v := loss * float(s.part) / sqrt(float(n)); for i in a.ids: c.hurt(i, v, 0, 0, a.col); if dead > 0: _st(a, i)
				for f in a.fs: f.hurt(v)
			for i in a.ids: a.was[i] = c.hp[i]
			for f in a.fs: a.was[f] = f.hp
			var P: Array = a.fs.map(func(f): return f.pos) + a.ids.filter(up).slice(0, 18).map(func(i): return c.pos(i)); for i in range(1, P.size()): fx.cord(P[i - 1] + Vector3.UP, P[i] + Vector3.UP, 0.06 + 0.02 * sin(a.age * 9 + i), a.col)
			if n == 0: a.t = 0
		"doom":
			var got: int = run.kills - a.k0; if got > 0: a.k0 = run.kills; a.t -= got * 0.08
			if a.n <= 0: a.n = 1.0; Sfx.play("bell", -8); fx.glow(h.pos, a.r, a.col, 0.5); if a.t > 0.5: run.say("%d" % ceili(a.t))
		"orbit":
			var g: float = clampf(a.age / s.dur, 0, 1); if s.has("back"): g = 1.0 - absf(g * 2 - 1)
			var R: float = s.rad * a.ar * (1.0 + s.get("grow", 0.0) * g); var hit: bool = a.n <= 0; if hit: a.n = 0.14
			for j in 2: for i in 20: var q: float = i * TAU / 20 + a.age * s.spd * (1 if j == 0 else -1); var g2: float = q + TAU / 20; var R2: float = R * (1.0 if j == 0 else 0.62); var y: Vector3 = Vector3.UP * (1.0 + 0.25 * sin(q * 3)); fx.cord(h.pos + Vector3(cos(q), 0, sin(q)) * R2 + y, h.pos + Vector3(cos(g2), 0, sin(g2)) * R2 + Vector3.UP * (1.0 + 0.25 * sin(g2 * 3)), 0.09, a.col)
			for j in 2: for i in int(s.n): var q: float = (i * TAU / s.n + a.age * s.spd) * (1 if j == 0 else -1); var p := h.pos + Vector3(cos(q), 0, sin(q)) * R * (1.0 if j == 0 else 0.62); fx.orb(p + Vector3(0, 1.0, 0), 1.1, a.col); fx.orb(p + Vector3(0, 1.0, 0), 0.5, Color.WHITE); if hit: run.hit_area(p, a.r, a.dmg, a.o.merged({"quiet": true, "proc": true}))
		"plague":
			var hit: bool = a.n <= 0; if hit: a.n = 0.4
			for i in a.sick.keys():
				a.sick[i] -= d; if up(i): fx.orb(c.pos(i) + Vector3(0, 1.75 + c.py[i] + sin(a.age * 6 + i) * 0.08, 0), 0.5, a.col); fx.orb(c.pos(i) + Vector3(0.18, 1.1 + c.py[i], 0.12), 0.3, a.col)
				if not up(i):
					a.sick.erase(i); var p := c.pos(i); if s.has("pop"): fx.burst(p + Vector3.UP * 0.6, a.col, 10, 8); run.hit_area(p, s.pop[0], h.power() * s.pop[1], {"kb": 4, "proc": true, "quiet": true})
					a.tot = int(a.get("tot", 0)); var m := int(s.jump); for j in near(p, 7.0): if m > 0 and a.tot < int(s.cap) and not a.sick.has(j): m -= 1; a.tot += 1; a.sick[j] = float(s.dur); var v := c.pos(j) - p; fx.thrust(p, atan2(v.x, v.z), v.length(), 0.12, a.col, 0.3)
				elif a.sick[i] <= 0: a.sick.erase(i)
				elif hit: c.hurt(i, a.dmg, 0, 0, a.col); if randf() < 0.3: fx.burst(c.pos(i) + Vector3.UP, a.col, 2, 3); _st(a, i)
			if hit: for f in big_near(h.pos, a.r): f.hurt(a.dmg * 2.0)
			a.t = 0.0 if a.sick.is_empty() else 1.0
		"ray":
			a.dir = a.dir.lerp(h.target_dir(), minf(1, d * 6)).normalized(); h.yaw = atan2(a.dir.x, a.dir.z)
			for q in int(s.get("sides", 1)): # the light itself: a white heart in a coloured skin, never quite still
				var v: Vector3 = a.dir.rotated(Vector3.UP, q * (PI if int(s.get("sides", 1)) == 2 else PI / 2)); var A := h.pos + Vector3.UP * 1.3 + v * 0.7; var B: Vector3 = h.pos + v * s.len + Vector3.UP * 0.6; var w: float = s.w * a.ar * (0.34 + 0.08 * sin(a.age * 40.0))
				fx.cord(A, B, w, Color(1, 0.86, 0.6)); for e in 9: var p := A.lerp(B, fmod(e / 9.0 + a.age * 1.8, 1.0)); fx.orb(p, w * 4.2, a.col)
				fx.orb(B, 2.6, a.col); fx.orb(A, 1.2, Color.WHITE)
			if a.n <= 0:
				a.n = s.tick; var m: float = 1.0 + s.get("ramp", 0.0) * clampf(a.age / s.dur, 0, 1); var once := {}; var w: float = s.w * a.ar
				for q in int(s.get("sides", 1)):
					var v: Vector3 = a.dir.rotated(Vector3.UP, q * (PI if int(s.get("sides", 1)) == 2 else PI / 2)); var l: float = s.len; fx.thrust(h.pos, atan2(v.x, v.z), l, w * 1.1, a.col, 0.2); fx.thrust(h.pos, atan2(v.x, v.z), l, w * 0.45, Color(1, 0.95, 0.8), 0.14); fx.burst(h.pos + v * l * randf() + Vector3.UP * 0.8, a.col, 4, 6); var j := 1.0
					while j < l: run.hit_area(h.pos + v * j, w, a.dmg * m, a.o.merged({"once": once, "quiet": true, "kb": 1, "proc": true}, true)); j += w * 1.4
				if int(a.age * 4) != int((a.age - s.tick) * 4): Sfx.play("fire", -8); fx.add_shake(0.2)
		"jar":
			var got: int = mini(run.kills - a.k0, int(s.max)); if s.has("leak") and got > a.full: _souls(a, mini(3, got - a.full), h.pos)
			a.full = got; for i in mini(got, 14): var q: float = a.age * 3 + i * TAU / mini(got, 14); fx.orb(h.pos + Vector3(cos(q) * 1.3, 1.2 + sin(a.age * 2 + i) * 0.4, sin(q) * 1.3), 0.32, a.col)
			if s.has("carry") and a.n <= 0: a.n = 0.3; h.buffs.append({"s": {"dmg": got * s.carry}, "t": 0.3})
			if got >= int(s.max): a.t = 0
		"door":
			var hit: bool = a.n <= 0; if hit: a.n = 0.12
			for p: Vector3 in a.at:
				if hit: run.crowd_pull(p, s.suck * 0.7); fx._q(p, 0, a.r * 1.3, a.r * 1.3, Color(0.35, 0.1, 0.5), 0.2, 5)
				for i in near(p, a.r): a.ate = int(a.get("ate", 0)) + 1; fx.burst(c.pos(i) + Vector3.UP * 0.7, a.col, 4, 5); c.hurt(i, 1e6, 0, 0, a.col)
				if hit and int(a.age * 2) != int((a.age - 0.12) * 2): for f in big_near(p, a.r + 3.0): f.hurt(a.dmg * float(s.get("bite", 1.0)))
		"wall":
			if s.has("walk"): a.p += a.dir * s.walk * d; for i in a.nodes.size(): a.nodes[i].position = a.p + a.off[i]
			var side := Vector3(a.dir.z, 0, -a.dir.x); var hit: bool = a.n <= 0; if hit: a.n = s.tick
			for i in near(a.p, a.w + 1.5):
				var v: Vector3 = c.pos(i) - a.p; var z: float = v.dot(a.dir); if absf(v.dot(side)) > a.w or z > 1.3 or z < -0.7: continue
				shove(i, a.p + side * v.dot(side) + a.dir * 1.35); if hit: c.hurt(i, a.dmg, a.dir.x * 5, a.dir.z * 5, a.col); _st(a, i)
			for f in big_near(a.p, a.w): var v: Vector3 = f.pos - a.p; var z: float = v.dot(a.dir); if absf(v.dot(side)) < a.w and z > -1.0 and z < 2.0: f.pos += a.dir * (2.0 - z) * (0.0 if f.boss else 1.0); if hit: f.hurt(a.dmg)
			for q in run.eshots: var v: Vector3 = q.p - a.p; if absf(v.dot(side)) < a.w and absf(v.dot(a.dir)) < 0.8: q.t = 0
		"barrage":
			while a.n <= 0 and a.left > 0:
				a.n += a.every; a.left -= 1; h.act_t = maxf(h.act_t, 0.1); var B := big_near(h.pos, a.r); var ids := near(h.pos, a.r); var g := h.pos + h.target_dir() * 5
				if not B.is_empty() and (s.has("focus") or randf() < 0.25 or ids.is_empty()): B.sort_custom(func(x, y): return x.max_hp > y.max_hp); g = B[0].pos
				elif not ids.is_empty(): g = c.pos(ids[randi() % ids.size()])
				var v := (g - h.pos).normalized(); h.yaw = atan2(v.x, v.z); h.ac.act("shoot", 0.12); Sfx.play("arrow", -8); var m := float(s.final) if s.has("final") and a.left == 0 else 1.0
				run.shots.append({"p": h.pos + Vector3(0, 1.1, 0), "v": v * 34, "r": 0.7 * a.ar * (1.0 if m == 1.0 else 1.8), "life": 0.6, "dmg": a.dmg * m, "pierce": 1 if m == 1.0 else 30, "hit": {}, "o": a.o, "col": a.col, "end": s.get("end"), "k": a.sk})
			if a.left <= 0: a.t = 0
		"circuit":
			a.q += s.spd / a.rr * d; var R: float = a.rr * (lerpf(1.0, 0.25, 1.0 - a.t / a.w0) if s.has("close") else 1.0); var p: Vector3 = a.c + Vector3(cos(a.q), 0, sin(a.q)) * R; var v := p - h.pos; h.yaw = atan2(v.x, v.z); h.pos = p; h.vel = Vector3.ZERO; h.iframe = maxf(h.iframe, 0.12); h.ac.moving = true; run.bound(h)
			if a.n <= 0:
				a.n = 0.06; if int(a.q / PI) != int(a.get("q0", 0.0) / PI): a.once = {}; Sfx.play("hoof", 2)
				a.q0 = a.q; run.hit_area(p, s.w * a.ar, a.dmg, a.o.merged({"once": a.once, "trample": true})); run.crowd_pull(a.c, a.rr); fx.puff(p, Color(0.5, 0.42, 0.34), 2, 1.0)
				a.lay = a.get("lay", 0) + 1; if s.has("lay") and a.lay % 3 == 0 and a.age < TAU * a.rr / s.spd: Skills.sub(h, s.lay, a.sk, p)
		"boomer":
			for q in a.c:
				if q.has("home"): continue
				var spd: float = s.spd
				if not q.back:
					q.p += q.v * spd * d; if q.p.distance_to(a.p) > s.dist * a.ar: q.back = true; q.once = {}
				elif q.hang > 0:
					q.hang -= d; if a.n <= 0: q.once = {}; if s.has("suck"): run.crowd_pull(q.p, s.suck)
				else: q.v = (h.pos - q.p).normalized(); q.p += q.v * spd * d; if q.p.distance_to(h.pos) < 1.2: q.home = true; h.gain(s.get("catch", 0.0) / s.n); fx.ring(h.pos, 2, a.col, 0.3); Sfx.play("thud0", -2)
				var w: float = a.age * 22.0; for e in 5: fx.orb(q.p + Vector3(sin(w) * (e - 2) * 0.6, 1.0, cos(w) * (e - 2) * 0.6), 0.5, a.col)
				run.hit_area(q.p, a.r, a.dmg, a.o.merged({"once": q.once, "quiet": randf() < 0.6}))
			if a.n <= 0: a.n = 0.3
			if a.c.all(func(q): return q.has("home")): a.t = 0
		"ward", "counter", "store": # a raised hand is worth nothing if nobody can see it
			var m: int = guard.get("n", 1) if a.k == "ward" else (3 if a.k == "counter" else 7); var R: float = 1.7 + (minf(1.5, guard.get("bank", 0.0) / h.st.max_hp) * 1.2 if a.k == "store" else 0.0)
			for i in m: var q: float = a.age * 4.0 + i * TAU / m; var p := h.pos + Vector3(cos(q) * R, 1.0, sin(q) * R); fx.orb(p, 0.9, a.col); fx.orb(p, 0.35, Color.WHITE); fx.cord(p, h.pos + Vector3(cos(q + 0.5) * R, 1.0, sin(q + 0.5) * R), 0.05, a.col)
			if a.n <= 0: a.n = 0.25; fx.glow(h.pos, R + 1.0, a.col, 0.35)
		"trail": if a.n <= 0 and h.vel.length() > 1.5: a.n = s.rate; Skills.sub(h, s.lay, a.sk, h.pos)
		"bait": if a.n <= 0: a.n = 0.6; subs(s.do, a, a.p); fx.glow(a.p, 5, a.col, 0.4)
		"tide":
			var u: float = fmod(a.age, 1.1) / 1.1; var out := u < 0.5; var hf := int(a.age / 0.55); if hf != a.half: a.half = hf; a.once = {}; Sfx.play("rain" if hf % 2 else "boom", -4); if hf % 2 and s.has("mend"): h.hp = minf(h.st.max_hp, h.hp + h.st.max_hp * s.mend)
			var R: float = a.r * (u * 2 if out else 2 - u * 2)
			if a.n <= 0:
				a.n = 0.05; fx._q(h.pos, 0, R * 1.05, R * 1.05, a.col, 0.22, 1)
				for i in near(h.pos, R + 0.8): var v := c.pos(i) - h.pos; var l := maxf(0.1, v.length()); if l > R - 1.8 and not a.once.has(i): a.once[i] = true; var g: float = s.kb * (1.0 if out else -1.0); c.hurt(i, a.dmg, v.x / l * g, v.z / l * g, a.col, 4.0 if out else 0.0); _st(a, i)
				for f in big_near(h.pos, R): if not a.once.has(f): a.once[f] = true; f.hurt(a.dmg * 1.4)
		"double":
			for i in a.nodes.size(): var n: Actor = a.nodes[i]; var g := h.pos + Vector3(sin(h.yaw), 0, cos(h.yaw)).rotated(Vector3.UP, PI if a.nodes.size() == 1 else (2.1 if i == 0 else -2.1)) * -3.4; var v := g - n.position; n.position += v * minf(1, d * 5); n.rotation.y = h.yaw + PI; n.move(v.length() > 0.6, 1.2); n.tick(d)
		"nail":
			var p := _nailed(a)
			if p == Vector3.INF:
				if s.has("again") or a.left * 2 > int(s.need): _renail(a)
			else:
				var y: float = 2.1 + (1.7 if a.f != null else 0.0) + 1.5 * a.left / float(s.need); fx.cord(p + Vector3.UP * (y - 1.7), p + Vector3.UP * y, 0.2, Color(0.75, 0.72, 0.68)); fx.cord(p + Vector3.UP * y, p + Vector3.UP * (y + 0.12), 0.55, a.col); if a.n <= 0: a.n = 0.25; fx.glow(p, 1.6 + (s.need - a.left) * 0.25, a.col, 0.3)
			if _nailed(a) == Vector3.INF: a.t = 0
func _line(a: Dictionary, A: Vector3, B: Vector3, w: float, drag: bool) -> void: ## a cutting rope between two points
	var v := B - A; var l := v.length(); if l > 13: return
	var j := 0.0; var once := {}
	while j < l: var p := A + v / maxf(0.1, l) * j; run.hit_area(p, w, a.dmg * 0.7, a.o.merged({"once": once, "quiet": true, "proc": true})); (run.crowd_pull(p, 2.0) if drag else null); j += 1.5
func _souls(a: Dictionary, n: int, from: Vector3) -> void:
	var B := big_near(from, 16.0); var ids := near(from, 14.0)
	for i in n:
		var g := from + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)); if not B.is_empty() and i % 2 == 0: g = B[randi() % B.size()].pos
		elif not ids.is_empty(): g = run.crowd.pos(ids[randi() % ids.size()])
		run.later(0.03 * i, func(): run.shots.append({"p": from + Vector3(0, 1.3, 0), "v": (g - from).normalized() * 24, "r": 0.9 * a.ar, "life": 0.8, "dmg": a.dmg, "pierce": 3, "hit": {}, "o": a.o, "col": a.col}))
func _nailed(a: Dictionary) -> Vector3:
	if a.f != null: return a.f.pos if is_instance_valid(a.f) and not a.f.dead else Vector3.INF
	return run.crowd.pos(a.i) if a.i >= 0 and up(a.i) else Vector3.INF
func _renail(a: Dictionary) -> void:
	var B := big_near(h.pos, 14.0); a.f = null; a.i = -1; if not B.is_empty(): a.f = B[0]
	else: var ids := near(h.pos, 12.0); if not ids.is_empty(): a.i = ids[randi() % ids.size()]
# --- how they finish
func _end(a: Dictionary) -> void:
	var s: Dictionary = a.s; var c := run.crowd; var fx := run.fx
	match a.k:
		"tether":
			fx.ring(h.pos, 6, a.col, 0.4); Sfx.play("crit", 0); for i in a.ids.filter(up): var v := c.pos(i) - h.pos; var l := maxf(0.1, v.length()); c.hurt(i, a.dmg / s.mult * s.snap * 0.8, v.x / l * s.kb, v.z / l * s.kb, a.col, 5.0); if up(i) and s.has("stun"): c.status(i, "stun", s.stun)
			for f in a.fs: if not f.dead: f.hurt(a.dmg / s.mult * s.snap); if not f.dead and s.has("stun"): f.stun = maxf(f.stun, s.stun)
			run.impact(a.ids.size(), true)
		"leap":
			h.pos = a.to; run.bound(h); h.ac.position = h.pos; boom(h.pos, a.r, a.dmg, a); fx.puff(h.pos, Color(0.5, 0.45, 0.38), 10, 1.6); subs(s.get("crater"), a, h.pos); subs(s.get("land"), a)
			if a.left > 1: var b := a.duplicate(); b.left -= 1; b.from = h.pos; b.to = thick(a.r, 9.0); b.t = 0.42; b.age = 0.0; b.nodes = []; h.iframe = maxf(h.iframe, 0.5); L.append(b)
		"dare":
			if a.has("won"):
				run.say("Answered"); Sfx.play("level", 0); subs(s.win, a); if s.has("again"): var b := a.duplicate(); b.erase("won"); b.t = float(s.dur); b.k0 = run.kills; b.s = s.duplicate(); b.s.erase("again"); L.append(b)
			else: run.say("Nobody could guess it"); h.gain(10)
		"fence", "wall", "totem", "bait": subs(s.get("end"), a, a.at[0] if a.k == "totem" and a.at.size() == 1 else a.p)
		"herd": subs(s.get("last"), a)
		"share": if s.has("end_mult"): for i in a.ids: if up(i): fx.beam(c.pos(i), 0.3, 7, a.col, 0.3); c.hurt(i, h.power() * s.end_mult, 0, 0, a.col, 5.0)
		"doom":
			Sfx.play("bell", 2); Sfx.play("boom", 0); fx.add_shake(1); run.flash = 0.2; var n := 0
			for i in a.ids:
				if not up(i): continue
				var mx: float = c.types[c.ty[i]].hp * c.hpmul; n += 1; if n < 26: fx.beam(c.pos(i), 0.4, 10, a.col, 0.5)
				c.hurt(i, 1e6 if c.hp[i] < mx * s.exec else a.dmg, 0, 0, a.col, 8.0)
			for f in a.fs: if is_instance_valid(f) and not f.dead: fx.beam(f.pos, 1.0, 12, a.col, 0.6); f.hurt(f.max_hp if f.hp < f.max_hp * s.exec and not f.boss and not f.d.has("mini") else a.dmg * 1.5)
			run.impact(n, true); if s.has("twice") and not a.has("done"): var b := a.duplicate(); b.done = true; b.t = 2.0; b.ids = Array(near(h.pos, a.r)); b.fs = big_near(h.pos, a.r); b.k0 = run.kills; L.append(b)
		"jar": Sfx.play("whoosh", 2); fx.ring(h.pos, 5, a.col, 0.5); if not s.has("leak"): _souls(a, maxi(int(s.min), a.full), h.pos)
		"door": for p: Vector3 in a.at: boom(p, 5.5, h.power() * (s.end_mult + s.get("spit", 0.0) * mini(20, int(a.get("ate", 0)))), a, {"kb": 10})
		"circuit": boom(a.c, a.rr * 1.05, h.power() * s.end_mult, a, {"kb": 9})
		"tide": subs(s.get("final"), a)
		"store":
			var bank: float = guard.get("bank", 0.0) / h.st.max_hp; if s.has("owed"): h.hp = minf(h.st.max_hp, h.hp + bank * h.st.max_hp * s.owed)
			if s.has("heal"): h.hp = minf(h.st.max_hp, h.hp + minf(0.5, bank * s.heal) * h.st.max_hp)
			boom(h.pos, a.r, a.dmg + h.power() * s.rate * minf(1.5, bank), a, {"launch": 8.0})
		"double": if s.has("boom"): for n in a.nodes: boom(n.position, s.boom[0], h.power() * s.boom[1], a, {"kb": 9})
		"veil": subs(s.get("reveal"), a)
		"nail": if _nailed(a) != Vector3.INF and a.left > 0: boom(_nailed(a), 2.5, h.power() * s.through * 0.4 * (1.0 - float(a.left) / s.need), a)
# --- what the rest of the game tells them
func absorb(v: float) -> bool: ## true when a blow never reached the hero
	if guard.is_empty(): return false
	var a: Dictionary = guard.a; var s: Dictionary = a.s; h.iframe = maxf(h.iframe, 0.25); run.fx.ring(h.pos, 2.4, a.col, 0.3); Sfx.play("perfect", -6)
	match guard.k:
		"ward": guard.n -= 1; boom(h.pos, a.r, a.dmg, a); if s.has("heal"): h.hp = minf(h.st.max_hp, h.hp + h.st.max_hp * s.heal)
		"counter":
			if a.get("cool", -1.0) < a.age: a.cool = a.age + 0.5; subs(s.do, a)
			h.iframe = maxf(h.iframe, 0.4); if s.has("heal"): h.hp = minf(h.st.max_hp, h.hp + h.st.max_hp * s.heal)
			if not s.has("keep"): guard.n = 0
		"store": guard.bank += minf(v, h.st.max_hp); a.r = minf(a.r + 0.15, 13.0); h.iframe = 0.1
	if guard.k != "store" and guard.n <= 0: a.t = 0; guard = {}
	return true
func swung(a: Dictionary, heavy: bool) -> void: ## the hero struck: smoke repeats it, nails go deeper, curtains fall
	for q in L:
		if q.k == "double": for n: Actor in q.nodes: run.later(0.28, func():
			if not is_instance_valid(n) or q.has("gone"): return
			n.act(a.get("anim", "atk1"), 0.4); var r: float = maxf(4.2, a.get("r", 0.0)) * h.reach(); run.fx.slash(n.position, n.rotation.y, r, PI * 0.8, q.col, 0.26); run.hit_area(n.position, r, h.power() * a.get("mult", 1.0) * (1.6 if a.has("shot") else 1.0) * q.s.part, {"kb": 3, "proc": true, "quiet": true}))
		elif q.k == "veil" and q.age > 0.15: q.left -= 1; if q.left <= 0: run.later(0.3, func(): q.t = 0)
func landed() -> void: ## one blow of the hero's found somebody
	for q in L:
		if q.k != "nail" or q.age < 0.1: continue
		var p := _nailed(q); if p == Vector3.INF: continue
		q.left -= 1; run.fx.burst(p + Vector3.UP * 1.3, q.col, 6, 8); Sfx.play("thud1", -3); if q.f != null: q.f.hurt(q.dmg); if q.f and q.s.has("jolt") and q.left % 3 == 0 and not q.f.boss: q.f.stun = maxf(q.f.stun, 0.9)
		if q.left <= 0:
			boom(p, q.r, h.power() * q.s.through * 0.3, q, {"launch": 7.0}); run.fx.beam(p, 0.8, 11, q.col, 0.6); run.hs = maxf(run.hs, 0.08)
			if q.f != null and not q.f.dead: q.f.hurt(h.power() * q.s.through * float(q.s.get("big", 1.0)))
			elif q.f == null and up(q.i): run.crowd.hurt(q.i, h.power() * q.s.through, 0, 0, q.col, 8.0)
			if q.s.has("again") and q.t > 1.0: q.left = int(q.s.need); _renail(q)
			else: q.t = 0
func said(s: Dictionary, k: int) -> void: ## a skill was used: echoes and doubles repeat it
	for q in L: if q.k == "double" and q.s.has("skills") and not s.kind in ["double", "echo", "stages"]: run.later(0.45, func(): if not h.dead: Skills.sub(h, _soft(s, q.s.skills), k))
	if echo.is_empty() or s.kind in ["echo", "double"]: return
	var e := echo; echo = {}; for i in e.n: run.later(0.5 * (i + 1), func(): if not h.dead: run.fx.ring(h.pos, 3, Color(1, 0.85, 0.5), 0.3); Skills.cast(h, _soft(s, e.mult), k))
func _soft(s: Dictionary, m: float) -> Dictionary: var o := s.duplicate(true); o.sub = 1; o.mult = s.get("mult", 1.0) * m; o.erase("t"); o.erase("hpcost"); o.erase("buff"); return o
