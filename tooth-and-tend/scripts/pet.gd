class_name Pet extends RefCounted
# An animal at home: wanders, sits, naps, and shows how it feels. `rec` is its entry in the save.
var rec: Dictionary
var b: Beast
var pos := Vector3(randf_range(-1, 1), 0, randf_range(-1, .5))
var yaw := randf_range(-.8, .8)
var v := 0.0
var goal = null
var run := false
var done := Callable()
var wait := 1.0
var act := {}
var zone := [-2.2, 2.2, -2.4, 1.4]
var turn_to = null
var hold := false
var placed := false
var pet_t := 0.0
func _init(r: Dictionary) -> void: rec = r; b = Beast.new(r.key, Data.COATS[r.key][r.coat]); b.stiff = 7; sync(1)
func sync(dt: float) -> void: b.dirt = lerpf(b.dirt, clampf(1.05 - rec.need.clean / 85, 0, 1), 1 - exp(-4 * dt)); b.wound = clampf(.9 - rec.hp / 80, 0, 1)
func go(p: Vector3, fast := false, cb := Callable()) -> void: goal = p; run = fast; done = cb; act = {}; b.eyes_shut = 0
func perform(base: String, secs: float, cb := Callable(), tick := Callable()) -> void: act = {"base": base, "t": secs, "done": cb, "tick": tick}; goal = null
func gesture(n: String) -> void: b.play(n, .85)
func busy() -> bool: return done.is_valid() or (act.size() and act.done.is_valid())
func calm() -> void: goal = null; act = {}; done = Callable()
func update(dt: float) -> void:
	var n: Dictionary = rec.need; sync(dt); var want := 0.0; b.wag = n.joy > 62 and rec.bond > 40
	if goal != null:
		var q: Vector3 = goal - pos; var dist := Vector2(q.x, q.z).length(); var a := angle_difference(yaw, atan2(q.x, q.z)); yaw += clampf(a, -4.2 * dt, 4.2 * dt); want = 0.0 if dist < .12 else minf(5.2 if run else 1.55, dist * 2.6 + .3) * clampf(1.25 - absf(a), 0, 1); b.base = "stand"
		if dist < .14: goal = null; var f := done; done = Callable(); wait = randf_range(1.5, 5); if f.is_valid(): f.call()
	elif act.size():
		var A := act; b.base = A.base; A.t -= dt; if A.tick.is_valid(): A.tick.call(dt, A.t)
		if A.t <= 0: act = {}; b.base = "stand"; b.eyes_shut = 0; wait = 1.5; if A.done.is_valid(): A.done.call()
	elif not hold:
		wait -= dt
		if wait < 0:
			var q := randf()
			if rec.hp < 30 or rec.sick or n.rest < 14: perform("rest", randf_range(6, 11))
			elif q < .45: go(Vector3(randf_range(zone[0], zone[1]), 0, randf_range(zone[2], zone[3])), n.joy > 70 and q < .1)
			elif q < .62: perform("sit", randf_range(4, 8))
			elif q < .72: perform("rest", randf_range(5, 9))
			elif q < .8: gesture("shake"); wait = 3
			elif q < .86 and n.joy > 55: gesture("hop"); wait = 2
			else: wait = randf_range(2, 4)
	if turn_to != null and goal == null: yaw += angle_difference(yaw, turn_to) * (1 - exp(-5 * dt))
	b.shiver = .35 if rec.hp < 25 and goal == null else 0.0
	if b.base == "sleep": b.eyes_shut = 1
	elif act.is_empty(): b.eyes_shut = .45 if n.rest < 14 else 0.0
	v = lerpf(v, want, 1 - exp(-9 * dt)); pos += Vector3(sin(yaw), 0, cos(yaw)) * v * dt; b.speed = v; b.position = pos; b.rotation.y = yaw; b.update(dt)
	if b.base == "stand" and goal == null and b.clip.is_empty(): b.cur[Beast.NP] -= ((.35 if n.joy < 25 else 0.0) + (.3 if rec.hp < 40 else 0.0)) * dt * 6
# Closest point where a ray touches the body, or null.
func ray(from: Vector3, d: Vector3):
	var best = null; var bd := 1e9
	for q in [[Beast.HIPS, .46], [Beast.SPINE, .46], [Beast.CHEST, .5], [Beast.NECK, .38], [Beast.HEAD, .34]]:
		var c := b.bone(q[0]); var r: float = q[1] * b.sp_.scale * (b.sp_.rib / .24); var k := (c - from).dot(d); var h := r * r - (from + d * k - c).length_squared()
		if h >= 0 and k - sqrt(h) < bd: bd = k - sqrt(h); best = from + d * bd
	return best
