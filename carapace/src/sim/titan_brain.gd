class_name TitanBrain
extends AiBrain
## The bot that stands in for a person against a titan. Reads the floor first, then fights the way it always does.
var noticed := {}; var heed := -1; var calm := false
func think(sim: FightSim) -> FightSim.Cmd:
	var s := sim as TitanSim; var c := FightSim.Cmd.new(); var q := s.f[0]; var S := FightSim.St; if s.over or q.st == S.FALLEN: return c
	if s.can_call(0):
		var role: String = q.mate.role; var good: bool = q.hp < q.hpmax * .45 or (role == "strike" and not s.downed() and s.dist() < 5.0) or (role == "snare" and s.f[1].phase == 1 and not s.downed()) or (role == "shield" and q.hp < q.hpmax * .7)
		if good and rng.randf() < .01 + .05 * skill: c.press = FightSim.CALL; return c
	for z in s.zones:
		if not TitanSim.inside(z, q.pos): continue
		if z.k == "pool":
			if z.age > z.warn * .6: c.move = (q.pos - z.p).normalized() if q.pos.distance_to(z.p) > .1 else Vector2.RIGHT; return c
			continue
		var left: int = z.warn - z.age; if left > lerpf(30, 46, skill) and z.k != "band": continue
		if not noticed.has(z): noticed[z] = rng.randf() < lerpf(.55, .97, skill); if noticed.size() > 12: noticed.clear(); noticed[z] = true
		if not noticed[z]: continue
		var out: Vector2 = q.pos - z.p
		match z.k:
			"band": out = z.p - q.pos if out.length() < 9.5 else out
			"lane": var ab: Vector2 = (z.b - z.p).orthogonal().normalized(); out = ab if ab.dot(out) >= 0 else -ab
		c.move = out.normalized() if out.length() > .1 else Vector2.RIGHT
		if q.st == S.FREE and left <= 8 and left > 0: c.press = FightSim.DODGE
		elif q.st == S.ATTACK and left <= 14 and q.kind == 1: c.press = FightSim.BREAK
		return c
	var inc := s.threat(0)   # greed is what kills people here: the patient stop swinging when a leg comes up
	if inc.on and q.st == S.ATTACK and q.t > q.wind:
		var n := s.f[1].serial; if n != heed: heed = n; calm = rng.randf() < lerpf(.10, .95, skill)
		if calm: return c
	return super.think(sim)
