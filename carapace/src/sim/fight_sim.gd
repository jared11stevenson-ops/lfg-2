class_name FightSim
extends RefCounted
## Pure 60 Hz duel + swarm simulation. No nodes, no rendering: the view reads state and drains `events`.
## Stances: 0 high, 1 left, 2 right, always in the owner's own frame. An attack from my right arrives on your left.

enum St { FREE, ATTACK, RECOIL, STUN, DODGE, BREAK, HELD, BROKEN, DOWN, FRENZY, FALLEN, PARRY }
const LIGHT := 1; const HEAVY := 2; const BREAK := 4; const DODGE := 8; const FRENZY := 16; const LOCK := 32; const CALL := 64
const MATE_AIM := 24; const MATE_HIT := 40; const MATE_END := 92; const MATE_R := 2.3   # a partner leaps, picks its spot, lands, leaves
const RADIUS := 13.0; const TIME_LIMIT := 180 * 60
const BODY := 1.9; const PARRY_WINDOW := 14; const COUNTER_WINDOW := 15; const PER_SIDE := 22

## Frenzy arts. hits: ticks that strike. d/last: base damage. r: duel reach. sw: swarm radius. thru: damage share through a guard.
const ARTS := {
	"goliarch": {"dur": 140, "hits": [34, 70, 112], "d": 6.4, "last": 13.0, "r": 4.2, "sw": 5.6, "thru": .45, "spd": 9.0},
	"manthrax": {"dur": 132, "hits": [16, 24, 32, 40, 48, 56, 64, 72, 80, 88, 114], "d": 1.9, "last": 8.0, "r": 3.4, "sw": 3.2, "thru": .3, "spd": 7.0},
	"stagmaw": {"dur": 150, "hits": [26, 118], "d": 4.0, "last": 24.0, "r": 3.6, "sw": 4.4, "thru": .7, "spd": 7.5},
	"vespyr": {"dur": 138, "hits": [30, 48, 66, 84, 112], "d": 3.4, "last": 8.0, "r": 6.6, "sw": 4.6, "thru": .35, "spd": 4.0},
	"skorvane": {"dur": 138, "hits": [28, 56, 108], "d": 7.0, "last": 17.0, "r": 4.0, "sw": 4.2, "thru": 1.0, "spd": 5.5},
	"formaul": {"dur": 96, "hits": [24, 48, 74], "d": 6.0, "last": 11.5, "r": 4.0, "sw": 4.6, "thru": .4, "spd": 6.2},
	"lunath": {"dur": 144, "hits": [20, 40, 60, 80, 100, 122], "d": 2.7, "last": 8.0, "r": 3.9, "sw": 4.6, "thru": .4, "spd": 6.6},
	"bastillid": {"dur": 104, "hits": [28, 56, 84], "d": 4.6, "last": 9.0, "r": 4.0, "sw": 5.2, "thru": .5, "spd": 4.6},
	"threnody": {"dur": 140, "hits": [22, 52, 64, 76, 88, 116], "d": 3.7, "last": 12.5, "r": 3.9, "sw": 4.0, "thru": .4, "spd": 5.4},
	"akridon": {"dur": 138, "hits": [38, 74, 112], "d": 6.2, "last": 13.0, "r": 3.6, "sw": 5.0, "thru": .45, "spd": 0.0},
	"scarabast": {"dur": 136, "hits": [34, 70, 110], "d": 5.4, "last": 13.0, "r": 3.8, "sw": 4.2, "thru": .5, "spd": 8.5},
	"phasmora": {"dur": 132, "hits": [30, 54, 78, 108], "d": 3.8, "last": 10.5, "r": 40.0, "sw": 3.0, "thru": .4, "spd": 0.0},
	"scolopex": {"dur": 142, "hits": [26, 48, 64, 80, 96, 118], "d": 3.4, "last": 9.5, "r": 3.4, "sw": 3.6, "thru": .7, "spd": 8.0},
	"lampyra": {"dur": 138, "hits": [24, 56, 84, 112], "d": 3.8, "last": 10.5, "r": 4.6, "sw": 5.4, "thru": .45, "spd": 5.6},
	"odonax": {"dur": 138, "hits": [26, 48, 70, 92, 118], "d": 3.4, "last": 8.0, "r": 3.4, "sw": 3.4, "thru": .4, "spd": 0.0},
	"cicadon": {"dur": 136, "hits": [26, 52, 78, 110], "d": 4.0, "last": 10.0, "r": 5.8, "sw": 6.6, "thru": .45, "spd": 3.6},
}
const GRABS := ["stagmaw", "scolopex"]   # arts whose first hit must catch the foe, or the rest never comes
const CHARGE := 60   # ticks of rolling (scarabast) or standing still (phasmora) for a full charge
class Cmd:
	var move := Vector2.ZERO; var stance := -1; var press := 0
	func _init(m := Vector2.ZERO, s := -1, p := 0) -> void: move = m; stance = s; press = p

class Fighter:
	var s := {}; var pos := Vector2.ZERO; var yaw := 0.0; var vel := Vector2.ZERO
	var hp := 100.0; var hpmax := 100.0; var stam := 100.0; var rest := 0; var spent := false; var gauge := 0.0
	var stance := 0; var stance_t := 99; var st := St.FREE; var t := 0; var dur := 0; var locked := false; var want_lock := true
	var kind := 0; var dir := 0; var wind := 0; var act := 4; var chain := 0; var unblock := false; var landed := false; var serial := 0
	var dash := Vector2.ZERO; var venom := 0; var bleed := 0; var buffered := 0; var buffer_t := 0; var riposte := 0; var kos := 0; var morale := 0.0; var guarded := 0; var ward := 0; var lift := 0; var mire := 0; var molts: Array = []; var heart := false; var fury := 0; var champ := ""; var phase := 0; var charge := 0; var dazzle := 0; var roar := 0
	var mate := {}; var horn := 0.0; var mt := -1; var mpos := Vector2.ZERO; var maim := Vector2.ZERO   # the bug waiting at the rail
	func set_st(v: int, d: int) -> void: st = v as St; t = 0; dur = d

var f: Array[Fighter] = [Fighter.new(), Fighter.new()]
var tick := 0; var over := false; var winner := -1; var events: Array = []; var rng := RandomNumberGenerator.new()
var hitstop := 0; var limit := TIME_LIMIT; var slow_foe := 1.0   # comfort option: the rival winds up more slowly
# swarm: structure of arrays
var gp := PackedVector2Array(); var gv := PackedVector2Array(); var gh := PackedFloat32Array(); var gs := PackedInt32Array(); var gt := PackedInt32Array(); var gyaw := PackedFloat32Array()
var reserve := [70, 70]; var swarm_on := true
var cap := [-1, -1]; var cap_t := [1500, 1500]; const CAP_HP := 5.0   # one officer mite a side: tougher, hits harder, and its death breaks the line

func setup(a: Dictionary, b: Dictionary, sd := 1, swarm := true) -> void:
	rng.seed = sd; swarm_on = swarm
	for i in 2:
		var q := f[i]; q.s = [a, b][i]; q.hpmax = q.s.hp; q.hp = q.hpmax; q.stam = q.s.stam; q.pos = Vector2(0, 7.5 if i == 0 else -7.5); q.yaw = _yaw(-q.pos); q.molts = q.s.get("molts", []); q.heart = "second_heart" in q.molts
		if "hot_blood" in q.molts: q.gauge = 30.0
		if "brood_call" in q.molts: reserve[i] += 30; cap_t[i] = 700
	if swarm:
		for i in PER_SIDE * 2:
			var side := i / PER_SIDE
			gp.append(_spawn(side)); gv.append(Vector2.ZERO); gh.append(1.0); gs.append(0); gt.append(rng.randi_range(0, 60)); gyaw.append(0.0 if side else PI)

static func _yaw(d: Vector2) -> float: return atan2(d.x, d.y)
static func fwd(y: float) -> Vector2: return Vector2(sin(y), cos(y))
static func mirror(d: int) -> int: return [0, 2, 1][d]
func _spawn(side: int) -> Vector2: return Vector2(rng.randf_range(-7, 7), (1 if side == 0 else -1) * rng.randf_range(9.0, 12.2)).limit_length(RADIUS - .6)
func ev(type: String, who: int, extra := {}) -> void: extra["e"] = type; extra["w"] = who; events.append(extra)
func dist() -> float: return f[0].pos.distance_to(f[1].pos)
func spd(q: Fighter) -> float: return (.82 + q.s.swift * .02) * (.5 if q.mire > 0 else 1.0)
func _rate(q: Fighter) -> float: return q.s.speed * (.92 + q.s.swift * .008) * (.78 if q.spent else 1.0) * (1.10 if q.phase and q.champ == "khepra" else 1.0)

func step(cmds: Array) -> void:
	if over: return
	if hitstop > 0:
		hitstop -= 1
		for i in 2: if cmds[i].press: f[i].buffered = cmds[i].press; f[i].buffer_t = 12
		return
	tick += 1
	for i in 2: _control(i, cmds[i])
	for i in 2: _advance(i)
	for i in 2: if f[i].mate.size(): _mate(i)
	_separate()
	if swarm_on: _swarm()
	if arena != "": _hazards()
	for i in 2:
		var q := f[i]
		if "iron_gut" in q.molts: q.venom = 0; q.bleed = 0
		if q.venom > 0: q.venom -= 1; if q.venom % 30 == 0: _hurt(i, 1.0, false)
		if q.mire > 0: q.mire -= 1
		if q.dazzle > 0: q.dazzle -= 1
		_charge(q)
		if q.roar > 0: q.roar -= 1
		if q.phase and q.champ == "emperor" and q.st != St.FRENZY: q.gauge = minf(100, q.gauge + .035)
		if q.ward > 0: q.ward -= 1
		if q.fury > 0: q.fury -= 1
		if q.bleed > 0: q.bleed -= 1; if q.bleed % 20 == 0: _hurt(i, 1.5, false)
	if not over and tick >= limit:
		var w := 0 if f[0].hp / f[0].hpmax >= f[1].hp / f[1].hpmax else 1; ev("time", w); _fall(1 - w)

## One counter, three uses: a scarab builds it by moving, a stick insect by standing still, a dragonfly gets a short window from a clean dodge.
func _charge(q: Fighter) -> void:
	match q.s.species:
		"scarabast": if q.st in [St.FREE, St.DODGE]: q.charge = clampi(q.charge + (2 if q.vel.length() > .9 else -(tick % 2)), 0, CHARGE)
		"phasmora": if q.st == St.FREE: q.charge = clampi(q.charge + (2 if q.vel.length() < .5 else -1), 0, CHARGE)
		"odonax": if q.charge > 0 and q.st != St.ATTACK: q.charge -= 1
		"akridon": q.charge = 0
func charged(q: Fighter) -> bool: return q.charge >= CHARGE or (q.s.species == "odonax" and q.charge > 0)

func _control(i: int, c: Cmd) -> void:
	var q := f[i]; var o := f[1 - i]; var d := dist()
	if c.press & LOCK: q.want_lock = not q.want_lock; q.locked = q.want_lock and d < 8.0
	if q.want_lock:
		if d < 4.8: q.locked = true
		elif d > 8.0: q.locked = false
	else: q.locked = false
	q.stance_t += 1; q.t += 1
	if c.stance >= 0 and c.stance != q.stance and (q.st != St.ATTACK or (q.t < 10 and q.kind < 2)):
		q.stance = c.stance; q.stance_t = 0; ev("stance", i)
		if q.st == St.ATTACK: q.dir = q.stance   # a swipe that finishes just after the button still aims the blow
	var p: int = c.press
	if p & ~LOCK: q.buffered = p; q.buffer_t = 14
	elif q.buffer_t > 0:
		q.buffer_t -= 1
		if q.st == St.FREE or (q.st == St.ATTACK and q.t > q.wind + q.act): p |= q.buffered
	if p & CALL: _call(i); p &= ~CALL; q.buffered &= ~CALL
	if q.rest > 0: q.rest -= 1
	elif q.st in [St.FREE, St.RECOIL, St.HELD]:
		q.stam = minf(q.s.stam, q.stam + (24.0 if not q.spent else 30.0) * (1.45 if "deep_lungs" in q.molts else 1.0) / 60.0)
		if q.spent and q.stam > q.s.stam * .45: q.spent = false
	var inc := threat(i)
	match q.st:
		St.FREE:
			if p & FRENZY and q.gauge >= 100.0: _frenzy(i); return
			if p & HEAVY and inc.on and inc.left <= parry_window(i) and q.stance == mirror(o.dir) and q.locked: _parry(i); return
			if p & DODGE: _dodge(i, c.move); return
			if p & BREAK and q.locked: _break(i); return
			if p & HEAVY: _attack(i, 1); return
			if p & LIGHT: _attack(i, 0); return
			var sp := (3.1 if q.locked else 5.8) * spd(q); q.vel = q.vel.move_toward(c.move.limit_length(1.0) * sp, .9)
			var face := (o.pos - q.pos) if q.locked else c.move
			if face.length() > .05: q.yaw = rotate_toward(q.yaw, _yaw(face), .22 if q.locked else .16)
		St.ATTACK:
			q.vel = q.vel.move_toward(Vector2.ZERO, .5)
			if q.t < q.wind and (o.pos - q.pos).length() < 6.5 and q.locked: q.yaw = rotate_toward(q.yaw, _yaw(o.pos - q.pos), .10)
			# feint: guard-break input cancels a heavy that has not committed yet
			if p & BREAK and q.kind == 1 and q.t < q.wind - 13: _spend(q, 8.0); q.set_st(St.FREE, 0); q.buffer_t = 0; q.chain = 0; ev("feint", i); return
			if q.t > q.wind + q.act + 4:
				var lim := (4 if q.s.species == "scolopex" else 3) if q.kind < 2 else 5
				if p & DODGE and q.t > q.wind + q.act + 8: _dodge(i, c.move)
				elif q.chain < lim and (q.landed or q.kind >= 2) and p & (LIGHT | HEAVY):
					if c.stance >= 0: q.stance = c.stance
					_attack(i, 1 if p & HEAVY else 0, q.chain)
		St.DODGE:
			var k := 1.0 - float(q.t) / q.dur; q.vel = q.dash * k * 13.0 * spd(q)
			if q.t > 11 and p & LIGHT: _attack(i, 0)
			elif q.t > 11 and p & HEAVY: _attack(i, 1)
		St.HELD:
			q.vel = Vector2.ZERO
			if c.press & BREAK and q.t <= COUNTER_WINDOW:
				q.set_st(St.RECOIL, 16); o.set_st(St.RECOIL, 22); var n := (q.pos - o.pos).normalized(); q.vel = n * 5; o.vel = n * -5; ev("counter", i)
		St.PARRY:
			q.vel = Vector2.ZERO
			if q.t > 9 and p & (LIGHT | HEAVY): q.riposte = 1; _attack(i, 1 if p & HEAVY else 0)
		St.FRENZY:
			var to := o.pos - q.pos; var des := c.move if c.move.length() > .2 else (to.normalized() if to.length() > 1.6 else Vector2.ZERO)
			q.vel = q.vel.move_toward(des * float(ARTS[q.s.species].spd), .8); if to.length() < 6: q.yaw = rotate_toward(q.yaw, _yaw(to), .2)
		_: q.vel = q.vel.move_toward(Vector2.ZERO, .45)

## The attack currently coming at fighter i: {on, left (ticks to impact), dir (in i's own frame), heavy, unblock}
func threat(i: int) -> Dictionary:
	var o := f[1 - i]; if o.st != St.ATTACK or o.t > o.wind or o.kind >= 2 or dist() > o.s.reach + 2.8: return {"on": false, "left": 999, "dir": 0, "heavy": false, "unblock": false}
	return {"on": true, "left": o.wind - o.t, "dir": mirror(o.dir), "heavy": o.kind == 1, "unblock": o.unblock}

## What is coming that no guard will stop: {} or {text, k (0..1 of the wait)}. Titans fill this in.
func warning(_i: int) -> Dictionary: return {}
func parry_window(i: int) -> int: return PARRY_WINDOW + (5 if "quick_eyes" in f[i].molts else 0)
func _spend(q: Fighter, a: float) -> void:
	q.stam -= a; q.rest = 34
	if q.stam <= 0: q.stam = 0; if not q.spent: q.spent = true; q.rest = 60; ev("spent", f.find(q))

func _attack(i: int, heavy: int, chain := 0) -> void:
	var q := f[i]; var r := _rate(q); q.buffer_t = 0; q.chain = chain + 1; q.landed = false; q.serial += 1; q.unblock = false
	q.dir = q.stance; var w: float
	if q.locked:
		q.kind = heavy; w = (46.0 if heavy else 31.0) - (6.0 if chain > 0 else 0.0)
		if q.s.species == "vespyr" and not heavy: w -= 3.0
		if q.s.species == "scolopex": w -= 3.0 * mini(chain, 3)
		if q.s.species == "odonax" and q.charge > 0: q.riposte = 1; q.charge = 0; ev("slip", i)
		if q.riposte: w = 24.0 if heavy else 14.0
		if q.s.species == "skorvane" and heavy and q.chain >= 3: q.unblock = true
		q.act = 4; q.wind = int(round(w / r)); q.set_st(St.ATTACK, q.wind + q.act + int(round((26.0 if heavy else 19.0) / r)))
		_spend(q, 16.0 if heavy else 9.0)
	else:   # swarm sweeps: faster, wider, flow into each other
		q.kind = 3 if heavy else 2; q.dir = [1, 2, 0][q.chain % 3] if not heavy else 0
		q.act = 5; q.wind = int(round((22.0 if heavy else 11.0) / r)); q.set_st(St.ATTACK, q.wind + q.act + int(round((22.0 if heavy else 13.0) / r))); _spend(q, 6.0 if heavy else 2.5)
		q.vel = fwd(q.yaw) * (4.0 if heavy else 5.5)
	if i == 1 and slow_foe != 1.0: var w0 := q.wind; q.wind = int(round(q.wind * slow_foe)); q.dur += q.wind - w0
	ev("swing", i, {"h": heavy, "d": q.dir, "u": q.unblock, "k": q.kind})

func _dodge(i: int, m: Vector2) -> void:
	var q := f[i]; var moon: bool = q.s.species == "lunath"; _spend(q, 7.0 if moon else 14.0); q.buffer_t = 0; q.chain = 0
	q.dash = m.normalized() if m.length() > .2 else -fwd(q.yaw); q.set_st(St.DODGE, 27 if moon else 24); ev("dodge", i)
	if q.phase and q.champ == "nyx" and dist() < 6.0:   # she steps through the dark and comes out beside you
		var o := f[1 - i]; var sd := fwd(o.yaw).orthogonal() * (1.0 if rng.randf() < .5 else -1.0); q.pos = (o.pos + sd * 2.6 - fwd(o.yaw) * .8).limit_length(RADIUS - .6); q.yaw = _yaw(o.pos - q.pos); q.dash = Vector2.ZERO; ev("blink", i)

func _untouchable(q: Fighter) -> bool:
	return q.roar > 0 or q.st == St.FRENZY or q.st == St.DOWN and q.t > 30 or (q.st == St.DODGE and q.t >= 2 and q.t <= (20 if q.s.species == "lunath" else 14))

func _break(i: int) -> void: _spend(f[i], 11.0); f[i].buffer_t = 0; f[i].chain = 0; f[i].landed = false; f[i].set_st(St.BREAK, 46); f[i].vel = fwd(f[i].yaw) * 5.0; ev("lunge", i)

func _parry(i: int) -> void:
	var q := f[i]; var o := f[1 - i]; q.set_st(St.PARRY, 34); q.buffer_t = 0; q.riposte = 0; o.set_st(St.STUN, 52 if o.kind == 0 else 42); _spend(o, 26.0); q.stam = minf(q.s.stam, q.stam + 12.0); q.gauge = minf(100, q.gauge + 14); q.horn = minf(100, q.horn + 8); hitstop = 7
	if q.s.species == "cicadon": o.gauge = maxf(0, o.gauge - 22)
	if q.s.species == "lampyra": o.dazzle = 240; ev("dazzle", 1 - i)
	ev("parry", i, {"d": q.stance})

func _frenzy(i: int) -> void: var q := f[i]; q.gauge = 0; q.spent = false; q.stam = q.s.stam; q.buffer_t = 0; q.set_st(St.FRENZY, ARTS[q.s.species].dur); hitstop = 16; ev("frenzy", i); _art_start(i)
func _art_start(i: int) -> void:
	var q := f[i]; var o := f[1 - i]
	match q.s.species:
		"manthrax":   # reappears behind you
			if dist() < 7.0: q.pos = (o.pos - fwd(o.yaw) * 2.0).limit_length(RADIUS - .6); q.yaw = _yaw(o.pos - q.pos); ev("blink", i)
		"formaul":   # the whole line comes back, angry
			q.fury = 540; reserve[i] += 16
			for g in range(i * PER_SIDE, (i + 1) * PER_SIDE): if swarm_on and gs[g] >= 3: gs[g] = 0; gh[g] = 1.0; gt[g] = 0; gp[g] = _spawn(i); gv[g] = Vector2.ZERO
		"bastillid": q.ward = 420
		"lampyra": if dist() < 9.0: o.dazzle = 420
		"lunath": o.stam = maxf(0, o.stam - 30.0)

func _advance(i: int) -> void:
	var q := f[i]; var o := f[1 - i]; q.pos = (q.pos + q.vel / 60.0).limit_length(RADIUS - .5)
	match q.st:
		St.ATTACK:
			if q.t < q.wind and q.t > q.wind - 14 and q.locked and dist() > 2.3: q.pos += fwd(q.yaw) * (.125 if q.s.species == "akridon" and q.kind == 1 else .055)
			if q.t == q.wind: _strike(i)
			if q.t >= q.dur: q.set_st(St.FREE, 0); q.riposte = 0; q.chain = 0
		St.BREAK:
			if q.t < 18: q.vel = fwd(q.yaw) * (5.0 if dist() > 1.9 else 0.0)
			if q.t == 18:
				if dist() < 2.9 and not _untouchable(o) and not (o.st == St.ATTACK and o.t > o.wind * .55) and o.st not in [St.FALLEN, St.BREAK]:
					o.set_st(St.HELD, COUNTER_WINDOW + 1); o.buffer_t = 0; q.set_st(St.RECOIL, COUNTER_WINDOW + 2); ev("grab", i)
				else: ev("whiff", i)
			if q.t >= q.dur and q.st == St.BREAK: q.set_st(St.FREE, 0)
		St.HELD:
			if q.lift > 0: q.lift -= 1; q.pos = o.pos + fwd(o.yaw) * 1.9; if q.lift > 0: return
			if q.t >= q.dur:
				var jaws: bool = o.s.species == "stagmaw"
				if q.spent: q.set_st(St.DOWN, 74); ev("throw", 1 - i)
				else: q.set_st(St.BROKEN, 64 if jaws else 52); ev("broken", i)
				if jaws: _hurt(i, 7.0 + o.s.might * .3)
				if o.st == St.RECOIL: o.set_st(St.FREE, 0)
		St.FRENZY:
			var art: Dictionary = ARTS[q.s.species]; if q.s.species in ["akridon", "odonax"]: _art_move(q, o, art)
			if q.t in art.hits: _frenzy_hit(i, q.t == art.hits[-1])
			if q.t >= q.dur: q.set_st(St.FREE, 0)
		St.FREE, St.FALLEN: pass
		_: if q.t >= q.dur: q.set_st(St.FREE, 0); q.riposte = 0

## Arts that travel: a locust comes down beside its foe, a dragonfly passes through and turns.
func _art_move(q: Fighter, o: Fighter, art: Dictionary) -> void:
	var hop: bool = q.s.species == "akridon"; var lead := 20 if hop else 13; var to := o.pos - q.pos
	for h in art.hits:
		if q.t == h - lead: q.dash = (o.pos - to.normalized() * 1.9 if hop else o.pos + to.normalized() * 2.7).limit_length(RADIUS - .6)
		if q.t > h - lead and q.t <= h + (0 if hop else 3): q.pos = q.pos.move_toward(q.dash, .40 if hop else .46)

func _dmg(q: Fighter, o: Fighter, base: float) -> float:
	return (.72 if q.dazzle > 0 else 1.0) * base * (.52 + q.s.might * .04) * q.s.dmg * (1.0 + clampf(q.morale, -1, 1) * .12) * (22.0 / (12.0 + o.s.guard))

func _strike(i: int) -> void:
	var q := f[i]; var o := f[1 - i]; var to := o.pos - q.pos; var d := to.length(); var fw := fwd(q.yaw); var sweep := q.kind >= 2
	var reach: float = q.s.reach + (1.1 if not sweep else 1.0 + q.s.sweep)
	if swarm_on:
		var n := 0; var cosarc := -.35 if sweep else .55
		for g in gp.size():
			if g / PER_SIDE == i or gs[g] >= 3: continue
			var v := gp[g] - q.pos; var l := v.length()
			if l < reach + .35 and (l < .6 or v.normalized().dot(fw) > cosarc): _mob_hit(g, i, 1.0 if sweep else .7, v.normalized() * (7.5 if q.kind == 3 else 4.5) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))); n += 1
		if n: ev("mow", i, {"n": n}); q.landed = true
	var ready: bool = (q.s.species == "scarabast" and q.kind in [1, 3] or q.s.species == "phasmora") and q.charge > 0; var load_ := float(q.charge) / CHARGE
	if ready: q.charge = 0
	if d > reach or to.normalized().dot(fw) < (.2 if sweep else .45): if not q.landed: ev("whiff", i); return
	if o.st == St.FALLEN: return
	if _untouchable(o):
		if o.st == St.DODGE:
			ev("evade", 1 - i)
			if o.s.species == "odonax": o.charge = 46; o.gauge = minf(100, o.gauge + 4)
			if o.s.species == "manthrax": q.set_st(St.STUN, 34); q.bleed = 120; o.gauge = minf(100, o.gauge + 10); ev("deflect", 1 - i)
		return
	var heavy := q.kind == 1 or q.kind == 3; var base := (9.8 if heavy else 5.0) * (1.0 + .08 * (q.chain - 1)); if sweep: base *= .55
	if q.riposte: base *= 1.15
	if ready: base *= 1.0 + load_ * (.34 if q.s.species == "scarabast" else .42); if load_ >= 1.0: ev("ready_hit", i)
	var dm := _dmg(q, o, base); var front := fwd(o.yaw).dot(-to.normalized()) > .2
	if o.st in [St.FREE, St.RECOIL] and o.locked and front and not q.unblock and (o.stance == mirror(q.dir) or sweep):
		var bast: bool = o.s.species == "bastillid"; var chip: float = ((.16 if heavy else 0.0) + q.s.chip) * dm; if bast: chip = 0.0; _spend(q, 9.0)
		o.set_st(St.RECOIL, 12 if heavy else 8); o.vel = to.normalized() * (3.0 if heavy else 1.6); o.guarded += 1; o.gauge = minf(100, o.gauge + 3.0 * (1.0 + o.s.frenzy)); hitstop = 4 if heavy else 2
		if o.s.species == "lampyra": q.dazzle = maxi(q.dazzle, 120); ev("dazzle", i)
		if o.s.species == "cicadon": q.gauge = maxf(0, q.gauge - (9.0 if heavy else 5.0))
		q.dur += 8; if q.s.species == "formaul" and not heavy and q.chain == 1: q.landed = true
		ev("block", 1 - i, {"h": heavy, "d": q.dir}); if chip > 0: _hurt(1 - i, minf(chip, maxf(0.0, o.hp - 1.0)))
		return
	q.landed = true; hitstop = 8 if heavy else 4; q.horn = minf(100, q.horn + (3.5 if heavy else 2.0))
	q.gauge = minf(100, q.gauge + (11.0 if heavy else 7.0) * (1.0 + q.s.frenzy)); o.gauge = minf(100, o.gauge + 5.0 * (1.0 + o.s.frenzy))
	if q.s.leech > 0: q.hp = minf(q.hpmax, q.hp + dm * q.s.leech * 2.0)
	if q.s.species == "vespyr" and not heavy: o.venom = 150
	if q.phase and q.champ == "khepra" and heavy: o.bleed = maxi(o.bleed, 150)
	if q.s.species == "threnody" and heavy: o.mire = maxi(o.mire, 110); ev("web", 1 - i)
	ev("hit", 1 - i, {"h": heavy, "d": q.dir, "a": dm})
	if o.s.thorns > 0 and not heavy: _hurt(i, o.s.thorns, false)
	var armored: bool = o.st == St.ATTACK and o.kind == 1 and o.s.species == "goliarch" and o.t > 8
	if o.phase and o.champ == "emperor" and not heavy and o.st in [St.ATTACK, St.FREE, St.RECOIL]: armored = true   # light blows no longer stop him
	if not armored:
		var was_down := o.st == St.DOWN; o.riposte = 0; o.chain = 0
		if not was_down: o.set_st(St.STUN, 30 if heavy else 20)
		o.vel = to.normalized() * (5.0 if heavy else 2.8)
	_hurt(1 - i, dm)

func _frenzy_hit(i: int, last: bool) -> void:
	var q := f[i]; var o := f[1 - i]; var d := o.pos - q.pos; var art: Dictionary = ARTS[q.s.species]; ev("burst", i, {"l": last, "r": art.sw}); var root: bool = q.s.species == "phasmora"; var mid: Vector2 = o.pos if root else q.pos
	if swarm_on: for g in gp.size(): if g / PER_SIDE != i and gs[g] < 3 and gp[g].distance_to(mid) < art.sw: _mob_hit(g, i, 9.0, (gp[g] - mid).normalized() * 9.0)
	if q.s.species == "lunath": q.hp = minf(q.hpmax, q.hp + q.hpmax * .022)
	if q.s.species in GRABS and q.t == art.hits[0] and (d.length() > art.r or _untouchable(o)): q.dur = q.t + 34; ev("whiff", i); return   # nothing in the jaws
	if q.s.species in GRABS and q.t != art.hits[0] and q.dur < art.hits[-1]: return
	if q.s.species == "threnody" and q.t == art.hits[0] and d.length() < 8.0 and not _untouchable(o) and o.st != St.FALLEN:   # the thread catches at any sane distance
		o.pos = q.pos + d.normalized() * minf(d.length(), 2.1); o.mire = 200; o.vel = Vector2.ZERO; ev("web", 1 - i); d = o.pos - q.pos
	if d.length() > art.r or _untouchable(o) or o.st == St.FALLEN: return
	if q.s.species == "cicadon": o.gauge = maxf(0, o.gauge - 25)
	var guard := o.st in [St.FREE, St.RECOIL] and o.locked; var dm: float = _dmg(q, o, art.last if last else art.d) * (art.thru if guard else 1.0)
	if q.s.species == "skorvane" and last: guard = false
	if q.s.species in GRABS and not last:
		guard = false
		if q.t == art.hits[0]: o.set_st(St.HELD, 100); o.t = COUNTER_WINDOW + 1; o.lift = 96
	if q.s.species == "scolopex": o.stam = maxf(0, o.stam - 9.0)
	if root: o.mire = maxi(o.mire, 90)
	if q.s.species == "vespyr": o.venom = 210
	if q.s.species == "manthrax" and last: o.bleed = 180
	if last and not guard: o.lift = 0; o.set_st(St.DOWN, 60); o.vel = d.normalized() * 7
	elif guard: o.set_st(St.RECOIL, 10)
	elif o.lift <= 0: o.set_st(St.STUN, 24); o.vel = d.normalized() * 1.2
	ev("block" if guard else "hit", 1 - i, {"h": last, "d": q.t / 8 % 3, "a": dm}); hitstop = 6 if last else 2; _hurt(1 - i, dm)

## The partner. Its horn fills with time and blows landed. Strikers and snarers leap at the foe: a guard does not stop them, a dodge does.
func set_mate(i: int, m: Dictionary) -> void: f[i].mate = m; f[i].horn = 35.0 if m.size() else 0.0
func can_call(i: int) -> bool:
	var q := f[i]; if q.mate.is_empty() or q.horn < 100.0 or q.mt >= 0 or over or f[1 - i].roar > 0: return false
	return q.st in [St.FREE, St.ATTACK, St.RECOIL, St.PARRY, St.DODGE] or (q.mate.role == "shield" and q.st in [St.STUN, St.HELD, St.BROKEN])   # only a shield can break in on a beating
func _call(i: int) -> void:
	if not can_call(i): return
	var q := f[i]; var to := (f[1 - i].pos - q.pos).normalized(); q.horn = 0; q.mt = 0; q.mpos = (q.pos - to * 5.0 + to.orthogonal() * (4.0 if tick % 2 else -4.0)).limit_length(RADIUS - .4); q.maim = q.pos; ev("call", i)
func mate_threat(i: int) -> bool: var o := f[1 - i]; return o.mt >= 8 and o.mt < MATE_HIT and o.mate.role in ["strike", "snare"]   # something is about to land on bug i
func _mate(i: int) -> void:
	var q := f[i]; var o := f[1 - i]; var m := q.mate; var onto: bool = m.role in ["strike", "snare"]
	if q.mt < 0: if q.st != St.FALLEN: q.horn = minf(100, q.horn + .055)
	if q.mt < 0: return
	q.mt += 1
	if q.mt <= MATE_AIM: q.maim = o.pos if onto else (q.pos + (o.pos - q.pos).normalized().orthogonal() * 1.7).limit_length(RADIUS - .6)
	if q.mt < MATE_HIT: q.mpos = q.mpos.lerp(q.maim, .12 if q.mt < MATE_AIM else .24)
	elif q.mt >= MATE_END: q.mt = -1; return
	if q.mt != MATE_HIT: return
	q.mpos = q.maim; ev("mate_land", i, {"p": q.maim, "on": onto})
	if swarm_on: for g in gp.size(): if g / PER_SIDE != i and gs[g] < 3 and gp[g].distance_to(q.maim) < 3.0: _mob_hit(g, i, 3.0, (gp[g] - q.maim).normalized() * 7.0)
	match m.role:
		"shield":
			q.ward = maxi(q.ward, 170)
			if q.st in [St.STUN, St.HELD, St.BROKEN]: q.set_st(St.FREE, 0); q.lift = 0; if o.st == St.BREAK: o.set_st(St.RECOIL, 20)
			if dist() < 5.0 and not _untouchable(o) and o.st not in [St.FALLEN, St.DOWN]: o.set_st(St.RECOIL, 28); o.chain = 0; o.vel = (o.pos - q.pos).normalized() * 9.0
			return
		"mend": q.hp = minf(q.hpmax, q.hp + q.hpmax * .055); q.stam = q.s.stam; q.spent = false; q.venom = 0; q.bleed = 0; q.mire = 0; q.dazzle = 0; return
	var wide := o.pos.distance_to(q.maim) > MATE_R
	if wide or o.st == St.FALLEN or _untouchable(o):
		if wide or o.st == St.DODGE: ev("mate_miss", i); o.gauge = minf(100, o.gauge + 6)
	else:
		var strike: bool = m.role == "strike"; var dm: float = (10.5 if strike else 7.0) * (.52 + float(m.might) * .04) * (22.0 / (12.0 + o.s.guard)); var away := (o.pos - q.mpos).normalized() if o.pos.distance_to(q.mpos) > .1 else fwd(q.yaw)
		if strike and o.st != St.DOWN: o.set_st(St.STUN, 34); o.vel = away * 4.0; o.chain = 0; o.riposte = 0
		elif not strike: o.mire = maxi(o.mire, 210); _spend(o, 28.0); if o.st in [St.FREE, St.ATTACK, St.RECOIL]: o.set_st(St.STUN, 24); o.chain = 0
		hitstop = 6; ev("hit", 1 - i, {"h": strike, "d": 0, "a": dm, "mate": true}); _hurt(1 - i, dm)

func st_near(i: int) -> bool: return dist() < 4.5 and f[1 - i].st != St.FALLEN
func _hurt(i: int, a: float, direct := true) -> void:
	var o := f[i]; if o.st == St.FALLEN or over or o.roar > 0: return
	if o.ward > 0: a *= .5; if direct and st_near(i): f[1 - i].hp = maxf(1.0, f[1 - i].hp - a * .5)   # the wall gives half of it back
	o.hp -= a
	if not direct: o.hp = maxf(o.hp, 1.0)   # damage over time never steals the finish
	if o.hp <= 0 and o.heart: o.heart = false; o.hp = o.hpmax * .10; o.gauge = minf(100, o.gauge + 30); ev("heart", i); return
	if o.hp <= 0: o.hp = 0; _fall(i)
	elif o.champ != "" and o.phase == 0 and o.hp <= o.hpmax * .5: _second_wind(i)

## Champions do not fade. At half vitality they throw you off and fight by a different rule until the end.
func _second_wind(i: int) -> void:
	var q := f[i]; var o := f[1 - i]; q.phase = 1; q.roar = 44; q.set_st(St.RECOIL, 44); q.spent = false; q.stam = q.s.stam; q.gauge = minf(100, q.gauge + 25); q.buffer_t = 0; q.venom = 0; q.bleed = 0; q.mire = 0; q.dazzle = 0; q.lift = 0; o.lift = 0
	if o.st != St.FALLEN: o.set_st(St.RECOIL, 34); o.vel = (o.pos - q.pos).normalized() * 9.0; o.buffer_t = 0; o.chain = 0
	if q.champ == "root": hz_t = 90
	if swarm_on and q.champ in ["khepra", "emperor"]: cap_t[i] = mini(cap_t[i], 60); reserve[i] += 20
	hitstop = 0; ev("phase", i)
func yield_bout(i: int) -> void: if not over: f[i].hp = 0; _fall(i)   # giving up ends it; no molt argues with that
func _fall(i: int) -> void: f[i].set_st(St.FALLEN, 0); over = true; winner = 1 - i; hitstop = 0; ev("fallen", i)

func _separate() -> void:
	var d := f[1].pos - f[0].pos; var l := d.length()
	var pass_ := false; for q in f: if q.s.species == "odonax" and q.st == St.FRENZY: pass_ = true   # its passes go through, not around
	if l < BODY and not pass_: var n := d / l if l > .01 else Vector2.RIGHT; f[0].pos -= n * (BODY - l) * .5; f[1].pos += n * (BODY - l) * .5
	for q in f: q.pos = q.pos.limit_length(RADIUS - .5)

# ---- swarm. states: 0 seek, 1 windup, 2 stagger, 3 dying, 4 waiting to respawn
func _mob_hit(g: int, by: int, a: float, kick: Vector2) -> void:
	gh[g] -= a; gv[g] = kick
	if gh[g] <= 0:
		if g == cap[1 - by]: _cap_down(1 - by, by)
		gs[g] = 3; gt[g] = 0; var q := f[by]; q.kos += 1; q.gauge = minf(100, q.gauge + (2.6 if q.s.species == "formaul" else 1.3) * (1.0 + q.s.frenzy)); q.morale = minf(1, q.morale + .035); f[1 - by].morale = maxf(-1, f[1 - by].morale - .035); ev("ko", by, {"p": gp[g]})
	else: gs[g] = 2; gt[g] = 0

## a captain steps up from the reserve; while it lives its side bites harder
## The pit joins in. Each region has one hazard, always telegraphed for WARN ticks, and it spares nobody.
const WARN := 96
const HAZARDS := {
	"rotwood": {"r": 2.3, "live": 14, "hit": 8.0, "n": 1},      # a root slams up: damage and a stagger
	"ossuary": {"r": 2.7, "live": 330, "hit": 0.0, "n": 1},     # sinkhole: slow feet, draining stamina
	"gloamcap": {"r": 2.6, "live": 300, "hit": 0.0, "n": 1},    # spore cloud: venom while you stand in it
	"amber": {"r": 1.5, "live": 14, "hit": 6.0, "n": 3},        # three resin geysers in a line
}
var arena := ""; var hz: Array = []; var hz_t := 1100   # [x, y, age]
func _hazards() -> void:
	var h: Dictionary = HAZARDS[arena]; hz_t -= 1
	if hz_t <= 0:
		hz_t = rng.randi_range(620, 900); var hunt := -1; for i in 2: if f[i].phase and f[i].champ == "root": hunt = 1 - i
		if hunt >= 0: hz_t = rng.randi_range(230, 330)
		var c := f[rng.randi() % 2 if hunt < 0 else hunt].pos.lerp(f[0].pos.lerp(f[1].pos, .5), rng.randf_range(0, .6)); var a := rng.randf_range(0, TAU)
		for k in int(h.n): var p: Vector2 = (c + Vector2.from_angle(a) * (k - (h.n - 1) * .5) * 2.7).limit_length(RADIUS - 2.0); hz.append([p.x, p.y, -k * 14])
		ev("omen", 0, {"p": c})
	for z in hz:
		z[2] += 1; var p := Vector2(z[0], z[1]); var age: int = z[2] - WARN
		if age == 0:
			ev("quake", 0, {"p": p}); if swarm_on: for g in gp.size(): if gs[g] < 3 and gp[g].distance_to(p) < h.r and g not in cap and h.hit > 0: gs[g] = 3; gt[g] = 0; gv[g] = (gp[g] - p).normalized() * 6.0
		if age < 0 or age > h.live: continue
		for i in 2:
			var q := f[i]; if q.pos.distance_to(p) > h.r or q.st == St.FALLEN or (q.phase and q.champ == "root"): continue   # her own roots know her
			if h.hit > 0:
				if age == 0 and not _untouchable(q):
					_hurt(i, h.hit, false); ev("hit", i, {"h": true, "d": 0, "a": h.hit, "hz": true})
					if q.st != St.HELD: q.set_st(St.STUN, 34); q.chain = 0; q.vel = (q.pos - p).normalized() * 5.0
			elif arena == "ossuary":
				q.mire = 6; if tick % 6 == 0: q.stam = maxf(0, q.stam - 1.6)
			elif q.venom < 40: q.venom = 70
	hz = hz.filter(func(z): return z[2] < WARN + h.live)
func _captains() -> void:
	for i in 2:
		if cap[i] >= 0: continue
		cap_t[i] -= 1; if cap_t[i] > 0: continue
		for g in range(i * PER_SIDE, (i + 1) * PER_SIDE, 3):   # hunters only: captains come for the champion
			if gs[g] == 0: cap[i] = g; gh[g] = CAP_HP; ev("captain", i); break
func _cap_down(side: int, by: int) -> void:
	cap[side] = -1; cap_t[side] = 1500; var q := f[by]; q.gauge = minf(100, q.gauge + 22); q.stam = minf(q.s.stam, q.stam + 30); q.morale = minf(1, q.morale + .3); f[side].morale = maxf(-1, f[side].morale - .3); ev("rout", by, {"p": Vector2.ZERO})
	for g in range(side * PER_SIDE, (side + 1) * PER_SIDE): if gs[g] < 2: gs[g] = 2; gt[g] = -70; gv[g] = (gp[g] - q.pos).normalized() * 4.0   # the line runs
func _swarm() -> void:
	_captains()
	var busy := [0, 0]
	for g in gp.size(): if gs[g] == 1: busy[1 - g / PER_SIDE] += 1
	for g in gp.size():
		var side := g / PER_SIDE; gt[g] += 1; var foe := f[1 - side]; var p := gp[g]
		match gs[g]:
			0:
				# a third of each swarm hunts the champion, the rest hold the line against the other swarm
				var target := foe.pos; var stop := 1.2; var hunter := g % 3 == 0
				if not hunter:
					var m := (1 - side) * PER_SIDE + (g % PER_SIDE); target = gp[m] if gs[m] < 3 else Vector2((g % PER_SIDE - PER_SIDE * .5) * .8, (1 - side * 2) * 2.5); stop = .9; var cl := (target - f[0].pos.lerp(f[1].pos, .5)); if cl.length() < 5.0: target += cl.normalized() * (5.0 - cl.length()) if cl.length() > .1 else Vector2(5, 0)
				var d := target - p; var l := d.length(); var want := Vector2.ZERO
				if l > stop: want = d / l * 2.7
				elif l < stop * .7: want = -d / maxf(l, .01) * 1.4
				if hunter and busy[1 - side] >= 2 and l < 3.2: want = d.orthogonal().normalized() * (1.2 if g % 2 else -1.2) - d / maxf(l, .01) * .5
				gv[g] = gv[g].lerp(want, .12); if l > .1: gyaw[g] = lerp_angle(gyaw[g], _yaw(d), .15)
				if l <= stop + .25 and gt[g] > 70 and (not hunter or busy[1 - side] < 2): gs[g] = 1; gt[g] = 0; if hunter: busy[1 - side] += 1
			1:
				gv[g] = gv[g] * .8
				if gt[g] == 26:
					if g % 3 == 0:
						if p.distance_to(foe.pos) < (2.3 if g == cap[side] else 1.9) and not _untouchable(foe) and foe.st != St.FALLEN and not (foe.s.species == "phasmora" and foe.charge > 50):
							var a := 1.1 * (1.5 if f[side].s.species == "formaul" else 1.0) * (3.0 if f[side].fury > 0 else 1.0) * (3.2 if g == cap[side] else (1.3 if cap[side] >= 0 else 1.0)); if foe.st == St.ATTACK: a *= .5
							ev("nip", 1 - side); _hurt(1 - side, a, false)
					else:
						var m := (1 - side) * PER_SIDE + (g % PER_SIDE)
						if gs[m] < 3 and m != cap[1 - side] and gp[m].distance_to(p) < 1.7 and rng.randf() < .30: gs[m] = 3; gt[m] = 0; gv[m] = (gp[m] - p).normalized() * 3.0
				if gt[g] > 44: gs[g] = 0; gt[g] = -rng.randi_range(0, 60)
			2: gv[g] = gv[g] * .88; if gt[g] > 22: gs[g] = 0; gt[g] = 0
			3:
				gv[g] = gv[g] * .93
				if gt[g] > 46: gs[g] = 4; gt[g] = -rng.randi_range(20, 200); gp[g] = Vector2(0, 999); continue
			4:
				if gt[g] > 0 and reserve[side] > 0: reserve[side] -= 1; gs[g] = 0; gh[g] = 1.0; gt[g] = 0; gp[g] = _spawn(side); gv[g] = Vector2.ZERO
				continue
		p += gv[g] / 60.0
		if gs[g] < 3:
			var n := (g + 1 + tick % 7) % gp.size()   # cheap rolling separation: a few neighbours per tick
			for k in 3:
				var h := (n + k * 7) % gp.size()
				if h != g and gs[h] < 3: var v := p - gp[h]; var l := v.length(); if l < .75 and l > .001: p += v / l * (.75 - l) * .3
			for q in f: var v := p - q.pos; var l := v.length(); if l < .85 and l > .001: p += v / l * (.85 - l) * .5
		gp[g] = p.limit_length(RADIUS + .2)

# ---- LAN: the host simulates, the guest renders these
func snapshot() -> Array:
	var a := [tick, over, winner, hitstop, reserve + cap + [gh[cap[0]] if cap[0] >= 0 else 0.0, gh[cap[1]] if cap[1] >= 0 else 0.0]]
	for q in f: a.append([q.pos, q.yaw, q.vel, q.hp, q.stam, q.spent, q.gauge, q.stance, q.st, q.t, q.dur, q.locked, q.kind, q.dir, q.wind, q.act, q.chain, q.unblock, q.riposte, q.kos, q.morale, q.serial, q.venom, q.bleed, q.ward, q.fury, q.lift, q.mire, q.charge, q.dazzle, snappedf(q.horn, .1), q.mt, q.mpos, q.maim])
	var m := PackedByteArray(); m.resize(gp.size() * 7)   # 7 bytes a mite keeps a frame under one UDP packet
	for g in gp.size(): m.encode_s16(g * 7, int(gp[g].x * 2000)); m.encode_s16(g * 7 + 2, int(gp[g].y * 2000)); m[g * 7 + 4] = gs[g]; m[g * 7 + 5] = clampi(gt[g], 0, 255); m[g * 7 + 6] = int(fposmod(gyaw[g], TAU) / TAU * 255)
	a.append(m); a.append(hz); return a

func apply(a: Array) -> void:
	tick = a[0]; over = a[1]; winner = a[2]; hitstop = a[3]; reserve = a[4].slice(0, 2); cap = a[4].slice(2, 4)
	for i in 2: if cap[i] >= 0 and cap[i] < gh.size(): gh[cap[i]] = a[4][4 + i]
	for i in 2:
		var q := f[i]; var v: Array = a[5 + i]
		q.pos = v[0]; q.yaw = v[1]; q.vel = v[2]; q.hp = v[3]; q.stam = v[4]; q.spent = v[5]; q.gauge = v[6]; q.stance = v[7]; q.st = v[8]; q.t = v[9]; q.dur = v[10]; q.locked = v[11]; q.kind = v[12]; q.dir = v[13]; q.wind = v[14]; q.act = v[15]; q.chain = v[16]; q.unblock = v[17]; q.riposte = v[18]; q.kos = v[19]; q.morale = v[20]; q.serial = v[21]; q.venom = v[22]; q.bleed = v[23]; q.ward = v[24]; q.fury = v[25]; q.lift = v[26]; q.mire = v[27]; q.charge = v[28]; q.dazzle = v[29]; q.horn = v[30]; q.mt = v[31]; q.mpos = v[32]; q.maim = v[33]
	hz = a[8]; var m: PackedByteArray = a[7]; if m.size() != gp.size() * 7: return
	for g in gp.size():
		var np := Vector2(m.decode_s16(g * 7), m.decode_s16(g * 7 + 2)) / 2000.0; gv[g] = gv[g].lerp((np - gp[g]) * 30.0, .4) if np.distance_to(gp[g]) < 1.0 else Vector2.ZERO
		gp[g] = np; gs[g] = m[g * 7 + 4]; gt[g] = m[g * 7 + 5]; gyaw[g] = m[g * 7 + 6] / 255.0 * TAU
