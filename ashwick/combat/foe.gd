class_name Foe extends Node3D
## Elites and bosses: full models, data-driven telegraphed attacks and phases.
var run: Run; var d: Dictionary; var id := ""; var ac: Actor; var pos := Vector3.ZERO; var hp := 1.0; var max_hp := 1.0; var dmg := 1.0; var boss := false; var phase := 0; var dead := false; var yaw := 0.0
var cds: Array = []; var cur := {}; var tele := 0.0; var rec := 0.0; var aim := Vector3.FORWARD; var kb := Vector3.ZERO; var dash := 0.0; var dash_v := Vector3.ZERO; var stun := 0.0; var frz := 0.0; var burn := 0.0; var bleed := 0.0; var dot := 0.0; var mark := false; var poss := 0.0; var hitcd := 0.0; var intro := 0.0; var poise := 0.0; var trail := 0.0; var vuln := 1.0; var warded := false; var born := 0.0; var age_v := 1.0; var col := Color.RED
func _worn() -> bool: return d.has("beast") and hp < max_hp * 0.25 # a wild beast is never killed, only worn down
func setup(r: Run, i: String, p: Vector3, hpm: float, dm: float) -> Foe:
	run = r; born = r.time; id = i; boss = Db.t.bosses.has(i); d = Db.t.bosses[i] if boss else Db.t.enemies[i]; pos = p; max_hp = d.hp * hpm; hp = max_hp; dmg = d.dmg * dm; col = Color(d.col); ac = Actor.new(); add_child(ac); ac.setup(d.model, d.scale)
	if d.get("weapon", "") != "": ac.weapon(d.weapon)
	if d.has("tint"): ac.param("tint", Color(d.tint))
	if d.has("squat"): ac.model.scale.y *= d.squat
	_atks(); position = pos; if boss or d.has("mini"): intro = 1.5; ac.act("cast", 1.4); Sfx.play("roar", 3)
	else: Sfx.play("howl" if d.has("howl") else "growl", 0)
	return self
func _atks() -> void: cds = []; for a in atks(): cds.append(randf_range(0.6, 1.6) + (a.cd * 0.5 if a.kind == "summon" else 0.0))
func atks() -> Array: return d.phases[phase] if boss else (d.attacks2 if phase > 0 else d.attacks)
func tick(dt: float) -> void:
	if dead: return
	if has_meta("calm"): ac.tick(dt); var v := run.hero.pos - pos; yaw = lerp_angle(yaw, atan2(v.x, v.z), dt * 3); _place(); return
	if _worn(): run.co.calm(self); return
	ac.tick(dt); hitcd -= dt; poise = maxf(0, poise - dt * 20)
	if burn > 0: burn -= dt; hp -= dot * dt
	if bleed > 0: bleed -= dt; hp -= dot * dt
	if hp <= 0: die(); return
	if intro > 0: intro -= dt; _place(); return
	if d.has("ward"): _place(); return
	kb *= 1.0 - minf(1, 7 * dt); pos += kb * dt
	if stun > 0: stun -= dt; ac.move(false); _place(); return
	var slow := 0.5 if frz > 0 else 1.0; frz -= dt; poss -= dt; var target := run.hero.pos
	if poss > 0: var j := run.crowd._seek(0); if j >= 0: target = run.crowd.pos(j); if hitcd <= 0: hitcd = 0.5; run.hit_area(pos, 3.2, dmg * 2, {"kb": 6, "nofoe": self}); ac.act("atk1", 0.4)
	var to := target - pos; to.y = 0; var dist := to.length(); var dir := to / maxf(dist, 0.01)
	if dash > 0: # charging
		dash -= dt; pos += dash_v * dt; if trail > 0 and int(dash * 30) % 3 == 0: run.hazards.append({"p": pos, "r": 1.8, "t": 4.0, "dmg": dmg * 0.35, "cd": 0.0}); run.fx.pool(pos, 1.8, col, 4.0)
		if run.hero.pos.distance_to(pos) < cur.get("w", 2.0) + 1.0 and hitcd <= 0: hitcd = 0.6; run.hero.hurt(dmg * cur.get("dmg", 1.0), pos)
		if dash <= 0: cur = {}; rec = 0.5; ac.move(false)
		_place(); return
	if not cur.is_empty():
		tele -= dt; if tele <= 0: _fire()
		_place(); return
	for i in cds.size(): cds[i] -= dt * slow
	if rec > 0: rec -= dt; _place(); return
	yaw = lerp_angle(yaw, atan2(dir.x, dir.z), minf(1, dt * 6))
	for i in cds.size():
		var a: Dictionary = atks()[i]; var reach: float = a.get("r", 0.0) if a.kind in ["sweep", "slam"] else a.get("dist", 40.0)
		if cds[i] <= 0 and dist < reach + 0.4 and poss <= 0: cds[i] = a.cd * randf_range(0.9, 1.25); _begin(a, dir, dist); _place(); return
	var keep: float = d.get("keep", 2.2 if not boss else 3.0) if lift < 0.6 else 1.2; var sp: float = d.speed * slow
	if dist > keep: pos += dir * sp * dt; ac.move(true, sp / 4.0)
	elif d.has("keep") and lift < 0.6 and dist < keep - 2: pos -= dir * sp * 0.7 * dt; ac.move(true, 0.8)
	else: ac.move(false)
	_place()
var lift := 0.0
func _place() -> void: var c := run.forest.push(pos.x, pos.z, 0.8, true); pos = Vector3(c.x, 0, c.y); var up := run.forest.high(c.x, c.y); lift = move_toward(lift, up, get_process_delta_time() * (7.0 if up > lift else 13.0)); position = pos + Vector3.UP * lift; ac.rotation.y = yaw
func _begin(a: Dictionary, dir: Vector3, dist: float) -> void:
	cur = a; tele = a.tele; aim = dir; yaw = atan2(dir.x, dir.z); var c := Color(1, 0.12, 0.06).lerp(col, 0.25); ac.moving = false
	match a.kind:
		"sweep": run.fx.tele_cone(pos, yaw, a.r, deg_to_rad(a.ang * 0.5), tele, c); ac.act(["atk1", "atk2", "heavy"][randi() % 3], tele + 0.35)
		"slam": run.fx.tele_circle(pos, a.r, tele, c); ac.act("atk3", tele + 0.4)
		"charge": run.fx.tele_line(pos, dir, a.dist, a.w, tele, c); ac.act("cast", tele)
		"ring": run.fx.tele_circle(pos, 2.5, tele, c); ac.act("cast", tele + 0.3)
		"teleport": aim = run.hero.pos + run.hero.vel * 0.25; run.fx.burst(pos + Vector3.UP, col, 14, 6); run.fx.tele_circle(aim, a.r, tele, c); ac.param("dissolve", 0.7)
		"pools": a = a.duplicate(); a.at = []; for i in int(a.n): var p := run.hero.pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (1.0 if i == 0 else 7.0); a.at.append(p); run.fx.tele_circle(p, a.r, tele, c)
		_: ac.act("cast", tele + 0.25)
	if a.kind == "pools": cur = a; ac.act("cast", tele + 0.25)
	if boss: Sfx.play("swing%d" % (randi() % 2), 2)
func _fire() -> void:
	var a := cur; var h := run.hero; cur = {}; rec = 0.35 if boss or d.has("mini") else 0.7; var m: float = dmg * a.dmg
	match a.kind:
		"sweep": run.allies.struck(pos + aim * a.r * 0.5, a.r * 0.7, m); run.fx.slash(pos, yaw, a.r, deg_to_rad(a.ang * 0.5), col, 0.3); var v := h.pos - pos; if v.length() < a.r + 0.4 and absf(angle_difference(atan2(v.x, v.z), yaw)) < deg_to_rad(a.ang * 0.5): h.hurt(m, pos)
		"slam", "teleport":
			if a.kind == "teleport": pos = aim; ac.param("dissolve", 0.0); ac.act("atk3", 0.5)
			run.fx.ring(pos, a.r * 1.25, col); run.fx.burst(pos, col, 22, 10); run.fx.add_shake(0.6); Sfx.play("boom"); if h.pos.distance_to(pos) < a.r + 0.3: h.hurt(m, pos)
			run.allies.struck(pos, a.r, m)
		"charge": cur = a; dash = a.dist / 19.0; dash_v = aim * 19.0; trail = a.get("trail", 0); ac.busy = 0; ac.moving = false; ac.move(true, 1.6); Sfx.play("hoof", 4)
		"volley":
			var k: int = int(a.n); for i in k: var an := yaw + deg_to_rad(a.spread) * ((i + 0.5) / k - 0.5); run.enemy_shot(pos + Vector3(0, 1.2, 0) + Vector3(sin(an), 0, cos(an)), Vector3(sin(an), 0, cos(an)), a.spd, m, col)
			Sfx.play("fire", -4)
		"ring": for i in int(a.get("rings", 1)): run.waves.append({"p": pos, "r": -i * 4.5, "max": a.r, "spd": 9.5, "dmg": m, "col": col, "hit": false, "enemy": true})
		"pools": for p in a.at: run.hazards.append({"p": p, "r": a.r, "t": a.dur, "dmg": m, "cd": 0.0}); run.fx.pool(p, a.r, col, a.dur); run.fx.burst(p, col, 6, 5)
		"summon": for i in int(a.n): var an = i * TAU / a.n; run.crowd.spawn(a.who, pos.x + cos(an) * 4, pos.z + sin(an) * 4); run.fx.burst(pos + Vector3(cos(an) * 4, 0.5, sin(an) * 4), col, 2)
func hurt(v: float, k := Vector3.ZERO, c := Color(1, 0.9, 0.7)) -> void:
	if dead or intro > 0 or has_meta("calm"): return
	age_v = 1.0 + maxf(0, run.time - born - 70.0) * 0.012 if boss else 1.0 # a long fight wears a lord down, so no fight drags
	v *= vuln * age_v * (0.12 if warded else 1.0)
	if d.has("front") and stun <= 0 and rec <= 0 and cur.is_empty(): # shielded from the front: get behind, or strike as it recovers
		var hv := run.hero.pos - pos; if absf(angle_difference(atan2(hv.x, hv.z), yaw)) < 1.1: v *= 0.3; k *= 0.2; c = Color(0.5, 0.6, 0.8); if randf() < 0.3: Sfx.play("crit", -10)
	hp -= v; ac.hit_flash(c); kb += k * (0.05 if boss or d.has("mini") else 0.35); poise += v / max_hp * 100
	if poise > (14 if boss or d.has("mini") else 22) and cur.is_empty() and dash <= 0: poise = 0; ac.act("hit", 0.3); rec = 0.3
	if _worn(): run.co.calm(self); return
	if has_meta("yield") and hp <= max_hp * 0.12: hp = maxf(hp, 1.0); run.qu.yielded(self); return
	if hp <= 0: die(); return
	if boss and phase < 2 and hp < max_hp * [0.66, 0.33][phase]:
		phase += 1; cur = {}; dash = 0; ac.param("dissolve", 0.0); _atks(); intro = 0.75; ac.act("cast", 0.7); Sfx.play("roar", 4); run.fx.ring(pos, 16, col, 0.8); run.fx.add_shake(1); run.voice(self, phase); if run.hero.pos.distance_to(pos) < 6: run.hero.kb = (run.hero.pos - pos).normalized() * 16
	if d.has("mini") and phase == 0 and hp < max_hp * 0.5: phase = 1; cur = {}; dash = 0; ac.param("dissolve", 0.0); _atks(); intro = 0.7; ac.act("cast", 0.6); Sfx.play("roar", 2); run.fx.ring(pos, 9, col, 0.6); run.say("%s is furious" % d.name)
func status(k: String, dur: float, dps := 0.0) -> void:
	match k:
		"burn": burn = maxf(burn, dur); dot = maxf(dot, dps)
		"bleed": bleed = maxf(bleed, dur); dot = maxf(dot, dps)
		"freeze": frz = maxf(frz, dur)
		"stun": stun = maxf(stun, dur * (0.15 if boss else 0.6)); if not boss: cur = {}
func die() -> void:
	if dead: return
	dead = true; ac.param("dissolve", 0.0); ac.act("death", 1.3); ac.busy = 99; Sfx.play("roar" if boss else "die", 2); run.fx.burst(pos + Vector3.UP, col, 40 if boss else 18, 11, 0.8); run.on_foe_dead(self)
	var tw := create_tween(); tw.tween_interval(1.4); tw.tween_method(func(v): ac.param("dissolve", v), 0.0, 1.0, 1.0); tw.tween_callback(queue_free)
