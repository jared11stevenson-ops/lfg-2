class_name Fighter extends RefCounted
# One combatant: input buffer, state machine and frame data, stepped at 60 Hz.
const SPECIAL := {"wolf": "rush", "tiger": "shadow", "bear": "quake", "lion": "roar", "rhino": "jugger", "gorilla": "boulder"}
const AURA := {"wolf": "#9fd8ff", "tiger": "#ff9a3a", "bear": "#e8b070", "lion": "#ffd050", "rhino": "#d8e0c0", "gorilla": "#c8d0ff"}
const FURY_COST := 34.0
const WALL := 8.6
const GRAV := 24.0
const DT := 1.0 / 60.0

class Pad:
	var l := false
	var r := false
	var u := false
	var d := false
	var g := false
	var buf := {}
	var tapped := {"l": -99, "r": -99}
	var f := 0
	var dash_dir := 0
	var queued := 0 # a second quick Light tap waits its turn, so fast tapping still gives the full combo
	func press(n: String) -> void: buf[n] = 9
	func tap(n: String) -> void:
		if n == "light": queued = 1 if has(n) else 0; buf[n] = 16
		else: press(n)
	func has(n: String) -> bool: return buf.get(n, 0) > 0
	func take(n: String) -> bool:
		if has(n):
			buf[n] = 18 if n == "light" and queued else 0
			if n == "light": queued = 0
			return true
		return false
	func dir(n: String, on: bool) -> void:
		var was: bool = get(n)
		if on and not was:
			if n == "l" or n == "r":
				if f - tapped[n] < 15: press("dash"); dash_dir = -1 if n == "l" else 1
				tapped[n] = f
			elif n == "u": press("jump")
		set(n, on)
	func feed(a: String, on: bool) -> void:
		if a in ["l", "r", "u", "d", "g"]: dir(a, on)
		elif on: tap(a)
	func tick() -> void: f += 1; for k in buf: if buf[k] > 0: buf[k] -= 1
	func clear() -> void: l = false; r = false; u = false; d = false; g = false; queued = 0; buf.clear()

var o: Dictionary
var key: String
var name: String
var side: int
var pad := Pad.new()
var beast: Beast
var aura: Color
var vmax := 100.0
var start := 100.0
var atk := 1.0
var def := 1.0
var spd := 1.0
var fury_gain := 1.0
var half := 1.0
var wins := 0
var fury := 0.0
var wind := false
var x := 0.0
var y := 0.0
var vx := 0.0
var vy := 0.0
var dir := 1
var yaw := 0.0
var state := "idle"
var t := 0
var hp := 1.0
var lag := 1.0
var grd := 100.0
var mv := {}
var mname := ""
var stun := 0
var combo_n := 0
var combo_d := 0.0
var inv := 0
var jug := 0
var hit_n := 0
var next_hit := 0
var stop := 0
var move_id := 0
var guard_t := 0
var done := false
var hard := false
var bounce := false
var dd := 1
var custom := ""

func _init(opt: Dictionary, sd: int) -> void:
	o = opt; key = o.key; name = o.name; side = sd; var s: Dictionary = Data.SPECIES[key]; var lv: int = o.get("lv", 1); var st: Dictionary = o.get("st", {}); var c: Dictionary = o.get("cond", {"atk": 1.0, "def": 1.0, "spd": 1.0, "start": 1.0, "fury": 1.0}); var size: float = o.get("size", 1.0)
	beast = Beast.new(key, o.get("coat", {}), size); beast.anger = 1; beast.stiff = 16; beast.dirt = o.get("dirt", 0.0); beast.wound = o.get("wound", 0.0); aura = Color(AURA[key])
	vmax = 112 * s.stats.hp * (1 + .06 * (lv - 1)) * (1.12 if o.get("boss") else 1.0); start = vmax * c.start; atk = s.stats.atk * (1 + .045 * (lv - 1) + .03 * st.get("pow", 0)) * c.atk; def = (1 + .02 * (lv - 1) + .03 * st.get("grd", 0)) * c.def; spd = s.stats.spd * (1 + .012 * st.get("spd", 0)) * c.spd; fury_gain = c.fury * (1 + .03 * st.get("hrt", 0))
	half = s.half * s.scale * size * 1.02; wind = o.get("wind", false); reset()
func reset() -> void:
	var s := 1 if side else -1; x = s * 2.7; y = 0; vx = 0; vy = 0; dir = -s; yaw = face(); state = "idle"; t = 0; hp = start; lag = start; grd = 100; mv = {}; stun = 0; release(); inv = 0; stop = 0; bounce = false; custom = ""; beast.clip = []; beast.dead = false; beast.eyes_shut = 0; beast.fade = 0
func face() -> float: return dir * (PI / 2 - .24)
func to(s: String, at := 0) -> void: state = s; t = at; if s != "atk": mv = {}
func neutral() -> bool: return state == "idle" or state == "guard"
func air() -> bool: return y > .02
func release() -> void: combo_n = 0; combo_d = 0; jug = 0
func gain(v: float) -> void: fury = minf(100, fury + v)
func voice() -> float: return beast.sp_.voice

func begin(nm: String, F: Fight) -> bool:
	if nm == "ult":
		if fury < 100 or F.cine.size(): return false
		F.start_ult(self); return true
	var m: Dictionary
	if nm == "special":
		if fury < FURY_COST: return false
		fury -= FURY_COST; m = Data.MOVES[SPECIAL[key]]; F.fx.wave(beast.bone(Beast.CHEST), aura, 3); Snd.voice(voice(), .5, .4); F.pop(beast.sp_.special, side)
	else: m = Data.MOVES[nm]
	if m.has("cost"):
		if grd < m.cost * .5: return false
		grd = maxf(1, grd - m.cost)
	to("atk"); mv = m; mname = nm; done = false; hit_n = 0; move_id += 1; next_hit = 0; if m.has("hop"): vy = 0
	Snd.play("whoosh", .7); return true
func _heavy() -> String: return "launch" if pad.u or pad.d else "pounce" if (pad.r if dir > 0 else pad.l) else "heavy"
func peek() -> String:
	for n in ["ult", "special", "grab"]: if pad.has(n): return n
	if pad.has("heavy"): return _heavy()
	if pad.has("light"): return "sweep" if pad.d else "light"
	return ""
func read() -> String:
	var a := peek()
	if a: pad.take("heavy" if a in ["launch", "pounce", "heavy"] else "light" if a in ["sweep", "light"] else a)
	return a

func step(F: Fight) -> void:
	var op := F.other(self); var p := pad; p.tick()
	if stop > 0: stop -= 1; return
	t += 1; if inv > 0: inv -= 1
	var m := mv
	if neutral() and not air(): dir = 1 if op.x > x else -1
	if state != "guard" and state != "blockstun": grd = minf(100, grd + .32)
	guard_t = guard_t + 1 if p.g else 0
	match state:
		"idle", "guard": _ground(F, p)
		"dash":
			vx *= .935; var a := peek() if t > 12 and dd == dir else ""
			if a: read()
			if a and begin("l1" if a == "light" else a, F): pass
			elif t > 19: to("idle")
		"jump":
			var a := read()
			if a in ["special", "ult", "grab"]: p.press(a)
			elif a: var v := vx; begin("air", F); vx = v
		"atk": _attack(F, op, m, p)
		"hit", "blockstun": vx *= .90; if t >= stun: to("idle"); release()
		"stun": vx *= .85; if t >= stun: to("idle"); grd = 60; release()
		"float":
			vx *= .985
			if not air() and vy <= 0 and t > 3:
				if bounce: bounce = false; vy = 4.2
				else: to("ko" if hp <= 0 else "down"); Snd.play("land"); F.fx.dust(Vector3(x, .1, 0), 12); F.fx.shake += .12
		"down": vx *= .84; inv = 2; if t > 26: to("getup"); release()
		"getup":
			inv = 4; if p.g: guard_t = 9
			if t > 17: to("idle")
		"ko": vx *= .88; inv = 99
		"win", "intro", "held": vx *= .8
	if air() or vy > 0:
		vy -= (GRAV * .8 * (1 + jug * .09) if state == "float" else GRAV) * DT; y += vy * DT
		if y <= 0:
			y = 0; vy = 0
			if state == "jump" or mv.has("airborne"): to("idle"); Snd.play("land", .7); F.fx.dust(Vector3(x, .1, 0), 7)
	x += vx * DT
	if absf(x) > WALL:
		if state == "float" and absf(vx) > 6: vx *= -.5; vy = 5; F.fx.hit(Vector3(x, y + .8, 0), Color("#fff0d0"), 1.1); F.fx.shake += .3; Snd.play("heavy"); hurt(4, F)
		x = clampf(x, -WALL, WALL)

func _ground(F: Fight, p: Pad) -> void:
	var held := p.g and not air()
	if held and state != "guard": to("guard")
	elif not held and state == "guard": to("idle")
	var a := read()
	if a:
		if begin("l1" if a == "light" else a, F): return
		if a == "ult" or a == "special": F.nope(self)
	if p.take("dash"):
		var q := p.dash_dir if p.dash_dir else -1 if p.l else 1 if p.r else -dir; p.dash_dir = 0
		if grd > 14: grd -= 14; to("dash"); dd = q; vx = q * 11.5 * spd; inv = 9; Snd.play("whoosh"); F.fx.dust(Vector3(x, .1, 0), 6); return
	if p.take("jump"): to("jump"); vy = 9.2; vx = (1 if p.r else -1 if p.l else 0) * 5 * spd; F.fx.dust(Vector3(x, .1, 0), 6); return
	var w := int(p.r) - int(p.l); vx = lerpf(vx, (w * (4.3 if w == dir else 3.2) * spd) if state == "idle" else 0.0, 1 - exp(-16 * DT))

func _attack(F: Fight, op: Fighter, m: Dictionary, p: Pad) -> void:
	var v := vx * .86; var L: Array = m.get("lunge", [])
	if L.size() and t >= L[0] and t <= L[1] and not (m.has("stopOnHit") and done): v = dir * L[2] * (.6 + .4 * spd)
	if not m.has("airborne"): vx = v
	if m.has("hop") and t == m.s - 1: vy = m.hop
	if m.has("blink"):
		beast.fade = smoothstep(0, 1, t / 10.0 if t < m.blink else (24 - t) / 9.0)
		if t == 4 or t == m.blink: for i in 20: F.fx.puffs.add(Vector3(x + randf_range(-.8, .8), randf_range(.2, 1.3), randf_range(-.4, .4)), Vector3(randf_range(-1, 1), randf_range(.2, 1.6), 0), Color(.03, .025, .04, .7), .6, .7, 0, 2, .8)
		if t == m.blink: x = clampf(op.x + dir * (half + op.half + .25), -WALL, WALL); dir = 1 if op.x > x else -1; yaw = face()
	var shot: String = m.get("shot", "")
	if shot and (t in m.shots if m.has("shots") else t == m.s): F.shoot(self, shot)
	if m.dmg > 0 and t >= m.s and t < m.s + m.a and (not done or (m.has("multi") and hit_n < m.hits and t >= next_hit)): F.try_hit(self, op, m)
	if mv.is_empty(): return
	if t == m.s and m.get("big", 0) and not air() and not m.has("up"): F.fx.dust(Vector3(x + dir * 1.1, .08, 0), 8)
	if t == m.s and (not shot or shot == "quake") and m.limb != "mouth": var at := limb(m); F.fx.slash(Vector3(x + dir * (half + .25), at.y, .55), aura, dir, -1.1 * dir if m.get("big", 0) else .4 if m.clip == "l2" else -.3, 3.0 if m.get("big", 0) else 2.3)
	if (done and t >= m.s + 2) or t > m.s + m.a + 7:
		var a := peek()
		if a == "light": a = {"l1": "l2", "l2": "l3"}.get(m.clip, "")
		if a and a in m.chain:
			read(); if (a != "ult" or fury >= 100) and begin(a, F): return
		if done and "jump" in m.chain and p.take("jump"): to("jump"); vy = 9.4; vx = dir * 3.5; return
	if t >= m.r and not (m.has("airborne") and air()): to("idle"); return
	if m.has("stopOnHit") and done and t < 60: t = 60

func hurt(d: float, F: Fight) -> void:
	if hp <= 0: return
	hp -= d
	if hp > 0: return
	if wind: wind = false; hp = vmax * .12; F.pop("Second wind", side); F.fx.parry(beast.bone(Beast.CHEST)); gain(40)
	else: hp = 0; F.ko(self)
func limb(m: Dictionary) -> Vector3: return beast.mouth() if m.limb == "mouth" else beast.bone((Beast.FR if m.limb == "fr" else Beast.FL) + 2)

func pose(dt: float) -> void:
	var b := beast; var s := state; b.speed = 0; b.lean = 0; var base := "fight"; var staged := s in ["intro", "win", "cine"]
	if s == "atk":
		var f := float(t); if mv.has("loopClip") and f > 6 and f < mv.s + mv.a: f = 6 + fmod(f - 6, mv.multi) / mv.multi * 13
		if mv.has("blink"): f = maxf(0, f - 14)
		b.hold(mv.clip, minf(f, Beast.clip_len(mv.clip) - .01)); if mv.has("airborne"): base = "air"
	elif not staged: b.clip = []
	match s:
		"idle", "dash": b.speed = vx * dir
		"guard", "blockstun": base = "guard"
		"jump": base = "air"
		"hit": base = "hurtHi" if hard else "hurt"
		"stun": base = "stun"; b.lean = sin(t * .12) * .15
		"held": base = "hurtHi"
		"float": base = "float"
		"down", "ko": base = "down"
	b.dead = s == "ko"; b.eyes_shut = 1.0 if s == "ko" or s == "down" else .5 if s == "stun" else 0.0; b.base = custom if custom else base
	var jolt := stop > 0 and (s == "hit" or s == "float"); b.shiver = 1.0 if jolt else 0.0; yaw += angle_difference(yaw, face()) * (1 - exp(-12 * dt))
	b.position = Vector3(x + (sin(Time.get_ticks_msec() * .12) * .035 if jolt else 0.0), y, 0); b.rotation.y = yaw; b.update(dt * .05 if stop > 0 else dt, staged)
	lag = lerpf(lag, hp, 1 - exp(-4 * dt)) if hp < lag and combo_n == 0 else maxf(lag, hp)
