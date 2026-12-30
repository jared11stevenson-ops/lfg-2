class_name Hero extends Node3D
## The player: movement, combo combat, class resources and mechanics.
var run: Run; var ac: Actor; var c: Dictionary; var st: Dictionary; var mech := ""; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var yaw := 0.0; var kb := Vector3.ZERO; var mounted := false
var hp := 100.0; var res := 0.0; var ult := 0.0; var shield := 0.0; var cds := [0.0, 0.0, 0.0]; var combo := 0; var combo_t := 0.0; var act_t := 0.0; var held := 0.0; var heavy_done := false; var queued := false; var dodge_t := 0.0; var dodge_cd := 0.0; var iframe := 0.0; var fod_if := 0.0
var buffs: Array = []; var spin := {}; var pend: Array = []; var last_kill := 9.0; var kills := 0; var still := 0.0; var dash := {}; var dead := false; var lock: Foe = null; var used_wind := false; var tr_t := 0.0; var step_t := 0.0; var weapon: Dictionary; var lamp: OmniLight3D
var trial := 0.0; var trial_cd := 0.0; var trial_n := 0.0; var on_seal := false; var seals := 0.0
var toll := 0; var nail := 0.0; var trail := 0.0
var chain := 0; var pd := 0.0; var focus := 0.0
var in_move := Vector2.ZERO; var in_atk := false
func setup(r: Run, p: Vector3) -> Hero:
	run = r; c = Game.cls(); st = Game.stats(); mech = c.mech; pos = p; mounted = mech == "charge"; hp = st.max_hp; weapon = Db.t.weapons[Game.hero().equip.weapon.base]; ac = Actor.new(); add_child(ac); ac.setup(c.model, 1.12 if not mounted else 1.05); ac.weapon(Game.hero().equip.weapon.base); Boons.dress(ac)
	lamp = OmniLight3D.new(); lamp.light_color = Color("ffc890"); lamp.omni_range = 13; lamp.light_energy = 1.7; lamp.position = Vector3(0, 3, 0.6); add_child(lamp); res = 100.0 if mech == "faith" else 0.0; craft = Craft.new().setup(self); return self
func flag(f: String) -> bool: return st.flags.has(f) or run.omens.flags.has(f)
func S(k: String) -> float:
	var v: float = st.get(k, 0.0)
	for b in buffs: v += b.s.get(k, 0.0)
	if craft: v += craft.aura.get(k, 0.0)
	return v
func rp() -> float: return res / maxf(st.res_cap, 1) * st.res_cap / 100.0 * (1.0 + st.get("res_power", 0.0))
func power() -> float: ## current damage of a 1.0x hit
	var m: float = 1.0 + S("dmg") - st.get("dmg", 0.0)
	match mech:
		"vow": m += rp() * (0.9 if flag("vow_rage") else 0.6)
		"flock": m += 0.05 * run.allies.count()
		"charge": m += rp() * 0.35
		"patience": m += (1.0 - hp / st.max_hp) * (1.0 if flag("defiant") else 0.6) * (1.0 + st.get("res_power", 0.0)) + rp() * 0.15 + (0.5 if trial > 0 else 0.0)
		"wisdom": m += 0.07 * run.allies.count("bound") + (0.3 if on_seal and flag("temple") else 0.0)
		"still": m += rp() * 0.3
	if flag("low_rage") and hp < st.max_hp * 0.4: m += 0.4
	if flag("still") and still > 1: m += 0.25
	if flag("crowd_power"): m += minf(0.4, run.near_n * 0.01)
	if focus > 0: m += 0.4
	return st.power * m * run.omens.dmg_mul()
func area() -> float: return 1.0 + S("area") + (rp() * 0.35 if mech == "fervor" else 0.0)
func reach() -> float: return 1.0 + S("reach") + (rp() * 0.3 if mech == "vigil" else 0.0)
func crit() -> float: return S("crit") + (rp() * 0.25 if mech == "vigil" else (rp() * 0.18 if mech == "still" else 0.0))
func gain(v: float) -> void:
	var was := res; res = clampf(res + v * (1.0 + st.get("res_gain", 0.0) if v > 0 else 1.0), 0, st.res_cap)
	if flag("full_burst") and was < st.res_cap and res >= st.res_cap: run.fx.ring(pos, 8, Color(c.res.col), 0.6); run.hit_area(pos, 8, power() * 3, {"kb": 10}); Sfx.play("boom"); if mech != "vigil": res *= 0.5
func target_dir() -> Vector3: ## auto-aim: locked boss, else nearest enemy, biased toward the stick
	if lock and not lock.dead: return (lock.pos - pos).normalized()
	var mv := Vector3(in_move.x, 0, in_move.y); var bias := pos + mv * 2.5; var best := 90.0 * reach(); var o := Vector3.ZERO; var buf := run.buf; var k := run.crowd.near(bias.x, bias.z, 8.0, buf)
	for q in k: var p := run.crowd.pos(buf[q]); var e := p.distance_squared_to(bias); if run.crowd.poss[buf[q]] <= 0 and e < best: best = e; o = p - pos
	for f in run.foes: var e: float = f.pos.distance_squared_to(bias) * 0.6; if not f.dead and e < best: best = e; o = f.pos - pos
	o.y = 0; if o.length() > 0.1: return o.normalized()
	return mv.normalized() if mv.length() > 0.1 else Vector3(sin(yaw), 0, cos(yaw))
func tick(d: float) -> void:
	ac.tick(d); if dead: return
	for i in 3: cds[i] = maxf(0, cds[i] - d)
	dodge_cd -= d; iframe -= d; pd -= d; focus -= d; fod_if -= d; combo_t -= d; last_kill += d; act_t -= d; shield = maxf(0, shield - d * 2)
	for i in range(buffs.size() - 1, -1, -1): buffs[i].t -= d; if buffs[i].t <= 0: buffs.remove_at(i)
	hp = minf(st.max_hp, hp + S("regen") * d)
	_mechanic(d); Boons.tick(self, d); craft.tick(d)
	for i in range(pend.size() - 1, -1, -1): pend[i].t -= d; if pend[i].t <= 0: var q: Callable = pend[i].f; pend.remove_at(i); q.call()
	if not spin.is_empty(): spin.t -= d; spin.n -= d; if spin.n <= 0: spin.n = spin.tick; spin.age = spin.get("age", 0.0) + spin.tick; var sr: float = spin.r * (1.0 + spin.grow * minf(1.0, spin.age / spin.dur)); run.fx.slash(pos, randf() * TAU, sr, PI, spin.col, 0.22); run.hit_area(pos, sr, power() * spin.mult, spin.o); Sfx.play("swing0", 0)
	if spin.get("t", 1.0) <= 0: spin = {}
	# attack input: tap = combo, hold = heavy, keep holding = keep fighting
	if in_atk:
		held += d
		if held > 0.38 and not heavy_done and act_t <= 0.05 and spin.is_empty(): heavy_done = true; _charge()
	else: held = 0; heavy_done = false
	if spin.is_empty() and dash.is_empty() and act_t <= 0 and dodge_t <= 0 and (queued or (in_atk and heavy_done)): queued = false; fin = combo == weapon.combo.size() - 1; _swing(weapon.combo[combo], false); combo = (combo + 1) % weapon.combo.size(); combo_t = 1.1; chain += 1; if combo == 0 and in_atk: heavy_done = false; held = 0.2
	if combo_t <= 0: combo = 0; chain = 0
	# movement
	var mv := Vector3(in_move.x, 0, in_move.y); var sp: float = st.move * (1.0 + S("speed") - st.get("speed", 0.0)) * (1.0 + (rp() * 0.25 if mech == "charge" else (rp() * 0.1 if mech == "still" else 0.0))) * (1.32 if run.co.riding else 1.0)
	if act_t > 0 and spin.is_empty(): sp *= 0.55 if not mounted else 0.85
	if dodge_t > 0: dodge_t -= d; vel = Vector3(sin(yaw), 0, cos(yaw)) * 15.0
	elif not dash.is_empty(): _dash(d)
	else: vel = vel.lerp(mv * sp, minf(1, d * 14)); if mv.length() > 0.15 and act_t <= 0: yaw = lerp_angle(yaw, atan2(mv.x, mv.z), minf(1, d * 13))
	kb *= 1.0 - minf(1, d * 8); pos += (vel + kb) * d; var q := run.forest.push(pos.x, pos.z, 0.45); pos = Vector3(q.x, 0, q.y); run.bound(self)
	var moving := vel.length() > 0.8; still = 0.0 if moving else still + d
	if spin.is_empty(): ac.move(moving, vel.length() / 5.6)
	elif not ac.up.current_animation == "ult": ac.act("ult", 0.45)
	if moving: step_t -= d * vel.length(); if step_t <= 0: step_t = 5.0; if mounted: Sfx.play("hoof", -10)
	if moving: foot_t -= d * vel.length(); if foot_t <= 0: foot_t = 1.15; _foot()
	position = pos; if run.forest is Forest: position.y = run.forest.lie(pos.x, pos.z)
	ac.rotation.y = yaw; RenderingServer.global_shader_parameter_set("player_pos", pos)
	if mech == "vow": var hb := maxi(ac.skel.find_bone("hair"), ac.skel.find_bone("hair1")); if hb >= 0: ac.skel.set_bone_pose_scale(hb, Vector3.ONE * (1.0 + 0.45 * res / st.res_cap))
var foot_t := 0.0; var foot_s := 1.0; var craft: Craft; var fin := false
func _foot() -> void: ## prints in the mud, dust in the dry, rings in the water
	foot_s = -foot_s; var p := pos + Vector3(cos(yaw), 0, -sin(yaw)) * 0.17 * foot_s; var m := run.forest.at(pos.x, pos.z)
	if m.g > 0.45: run.fx.scar(p, 1.0, Color(0.7, 0.8, 0.95), 4, 0.8); return
	run.fx.scar(p, 0.24, Color(0.01, 0.01, 0.012), 3, 9.0, yaw); if run.forest.air.wetness < 0.3: run.fx.scar(p, 0.75, Color(0.36, 0.32, 0.27), 2, 0.7)
func _mechanic(d: float) -> void:
	match mech:
		"vow":
			if last_kill > 4 and not flag("vow_rage"): gain(-9 * d)
		"flock":
			if res >= 25 and run.allies.count("sheep") < 6: res -= 25; run.allies.summon("sheep", 14, 0.6)
			if flag("flock_heal"): hp = minf(st.max_hp, hp + run.allies.count() * 1.2 * d)
		"verdict": res = minf(st.res_cap, run.marked)
		"fervor": gain(-2.0 * d)
		"faith": gain(5.0 * d)
		"wisdom":
			gain(3.5 * d); on_seal = run.zones.any(func(z): return z.get("seal", false) and z.p.distance_to(pos) < z.r)
			if on_seal and flag("temple"): hp = minf(st.max_hp, hp + st.max_hp * 0.02 * d)
		"still": gain(9.0 * d)
		"patience":
			trial_cd -= d; if trial > 0: _trial(d)
			elif last_kill > 5: gain(-4 * d)
		"vigil": gain(30 * d if vel.length() < 1 else (10 * d if flag("moving_vigil") else -11 * d))
		"charge":
			gain(17 * d if vel.length() > 3 else -22 * d); tr_t -= d
			if tr_t <= 0 and vel.length() > 3 and res > 15: tr_t = 0.2; var big = flag("trample_plus") and res >= st.res_cap - 1; var k := run.hit_area(pos + vel.normalized() * 0.8, 2.0 if not big else 3.6, power() * 0.55 * rp() * (1 + S("s1_dmg")), {"kb": 6, "quiet": true, "trample": true}); if k > 0: Sfx.play("hoof", 2); if big: run.fx.ring(pos, 3.6, Color(c.res.col), 0.3)
func on_kill(p: Vector3) -> void:
	kills += 1; last_kill = 0; ult = minf(100, ult + 0.62 * (1 + S("ult_gain"))); run.omens.on_kill(); craft.fire("kill", p)
	match mech:
		"vow": gain(2.0); if flag("vow_armor") and kills % 10 == 0: hp = minf(st.max_hp, hp + st.max_hp * (0.04 if run.grit == null else 0.02))
		"flock": gain(3.0)
		"faith": gain(0.8)
		"wisdom": gain(1.4)
		"still": gain(1.2)
		"patience": gain(1.1); trial_n += 1
	if randf() < S("shield_kill"): shield = minf(st.max_hp * 0.4, shield + st.max_hp * 0.08)
	if randf() < S("nova_kill"): run.later(0.08, func(): run.fx.ring(p, 3.4, Color(0.7, 0.85, 1)); run.hit_area(p, 3.4, power() * 1.2, {"kb": 5, "proc": true}))
const TRIAL_N := 10.0
func _trial(d: float) -> void: ## the killing blow has landed and he is still standing. Slay enough and it is all given back
	trial -= d; hp = maxf(1, hp); if int(trial * 5) != int((trial + d) * 5): run.fx.burst(pos + Vector3.UP, Color(0.7, 0.85, 1), 5, 6); run.fx.glow(pos, 5, Color(0.6, 0.8, 1), 0.3)
	if trial_n >= TRIAL_N or run.crowd.alive + run.foes.size() == 0: restored()
	elif trial <= 0: trial = 0; iframe = 0; hurt(1e9, pos)
func restored() -> void:
	trial = 0; hp = st.max_hp; res = st.res_cap; iframe = 1.2; if flag("blameless"): shield = maxf(shield, st.max_hp * 0.5)
	run.fx.ring(pos, 9, Color(1, 0.85, 0.5), 0.8); run.fx.beam(pos, 1.6, 12, Color(1, 0.85, 0.5), 1.0); run.hit_area(pos, 9, power() * 3, {"kb": 13, "launch": 7.0, "proc": true}); run.say("Restored"); Sfx.play("holy", 2); Game.buzz(120, 0.9)
func _swing(a: Dictionary, heavy: bool) -> void:
	var dir := target_dir(); yaw = atan2(dir.x, dir.z); var t: float = a.t / (1.0 + S("aspd")); act_t = t; ac.busy = 0; ac.moving = vel.length() > 0.8; ac.act(a.anim, t); var col := Color(c.res.col).lightened(0.12)
	if a.has("hop"): kb -= dir * a.hop
	var last := fin and not heavy; if not heavy: craft.fire("swing")
	run.arts.swung(a, heavy)
	if a.has("shot"): pend.append({"t": t * 0.3, "f": func(): shoot(a.shot, power() * a.mult, {"kb": a.kb, "basic": true}); Boons.blow(self, heavy, 1); _struck(1, last, heavy); if heavy: run.fx.add_shake(0.25)}); return
	kb += dir * (3.0 if not heavy else 4.5) * (0.4 if mounted else 1.0); Sfx.play("swing%d" % (randi() % 2), -3)
	pend.append({"t": t * 0.38, "f": func():
		if a.has("line"): _struck(_thrust(a, heavy), last, heavy); return
		var r: float = a.r * reach(); var half := minf(PI, deg_to_rad(a.ang * 0.5) * (1.0 + S("arc"))); run.fx.slash(pos, yaw, r, half, col, 0.3 if heavy else 0.24); if a.has("pull"): run.crowd_pull(pos, r + 4.0)
		var k := run.hit_area(pos, r, power() * a.mult, {"kb": a.kb, "launch": (12.0 if a.has("high") else 7.0) if a.has("launch") else 0.0, "yaw": yaw, "half": half, "basic": true}); run.impact(k, heavy or a.has("launch")); Boons.blow(self, heavy or a.has("quake"), k); _struck(k, last, heavy)
		if a.has("quake"): var qp := pos + Vector3(sin(yaw), 0, cos(yaw)) * r * 0.55; run.fx.ring(qp, r * 1.15, col, 0.45); run.fx.burst(qp, Color(0.6, 0.5, 0.4), 16, 9, 0.5); run.fx.add_shake(0.45); Sfx.play("boom", -7)
		if a.has("launch") or a.has("quake"): run.omens.on_finish(pos)
		if heavy: run.fx.ring(pos + Vector3(sin(yaw), 0, cos(yaw)) * r * 0.4, r * 0.8, col, 0.35)
		if a.has("launch") and flag("echo_finish"): run.fx.ring(pos, r * 1.6, col, 0.4); run.hit_area(pos, r * 1.6, power() * 0.9, {"kb": 8, "proc": true})})
func _struck(k: int, last: bool, heavy: bool) -> void: ## what the stance makes of a blow
	if k > 0: run.arts.landed(); if heavy: run.arts.landed()
	if heavy: craft.fire("heavy"); return
	if k > 0: craft.fire("hit")
	if last: craft.fire("finish")
func _thrust(a: Dictionary, heavy: bool) -> int: ## narrow and long: rewards lining them up
	var l: float = a.r * reach(); var w: float = a.line * (1.0 + S("arc")); var d := Vector3(sin(yaw), 0, cos(yaw)); var once := {}; var k := 0; var j := 0.6
	run.fx.thrust(pos, yaw, l, w * 1.1, Color(c.res.col).lightened(0.2), 0.24)
	while j < l: k += run.hit_area(pos + d * j, w, power() * a.mult, {"kb": a.kb, "launch": 7.0 if a.has("launch") else 0.0, "basic": true, "once": once}); j += w * 1.2
	run.impact(k, heavy or a.has("launch")); Boons.blow(self, heavy, k); if a.has("launch"): run.omens.on_finish(pos + d * l * 0.6)
	return k
func _charge() -> void: ## hold after 1, 2, 3 or more hits: four different answers to a crowd
	var hv: Dictionary = weapon.heavy; var m: float = hv.mult; var n := chain; chain = 0; combo = 0
	if craft.style.has("heavy"): # a stance has its own answer, and a longer combo makes it hit harder
		var dir := target_dir(); yaw = atan2(dir.x, dir.z); act_t = 0.6; ac.busy = 0; ac.act("cast" if hv.has("shot") else "heavy", 0.6); var f := 0.8 + 0.14 * mini(n, 4); Sfx.play("whoosh", 1)
		for q: Dictionary in craft.style.heavy: run.later(0.2 + float(q.t), func(): if not dead: Skills.sub(self, q.merged({"mult": q.get("mult", 1.0) * f, "launch": 6.0}, true), 0))
		run.later(0.24, func(): if not dead: Boons.blow(self, true, 1); craft.fire("heavy"))
		return
	if hv.has("shot"):
		var s: Dictionary = hv.shot
		match clampi(n, 0, 4):
			0, 1: _swing(hv, true)
			2: _swing({"t": 0.55, "anim": "shoot", "mult": m * 0.9, "kb": 6, "shot": s.merged({"n": 14, "spread": 335, "pierce": 1}, true)}, true)
			3: _swing({"t": 0.6, "anim": "shoot", "mult": m * 1.9, "kb": 12, "hop": 9.0, "shot": s.merged({"n": 1, "spread": 0, "pierce": 24, "r": 1.6, "spd": 38}, true)}, true)
			4: _swing({"t": 0.7, "anim": "shoot", "mult": m * 0.8, "kb": 7, "shot": s.merged({"n": int(s.n) + 9, "spread": 110, "pierce": 3}, true)}, true)
		return
	match clampi(n, 0, 4):
		0, 1: _swing(hv, true)
		2: _swing({"t": 0.55, "r": 4.6, "ang": 200, "mult": m * 0.8, "kb": 2, "anim": "upper", "launch": 1, "high": 1}, true)
		3: _swing({"t": 0.6, "r": 5.6, "ang": 360, "mult": m * 0.95, "kb": 1, "anim": "spin", "pull": 1}, true)
		4: _swing({"t": 0.75, "r": 6.0, "ang": 360, "mult": m * 1.35, "kb": 14, "anim": "smash", "launch": 1, "quake": 1}, true)
func perfect() -> void: ## dodged a real attack at the last moment
	pd = 0; focus = 3.0; ult = minf(100, ult + 8); dodge_cd = 0; run.slow = maxf(run.slow, 0.45); run.fx.ring(pos, 5, Color(0.75, 0.9, 1), 0.5); run.hud.toast("Perfect dodge", Color("bfe0ff")); Sfx.play("perfect", 0); Game.buzz(40, 0.7); craft.fire("perfect")
func shoot(s: Dictionary, dmg: float, o: Dictionary) -> void:
	var n: int = int(s.n) + int(S("extra_proj")) + (1 if flag("moving_vigil") else 0); var sp: float = maxf(s.spread, 9.0 * (n - 1)); Sfx.play("arrow", -4)
	for i in n: var a := yaw + deg_to_rad(sp) * ((i + 0.5) / n - 0.5); run.shots.append({"end": s.get("end"), "k": s.get("k", 0), "p": s.get("at", pos) + Vector3(sin(a), 1.0, cos(a)), "v": Vector3(sin(a), 0, cos(a)) * s.spd, "r": s.r * (1.0 + S("area") * 0.5), "life": s.life * reach(), "dmg": dmg, "pierce": int(s.pierce), "hit": {}, "o": o, "col": Color(s.get("col", "ffffff"))})
func _dash(d: float) -> void:
	dash.t -= d; vel = dash.dir * dash.spd; dash.n -= d; if dash.n <= 0: dash.n = 0.05; run.hit_area(pos + dash.dir, dash.w, dash.dmg, dash.o); run.fx.burst(pos, dash.col, 3, 5); if dash.trail and pos.distance_to(dash.get("tp", Vector3.INF)) > 2.2: dash.tp = pos; Skills.sub(self, dash.trail, dash.k)
	if dash.t <= 0: run.impact(6, true); dash = {}
func dodge() -> void:
	if dodge_cd > 0 or dead: return
	dodge_cd = 1.1 / (1.0 + S("dodge_cd")); dodge_t = 0.26; iframe = 0.36; pd = 0.3; chain = 0; act_t = 0; pend.clear(); queued = false; if in_move.length() > 0.1: yaw = atan2(in_move.x, in_move.y)
	ac.busy = 0; ac.moving = false; ac.act("dodge", 0.32); Sfx.play("dodge"); Boons.dodged(self); craft.fire("dodge"); if flag("dodge_nova"): run.fx.ring(pos, 4.5, Color(c.res.col)); run.hit_area(pos, 4.5, power() * 0.8, {"kb": 9, "proc": true})
func skill(i: int) -> bool:
	if dead: return false
	var s: Dictionary = craft.sk[i]; var k: int = craft.kit[i]; var mid: int = craft.part.get(k, 0); var art := run.arts
	if i < 3 and (cds[i] > 0 or (mid == 0 and res < s.cost and not art.echo.get("free", false))): return false
	if i == 3 and ult < 100: return false
	if i < 3:
		cds[i] = s.cd * (1.0 - minf(0.5, S("cdr"))) * (1.0 - minf(0.5, S("s%d_cd" % k))) * (0.5 if art.echo.get("half", false) and s.kind != "echo" else 1.0); res -= s.cost if mid == 0 and not art.echo.get("free", false) else 0.0; if s.has("charges"): craft.again[i] = not craft.again[i]; if craft.again[i]: cds[i] = 0.3
	else: ult = 25.0 if flag("ult_refund") else 0.0; run.fx.add_shake(0.9); run.flash = 0.28; Game.buzz(120, 1.0); run.slow = 0.35; run.cine = 1.0; iframe = maxf(iframe, 0.8); Sfx.play("bell", -6)
	if i == 3: run.say(s.name)
	if s.has("stages"): # said in parts: each tap is the next one
		var P: Array = s.stages; var q: Dictionary = P[mid].duplicate(true); if q.has("r"): q.r *= s.r
		for w in ["name", "anim", "sfx", "col", "desc"]: if not q.has(w): q[w] = s[w]
		for w in ["verse", "verse2"]: if s.has(w): q["and"] = q.get("and", []) + [s[w]]
		craft.part[k] = (mid + 1) % P.size(); if craft.part[k] > 0: cds[i] = 0.45
		s = q; s.mult = s.get("mult", 1.0)
	Skills.cast(self, s, k); craft.fire("skill"); craft.fire("s%d" % k); art.said(s, k); if i < 3 and flag("skill_echo") and randf() < 0.35 and not s.kind in ["echo", "double", "veil", "leap", "circuit", "swap"]: run.later(0.45, func(): Skills.cast(self, s, k))
	return true
func hurt(v: float, from: Vector3, fodder := false) -> void:
	if pd > 0 and not fodder and not dead: perfect(); return
	if dead or iframe > 0 or (fodder and fod_if > 0) or not spin.is_empty() and fodder or trial > 0 and v < 1e8: return
	if v < 1e8 and run.arts.absorb(v): return
	if fodder and run.grit: v = maxf(v, st.max_hp * run.grit.nip)
	v *= 1.0 + run.omens.foe_dmg; run.omens.on_hurt()
	if fodder: fod_if = lerpf(0.4, 0.22, clampf((run.lvl - 1) / 11.0, 0, 1)) if run.grit else 0.22 # being swarmed kills more slowly on the early nights
	else: iframe = 0.3
	var arm: float = st.armor_t + S("armor") - st.get("armor", 0.0) + (rp() * 40 if flag("vow_armor") else 0.0) + (25 if flag("still") and still > 1 else 0); v *= 100.0 / (100.0 + arm * 1.6) * (1.2 if flag("vow_rage") else 1.0) * (0.6 if not dash.is_empty() else 1.0)
	if shield > 0: var q := minf(shield, v); shield -= q; v -= q
	if run.co.riding: run.co.ba.hp -= v * 0.7; v *= 0.6
	if mech == "patience": gain(v / st.max_hp * 150)
	elif mech == "still" and not flag("kenite"): res = maxf(0, res - (4 if fodder else 25))
	hp -= v; run.hud_hurt = 1.0; Game.buzz(35, 0.8); ac.hit_flash(Color(1, 0.2, 0.15)); Sfx.play("hurt", -3); Boons.struck(self); craft.fire("struck"); if not fodder: craft.fire("hurt")
	if S("thorns") > 0: run.hit_area(pos, 3, v * S("thorns") * 3, {"kb": 3, "proc": true})
	if not fodder: kb += (pos - from).normalized() * 9; run.fx.add_shake(0.5); if act_t <= 0: ac.act("hit", 0.25)
	if hp <= 0 and S("undying") > 0: hp = 1.0
	if hp <= 0:
		if mech == "patience" and trial_cd <= 0: trial = 6.0; trial_n = 0; trial_cd = 45.0 if flag("blameless") else 90.0; hp = 1; run.say("The Trial"); run.slow = 0.5; run.fx.ring(pos, 7, Color(0.6, 0.8, 1), 0.7); run.hit_area(pos, 5, power(), {"kb": 9, "proc": true}); Sfx.play("bell", 2); return
		if flag("second_wind") and not used_wind: used_wind = true; hp = st.max_hp * 0.4; iframe = 2.0; run.fx.ring(pos, 10, Color(c.res.col), 0.8); run.hit_area(pos, 10, power() * 3, {"kb": 14}); run.say("Not yet."); return
		dead = true; hp = 0; ac.act("death", 1.2); ac.busy = 99; run.on_death()
