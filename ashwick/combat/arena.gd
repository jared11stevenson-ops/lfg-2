class_name Arena extends RefCounted
## One signature question per boss. hint() is where the hero should stand (used by the HUD arrow and by test bots).
var run: Run; var kind := ""; var t := 10.0; var on := 0.0; var warn := 0.0; var tk := 0.0; var safe: Array = []; var pillars: Array = []; var walls: Array = []; var wards: Array = []; var lamp: Array = []; var amb := -1.0; var sune := -1.0; var used := 0
const R := 20.5
func setup(r: Run) -> void:
	run = r; kind = r.boss.d.get("arena", "")
	if kind in ["pillars", "hush"]: for i in 4: var a := PI / 4 + i * PI / 2; _pillar(Vector3(cos(a), 0, sin(a)) * 12.0)
func _pillar(p: Vector3) -> void: var n := run.forest.prop("pillar", p, randf() * TAU, 0.0); n.scale = Vector3.ONE * 1.5; pillars.append({"p": p, "n": n, "t": 0.0}); run.fx.ring(p, 3, run.boss.col, 0.5)
func hint() -> Vector3:
	var h := run.hero.pos; var best := Vector3.INF
	for s in safe: if s.p.distance_to(h) < best.distance_to(h): best = s.p
	for w in wards: if not w.dead and w.pos.distance_to(h) < best.distance_to(h): best = w.pos
	if kind == "hush" and warn > 0: for p in pillars: if p.t <= 0: var q: Vector3 = p.p + (p.p - run.boss.pos).normalized() * 2.4; if q.distance_to(h) < best.distance_to(h): best = q
	for w in walls: if w.at < h.dot(w.d) + 1.0: var side := Vector3(w.d.z, 0, -w.d.x); var q: Vector3 = side * w.gap + w.d * h.dot(w.d); if best == Vector3.INF: best = q
	return best
func covered() -> bool:
	var b := run.boss.pos; var h := run.hero.pos; var l := b.distance_to(h)
	for p in pillars: if p.t <= 0 and b.distance_to(p.p) < l: if Geometry3D.get_closest_point_to_segment(p.p, b, h).distance_to(p.p) < 1.8: return true
	return false
func tick(d: float) -> void:
	var b := run.boss; var h := run.hero; if kind == "" or h.dead: return
	for p in pillars: # solid for the hero, and they grow back
		if p.t > 0:
			p.t -= d; if p.t <= 0: p.n.visible = true; run.fx.ring(p.p, 3, b.col, 0.4)
		else: var v: Vector3 = h.pos - p.p; if v.length() < 1.3: h.pos = p.p + v.normalized() * 1.3
	if b.intro > 0: return
	t -= d; b.vuln = maxf(1.0, b.vuln - d * 0.15)
	match kind:
		"flock":
			if not wards.is_empty():
				b.warded = true; tk -= d
				if tk <= 0: tk = 0.4; for w in wards: if not w.dead: run.fx.beam(w.pos, 0.4, 7, Color(0.7, 0.4, 1), 0.45); run.fx.glow(b.pos + Vector3.UP * 1.5, 3, Color(0.7, 0.4, 1) * 0.6, 0.45)
				if wards.all(func(w): return w.dead): wards.clear(); b.warded = false; stagger(3.0); run.say("The count is broken"); t = 30
			elif t <= 0:
				used += 1; run.say("He counts his flock. Break the count"); Sfx.play("bell", 0); h.lock = null
				for i in 3: var a := i * TAU / 3 + randf(); var w := run._foe("ward", Vector3(cos(a), 0, sin(a)) * 14); w.ac.param("tint", Color(0.35, 0.2, 0.5)); run.foes.append(w); wards.append(w); run.fx.beam(w.pos, 1, 10, Color(0.7, 0.4, 1), 0.7)
		"stones":
			if warn > 0:
				warn -= d; if warn <= 0: on = 4.2; tk = 0.25; run.fx.pool(Vector3.ZERO, R + 1, Color(0.3, 0.75, 0.35) * 0.8, 4.2); Sfx.play("roar", -4)
			elif on > 0:
				on -= d; tk -= d; if tk <= 0: tk = 0.5; if not in_safe(): h.hurt(b.dmg * 0.45, h.pos + Vector3.FORWARD)
				if on <= 0: safe.clear(); t = 19
			elif t <= 0: used += 1; warn = 3.4; run.say("The mire rises. Find dry ground"); Sfx.play("horn", -4); var o := atan2(h.pos.z, h.pos.x) + PI / 3 + randf_range(-0.35, 0.35); for i in 3: var a := o + i * TAU / 3; put_safe(Vector3(cos(a), 0, sin(a)) * randf_range(8, 13), 3.6, 7.6, Color(0.8, 1, 0.7))
		"pillars":
			if b.dash > 0: for p in pillars: if p.t <= 0 and b.pos.distance_to(p.p) < 3.0:
				used += 1; p.t = 16.0; p.n.visible = false; b.dash = 0; b.cur = {}; run.fx.burst(p.p + Vector3.UP, Color(0.7, 0.65, 0.6), 30, 12, 0.8); Sfx.play("boom", 2); stagger(3.6); run.say("The stone holds. Strike"); break
			elif t <= 0 and used == 0: t = 14; run.say("Stand behind a stone when he charges")
		"hush":
			if warn > 0:
				warn -= d; b.rec = 0.3; tk -= d; if tk <= 0: tk = 0.45; run.fx.ring(b.pos, 4 + (3.6 - warn) * 2, b.col, 0.4)
				if warn <= 0:
					run.fx.ring(b.pos, 40, Color(1, 0.8, 0.6), 0.7); run.fx.add_shake(1.0); Sfx.play("horn", 4); Sfx.play("boom", 2)
					if covered(): run.hud.toast("The stone took the note", Color("ffe0b0"))
					else: h.iframe = 0; h.pd = 0; h.dodge_t = 0; h.hurt(b.dmg * 3.2, b.pos)
					t = 17
			elif t <= 0 and b.cur.is_empty() and b.dash <= 0: used += 1; warn = 3.6; b.ac.act("cast", 3.6); run.say("He draws breath. Put a stone between you")
		"tide":
			for i in range(walls.size() - 1, -1, -1):
				var w: Dictionary = walls[i]; w.at += d * 9.5; var side := Vector3(w.d.z, 0, -w.d.x)
				if w.at > -R: for k in 21: var s := (k - 10) * 2.1; if absf(s - w.gap) > 3.0 and s * s + w.at * w.at < 460: run.fx.orb(w.d * w.at + side * s + Vector3(0, 0.9, 0), 1.7, Color(0.35, 0.75, 1))
				if not w.hit and absf(h.pos.dot(w.d) - w.at) < 0.9 and absf(h.pos.dot(side) - w.gap) > 2.8: w.hit = true; h.hurt(b.dmg * 1.4, h.pos - w.d); h.kb = w.d * 14
				if w.at > R: walls.remove_at(i)
			if t <= 0:
				used += 1; t = 18; run.say("The river comes through. Find the gap"); Sfx.play("horn", -2); var a := randi() % 4 * PI / 2; var dir := Vector3(cos(a), 0, sin(a)); var g := clampf(h.pos.dot(Vector3(dir.z, 0, -dir.x)) + randf_range(4, 8) * (1 if randf() < 0.5 else -1), -10, 10)
				for i in 3: walls.append({"d": dir, "at": -R - 14 - i * 15.0, "gap": clampf(g + (i - 1) * 6.0 * (1 if g < 0 else -1), -11, 11), "hit": false})
		"dark":
			if on > 0:
				on -= d; tk -= d; for i in safe.size(): var s: Dictionary = safe[i]; s.a += d * 0.32 * (1 if i == 0 else -1); s.p = Vector3(cos(s.a), 0, sin(s.a)) * 9.5; lamp[i].position = s.p + Vector3(0, 0, 0)
				dim(minf(1, (10.5 - on) * 1.2) if on > 1 else on)
				if tk <= 0: tk = 0.5; for s in safe: run.fx.pool(s.p, 4.2, Color(1, 0.75, 0.35) * 0.8, 0.6)
				if tk > 0.49 and on < 8.5 and not in_safe(): h.hurt(b.dmg * 0.35, h.pos + Vector3.FORWARD)
				if on <= 0: safe.clear(); for l in lamp: l.queue_free(); lamp.clear(); dim(0); t = 18
			elif t <= 0:
				used += 1; on = 10.5; run.say("He puts out the lights. Keep to a lamp"); Sfx.play("holy", -2)
				for i in 2: var a := h.pos.angle_to(Vector3.RIGHT) + i * PI; safe.append({"p": Vector3(cos(a), 0, sin(a)) * 9.5, "r": 4.6, "a": a}); var n := Models.inst("lamp"); run.add_child(n); var ol := OmniLight3D.new(); ol.light_color = Color(1, 0.75, 0.4); ol.light_energy = 3; ol.omni_range = 9; ol.position.y = 2.6; n.add_child(ol); lamp.append(n)
func dim(k: float) -> void: ## 0 normal, 1 dark
	if amb < 0: amb = run.forest.env.ambient_light_energy; sune = run.forest.sun.light_energy
	run.forest.env.ambient_light_energy = amb * (1 - 0.72 * k); run.forest.sun.light_energy = sune * (1 - 0.85 * k)
func in_safe() -> bool: return safe.any(func(s): return s.p.distance_to(run.hero.pos) < s.r)
func put_safe(p: Vector3, r: float, dur: float, col: Color) -> void: safe.append({"p": p, "r": r}); run.fx.ring(p, r, col, 0.8); run.fx.pool(p, r, col, dur)
func stagger(s: float) -> void: var b := run.boss; b.stun = s; b.vuln = 1.6; b.cur = {}; b.dash = 0; b.ac.act("hit", 0.5); run.fx.add_shake(0.9); run.slow = 0.5; run.hero.lock = b; Sfx.play("perfect", 0)
func stop() -> void: ## boss down
	for w in wards: if not w.dead: w.die()
	for l in lamp: l.queue_free()
	safe.clear(); walls.clear(); lamp.clear(); wards.clear(); kind = ""; if amb >= 0: dim(0)
