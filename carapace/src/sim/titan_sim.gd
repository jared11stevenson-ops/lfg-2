class_name TitanSim
extends FightSim
## Three bugs, one at a time, against something the size of a house. f[1] stands for whichever part of the titan you
## are facing, so guards, parries, traits and Frenzies work on it by the same rules as on any bug.
## Break legs to bring it down, then strike the heart. What the floor marks cannot be blocked: get out of it.

const LEG_R := .95; const WINDOW := 390
var T := {}; var tp := Vector2(0, -4.0); var ty := 0.0; var legs := PackedFloat32Array(); var leg_max := 1.0
var part := 0; var limb := -1; var act := ""; var at := 0; var cd := 110; var sig_cd := 520; var falls := 0; var down: Array = []; var side := 1.0; var final := false
var hidden := false; var open := false; var dark := 0; var zones: Array = []; var skill := .5; var kicks := 0; var step_v := 0.0
var squad: Array[Fighter] = []; var on := 0; var next_t := 0; var forced := 0

func setup_titan(t: Dictionary, ts: Dictionary, team: Array, sd := 1) -> void:
	T = t; skill = t.skill; var brood: bool = t.sig == "brood"; setup(team[0].stats, ts, sd, brood); limit = 330 * 60
	if brood:   # her swarm only: none of yours follow you down here
		for g in gp.size(): gs[g] = 4; gt[g] = 0; gp[g] = Vector2(0, 999)
		reserve = [0, 0]; cap_t = [1 << 30, 1 << 30]
	leg_max = ts.hp * .085; legs.resize(6); legs.fill(leg_max); f[1].pos = tp; f[1].want_lock = false
	for m in team:
		var q := Fighter.new(); q.s = m.stats; q.hpmax = q.s.hp; q.hp = q.hpmax; q.stam = q.s.stam; q.molts = q.s.get("molts", []); q.heart = "second_heart" in q.molts; q.horn = 55.0; q.gauge = maxf(m.get("gauge", 0.0), 30.0 if "hot_blood" in q.molts else 0.0); squad.append(q)
	f[0] = squad[0]; f[0].pos = Vector2(0, 8.5); f[0].yaw = PI; _lineup(); _aim()

# ---- geometry
func w(v: Vector2) -> Vector2: return tp + Vector2(v.x * cos(ty) + v.y * sin(ty), -v.x * sin(ty) + v.y * cos(ty))
func toe(i: int) -> Vector2: var v: Vector2 = T.toes[i / 2]; return w(Vector2(v.x * (1 if i % 2 == 0 else -1), v.y) * float(T.scale))
func heart_pos() -> Vector2: return w(Vector2(side * .66, .12) * float(T.scale))
func broken() -> int: return Array(legs).filter(func(x): return x <= 0).size()
func downed() -> bool: return open   # its own flag: for an instant inside every hit the state says something else
func _aim() -> void:   # face the nearest leg that still stands, without flickering between two
	var o := f[1]; var q := f[0]
	if downed(): part = -1; o.pos = heart_pos()
	elif hidden: o.pos = zones[-1].p if zones.size() else tp
	else:
		var best := -1; var bd := 1e9
		for i in 6: if legs[i] > 0: var d := q.pos.distance_to(toe(i)) - (.9 if i == part else 0.0); if d < bd: bd = d; best = i
		part = maxi(0, best); o.pos = toe(part)
	o.yaw = _yaw(q.pos - o.pos)

func step(cmds: Array) -> void:
	var was := tick; super.step(cmds); if over or tick == was: return
	for z in zones: _zone(z)
	zones = zones.filter(func(z): return z.age < z.warn + z.live)
	if dark > 0: dark -= 1
	for i in squad.size(): var q := squad[i]; if i != on and q.st != St.FALLEN: q.hp = minf(q.hpmax, q.hp + q.hpmax * .00009); q.stam = q.s.stam; q.spent = false; q.venom = 0; q.bleed = 0
	if f[0].st == St.FALLEN and next_t > 0:
		next_t -= 1; if next_t == 0: _swap(_next(), true)
	_aim()

func _separate() -> void:   # the body is solid and so is every leg; the gaps between are not
	var q := f[0]; if q.st == St.FALLEN: return
	if not hidden:
		_push(q, tp, 2.5 if downed() else 1.9)
		if not (q.s.species == "odonax" and q.st == St.FRENZY): for i in 6: _push(q, toe(i), LEG_R)
	q.pos = q.pos.limit_length(RADIUS - .5)
func _push(q: Fighter, p: Vector2, r: float) -> void: var d := q.pos - p; if d.length() < r: q.pos = p + (d.normalized() if d.length() > .01 else Vector2.RIGHT) * r

# ---- your side
func _next() -> int:   # who comes in when this one leaves
	for k in range(1, squad.size()): var n := (on + k) % squad.size(); if squad[n].st != St.FALLEN: return n
	return -1
func standing() -> int: return squad.filter(func(q): return q.st != St.FALLEN).size()
func _lineup() -> void:
	var n := _next(); f[0].mate = {} if n < 0 else {"species": squad[n].s.species, "role": Data.MATES[squad[n].s.species], "might": squad[n].s.might}
func can_call(i: int) -> bool:
	var q := f[0]; return i == 0 and not over and q.horn >= 100.0 and q.mate.size() > 0 and (q.st in [St.FREE, St.ATTACK, St.RECOIL, St.PARRY, St.DODGE] or (q.mate.role == "shield" and q.st in [St.STUN, St.DOWN]))
func _call(i: int) -> void: if can_call(i): _swap(_next(), false)
func _mate(i: int) -> void: if i == 0 and f[0].st != St.FALLEN: f[0].horn = minf(100, f[0].horn + .070)
func mate_threat(_i: int) -> bool: return false
func _swap(n: int, fell: bool) -> void:
	if n < 0: return
	var old := f[0]; var q := squad[n]; q.pos = (old.pos + (old.pos - tp).normalized() * 1.6).limit_length(RADIUS - .6); q.yaw = _yaw(tp - q.pos); q.vel = Vector2.ZERO; q.want_lock = old.want_lock; q.locked = false; q.set_st(St.FREE, 0); q.buffer_t = 0; q.chain = 0; q.riposte = 0; q.roar = 55; q.horn = 0; q.lift = 0
	f[0] = q; on = n; _lineup(); _aim(); var role: String = Data.MATES[q.s.species]; ev("tag", 0, {"n": n, "fell": fell, "role": role})
	if fell: return
	match role:   # arriving on purpose brings the same trick a partner would
		"strike": _hurt(1, leg_max * .42)
		"snare": f[1].mire = maxi(f[1].mire, 420)
		"shield": q.ward = maxi(q.ward, 260)
		"mend": q.hp = minf(q.hpmax, q.hp + q.hpmax * .14); q.gauge = minf(100, q.gauge + 15)
func _untouchable(q: Fighter) -> bool: return (hidden or q.roar > 0) if q == f[1] else super._untouchable(q)
func _fall(i: int) -> void:
	if i == 1: f[1].hp = 0; super._fall(1); return
	if f[0].st == St.FALLEN: return
	f[0].set_st(St.FALLEN, 0); f[0].hp = 0
	if _next() < 0: down.append(on); over = true; winner = 1; hitstop = 0; ev("fallen", 0); return
	next_t = 80; down.append(on); ev("out", 0, {"n": on})
func yield_bout(i: int) -> void: if not over: f[i].hp = 0; f[i].set_st(St.FALLEN, 0); over = true; winner = 1 - i; ev("fallen", i)

## Everything your bug does to the titan runs through the ordinary rules, except that nothing knocks it about.
func _strike(i: int) -> void:
	if i == 1: _blow(); return
	var o := f[1]; var k := [o.st, o.t, o.dur, forced]; super._strike(0); _steady(o, k)
func _frenzy_hit(i: int, last: bool) -> void: var o := f[1]; var k := [o.st, o.t, o.dur, forced]; super._frenzy_hit(i, last); _steady(o, k)
func _steady(o: Fighter, k: Array) -> void:
	o.vel = Vector2.ZERO; o.lift = 0; if not over and forced == k[3]: o.st = k[0]; o.t = k[1]; o.dur = k[2]
func _advance(i: int) -> void:
	if i == 1: return   # _control moves it
	var q := f[0]
	if q.st == St.BREAK and q.t == 18:   # there is no guard to break here, but a cracked plate can be prised off
		q.pos = (q.pos + q.vel / 60.0).limit_length(RADIUS - .5)
		if dist() < 3.0 and not _untouchable(f[1]): ev("pry", 0); _hurt(1, _dmg(q, f[1], 9.0)); hitstop = 6; q.horn = minf(100, q.horn + 5)
		else: ev("whiff", 0)
		return
	super._advance(0)
func _parry(i: int) -> void: var o := f[1]; super._parry(i); o.stam = o.s.stam; o.spent = false; var k := limb if limb >= 0 else part; if k >= 0 and k < 6 and legs[k] > 0: ev("crack", 1, {"n": k}); _wound(k, leg_max * .26)
func threat(i: int) -> Dictionary:
	var o := f[1]; if i == 1 or o.st != St.ATTACK or o.t > o.wind or not _reaches(): return {"on": false, "left": 999, "dir": 0, "heavy": false, "unblock": false}
	return {"on": true, "left": o.wind - o.t, "dir": mirror(o.dir), "heavy": o.kind == 1, "unblock": false}

func _hurt(i: int, a: float, direct := true) -> void:
	if i == 0: super._hurt(0, a, direct); return
	var o := f[1]; if over or o.roar > 0 or hidden: return
	if downed(): o.hp -= a * 3.0
	elif direct and part >= 0: o.hp -= a * .30; _wound(part, a)
	else: o.hp -= a * .5
	if not direct: o.hp = maxf(1.0, o.hp)
	if o.hp <= 0: _fall(1)
	elif o.phase == 0 and o.hp <= o.hpmax * .5 and not downed(): _rage()
func _wound(k: int, a: float) -> void:
	if legs[k] <= 0 or over: return
	legs[k] -= a; if legs[k] > 0: return
	legs[k] = 0; f[1].hp = maxf(1.0, f[1].hp - f[1].hpmax * .02); forced += 1; ev("leg", 1, {"n": k, "p": toe(k)}); f[0].gauge = minf(100, f[0].gauge + 12); act = ""; limb = -1; hidden = false; zones = zones.filter(func(z): return z.k == "pool")
	if broken() % 2 == 0: _topple()
	else: f[1].set_st(St.STUN, 70); cd = 40
func _topple() -> void:
	falls += 1; open = true; final = broken() >= 6; var l := f[0].pos - tp; side = 1.0 if l.x * cos(ty) - l.y * sin(ty) >= 0 else -1.0
	f[1].set_st(St.BROKEN, WINDOW if not final else 1 << 30); forced += 1; at = 0; cd = 200; ev("topple", 1, {"final": final})
func _rage() -> void: var o := f[1]; o.phase = 1; o.roar = 90; forced += 1; act = ""; zones = zones.filter(func(z): return z.k == "pool"); o.set_st(St.RECOIL, 90); o.mire = 0; o.dazzle = 0; o.venom = 0; o.bleed = 0; cd = 20; sig_cd = 60; ev("phase", 1)

# ---- its side
func _reaches() -> bool:
	var p := f[0].pos; if limb >= 0: return p.distance_to(toe(limb)) < 4.7
	var d := p - tp; return d.length() < float(T.head) + .5 and absf(angle_difference(ty, _yaw(d))) < 1.15
func _blow() -> void:
	if not _reaches(): ev("whiff", 1); return
	var o := f[1]; var keep := [o.st, o.t, o.dur]; super._strike(1)
	if o.st == St.STUN: act = ""   # a mantis turned it aside
	elif o.st != keep[0]: o.st = keep[0]; o.t = keep[1]
func _pace() -> float: return (1.0 - .16 * int(f[1].phase)) * (1.35 if f[1].mire > 0 else 1.0) * lerpf(1.18, .92, skill)
func _control(i: int, c: Cmd) -> void:
	if i == 0: super._control(0, c); return
	var o := f[1]; var q := f[0]; o.t += 1; at += 1; cd -= 1; sig_cd -= 1; step_v = 0.0; o.stam = o.s.stam; o.spent = false
	if act != "": call("_act_" + act); return
	match o.st:
		St.ATTACK:
			if o.t < o.wind * .55 and limb < 0: _turn(q.pos - tp, .010)
			if o.t == o.wind: _strike(1)
			if o.t >= o.dur: o.set_st(St.FREE, 0); limb = -1; cd = int(rng.randf_range(24, 70) * _pace() * lerpf(1.3, .8, skill)) if kicks <= 0 else 4; kicks -= 1
		St.BROKEN:
			if final and o.t % 300 == 150 or o.t == o.dur - 70 and not final: _mark("ring", tp, float(T.slam) - .3, 70, {"hit": 8.0, "push": true})   # it bucks before it gets up
			if o.t >= o.dur: open = false; o.set_st(St.FREE, 0); cd = 70; sig_cd = maxi(sig_cd, 160); ev("rise", 1); if o.hp <= o.hpmax * .5 and o.phase == 0: _rage()
		St.FREE: _think(q)
		_: if o.t >= o.dur: o.set_st(St.FREE, 0)
func _turn(d: Vector2, rate: float) -> void: ty = rotate_toward(ty, _yaw(d), rate * (1.0 - .07 * broken()) * (.6 if f[1].mire > 0 else 1.0))
func _think(q: Fighter) -> void:
	var d := q.pos - tp; var l := d.length(); var ang := absf(angle_difference(ty, _yaw(d))); if q.st == St.FALLEN: return
	if cd <= 0:
		if sig_cd <= 0: act = T.sig; at = 0; sig_cd = int(rng.randf_range(900, 1300) * (.62 if f[1].phase else 1.0)); f[1].set_st(St.RECOIL, 9999); ev("sig", 1, {"k": act}); return
		if l < 4.1 and rng.randf() < .55: act = "slam"; at = 0; f[1].set_st(St.RECOIL, 9999); return
		limb = -1
		if ang < 1.0 and l < float(T.head): _swing()
		else:
			for i in 6: if legs[i] > 0 and q.pos.distance_to(toe(i)) < 3.9 and (limb < 0 or q.pos.distance_to(toe(i)) < q.pos.distance_to(toe(limb))): limb = i
			if limb >= 0: _swing()
			else: cd = 8
		return
	if ang > .45: _turn(d, .015)
	if l > 6.2 and ang < .8: step_v = 2.5 * (1.0 - .08 * broken()) * (.5 if f[1].mire > 0 else 1.0); tp = (tp + fwd(ty) * step_v / 60.0).limit_length(7.6)
	elif l < 3.0 and tp.length() < 6.5: tp -= fwd(ty) * .012
func _swing() -> void:
	var o := f[1]; var heavy := int(rng.randf() < .42); o.kind = heavy; o.dir = rng.randi() % 3; o.serial += 1; o.landed = false; o.chain = 1; o.unblock = false; o.wind = int(round((58.0 if heavy else 43.0) * _pace() * slow_foe)); o.act = 4; o.set_st(St.ATTACK, o.wind + (50 if heavy else 34))
	if kicks < 0: kicks = 1 if rng.randf() < .15 + .35 * skill + .2 * int(o.phase) else 0
	ev("swing", 1, {"h": heavy, "d": o.dir, "u": false, "k": heavy, "limb": limb})

# ---- what the floor says. k: ring, band (safe close in), lane, pool
func _mark(k: String, p: Vector2, r: float, warn: int, extra := {}) -> Dictionary:
	var z := {"k": k, "p": p, "r": r, "r0": 0.0, "b": p, "age": 0, "warn": int(warn * lerpf(1.2, 1.0, skill) * minf(slow_foe, 1.2)), "live": 1, "hit": 13.0}; z.merge(extra, true); zones.append(z); ev("omen", 1, {"p": p, "k": k}); return z
static func inside(z: Dictionary, p: Vector2) -> bool:
	match z.k:
		"lane": var ab: Vector2 = z.b - z.p; return p.distance_to(z.p + ab * clampf((p - z.p).dot(ab) / maxf(.01, ab.length_squared()), 0, 1)) < z.r
		"band": var d: float = p.distance_to(z.p); return d > z.r0 and d < z.r
	return p.distance_to(z.p) < z.r
func _zone(z: Dictionary) -> void:
	z.age += 1; var q := f[0]
	if z.k == "pool":
		if z.age >= z.warn and inside(z, q.pos) and q.st != St.FALLEN: q.mire = maxi(q.mire, 6); if tick % 6 == 0: q.stam = maxf(0, q.stam - 1.4)
		return
	if z.age != z.warn or z.k == "lane": return
	ev("quake", 1, {"p": z.p, "k": z.k, "r": z.r})
	if inside(z, q.pos): _crush(z.hit, q.pos - z.p)
func _crush(base: float, away: Vector2) -> void:
	var q := f[0]; if q.st == St.FALLEN: return
	if _untouchable(q):
		if q.st == St.DODGE: ev("evade", 0); q.gauge = minf(100, q.gauge + 6); if q.s.species == "odonax": q.charge = 46
		return
	var dm := _dmg(f[1], q, base); q.set_st(St.DOWN, 62); q.vel = (away.normalized() if away.length() > .1 else -fwd(q.yaw)) * 9.0; q.chain = 0; q.riposte = 0; q.buffer_t = 0; hitstop = 8; q.gauge = minf(100, q.gauge + 8); ev("hit", 0, {"h": true, "d": 0, "a": dm}); _hurt(0, dm)
func warning(_i: int) -> Dictionary:
	var q := f[0]; if q.st == St.FALLEN: return {}
	for z in zones:
		if z.k == "pool" or z.age >= z.warn + (40 if z.k == "lane" else 0) or not inside(z, q.pos): continue
		var left: int = z.warn - z.age; return {"text": "DODGE" if left < 16 else ("GET IN CLOSE" if z.k == "band" else "GET OUT"), "k": clampf(float(z.age) / z.warn, 0, 1), "left": left}
	return {}
func _done(rest: int) -> void: act = ""; f[1].set_st(St.FREE, 0); cd = int(rest * _pace())

func _act_slam() -> void:
	if at == 1: _mark("ring", tp, T.slam, 58)
	if at == 100 and f[1].phase and rng.randf() < .6: _mark("band", tp, 11.0, 46, {"r0": float(T.slam) - .6, "hit": 11.0})   # enraged, it sends the shock outward too
	if at >= (112 if f[1].phase == 0 else 176): _done(60)
func _act_charge() -> void:
	var q := f[0]
	if at < 46: _turn(q.pos - tp, .055); return
	if at == 46: var e := _wall(tp, fwd(ty)); _mark("lane", tp, 2.9, 44, {"b": e, "live": 60})
	var go: Dictionary = {}; for z in zones: if z.k == "lane": go = z
	if go.is_empty(): _done(40); return
	if go.age < go.warn: return
	step_v = 16.0; tp = tp.move_toward(go.b, .29)
	if go.get("hurt", 0) == 0 and q.pos.distance_to(tp) < 3.0: go.hurt = 1; var sd := ((go.b - go.p) as Vector2).orthogonal().normalized(); _crush(15.0, sd if sd.dot(q.pos - tp) >= 0 else -sd)
	if tp.distance_to(go.b) < .05: zones.erase(go); ev("crash", 1, {"p": tp + fwd(ty) * 4.0}); act = ""; f[1].set_st(St.STUN, 130); cd = 40
func _wall(p: Vector2, d: Vector2) -> Vector2:   # how far it can run before the pit stops it
	for k in 90:
		var n := p + d * .25; if n.length() > 8.4 and n.length() > p.length(): return p
		p = n
	return p
func _act_burrow() -> void:
	var q := f[0]
	if at == 1: ev("dig", 1, {"p": tp})
	if at == 56: hidden = true; _mark("ring", q.pos, 3.7, 118, {"hit": 16.0, "track": true})
	if at < 56: return
	var z: Dictionary = {}; for x in zones: if x.has("track"): z = x
	if z.is_empty() and hidden: hidden = false; _done(60); return
	if hidden:
		if z.age < z.warn - 44: z.p = z.p.lerp(q.pos, .07 + .03 * skill).limit_length(8.4); z.b = z.p
		tp = z.p; ty = _yaw(q.pos - tp) if q.pos.distance_to(tp) > .3 else ty
		if z.age >= z.warn - 1: hidden = false; z.erase("track"); at = 1000; ev("erupt", 1, {"p": tp})
	elif at > 1075: _done(70)
func _act_whips() -> void:
	if at == 1: dark = 320
	if at == 34 or (at == 150 and f[1].phase): _mark("band", tp, 12.6, 84 if at == 34 else 66, {"r0": 4.6, "hit": 12.0})
	if at == 128 and f[1].phase: _mark("ring", tp, 4.4, 60, {"hit": 11.0})
	if at >= (150 if f[1].phase == 0 else 260): _done(50)
func _act_brood() -> void:
	if at == 36:
		var c := f[0].pos; for k in 3: _mark("pool", (c + Vector2.from_angle(k * 2.1 + rng.randf()) * (3.4 if k else .4)).limit_length(11.0), 2.1, 70, {"live": 620, "hit": 0.0})
	if at == 50:
		var n := 9 + 4 * int(f[1].phase); ev("brood", 1)
		for g in range(PER_SIDE, PER_SIDE * 2): if n > 0 and gs[g] == 4: n -= 1; gs[g] = 0; gh[g] = 1.0; gt[g] = 0; gp[g] = tp + Vector2.from_angle(rng.randf() * TAU) * 2.4; gv[g] = Vector2.ZERO
	if at >= 110: _done(40)

# ---- saving a bout in progress
func state() -> Dictionary: return {"hp": squad.map(func(q): return 0.0 if q.st == St.FALLEN else q.hp / q.hpmax), "gauge": squad.map(func(q): return q.gauge), "horn": f[0].horn, "on": on, "foe": f[1].hp / f[1].hpmax, "legs": Array(legs).map(func(x): return x / leg_max), "phase": f[1].phase, "tick": tick, "falls": falls, "down": down.duplicate()}
func restore(d: Dictionary) -> void:
	for i in squad.size(): squad[i].hp = squad[i].hpmax * float(d.hp[i]); squad[i].gauge = d.gauge[i]; if d.hp[i] <= 0: squad[i].hp = 0; squad[i].set_st(St.FALLEN, 0)
	on = int(d.on); if squad[on].st == St.FALLEN: var n := _next(); if n >= 0: on = n
	var p := f[0].pos; f[0] = squad[on]; f[0].pos = p; f[0].yaw = PI; f[0].horn = d.horn; f[1].hp = maxf(1.0, f[1].hpmax * float(d.foe)); f[1].phase = int(d.phase); tick = int(d.tick); falls = int(d.falls); down = d.get("down", []).duplicate(); for i in 6: legs[i] = leg_max * float(d.legs[i])
	_lineup(); if broken() >= 6: _topple()
	_aim()
