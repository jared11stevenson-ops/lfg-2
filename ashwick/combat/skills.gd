class_name Skills
## Every skill is data: "kind" picks one of these effects, the tree adds twists ("s1:burn") on top.
static func opts(h: Hero, s: Dictionary, k: int) -> Dictionary:
	var o := {"kb": s.get("kb", 3), "skill": k, "st": {}}
	for f in ["burn", "bleed", "freeze", "stun"]:
		if s.has(f): o.st[f] = float(s[f])
		if h.flag("s%d:%s" % [k, f]): o.st[f] = maxf(o.st.get(f, 0.0), {"burn": 4.0, "bleed": 5.0, "freeze": 2.2, "stun": 1.1}[f])
	if h.flag("s%d:heal" % k): o.heal = 0.004
	if s.has("mark"): o.mark = true
	return o
static func cast(h: Hero, s: Dictionary, k: int) -> void:
	_do(h, s, k)
	if h.flag("s%d:repeat" % k): h.run.later(0.55, func(): if not h.dead: _do(h, s, k))
static func _do(h: Hero, s: Dictionary, k: int) -> void:
	var run := h.run; var o := opts(h, s, k); var dmg: float = h.power() * s.get("mult", 1.0) * (1.0 + h.S("s%d_dmg" % k)); var ar: float = h.area() * (1.0 + h.S("s%d_area" % k)); var col := Color(s.col); var dir := h.target_dir(); var fx := run.fx; var r: float = s.get("r", 4.0) * ar
	h.yaw = atan2(dir.x, dir.z); h.act_t = 0.35; h.pend.clear(); h.ac.busy = 0; h.ac.act(s.anim, 0.55); Sfx.play(s.sfx, 1); fx.burst(h.pos + Vector3.UP, col, 10, 6); fx.glow(h.pos, 4, col, 0.4)
	var c := h.pos + dir * float(s.get("fwd", 0.0))
	if h.flag("s%d:pull" % k): run.crowd_pull(c, r + 5.0)
	if s.has("buff"): h.buffs.append({"s": s.buff, "t": float(s.bdur)})
	match s.kind:
		"dash":
			var sp := 26.0; h.dash = {"t": s.dist * ar / sp, "dir": dir, "spd": sp, "w": s.w * ar, "dmg": dmg * 0.6, "n": 0.0, "col": col, "o": o.merged({"launch": 6.0, "once": {}, "trample": true})}; h.iframe = maxf(h.iframe, s.dist * ar / sp)
		"nova":
			run.later(0.18, func(): fx.ring(c, r * 1.1, col, 0.5); fx.burst(c, col, 24, 11); fx.add_shake(0.5); run.impact(run.hit_area(c, r, dmg, o.merged({"launch": 5.0})), true))
		"arc":
			for i in int(s.n): run.later(0.12 + i * 0.26, func(): var y := h.yaw + (i % 2) * 0.5; fx.slash(h.pos, y, r, minf(PI, deg_to_rad(s.ang * 0.5)), col, 0.34); fx.ring(h.pos, r, col, 0.35); run.impact(run.hit_area(h.pos, r, dmg, o.merged({"yaw": y, "half": deg_to_rad(s.ang * 0.5), "launch": 6.0 if s.has("launch") else 0.0})), true))
		"spin": h.spin = {"t": s.dur, "n": 0.0, "tick": s.tick, "r": r, "mult": s.mult * (1.0 + h.S("s%d_dmg" % k)), "col": col, "o": o}; h.iframe = 0.5
		"shot": h.shoot({"n": s.n, "spread": s.spread, "spd": s.spd, "pierce": s.pierce, "r": s.r * ar, "life": s.life, "col": s.col}, dmg, o)
		"rain":
			for i in int(s.n):
				run.later(0.1 + s.over * i / s.n, func():
					var p = h.pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length(1) * s.spread * ar; var j := randi() % maxi(1, run.crowd.n)
					if randf() < 0.65 and run.crowd.st[j] == 1 and run.crowd.pos(j).distance_to(h.pos) < s.spread * ar: p = run.crowd.pos(j)
					elif randf() < 0.4 and run.foes.size() > 0: p = run.foes[randi() % run.foes.size()].pos
					fx.beam(p, 0.5 if not s.has("beam") else r * 0.4, 11, col, 0.4); fx.ring(p, r, col, 0.4); fx.burst(p, col, 7, 8); run.hit_area(p, r, dmg, o); Sfx.play("boom" if s.has("beam") else "hit1", -5))
			if s.has("beam"): fx.add_shake(1)
		"pool": run.zones.append({"p": c, "r": r, "t": float(s.dur), "tick": float(s.tick), "n": 0.0, "dmg": dmg, "o": o.merged({"quiet": true, "kb": 0}), "follow": s.has("follow"), "col": col, "beam": s.has("beam"), "weak": s.has("weak")}); if not s.has("follow"): fx.pool(c, r, col, s.dur)
		"summon": for i in int(s.n) + (1 if h.flag("sheep_boom") and s.who == "dog" else 0): run.allies.summon(s.who, s.dur, s.mult * (1.0 + h.S("s%d_dmg" % k)))
		"turret": run.allies.turret(h.pos + dir * 1.5, s, dmg, k)
		"trap": for i in int(s.n): var a = i * TAU / s.n; run.allies.trap(h.pos + dir * 3 + Vector3(cos(a), 0, sin(a)) * 2.6, s, dmg, o, r)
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
			for q in kn: if n > 0 and run.crowd.st[buf[q]] == 1 and (kn - q <= n or randf() < 0.6): run.crowd.poss[buf[q]] = dur; run.crowd.tgt[buf[q]] = -1; n -= 1; fx.burst(run.crowd.pos(buf[q]) + Vector3.UP, col, 2, 4)
			for f in run.foes: if f.pos.distance_to(h.pos) < r: if f.boss: f.hurt(dmg * 6 + h.power() * 6)
			for f in run.foes: if f.pos.distance_to(h.pos) < r and not f.boss: f.poss = dur * 0.7
		"wave":
			fx.ring(h.pos, r, col, 0.7); fx.add_shake(1); run.later(0.15, func(): run.impact(run.hit_area(h.pos, r, dmg, o.merged({"kb": s.kb, "st": o.st.merged({"stun": float(s.stun)})})), true))
		"riders": for i in 4: run.allies.rider(i, dir, s.w * ar, dmg, o, col)
		"buff": if s.has("fill"): h.res = h.st.res_cap; fx.ring(h.pos, 5, col, 0.5)
