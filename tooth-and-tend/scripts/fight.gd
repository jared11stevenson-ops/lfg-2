class_name Fight extends Node3D
# A match: rounds, hit resolution, throws, projectiles, ultimates, camera and the rival's decisions.
signal ended(side: int)
const DT := Fighter.DT
const WALL := Fighter.WALL
var fx := FX.new()
var f: Array[Fighter] = []
var hud # Hud, or null in headless tests
var cam: Camera3D
var lift := 0.0 # frames the fighters higher, clear of on-screen buttons
var cpu := [false, true]
var skill := .4
var best := 3
var shots: Array[Dictionary] = []
var toss := {}
var cine := {}
var round_n := 1
var phase := "intro"
var t := 0
var slow := 1.0
var acc := 0.0
var time := 60
var zoom := 0.0
var dark := 0.0
var winner: Fighter
var brains := []
var stats := {"combo": 0, "parries": 0}
var cam_p := Vector3(0, 1.6, 9)
var cam_l := Vector3(0, 1, 0)
var clock := 0.0

func setup(opt: Dictionary, place: Place = null) -> Fight:
	add_child(fx); cpu = opt.get("cpu", cpu); skill = opt.get("skill", skill); best = opt.get("best", 3)
	for i in 2:
		var a := Fighter.new(opt.a if i == 0 else opt.b, i); a.to("intro"); f.append(a); add_child(a.beast); brains.append({"t": 0, "seen": -1, "hold": 0, "air": 0}); if place: a.beast.set_rim(Color(place.c.rim))
	return self
func other(a: Fighter) -> Fighter: return f[1 - a.side]
func pop(m: String, side: int) -> void: if hud: hud.pop(m, side)
func nope(a: Fighter) -> void: if hud and not cpu[a.side]: hud.nope(a.side)
func say(n: String, a := []) -> void: if hud: hud.callv(n, a)

func update(dt: float) -> void:
	var sdt := dt * slow; acc += sdt; var n := 0
	while acc >= DT and n < 5: acc -= DT; n += 1; step()
	if n >= 5: acc = 0
	for a in f: a.pose(sdt * .02 if cine.get("freeze", false) and a != cine.f else sdt)
	fx.update(sdt); if cam: camera(dt)
	Snd.heat = clampf(1 - minf(f[0].hp / f[0].vmax, f[1].hp / f[1].vmax) + (.3 if phase == "fight" else 0.0), 0, 1)
func step() -> void:
	t += 1; var a := f[0]; var b := f[1]
	if cine.size(): return step_ult()
	if phase == "intro":
		if t == 1: say("card", [a])
		var T := 118 if round_n == 1 else 10
		if round_n == 1 and t == 12: a.beast.play("roar"); Snd.voice(a.voice(), .9, .6, a.key == "wolf")
		if round_n == 1 and t == 62: say("card", [b]); b.beast.play("roar"); Snd.voice(b.voice() * .9, .9, .6)
		if t == T: say("big", ["Final round" if round_n == 3 else "Round %d" % round_n]); Snd.play("gong")
		if t == T + 62: say("big", ["Fight"]); Snd.play("bell"); phase = "fight"; t = 0; for q in f: q.to("idle"); q.pad.clear()
		return
	if phase == "fight":
		if t % 60 == 0 and time > 0: time -= 1; if time == 0: time_up()
		for i in 2: if cpu[i]: think(f[i], brains[i])
	a.step(self); b.step(self); push(); step_shots()
	if phase == "ko":
		if t == 1: slow = .22
		if t == 22: slow = 1
		if t > 60 and t < 70 and winner.state == "idle": winner.to("win"); var g := winner.key == "gorilla"; winner.beast.play("drum" if g else "roar", 1.0 if g else .8, g); Snd.voice(winner.voice(), 1.2, .7, winner.key == "wolf")
		if t == 190:
			if winner.wins >= ceili(best / 2.0): phase = "end"; ended.emit(winner.side)
			else: next_round()
func next_round() -> void:
	round_n += 1; for a in f: a.reset(); a.to("intro")
	for s in shots: if s.has("m"): s.m.queue_free()
	shots.clear(); toss = {}; phase = "intro"; t = 0; time = 60; say("clear")
func push() -> void:
	var a := f[0]; var b := f[1]
	for q in f: if q.state in ["ko", "down"] or (q.mv.has("blink") and q.t < 20): return
	if absf(a.y - b.y) > 1.25: return
	var dx := b.x - a.x; var over := a.half + b.half - .12 - absf(dx)
	if over > 0:
		var s := 1 if dx >= 0 else -1; var wa := 0.0 if absf(a.x) >= WALL else 1.0; var wb := 0.0 if absf(b.x) >= WALL else 1.0; var w := maxf(wa + wb, 1)
		a.x = clampf(a.x - s * over * wa / w * .5, -WALL, WALL); b.x = clampf(b.x + s * over * wb / w * .5, -WALL, WALL)
func gap(a: Fighter, b: Fighter) -> float: return absf(a.x - b.x) - a.half - b.half

func try_hit(a: Fighter, d: Fighter, m: Dictionary) -> void:
	if d.inv > 0 or d.state in ["ko", "down"] or (d.x - a.x) * a.dir < -.4 or gap(a, d) > m.reach or absf(a.y - d.y) > (2.4 if m.has("up") else 1.7): return
	if m.has("throw"):
		if d.air() or d.state in ["hit", "float"]: return
		a.done = true; return throw(a, d)
	a.done = true; a.hit_n += 1; a.next_hit = a.t + m.get("multi", 0)
	if m.has("multi") and a.hit_n == m.hits: m = m.merged(m.last, true); a.t = maxi(a.t, m.s + m.a - 8)
	var p := a.limb(m); hit(a, d, m, Vector3(d.x - a.dir * d.half * .78, clampf(p.y, d.y + .3, d.y + 1.5), .5))
func hit(a: Fighter, d: Fighter, m: Dictionary, at: Vector3, shot := false) -> void:
	var big: float = m.get("big", 0); var stop := 11 if big else 6; var kb: float = m.kb; var guard: float = m.get("guard", m.dmg * 1.1)
	if d.state in ["guard", "blockstun"]:
		if d.state == "guard" and d.guard_t <= 8 and not shot:
			fx.parry(at); Snd.play("parry"); a.to("stun"); a.stun = 46; a.vx = -a.dir * 3; a.stop = 14; d.stop = 14; d.gain(16 * d.fury_gain); d.to("idle"); pop("Parry", d.side); zoom = .5
			if d.side == 0: stats.parries += 1
			if not cpu[d.side]: Store.buzz(40)
			return
		d.grd -= guard; d.vx = a.dir * (kb * .7 + 1); if not shot: a.vx = -a.dir * 1.6
		d.hurt(minf(d.hp - .5, m.dmg * .1 * a.atk), self); d.gain(2); d.stop = int(stop * .7); if not shot: a.stop = d.stop
		fx.block(at); Snd.play("block")
		if d.grd <= 0: d.grd = 0; d.to("stun"); d.stun = 80; pop("Guard broken", a.side); Snd.play("heavy"); fx.shake += .3
		else: d.to("blockstun"); d.stun = m.get("bs", 12)
		return
	var atk := d.state == "atk"; var counter: bool = atk and d.t < d.mv.s; var arm: bool = atk and ((d.mv.has("armor") and d.t < d.mv.s + d.mv.a) or (d.beast.sp_.has("armor") and d.mname == "heavy" and d.t < d.mv.s and not big))
	d.combo_n += 1; var dmg: float = m.dmg * a.atk / d.def * maxf(.3, pow(.88, d.combo_n - 1)) * (1.25 if counter else 1.0) * (.6 if arm else 1.0); d.combo_d += dmg; a.gain(dmg * .95 * a.fury_gain); d.gain(dmg * .7 * d.fury_gain); if a.side == 0: stats.combo = maxi(stats.combo, d.combo_n)
	if counter: pop("Counter", a.side); stop += 5
	a.stop = 0 if shot else stop; d.stop = stop + 2; d.beast.flash = .75 if big else .45; d.beast.wound = clampf(1.1 - d.hp / d.vmax * 1.1, 0, 1); fx.hit(at, a.aura, 1.5 if big else .95, a.dir); fx.shake += .42 if big else .13
	if big: fx.flash += .10; zoom = .55
	Snd.play("heavy" if big or m.has("snap") else "light"); if big or randf() < .3: Snd.voice(d.voice() * 1.25, .28, .35)
	if not (cpu[0] and cpu[1]): Store.buzz(35 if big else 12)
	if m.has("stun"): d.to("stun"); d.stun = m.stun; d.vx = a.dir * kb
	elif not arm:
		if m.has("up") or d.air() or d.state == "float":
			d.to("float"); d.jug += 1; d.vy = m.up if m.has("up") else maxf(3.2, 5.6 - d.jug * .5); d.y = maxf(d.y, .05); d.vx = a.dir * (kb if m.has("up") else kb * .55 + .8)
			if m.has("airborne") or m.has("kd"): d.vy = -7.0 if m.has("airborne") else 4.0; d.vx = a.dir * kb; d.bounce = true
		elif m.has("kd") or m.has("trip"): d.to("float"); d.vy = 2.6 if m.has("trip") else 4.8; d.y = .05; d.vx = a.dir * kb * .9
		else: d.hard = big > 0 or m.has("snap"); d.to("hit"); d.stun = m.hs + (8 if counter else 0); d.vx = a.dir * kb
	if d.combo_n > 1: say("combo", [a.side, d.combo_n, d.combo_d])
	d.hurt(dmg, self)
func throw(a: Fighter, d: Fighter) -> void: a.to("cine"); a.beast.play("toss"); d.to("held"); d.vx = 0; d.combo_n = 1; toss = {"a": a, "d": d, "t": 0}; Snd.voice(a.voice(), .5, .5)
func step_toss() -> void:
	if toss.is_empty(): return
	var a: Fighter = toss.a; var d: Fighter = toss.d; toss.t += 1; var k: int = toss.t
	if k < 17: d.x = clampf(a.x + a.dir * (a.half + d.half - .35), -WALL, WALL); d.y = smoothstep(4, 14, k) * .7
	if k == 17: hit(a, d, {"dmg": Data.MOVES.grab.dmg, "kd": 1, "kb": 9.0, "big": 1.1}, Vector3((a.x + d.x) / 2, 1.1, .5)); d.y = maxf(d.y, .5)
	if k > 36: toss = {}; if a.state == "cine": a.to("idle")
func shoot(a: Fighter, kind: String) -> void:
	var s := {"kind": kind, "a": a, "x": a.x + a.dir * (a.half + .3), "y": 1.0, "dir": a.dir, "t": 0, "vx": 9.0, "vy": 0.0, "life": 62}
	match kind:
		"quake": fx.ring(Vector3(a.x + a.dir, 0, 0), a.aura, 8); fx.shake += .5; Snd.play("quake")
		"roar": s.vx = 11.0; s.life = 32; Snd.voice(a.voice(), .6, .6); fx.shake += .1
		"boulder": s.vx = 10.5; s.vy = .8; s.y = 1.7; s.life = 80; var m := MeshInstance3D.new(); m.mesh = load("res://assets/places/item_boulder.res"); m.scale = Vector3.ONE * .36; add_child(m); s.m = m; Snd.play("whoosh")
	shots.append(s)
func step_shots() -> void:
	step_toss()
	for i in range(shots.size() - 1, -1, -1):
		var s := shots[i]; var a: Fighter = s.a; var d := other(a); s.t += 1; s.x += s.dir * s.vx * DT; var gone: bool = s.t > s.life or absf(s.x) > WALL + 2; var near: bool = absf(s.x - d.x) < d.half + (.4 if s.kind == "boulder" else .2); var m := {}
		match s.kind:
			"quake":
				near = near and d.y < .45; m = {"dmg": 11, "up": 7.0, "kb": 3.0, "guard": 26, "bs": 16}
				if s.t % 3 == 0: fx.burst(Vector3(s.x, .05, 0), 4, Color("#8a6a4a"), 4.5, .1, .6, 12, 1, 0, false); fx.dust(Vector3(s.x, .1, 0), 2, Color("#a8907a"), 1.4); fx.quad(FX.PILLAR, Vector3(s.x, .5, .2), .22, 1.5, a.aura, 1.4)
			"roar":
				near = near and d.y < 1.6; m = {"dmg": 5, "kb": 3.4, "guard": 16, "bs": 14, "stun": 34}
				if s.t % 3 == 0: fx.quad(FX.OVAL, Vector3(s.x, 1.05, .1), .24, 2 + s.t * .05, a.aura, 2)
			"boulder":
				near = near and absf(d.y + .7 - s.y) < 1.1; m = {"dmg": 17, "kd": 1, "kb": 7.0, "guard": 30, "bs": 18, "big": 1.1}; s.vy -= 7 * DT; s.y += s.vy * DT; s.m.position = Vector3(s.x, s.y, .1); s.m.rotation.z -= s.dir * .16; if s.y < .3: gone = true
		if not gone and near and d.inv <= 0 and not d.state in ["ko", "down"]: hit(a, d, m, Vector3(d.x - s.dir * .5, .5 if s.kind == "quake" else maxf(.5, s.y), .5), true); gone = true
		if gone:
			if s.has("m"): fx.burst(Vector3(s.x, s.y, 0), 18, Color("#8a8270"), 6, .1, .7, 14, 1, 0, false); fx.dust(Vector3(s.x, .2, 0), 8, Color("#a8a08a")); s.m.queue_free(); Snd.play("land")
			shots.remove_at(i)

# ---------- Ultimate ----------
func start_ult(a: Fighter) -> void: a.fury = 0; a.to("cine"); a.vx = 0; cine = {"f": a, "d": other(a), "t": 0, "freeze": true, "n": 0, "ok": false, "block": false, "x0": 0.0}; a.beast.play("roar", .8); Snd.play("charge"); Snd.voice(a.voice(), 1.3, .8, a.key == "wolf"); say("ult", [a])
func step_ult() -> void:
	const T0 := 58; var a: Fighter = cine.f; var d: Fighter = cine.d; cine.t += 1; var k: int = cine.t
	if k < T0:
		if k % 3 == 0: fx.burst(a.beast.bone(Beast.CHEST), 3, a.aura, 3.5, .045, .8, -5, 3)
		if k == 14: fx.wave(a.beast.mouth(), a.aura, 6, .8); fx.shake += .4
		return
	if k == T0: cine.freeze = false; a.dir = 1 if d.x > a.x else -1; cine.ok = gap(a, d) < 5.5 and d.y < 1.5 and d.state != "down" and not (d.inv > 0 and d.state == "dash"); cine.block = d.state in ["guard", "blockstun"]; cine.x0 = a.x; Snd.play("whoosh")
	if k <= T0 + 12:
		var q := smoothstep(0, 12, k - T0); a.x = clampf(lerpf(cine.x0, d.x - a.dir * (a.half + d.half - .15), q) if cine.ok else a.x + a.dir * .5, -WALL, WALL); a.beast.hold("pounce", lerpf(8, 18, q), 0); a.y = sin(q * PI) * .5; fx.dust(Vector3(a.x, .1, 0), 2); return
	a.y = 0
	if not cine.ok: cine = {}; a.to("stun"); a.stun = 44; pop("Missed", a.side); return
	var u := k - T0 - 13; var total := 46 * (.45 if cine.block else 1.0) * a.atk / d.def
	if u == 0: d.to("held"); d.combo_n = maxi(1, d.combo_n)
	if u < 72:
		if u % 8 == 0: a.beast.hold(["l1", "l2", "l3"][cine.n % 3], 4, 1.2)
		if u % 8 == 4:
			cine.n += 1; var at := Vector3(d.x - a.dir * randf_range(.1, .7), randf_range(.5, 1.4), .6); d.combo_n += 1; d.combo_d += total * .075; d.custom = "hurt" if cine.n % 2 else "hurtHi"; d.beast.flash = .5; fx.hit(at, a.aura, 1, a.dir); fx.slash(at, a.aura, a.dir, randf_range(-1, 1), 3.4); fx.shake += .2; Snd.play("light"); say("combo", [a.side, d.combo_n, d.combo_d]); d.hp = maxf(1, d.hp - total * .075)
	elif u == 72: a.beast.hold("heavy", 4, .9); d.custom = "stun"; Snd.voice(a.voice(), .7, .7)
	elif u == 90:
		var at := Vector3(d.x, .9, .5); d.custom = ""; cine = {}
		for i in 3: fx.ring(Vector3(d.x, 0, 0), a.aura, 8 + i * 4, .5 + i * .2)
		fx.burst(at, 70, a.aura, 13, .06, 1, 9, 4); fx.dust(at, 22, Color("#c0a88a"), 6); fx.flash = .6; fx.shake += 1.1; Snd.play("quake"); Store.buzz(120)
		hit(a, d, {"dmg": total * .4 / a.atk * d.def / maxf(.3, pow(.88, d.combo_n)), "kd": 1, "kb": 11.0, "big": 1.6}, at)
		a.to("atk", 22); a.mv = Data.MOVES.heavy.merged({"s": -9, "a": 0, "chain": []}, true); a.mname = "ult"; a.done = true
func time_up() -> void: var a := f[0]; var b := f[1]; var L := a if a.hp / a.vmax < b.hp / b.vmax else b; say("big", ["Time"]); L.to("ko"); ko(L, true)
func ko(d: Fighter, timed := false) -> void:
	if phase != "fight": return
	phase = "ko"; t = 0; winner = other(d); winner.wins += 1; if timed: return
	say("big", ["Knockout", true]); Snd.play("ko"); Store.buzz(200); fx.shake += .7; fx.flash = .4
	if d.state != "float": d.to("float"); d.vy = 4.6; d.y = .05; d.vx = winner.dir * 6

func camera(dt: float) -> void:
	clock += dt; var a := f[0]; var b := f[1]; var mid := (a.x + b.x) / 2; var g := absf(a.x - b.x); var P: Vector3; var L: Vector3; var k := 6.0; var dk := 0.0; zoom *= exp(-3 * dt)
	if cine.size():
		var c: Fighter = cine.f; var d: Fighter = cine.d
		if cine.t < 58: var h := c.beast.bone(Beast.HEAD); var q: float = cine.t / 58.0; P = Vector3(h.x + c.dir * (2.5 - q * .5), h.y - .15 + q * .2, 2.5 - q * .8); L = h + Vector3(c.dir * .1, -.05, 0); k = 60.0 if cine.t < 3 else 9.0; dk = 1
		else: var u: float = (cine.t - 58) / 100.0; var an := lerpf(-.7, .7, u) * c.dir; P = Vector3(d.x - c.dir + sin(an) * 5.6, 1.0 + u * .9, cos(an) * 5.4); L = Vector3((c.x + d.x) / 2, .95, 0); k = 10; dk = .6
	elif phase == "intro" and round_n == 1 and t < 118: var c := a if t < 60 else b; var q := (t % 60) / 60.0; var h := c.beast.bone(Beast.HEAD); P = Vector3(c.x + c.dir * (3.0 - q * .5), .8 + q * .3, 3.0); L = Vector3(h.x - c.dir * .35, h.y - .15, 0); k = 80.0 if t % 60 < 3 else 6.0
	elif (phase == "ko" and t > 45) or phase == "end": var w := winner; var q := minf(1, (t - 45) / 150.0); P = Vector3(w.x + w.dir * (2.7 - q * .3), 1.0, 4.2 - q * .6); L = Vector3(w.x + w.dir * .2, 1.05, 0); k = 3
	else: var hy := maxf(a.y, b.y); P = Vector3(clampf(mid, -6.4, 6.4) + sin(clock * .23) * .35, 1.55 + g * .05 + hy * .35, clampf(4.5 + g * .60, 6.0, 10.2) - zoom * 1.6 + lift * 1.5); L = Vector3(clampf(mid, -6.6, 6.6), 1.02 + hy * .34 - lift, 0); k = 2.5 if phase == "ko" else 7.0
	var e := 1 - exp(-k * dt); cam_p = cam_p.lerp(P, e); cam_l = cam_l.lerp(L, e); var s := minf(fx.shake, 1.2) * .16; cam.look_at_from_position(cam_p + Vector3(sin(clock * 71) * s, sin(clock * 83 + 1) * s, 0), cam_l); cam.rotation.z += sin(clock * 59) * s * .12; dark = lerpf(dark, dk, 1 - exp(-9 * dt))

# ---------- Rival brain ----------
func _p(q: float) -> bool: return randf() < q
func _go(p: Fighter.Pad, d: int) -> void: p.l = d < 0; p.r = d > 0
func think(a: Fighter, b: Dictionary) -> void:
	if a.state == "cine": return
	var p := a.pad; var o := other(a); var S := skill; var g := gap(a, o); var threat := -1; var om := o.mv
	if o.state == "atk" and o.t < om.s + om.a:
		var L: Array = om.get("lunge", [0, 0, 0]); if g < om.reach + 1.1 + (L[1] - L[0]) * DT * L[2] * .7: threat = o.move_id
	if threat == -1: for s in shots: if s.a != a and absf(s.x - a.x) < 3.4: threat = -7 - shots.size(); break
	if threat != -1 and b.seen != threat:
		b.seen = threat; var thr := om.has("throw")
		if a.neutral() and _p(.1 + S * .4 if thr else .12 + S * .68):
			if (threat < -1 and _p(.6)) or thr: p.press("jump")
			elif om.get("guard", 0) > 25 and _p(.45): p.dash_dir = -a.dir; p.press("dash")
			else: b.hold = 14 + randi() % 16; _go(p, 0); p.g = true
	if b.hold > 0:
		b.hold -= 1; p.g = b.hold > 0
		if b.hold == 0: b.t = 0; if _p(.3 + S * .6) and g < .8: p.press("light" if _p(.5) else "grab")
		return
	p.g = false
	if a.state == "atk" and a.done and a.mv.chain.size() and a.t == a.mv.s + 4 and _p(.35 + S * .6):
		var c: Array = a.mv.chain
		if a.fury >= 100 and _p(.5): p.press("ult")
		elif "jump" in c: p.press("jump"); b.air = 12
		elif a.fury >= Fighter.FURY_COST and "special" in c and _p(.14 + S * .3): p.press("special")
		elif "l2" in c or "l3" in c: p.d = a.mv.clip == "l2" and _p(S * .6); p.press("heavy" if p.d else "light")
	if b.air > 0: b.air -= 1; if b.air == 0: p.press("light")
	b.t -= 1; if b.t > 0: return
	b.t = int(lerpf(24, 7, S) * randf_range(.6, 1.4)); p.d = false; p.u = false; _go(p, 0); if not a.neutral(): return
	var vuln: bool = o.state == "stun" or (o.state == "atk" and o.t > om.s + om.a); var r := randf()
	if a.fury >= 100 and g < 4.4 and (vuln or _p(.08 + S * .22)) and not o.state in ["down", "getup", "float"]: p.press("ult")
	elif vuln and g < 1: p.press("light" if _p(.5) else "heavy"); p.d = _p(S)
	elif o.state == "down": _go(p, a.dir if g > .9 else 0)
	elif g > 3.2:
		if a.fury >= Fighter.FURY_COST and a.key != "wolf" and _p(.10 + S * .35): p.press("special"); return
		_go(p, a.dir); if _p(.12 + S * .1): p.dash_dir = a.dir; p.press("dash")
	elif g > .75:
		if r < .52: _go(p, a.dir)
		elif r < .62 + S * .08: _go(p, a.dir); p.press("heavy")
		elif r < .74: p.press("jump"); _go(p, a.dir); b.air = 16
		elif r < .84: _go(p, -a.dir)
		elif r < .92 and a.fury >= Fighter.FURY_COST: p.press("special")
	elif o.state == "guard":
		if r < .28 + S * .35: p.press("grab")
		elif r < .7: p.press("heavy")
		else: p.d = true; p.press("light")
	elif r < .42 + S * .12: p.press("light")
	elif r < .62: p.d = true; p.press("heavy")
	elif r < .72: p.press("heavy")
	elif r < .80: p.d = true; p.press("light")
	elif r < .87: p.press("grab")
	else: _go(p, -a.dir)
