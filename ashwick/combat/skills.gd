class_name Skills
## Every skill is data: "kind" picks one of these effects. Forms from the tree rewrite that data (craft.gd) and hang more casts on it ("and", "end").
static func opts(h: Hero, s: Dictionary, k: int) -> Dictionary:
	var o := {"kb": s.get("kb", 3), "skill": k, "st": {}}
	for f in ["burn", "bleed", "freeze", "stun"]:
		if s.has(f): o.st[f] = float(s[f])
	for f in ["heal", "kill", "vs", "big", "exec", "keep", "ex"]: if s.has(f): o[f] = s[f]
	if s.has("mark"): o.mark = true
	return o
static func cast(h: Hero, s: Dictionary, k: int) -> void:
	_do(h, s, k); var end: float = s.dist * h.area() * (1.0 + h.S("s%d_area" % k)) / 26.0 if s.kind == "dash" else 0.15
	for a: Dictionary in s.get("and", []): h.run.later(maxf(0.01, float(a.t) + (end if a.has("at") else 0.0) + float(a.get("lag", 0.0))), func(): if not h.dead: sub(h, a, k))
static func sub(h: Hero, a: Dictionary, k: int, at := Vector3.INF) -> void: ## a cast that comes out of another cast, or out of a rule
	var s := {"col": Color(h.c.res.col).to_html(false) if k == 0 else h.craft.all[k - 1].col, "kb": 4, "mult": 1.0, "sub": 1}.merged(a, true); s.erase("at"); if at != Vector3.INF: s.at = at
	_do(h, s, k)
static func _do(h: Hero, s: Dictionary, k: int) -> void:
	var run := h.run; var o := opts(h, s, k); var dmg: float = h.power() * s.get("mult", 1.0) * (1.0 + h.S("s%d_dmg" % k)); var ar: float = h.area() * (1.0 + h.S("s%d_area" % k)); var col := Color(s.col); var dir := h.target_dir(); var fx := run.fx
	if s.has("big") and s.kind == "shot": # made for something large, so it looks for one
		var far := 17.0; for f in run.foes: if not f.dead and f.intro <= 0 and f.pos.distance_to(h.pos) < far: far = f.pos.distance_to(h.pos); dir = (f.pos - h.pos).normalized()
	var r: float = s.get("r", 4.0) * ar
	if s.has("hpcost"): h.hp = maxf(1, h.hp - h.st.max_hp * float(s.hpcost)); dmg *= 1.0 + float(s.wounded) * (1.0 - h.hp / h.st.max_hp); if s.hpcost >= 0.04: h.gain(12)
	if not s.has("sub"): h.yaw = atan2(dir.x, dir.z); h.act_t = 0.35; h.pend.clear(); h.ac.busy = 0; h.ac.act(s.anim, 0.55); Sfx.play(s.sfx, 1); fx.burst(h.pos + Vector3.UP, col, 10, 6); fx.glow(h.pos, 4, col, 0.4)
	var c: Vector3 = s.get("at", h.pos) + dir * float(s.get("fwd", 0.0))
	if s.has("buff"): h.buffs.append({"s": s.buff, "t": float(s.bdur)}); h.craft.t = 0
	match s.kind:
		"dash":
			if s.has("back"): dir = -Vector3(sin(h.yaw), 0, cos(h.yaw)); h.yaw = atan2(dir.x, dir.z); Sfx.play("hoof", 3)
			var sp := 26.0; h.dash = {"trail": s.get("trail"), "tn": 0.0, "k": k, "t": s.dist * ar / sp, "dir": dir, "spd": sp, "w": s.w * ar, "dmg": dmg * 0.6, "n": 0.0, "col": col, "o": o.merged({"launch": 6.0, "once": {}, "trample": true})}; h.iframe = maxf(h.iframe, s.dist * ar / sp)
		"nova":
			run.later(0.18, func(): fx.ring(c, r * 1.1, col, 0.5); fx.burst(c, col, 24, 11); fx.add_shake(0.5); run.impact(run.hit_area(c, r, dmg, o.merged({"launch": 5.0})), true))
		"arc":
			for i in int(s.n): run.later(0.12 + i * 0.26, func(): var y := h.yaw + (i % 2) * 0.5; fx.slash(h.pos, y, r, minf(PI, deg_to_rad(s.ang * 0.5)), col, 0.34); fx.ring(h.pos, r, col, 0.35); run.impact(run.hit_area(h.pos, r, dmg, o.merged({"yaw": y, "half": deg_to_rad(s.ang * 0.5), "launch": 6.0 if s.has("launch") else 0.0})), true))
		"spin": h.spin = {"dur": float(s.dur), "grow": float(s.get("grow", 0.0)), "t": float(s.dur), "n": 0.0, "tick": s.tick, "r": r, "mult": s.mult * (1.0 + h.S("s%d_dmg" % k)), "col": col, "o": o}; h.iframe = 0.5
		"shot": h.shoot({"n": s.n, "spread": s.spread, "spd": s.spd, "pierce": s.pierce, "r": s.r * ar, "life": s.life, "col": s.col, "end": s.get("end"), "k": k, "at": s.get("at", h.pos)}, dmg, o)
		"rain":
			for i in int(s.n):
				run.later(0.1 + s.over * i / s.n, func():
					var p = h.pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length(1) * s.spread * ar; var j := randi() % maxi(1, run.crowd.n)
					if randf() < 0.65 and run.crowd.st[j] == 1 and run.crowd.pos(j).distance_to(h.pos) < s.spread * ar: p = run.crowd.pos(j)
					elif randf() < 0.4 and run.foes.size() > 0: p = run.foes[randi() % run.foes.size()].pos
					fx.beam(p, 0.5 if not s.has("beam") else r * 0.4, 11, col, 0.4); fx.ring(p, r, col, 0.4); fx.burst(p, col, 7, 8); run.hit_area(p, r, dmg, o); Sfx.play("boom" if s.has("beam") else "hit1", -5); if s.has("end"): sub(h, s.end, k, p))
			if s.has("beam"): fx.add_shake(1)
		"pool": run.zones.append(_live(s, k, dir, {"p": c, "r": r, "t": float(s.dur), "tick": float(s.tick), "n": 0.0, "dmg": dmg, "o": o.merged({"quiet": true, "kb": 0}), "follow": s.has("follow"), "col": col, "beam": s.has("beam"), "weak": s.has("weak"), "seal": s.has("seal")})); if not ["follow", "roam", "walk"].any(func(q): return s.has(q)): fx.pool(c, r, col, s.dur)
		"summon": for i in int(s.n) + (1 if h.flag("sheep_boom") and s.who == "dog" else 0): run.allies.summon(s.who, s.dur, s.mult * (1.0 + h.S("s%d_dmg" % k)))
		"turret": run.allies.turret(h.pos + dir * 1.5, s, dmg, k)
		"trap": for i in int(s.n): var a = i * TAU / s.n; run.allies.trap(c + (dir * 3 + Vector3(cos(a), 0, sin(a)) * (2.6 if s.n < 7 else 4.6) if s.n > 1 else Vector3.ZERO), s, dmg, o, r, k)
		"call": for i in int(s.n): var a: float = i * TAU / s.n + 0.7; run.allies.call_up(s, c + (Vector3(cos(a), 0, sin(a)) if s.n > 1 else Vector3(-0.5, 0, -0.9)) * (2.5 + s.get("scale", 1.0)), h.S("s%d_dmg" % k), k, o)
		"mend": h.hp = minf(h.st.max_hp, h.hp + h.st.max_hp * float(s.get("heal", 0.0))); h.shield = maxf(h.shield, h.st.max_hp * float(s.get("shield", 0.0))); h.ult = minf(100, h.ult + s.get("ult", 0.0)); h.gain(s.get("res", 0.0)); if s.get("heal", 0.0) >= 0.05 or s.has("shield"): fx.ring(h.pos, 3, Color(0.6, 1, 0.65) if s.has("heal") else col, 0.5)
		"gain": h.gain(s.v)
		"rush": for i in 3: h.cds[i] = maxf(0, h.cds[i] - s.v)
		"stages": pass
		"pull": fx.ring(c, r, col, 0.4); run.crowd_pull(c, r)
		"chain": # one word, or one bolt, going from body to body
			var L: Array = []; var from: Vector3 = c; var kn := run.crowd.near(from.x, from.z, s.get("r", 12.0) * ar, run.buf); for q in kn: L.append(run.crowd.pos(run.buf[q]))
			L.shuffle(); L = run.foes.filter(func(f): return not f.dead and f.pos.distance_to(from) < 16).map(func(f): return f.pos) + L; L = L.slice(0, int(s.n))
			for i in L.size(): var p: Vector3 = L[i]; var q: Vector3 = from if i == 0 else L[i - 1]; run.later(i * 0.05, func(): fx.thrust(q, atan2(p.x - q.x, p.z - q.z), q.distance_to(p), 0.35, col, 0.2); fx.beam(p, 0.4, 9, col, 0.3); fx.burst(p + Vector3.UP, col, 6, 9); run.hit_area(p, 1.5, dmg, o.merged({"proc": true, "quiet": i % 3 > 0})); if i % 3 == 0: Sfx.play("crit", -5))
		"mark": fx.ring(h.pos, r, col, 0.6); run.hit_area(h.pos, r, dmg, o.merged({"mark": true, "quiet": true, "kb": 0}))
		"sentence": run.sentence(dmg * (1.0 + 0.02 * h.res * (1.0 + h.st.get("res_power", 0.0))), s.er * ar, o, col)
		"judgment":
			fx.ring(h.pos, r, col, 1.0); run.hit_area(h.pos, r, 1, o.merged({"mark": true, "quiet": true, "kb": 0}))
			run.later(0.8, func(): run.sentence(dmg, s.er * ar, o, col); fx.add_shake(1))
		"banish":
			run.later(0.15, func(): fx.ring(h.pos, r, col, 0.6); fx.beam(h.pos, r * 0.5, 9, col, 0.5); run.impact(run.hit_area(h.pos, r, dmg, o.merged({"exec": s.exec, "banish": true, "kb": 6})), true))
		"possess":
			var n := int(s.n); var buf := PackedInt32Array(); var kn := run.crowd.near(h.pos.x, h.pos.z, r, buf); var dur: float = s.dur * (2.0 if h.flag("long_possess") else 1.0); fx.ring(h.pos, r, col, 0.7)
			if s.has("burst"): run.hit_area(h.pos, r, dmg, o.merged({"kb": 2, "quiet": true}))
			if s.has("reap"): run.later(dur - 0.15, func(): _reap(h, s, dmg, o, col))
			for q in kn: if n > 0 and run.crowd.st[buf[q]] == 1 and (kn - q <= n or randf() < 0.6): run.crowd.poss[buf[q]] = dur; run.crowd.tgt[buf[q]] = -1; n -= 1; fx.burst(run.crowd.pos(buf[q]) + Vector3.UP, col, 2, 4)
			for f in run.foes: if f.pos.distance_to(h.pos) < r: if f.boss: f.hurt(dmg * 6 + h.power() * 6)
			for f in run.foes: if f.pos.distance_to(h.pos) < r and not f.boss: f.poss = dur * 0.5
		"wave":
			fx.ring(h.pos, r, col, 0.7); fx.add_shake(1); run.later(0.15, func(): run.impact(run.hit_area(h.pos, r, dmg, o.merged({"kb": s.kb, "st": o.st.merged({"stun": float(s.stun)})})), true))
		"riders": for i in int(s.get("n", 4)): run.allies.rider(i, dir.rotated(Vector3.UP, s.get("turn", 0.0)), s.w * ar, dmg, o, col)
		"whirl":
			var z := _live(s, k, dir, {"p": c, "r": r, "t": float(s.dur) + 0.05, "tick": float(s.tick), "n": 0.0, "dmg": dmg, "o": o.merged({"quiet": true, "kb": 0}, true), "follow": s.has("follow"), "col": col, "beam": false, "suck": r + 4.0}); run.zones.append(z); if not s.has("follow") and not s.has("roam"): fx.pool(c, r, col, s.dur)
			run.later(s.dur, func(): c = z.p; fx.ring(c, r * 1.3, col, 0.6); fx.beam(c, r * 0.4, 14, col, 0.6); fx.burst(c, col, 30, 13); fx.add_shake(0.8); Sfx.play("boom", 1); run.impact(run.hit_area(c, r * 1.2, dmg / s.mult * s.burst, o.merged({"kb": s.kb, "launch": 9.0}, true)), true))
		"restore":
			var lost: float = 1.0 - h.hp / h.st.max_hp; h.trial = 0; h.hp = h.st.max_hp; h.shield = maxf(h.shield, h.st.max_hp * minf(1.0, lost + 0.25)); h.res = h.st.res_cap
			for i in 2: run.later(0.2 + i * 0.35, func(): fx.ring(h.pos, r, col, 0.7); fx.beam(h.pos, 2.0, 13, col, 0.7); fx.add_shake(1); run.impact(run.hit_area(h.pos, r, dmg * (0.6 + lost), o.merged({"launch": 8.0})), true))
		"bind":
			var best: Foe = null; fx.ring(h.pos, r, col, 0.5)
			for f in run.foes: if not f.dead and not f.boss and not f.d.has("mini") and not f.d.has("ward") and not f.d.has("beast") and f.hp < f.max_hp * s.get("under", 0.5) and f.pos.distance_to(h.pos) < r and (best == null or f.hp > best.hp): best = f
			if best: var id := best.id; var at := best.pos; best.intro = 0; best.die(); best.queue_free(); run.allies.bind(id, at, s.dur * (2.0 if h.flag("more_seals") else 1.0), dmg / h.power(), k); run.say("%s is bound" % Db.t.enemies[id].name)
			if s.has("lesser") or best == null: for i in int(s.get("lesser", 1)): run.allies.bind(["demon", "witch", "thrall"][i % 3], h.pos + dir.rotated(Vector3.UP, i * 2.1) * 2.5, 16.0, dmg / h.power() * 0.5, k, true, s.get("boom", []))
			for f in run.foes: if not f.dead and (f.boss or f.d.has("mini")) and f.pos.distance_to(h.pos) < r: f.hurt(dmg * 2.2); f.stun = maxf(f.stun, 0.6); fx.beam(f.pos, 1.0, 9, col, 0.5)
		"host":
			fx.ring(h.pos, r, col, 0.9); fx.add_shake(1); run.later(0.2, func(): run.impact(run.hit_area(h.pos, r, dmg, o.merged({"launch": 6.0})), true))
			var ids := ["demon", "thrall", "werewolf", "golem", "witch"]; for i in int(s.n): var a: float = i * TAU / s.n; run.allies.bind(ids[i % 5], h.pos + Vector3(cos(a), 0, sin(a)) * 4, s.dur, 1.7 * (1.0 + h.S("s4_dmg")), k, true, s.get("boom", []))
		"lure":
			var n := Models.inst("lamp"); run.add_child(n); n.position = c; run.later(s.dur, n.queue_free); fx.pool(c, r, col, s.dur)
			for i in int(s.dur / s.tick): run.later(i * s.tick, func(): run.crowd_pull(c, r); fx.glow(c, r, col, 0.5); run.hit_area(c, r, dmg, o.merged({"quiet": true, "kb": 0, "st": o.st.merged({"freeze": 1.0})}, true)); run.hit_area(c, r * 0.5, 0.0, {"quiet": true, "kb": 0, "proc": true, "st": {"stun": 0.9}}))
			if h.flag("open_tent"): run.later(s.dur, func(): fx.ring(c, r, Color(1, 0.6, 0.3), 0.6); fx.burst(c, Color(1, 0.6, 0.3), 26, 12); Sfx.play("boom", 0); run.impact(run.hit_area(c, r, h.power() * 3.2, {"kb": 9, "launch": 7.0, "st": {"burn": 4.0}}), true))
		"finish":
			var to := h.pos + dir * 5.0; var bs := -1.0; var best: Foe = null; var dd: float = s.dist; var j := -1; var kn := run.crowd.near(h.pos.x, h.pos.z, dd, run.buf)
			for q in kn: var i := run.buf[q]; var w := (2.0 if run.crowd.stun[i] > 0 or run.crowd.frz[i] > 0 else 0.0) + 1.0 - run.crowd.pos(i).distance_to(h.pos) / dd; if w > bs: bs = w; to = run.crowd.pos(i); j = i
			for f in run.foes: if not f.dead and f.pos.distance_to(h.pos) < dd: var w := 2.2 + (1.5 if f.stun > 0 or f.frz > 0 else 0.0) + 1.0 - f.hp / f.max_hp; if w > bs: bs = w; to = f.pos; best = f; j = -1
			var v := to - h.pos; var st := h.pos; h.pos = to - v.normalized() * (1.6 if best else 0.6); h.iframe = maxf(h.iframe, 0.5); h.yaw = atan2(v.x, v.z); fx.thrust(st, h.yaw, v.length(), 1.0, col, 0.3); var k0 := run.kills
			run.later(0.1, func():
				if best and not best.dead and not best.boss and not best.d.has("mini") and not best.d.has("beast") and best.hp < best.max_hp * s.exec: best.hurt(1e7)
				fx.ring(to, r, col, 0.4); fx.beam(to, 0.5, 9, col, 0.4); fx.burst(to, col, 20, 11); fx.add_shake(0.6); run.impact(run.hit_area(to, r, dmg, o.merged({"launch": 6.0, "exec": float(s.exec)})), true)
				if run.kills > k0 and k > 0: h.craft.ready(k, 0.25))
		"sleep":
			fx.ring(h.pos, r, col, 1.0); var c0 := h.pos; run.hit_area(c0, r, dmg * 0.1, o.merged({"quiet": true, "kb": 0, "st": o.st.merged({"stun": float(s.stun)}, true)}, true)); h.iframe = maxf(h.iframe, 0.4 + s.n * 0.15)
			for i in int(s.n): run.later(0.4 + i * 0.15, func():
				if h.dead: return
				var p := Vector3.INF; var fs := run.foes.filter(func(f): return not f.dead and f.pos.distance_to(c0) < r + 3); if fs.size() > 0 and i % 2 == 0: p = fs.pick_random().pos
				else: var kn := run.crowd.near(c0.x, c0.z, r, run.buf); if kn > 0: p = run.crowd.pos(run.buf[randi() % kn])
				if p == Vector3.INF: return
				var q := h.pos; h.pos = p + Vector3(0.8, 0, 0.4); var w := h.pos - q; h.yaw = atan2(w.x, w.z); fx.thrust(q, h.yaw, w.length(), 0.6, col, 0.25); fx.slash(p, randf() * TAU, 3.4, PI, col, 0.25); Sfx.play("crit", -4); run.hs = 0.03; run.hit_area(p, 3.4 * ar, dmg, o.merged({"kb": 4, "launch": 5.0}, true)); h.ac.act("atk2", 0.15))
		"tether", "leap", "dare", "critters", "fence", "muster", "ward", "counter", "store", "herd", "totem", "share", "doom", "plague", "swap", "jar", "door", "wall", "barrage", "circuit", "boomer", "trail", "bait", "tide", "echo", "double", "veil", "nail", "hang", "orbit", "ray": run.arts.cast(s, k, c, r, dmg, ar, col, dir, o)
		"buff": if s.has("fill"): h.res = h.st.res_cap; fx.ring(h.pos, 5, col, 0.5)
static func _live(s: Dictionary, k: int, dir: Vector3, z: Dictionary) -> Dictionary: ## ground that moves, mends, drags or ends badly
	z.k = k; z.dir = dir; z.tn = 0.3
	for q in ["roam", "walk", "mend", "aura", "suck", "end", "trail"]: if s.has(q): z[q] = s[q]
	return z
static func _reap(h: Hero, s: Dictionary, dmg: float, o: Dictionary, col: Color) -> void: ## everyone still turned falls together
	var run := h.run; var m := 0; var kin := o.merged({"proc": true, "quiet": true, "kb": 6})
	for i in run.crowd.n:
		if run.crowd.st[i] != 1 or run.crowd.poss[i] <= 0: continue
		var p := run.crowd.pos(i); m += 1; if m < 26: run.fx.beam(p, 0.4, 8, col, 0.4); run.hit_area(p, s.reap[0], h.power() * s.reap[1], kin)
		if run.crowd.st[i] == 1: run.crowd.hurt(i, 1e6, 0, 0, col, 5); if o.has("kill"): h.craft.slain(o, p)
	run.impact(m, true); Sfx.play("boom", 0)
