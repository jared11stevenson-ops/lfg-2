class_name AiBrain
extends RefCounted
## Plays by the same inputs a person has. Skill changes reaction time and choices, never the rules.
var skill := .5; var me := 1; var rng := RandomNumberGenerator.new()
var seen := -1; var plan := ""; var plan_dir := 0; var cool := 40; var held := -1; var feint := false; var strafe := 1.0; var strafe_t := 0; var mood := 0; var mood_t := 0; var stance_cd := 0; var stance := 0
## What this keeper cannot help doing. Shown on the stakes screen, and meant to be punished. See Data.HABITS.
var h := {}; var dodge_mt := -1
func hb(k: String, d := 0.0) -> float: return float(h.get(k, d))

func _init(who := 1, sk := .5, sd := 7) -> void: me = who; skill = sk; rng.seed = sd

func think(sim: FightSim) -> FightSim.Cmd:
	var c := FightSim.Cmd.new(); var q := sim.f[me]; var o := sim.f[1 - me]; var S := FightSim.St; if sim.over: return c
	var to := o.pos - q.pos; var d := to.length(); var dir := to / maxf(d, .01); var inc := sim.threat(me); cool -= 1; stance_cd -= 1; strafe_t -= 1; mood_t -= 1
	if strafe_t <= 0: strafe_t = rng.randi_range(40, 130); strafe = [-1.0, 1.0, .0][rng.randi() % 3] if rng.randf() < .2 else (1.0 if rng.randf() < .5 else -1.0)
	if mood_t <= 0: mood_t = rng.randi_range(240, 520); mood = 1 if sim.swarm_on and q.gauge < 85 and rng.randf() < hb("swarm") + (.30 if sim.cap[1 - me] < 0 else .30 + .3 * skill) else 0
	if q.gauge >= 100 and d < 3.6 and q.st == S.FREE and o.st not in [S.DODGE] and rng.randf() < .02 + .05 * skill: c.press = FightSim.FRENZY; return c
	if q.horn >= 100 and sim.can_call(me):   # when to send the partner in depends on what it is good for
		var good := false
		match q.mate.role:
			"strike": good = d < 6.5 and o.st in [S.ATTACK, S.RECOIL, S.FREE] and o.st != S.DODGE
			"snare": good = d < 7.0
			"shield": good = q.hp < q.hpmax * .8 and (q.st in [S.STUN, S.HELD, S.BROKEN] or (inc.on and d < 4.0))
			"mend": good = q.hp < q.hpmax * .72
		if good and rng.randf() < .012 + .05 * skill: c.press = FightSim.CALL; return c
	if sim.mate_threat(me):
		if o.mt == 8: dodge_mt = rng.randi_range(28, 36) if rng.randf() < lerpf(.12, .66, skill) else -1
		if o.mt == dodge_mt and q.st == S.FREE: c.press = FightSim.DODGE; c.move = dir.orthogonal() * strafe if strafe != 0 else -dir; return c
	# --- defence: one decision per incoming attack, made after a human-scale reaction delay
	var react := int(lerpf(25, 12, skill)) + (4 if q.dazzle > 0 else 0)
	if inc.on and d < o.s.reach + 1.6 and q.st in [S.FREE, S.RECOIL]:
		if o.serial != seen and o.t >= react:
			seen = o.serial; var r := rng.randf(); plan = "eat"; plan_dir = inc.dir
			var pb := minf(.94, lerpf(.30, .86, skill) - (.12 if not inc.heavy else 0.0) + hb("block"))
			if inc.unblock: plan = "dodge" if r < lerpf(.35, .85, skill) else "eat"
			elif r < pb:
				var r2 := rng.randf(); plan = "parry" if r2 < lerpf(.03, .36, skill) * (1.0 if inc.heavy else .45) * hb("parry", 1.0) else ("dodge" if r2 > ({"manthrax": .72, "lunath": .72, "odonax": .62}.get(q.s.species, .90) as float) - hb("dodge") else "block")
		if o.serial == seen:
			if plan in ["block", "parry"]: c.stance = plan_dir; stance = plan_dir; stance_cd = 20
			if plan == "parry" and inc.left <= rng.randi_range(4, 10): c.press = FightSim.HEAVY; plan = "block"
			elif plan == "dodge" and inc.left <= 7: c.press = FightSim.DODGE; c.move = dir.orthogonal() * strafe if q.s.species != "manthrax" else dir; plan = "done"
			return c
	if q.st == S.HELD:
		if held < 0: held = rng.randi_range(4, 13) if rng.randf() < lerpf(.12, .72, skill) else 99
		if q.t == held: c.press = FightSim.BREAK
		return c
	held = -1
	if q.st == S.PARRY and q.t > 10: c.press = FightSim.HEAVY if o.st == S.STUN and o.kind == 0 else FightSim.LIGHT; c.stance = _open(o); return c
	if q.st == S.ATTACK:
		if feint and q.kind == 1 and q.t > q.wind - 22: c.press = FightSim.BREAK; feint = false; cool = 1
		elif q.t > q.wind + q.act + 4 and q.landed and rng.randf() < .10 + .18 * skill: c.stance = _open(o); c.press = FightSim.HEAVY if rng.randf() < .4 else FightSim.LIGHT
		return c
	if q.st != S.FREE: return c
	for z in sim.hz:   # step out of a telegraphed hazard; the unskilled notice late or never
		var p := Vector2(z[0], z[1]); var hr: float = FightSim.HAZARDS[sim.arena].r + .5
		if q.pos.distance_to(p) < hr and z[2] > lerpf(90, 30, skill) and (skill > .25 or strafe > 0): c.move = (q.pos - p).normalized() if q.pos.distance_to(p) > .1 else Vector2.RIGHT; return c
	# --- offence
	var reach: float = q.s.reach + .7
	if q.s.species == "odonax" and q.charge > 0 and d < reach + .6: c.stance = _open(o); c.press = FightSim.HEAVY if q.charge > 24 else FightSim.LIGHT; return c
	if q.s.species == "akridon" and cool <= 0 and d > reach and d < reach + 1.5 and q.stam > 40 and rng.randf() < .10: cool = 50; c.stance = _open(o); c.press = FightSim.HEAVY; return c
	if q.s.species == "phasmora" and q.charge < FightSim.CHARGE and d > 2.2 and d < 6.5 and mood == 0 and strafe >= 0 and stance_cd > 0 and cool > 0: return c   # it waits, very still
	if mood == 1 and d > 4.6:
		var best := Vector2.INF; var bd := 99.0; var cg: int = sim.cap[1 - me]
		for g in sim.gp.size(): if g / FightSim.PER_SIDE != me and sim.gs[g] < 3: var l := sim.gp[g].distance_to(q.pos) - (6.0 if g == cg else 0.0); if l < bd: bd = l; best = sim.gp[g]
		if bd < 90: bd = best.distance_to(q.pos); c.move = (best - q.pos).normalized() if bd > 1.3 else Vector2.ZERO; if bd < 2.0 and rng.randf() < .12: c.press = FightSim.LIGHT if rng.randf() < .75 else FightSim.HEAVY
		return c
	if d > reach + .3: c.move = (dir + dir.orthogonal() * strafe * .45).normalized()
	elif d < 2.1 and rng.randf() < .4: c.move = -dir * .7 + dir.orthogonal() * strafe * .5
	else: c.move = dir.orthogonal() * strafe * .55
	if stance_cd <= 0: stance_cd = rng.randi_range(28, 80); stance = rng.randi_range(0, 2); c.stance = stance
	if o.st in [S.BROKEN, S.DOWN] and d < reach + .5: c.stance = _open(o); c.press = FightSim.HEAVY; return c
	if o.st == S.STUN and d < reach + .4 and rng.randf() < .05 + .2 * skill: c.stance = _open(o); c.press = FightSim.LIGHT; return c
	if cool > 0 or q.spent or q.stam < 22: return c
	if d < reach + .35:
		cool = int(rng.randf_range(34, 125) * lerpf(1.6, .78, skill) * hb("pace", 1.0)); var r := rng.randf(); feint = false
		if r < .17 + .06 * skill + hb("grab") and d < 2.3: c.press = FightSim.BREAK
		elif r < .58 - hb("heavy"): c.stance = _open(o); c.press = FightSim.LIGHT
		else: c.stance = _open(o); c.press = FightSim.HEAVY; feint = rng.randf() < .30 * skill + hb("feint")
		if h.has("side") and rng.randf() < .62: c.stance = int(h.side) if c.press != FightSim.BREAK else -1
	return c

func _open(o: FightSim.Fighter) -> int:   # a side the opponent is not guarding right now
	var ds := [0, 1, 2]; ds.erase(FightSim.mirror(o.stance)); return ds[rng.randi() % 2] if rng.randf() < .55 + .4 * skill else rng.randi_range(0, 2)
