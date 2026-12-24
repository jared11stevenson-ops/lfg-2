class_name YardBrain
extends RefCounted
## Old Moss as a sparring partner. Each lesson tells him how to behave; nothing here can kill you.
var me := 1; var act := "idle"; var cd := 60; var rng := RandomNumberGenerator.new()
func _init() -> void: rng.seed = 11
func think(sim: FightSim) -> FightSim.Cmd:
	var c := FightSim.Cmd.new(); var q := sim.f[me]; var o := sim.f[1 - me]; var S := FightSim.St; var to := o.pos - q.pos; var d := to.length(); cd -= 1
	q.hp = maxf(q.hp, q.hpmax * .6); o.hp = maxf(o.hp, o.hpmax * .4)
	if q.st != S.FREE: return c
	var reach: float = q.s.reach + .8
	if act != "idle" and act != "swarm" and d > reach: c.move = to.normalized()
	match act:
		"open": if cd <= 0: cd = 80; c.stance = FightSim.mirror(o.stance); c.stance = (c.stance + 1) % 3   # guards the wrong side on purpose
		"turtle": c.stance = FightSim.mirror(o.stance)   # reads you: strikes are blocked until you break him
		"light", "heavy":
			if cd <= 0 and d <= reach + .4: cd = 130; c.stance = rng.randi_range(0, 2); c.press = FightSim.HEAVY if act == "heavy" else FightSim.LIGHT
		"grab": if cd <= 0 and d < 2.8: cd = 150; c.press = FightSim.BREAK
		"swarm": c.move = to.normalized() * -.4 if d < 6 else Vector2.ZERO
	return c
