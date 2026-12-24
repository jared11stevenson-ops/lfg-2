class_name Sanctuary extends Node3D
# Home. Feeding, grooming, fetch, training, sleep, medicine and foraging, plus the clock that never stops.
signal died(b: Dictionary, cause: String)
var ui: UI
var cam: Camera3D
var place: Place
var fx := FX.new()
var pets: Array[Pet] = []
var yaw := 0.0
var pitch := .16
var mode := {} # active hands-on mode: groom, play or train
var locked := false
var focus := Vector3(0, .8, 0)
var cam_p := Vector3(0, 2.4, 9)
var warned := {}
var late: Array = [] # deaths that happened during a time skip
var later: Array = [] # [seconds, Callable]
var save_t := 0.0
var clock := 0.0
var closed := false

func open(p: Place, c: Camera3D, u: UI) -> void: place = p; cam = c; ui = u; add_child(fx); refresh()
func refresh() -> void:
	for p in pets: p.b.queue_free()
	pets.clear()
	for r in Store.s.beasts: var p := Pet.new(r); p.b.set_rim(Color(place.c.rim)); add_child(p.b); pets.append(p)
	zones(); place.set_stones(Store.s.fallen); place.set_food("")
func zones() -> void:
	var k := 0
	for i in pets.size():
		var p := pets[i]
		if i == Store.s.active: p.zone = [-2.2, 2.2, -2.2, 1.3]
		else:
			p.zone = [4.2, 6.4, -4.6, -2.8] if k else [-5.6, -3.4, -4.8, -2.6]; k += 1
			if not p.placed: p.pos = Vector3((p.zone[0] + p.zone[1]) / 2, 0, (p.zone[2] + p.zone[3]) / 2)
		p.placed = true
var pet: Pet:
	get: return pets[Store.s.active] if pets.size() else null
func after(secs: float, f: Callable) -> void: later.append([secs, f])
func heart(p: Pet, n := 3) -> void: for i in n: after(i * .13, func() -> void: fx.quad(FX.HEART, p.b.bone(Beast.HEAD) + Vector3(randf_range(-.4, .4), .35 + randf() * .3, .3), 1.1, .42, Color("#ff5a6a"), 1.7, false, true, 0, 1, .7))
func say(m: String, k := "") -> void: ui.toast(m, k)
func finish() -> void: locked = false; Store.save(); ui.care()

# ---------- Care ----------
func feed(kind: String) -> void:
	var p := pet; var r := p.rec
	if locked: return
	if Store.s["items"][kind] < 1: return Snd.play("no")
	if r.need.food > 96: return say("%s is full." % r.name)
	Store.s["items"][kind] -= 1; locked = true; place.set_food(kind); ui.care(); var likes: Array = Data.SPECIES[r.key].likes; var like := kind in likes; var chew := {"k": 0.0}
	var eaten := func() -> void:
		p.turn_to = null; place.set_food(""); Store.bump(r.need, "food", 40 if like else 18); Store.bump(r.need, "joy", 9 if like else -6)
		if like: Store.bump(r, "bond", 3); heart(p); p.gesture("nuzzle")
		else: say("%s ate it, but would rather have %s." % [r.name, likes[0]])
		finish()
	var tick := func(dt: float, left: float) -> void:
		chew.k += dt; p.b.cur[Beast.JW] = .25 + .3 * sin(left * 16); place.food.scale = Vector3.ONE * clampf(left / 3.2, .05, 1)
		if chew.k > .32: chew.k = 0; Snd.play("eat"); fx.burst(p.b.mouth(), 3, Color({"meat": "#8a2a20", "fish": "#7a9aa8", "fruit": "#c8502a", "greens": "#6a9a30"}[kind]), 1.6, .035, .4, 9, 1, 0, false)
	p.go(Place.SPOT.bowl + Vector3(1.35 * p.b.sp_.scale, 0, .15), false, func() -> void: p.turn_to = -PI / 2; p.perform("eat", 3.6, eaten, tick))
func water() -> void:
	var p := pet; var r := p.rec
	if locked: return
	if r.need.water > 96: return say("%s isn’t thirsty." % r.name)
	locked = true; var sip := {"k": 0.0}
	var drunk := func() -> void: p.turn_to = null; r.need.water = 100.0; Store.bump(r, "bond", 1); finish()
	var tick := func(dt: float, left: float) -> void:
		sip.k += dt; p.b.cur[Beast.JW] = .12 + .12 * sin(left * 20)
		if sip.k > .28: sip.k = 0; Snd.play("sip"); fx.burst(p.b.mouth(), 3, Color("#a8dce8"), 1.4, .025, .35)
	p.go(Place.SPOT.trough + Vector3(-1.75 * p.b.sp_.scale, 0, .1), false, func() -> void: p.turn_to = PI / 2; p.perform("eat", 2.8, drunk, tick))
func heal() -> void:
	var p := pet; var r := p.rec
	if locked: return
	if Store.s["items"].med < 1: Snd.play("no"); return ui.pantry()
	if not r.sick and r.hp > 92: return say("%s is healthy. Save it." % r.name)
	Store.s["items"].med -= 1; r.sick = false; Store.bump(r, "hp", 45); Store.bump(r, "bond", 5); Snd.play("heal"); fx.burst(p.b.bone(Beast.CHEST), 34, Color("#a8f0b0"), 2.5, .045, 1.2, -2, 2); heart(p, 2); p.gesture("nuzzle"); say("%s is patched up." % r.name, "good"); finish()
func sleep() -> void:
	var p := pet; var r := p.rec
	if locked: return
	if r.need.rest > 92: return say("%s isn’t tired." % r.name)
	locked = true; var st := {"a": false, "b": false}
	var woke := func() -> void: p.turn_to = null; r.need.rest = maxf(r.need.rest, 90); finish(); say("%s slept. Everyone else got hungrier." % r.name if pets.size() > 1 else "%s slept." % r.name); check()
	var tick := func(_dt: float, left: float) -> void:
		if not st.a and left < 4.6: st.a = true; ui.fade(1)
		if not st.b and left < 2.6: st.b = true; late = Store.advance(.36, r); ui.care(); ui.fade(0)
	p.go(Place.SPOT.bed, false, func() -> void: p.turn_to = .5; p.perform("sleep", 6.5, woke, tick))
func forage() -> void:
	var p := pet; var r := p.rec
	if locked: return
	if r.need.rest < 12: return say("%s is too tired to forage." % r.name)
	locked = true
	var back := func() -> void:
		Store.bump(r.need, "rest", -14); Store.bump(r.need, "clean", -12); var got := [Data.SPECIES[r.key].likes.pick_random(), Store.FOODS.keys().pick_random()]; var c := 6 + randi() % 9
		for k in got: Store.s["items"][k] += 1
		Store.s.coins += c; late = Store.advance(.09); ui.fade(0); Snd.play("coin"); say("%s brought back %s, and %d coins." % [r.name, "two lots of " + got[0] if got[0] == got[1] else got[0] + " and " + got[1], c], "good"); p.go(Vector3.ZERO); finish(); check()
	p.go(Vector3(9, 0, -7), true, func() -> void: ui.fade(1); after(.9, back))

# ---------- Hands-on modes ----------
func begin(m: String, arg := "") -> void:
	if locked: return
	var p := pet; var r := p.rec
	if m == "play" and r.need.rest < 10: return say("%s needs sleep, not games." % r.name)
	if m == "train" and (r.need.rest < 20 or r.need.food < 12): return say("%s is too %s to train." % [r.name, "tired" if r.need.rest < 20 else "hungry"])
	mode = {"m": m, "arg": arg, "n": 0, "rub": 0.0, "s": 0.0, "t": 0.0, "cool": 0.0, "good": 0.0, "ready": false, "live": false, "chase": 0.0, "v": Vector3.ZERO, "full": false}; p.calm(); p.hold = true
	match m:
		"groom": p.go(Vector3(0, 0, .4), false, func() -> void: p.turn_to = .95); ui.mode("Rub every muddy patch.", "Done")
		"play": var b := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = .2; s.height = .4; s.radial_segments = 20; s.rings = 12; var mt := StandardMaterial3D.new(); mt.albedo_color = Color("#e8432a"); mt.emission_enabled = true; mt.emission = Color("#4a1208"); s.material = mt; b.mesh = s; b.position = Vector3(1, .2, 3); add_child(b); mode.ball = b; ui.mode("Tap the ground to throw the ball.", "Done")
		"train":
			locked = true; var M := mode
			p.go(Place.SPOT.post + Vector3(-1.62 * p.b.sp_.scale, 0, .1), true, func() -> void: p.turn_to = PI / 2; locked = false; M.ready = true; ui.ring(true))
			ui.mode("%s drill: tap when the ring closes on the mark." % Store.TRAIN[arg][0], "Stop")
func end() -> void:
	if mode.is_empty(): return
	var M := mode; var p := pet; mode = {}; locked = false; ui.ring(false); ui.mode(""); if M.has("ball"): M.ball.queue_free()
	if p == null: return
	p.hold = false; p.turn_to = null; var r := p.rec; var n: Dictionary = r.need
	if M.m == "groom" and M.rub > 20: p.gesture("shake"); if n.clean > 85: heart(p, 4)
	if M.m == "train" and M.n > 0:
		var gain := roundi(M.good / 5.0 * 3); var cap: int = r.lv * 3 + 3; var was: int = r.st[M.arg]; r.st[M.arg] = clampi(was + gain, was, maxi(cap, was)); for q in [["rest", 20], ["food", 8], ["water", 12], ["clean", 6]]: Store.bump(n, q[0], -q[1])
		var g: int = r.st[M.arg] - was; var nm: String = Store.TRAIN[M.arg][0]
		say("%s up by %d." % [nm, g] if g else "%s is maxed for level %d. Win fights to level up." % [nm, r.lv] if was >= cap else "No gain. Tap as the ring meets the mark.", "good" if g else ""); if g: Snd.play("level")
	Store.save(); ui.care()
func strike() -> void:
	var M := mode; if M.get("m") != "train" or not M.ready or M.cool > 0: return
	var e := absf(M.t - 1); var q := 2 if e < .07 else 1 if e < .17 else 0; M.good += q / 2.0; M.n += 1; M.cool = .5; pet.b.hold(["l1", "l2", "heavy"][M.n % 3], 3, 1.3); ui.ring_hit(q, M.n); Store.buzz(30 if q == 2 else 10)
	after(.09, func() -> void:
		if q: fx.hit(Place.SPOT.post + Vector3(-.35, 1.1, .3), Color("#ffe08a") if q > 1 else Color.WHITE, 1.3 if q > 1 else .7, 1); Snd.play("heavy" if q > 1 else "light"); fx.shake += q * .1
		else: Snd.play("whoosh"))

# ---------- Touch ----------
func tap(at: Vector2) -> void:
	var p := pet; var from := cam.project_ray_origin(at); var d := cam.project_ray_normal(at); if p == null: return
	if mode.get("m") == "train": return strike()
	if mode.get("m") == "play":
		if mode.live or d.y > -.02: return
		var g := from + d * (-from.y / d.y); g.x = clampf(g.x, -6.5, 6.5); g.z = clampf(g.z, -4, 3); var b: Node3D = mode.ball; b.position = Vector3(cam.position.x * .4, 1.4, 4.6); mode.v = Vector3((g.x - b.position.x) / .85, 5, (g.z - b.position.z) / .85); mode.live = true; mode.chase = 1.0; Snd.play("whoosh"); return
	if mode.size(): return
	for i in pets.size(): if i != Store.s.active and pets[i].ray(from, d) != null and p.ray(from, d) == null: return pick(i)
	if p.ray(from, d) != null and not p.busy():
		p.calm(); p.gesture("nuzzle"); p.wait = 3; Snd.voice(p.b.sp_.voice * .8, .7, .3); heart(p); Store.buzz(15)
		if p.pet_t <= 0: p.pet_t = 6; Store.bump(p.rec.need, "joy", 5); Store.bump(p.rec, "bond", 1.5); ui.care()
func pick(i: int) -> void:
	if locked or mode.size(): return
	Store.s.active = i; zones(); Snd.play("ui"); Store.save(); ui.care()
func drag(rel: Vector2, at: Vector2) -> void:
	if mode.get("m") == "groom":
		var p := pet; var h = p.ray(cam.project_ray_origin(at), cam.project_ray_normal(at))
		if h != null:
			var r := p.rec; var l := minf(40, rel.length()); mode.rub += l; mode.s += l; Store.bump(r.need, "clean", l * .032); Store.bump(r.need, "joy", l * .004); Store.bump(r, "bond", l * .0012)
			if mode.s > 34:
				mode.s = 0; Snd.play("scrub", .7); Store.buzz(6); for i in 4: fx.puffs.add(h + Vector3(randf_range(-.15, .15), randf_range(-.1, .1), randf_range(.05, .2)), Vector3(randf_range(-.5, .5), randf_range(.3, 1.1), randf_range(.2, .7)), Color(1, 1, 1, .8), randf_range(.06, .15), randf_range(.5, 1.1))
			if r.need.clean >= 100 and not mode.full: mode.full = true; Snd.play("ok"); ui.mode("Spotless.", "Done"); heart(p, 4)
			return
	yaw = clampf(yaw - rel.x * .004, -1.2, 1.2); pitch = clampf(pitch + rel.y * .003, .02, .6)
func check() -> void: var q := late; late = []; if q.size(): died.emit(q[0][0], q[0][1])

func update(dt: float, paused: bool) -> void:
	clock += dt; var p := pet
	for i in range(later.size() - 1, -1, -1):
		later[i][0] -= dt; if later[i][0] <= 0: var f: Callable = later[i][1]; later.remove_at(i); f.call()
	if closed: return
	fx.update(dt); if p == null: return
	p.pet_t -= dt
	if not paused:
		var dead := Store.advance(dt / Store.DAY); if dead.size(): end(); died.emit(dead[0][0], dead[0][1]); return
		for b in Store.s.beasts:
			var m := Store.mood(b); if m[1] == 3 and warned.get(b.id, "") != m[0]: warned[b.id] = m[0]; say("%s: %s." % [b.name, m[0].to_lower()], "bad"); Snd.play("no"); Store.buzz(80)
			if m[1] < 3: warned[b.id] = ""
	save_t += dt; if save_t > 5: save_t = 0; Store.save()
	place.set_time(Store.s.tod); Snd.heat = place.night; for q in pets: q.update(dt)
	match mode.get("m", ""):
		"play": _play(dt, p)
		"train": _train(dt)
	if closed: return
	var m: String = mode.get("m", ""); var D := 4.6 if m == "groom" else 8.2 if m == "play" else 6.4; var F := Vector3(p.pos.x - (.55 if m == "" else 0.0), .73, p.pos.z); if m == "play": F = Vector3(p.pos.x * .4, .6, p.pos.z * .3 - .5)
	focus = focus.lerp(F, 1 - exp(-2.6 * dt)); var pt := pitch + (.12 if m == "play" else 0.0); var yw := yaw + sin(clock * .13) * .06; cam_p = cam_p.lerp(Vector3(focus.x + sin(yw) * cos(pt) * D, maxf(.35, focus.y + .25 + sin(pt) * D), focus.z + cos(yw) * cos(pt) * D), 1 - exp(-5 * dt)); cam.look_at_from_position(cam_p + Vector3(sin(clock * 70) * fx.shake * .1, 0, 0), focus)
func _play(dt: float, p: Pet) -> void:
	var M := mode; var b: MeshInstance3D = M.ball
	if M.live:
		var v: Vector3 = M.v; v.y -= 11 * dt; b.position += v * dt
		if b.position.y < .2:
			b.position.y = .2
			if v.y < -1: v = Vector3(v.x * .75, v.y * -.55, v.z * .75); Snd.play("land", .5)
			else: v *= exp(-3 * dt)
		M.v = v; b.rotation += Vector3(v.z, 0, -v.x) * dt * 4; M.chase += dt; var to := Vector3(b.position.x, 0, b.position.z)
		if p.goal == null or M.chase > .15: M.chase = 0; p.go(to + (p.pos - to).normalized() * .95, true)
		if Vector2(to.x - p.pos.x, to.z - p.pos.z).length() < 1.35 and b.position.y < 1.2:
			M.n += 1; M.live = false; p.calm(); p.gesture("hop" if M.n % 2 else "l1"); Snd.play("pop"); Snd.voice(p.b.sp_.voice * 1.2, .3, .3); Store.buzz(20); var r := p.rec; Store.bump(r.need, "joy", 13); Store.bump(r.need, "rest", -3); Store.bump(r.need, "clean", -1.5); Store.bump(r, "bond", 2.5); heart(p, 2); ui.care(); ui.mode("%s is delighted." % r.name if r.need.joy > 97 else "Caught it. Throw again.", "Done")
	elif M.n: b.position = b.position.lerp(p.b.mouth(), 1 - exp(-9 * dt))
func _train(dt: float) -> void:
	var M := mode; if not M.ready: return
	if M.cool > 0:
		M.cool -= dt; if M.cool <= 0: M.t = 0; if M.n >= 5: return end()
	else:
		M.t += dt * (.85 + M.n * .13)
		if M.t > 1.25: M.n += 1; M.t = 0; ui.ring_hit(0, M.n); if M.n >= 5: return end()
	ui.ring_set(M.t)
func close() -> void:
	if mode.size(): mode.m = "x"; end()
	closed = true
