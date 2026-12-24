class_name LinkLane
extends Control
## The link: discs drift along a silk thread toward your ring. Tap as each one lands. Bolt discs count triple,
## thorn discs must be left alone.
signal done(score: float)
signal struck(good: bool)
const PERFECT := .060; const GOOD := .135; const TRAVEL := 1.65
var notes: Array = []; var t := -1.0; var total := 0.0; var got := 0.0; var streak := 0; var pops: Array = []; var from := 0.0; var power := 60.0; var title := ""; var col := Ui.AMBER; var ended := false; var ring_k := 0.0; var auto := false; var ended_t := 0.0; var err := 0.0; var word := "Link"
func start(level: int, link_from: float, link_gain: float, name_: String, c: Color, sd: int, easy := false) -> void:
	Ui.fonts(); from = link_from; power = link_gain; title = name_; col = c; var rng := RandomNumberGenerator.new(); rng.seed = sd; var beat := 60.0 / clampf(92 + level * 3.0, 92, 150); var at := .9
	var n := 10 if easy else 14; var i := 0
	while i < n:
		var k := "thorn" if not easy and i > 2 and rng.randf() < .10 + level * .006 else ("bolt" if rng.randf() < .16 or i == n - 1 else "disc"); notes.append({"t": at, "k": k, "s": 0}); if k != "thorn": total += 3.0 if k == "bolt" else 1.0; i += 1
		at += beat * (1.0 if easy or rng.randf() < .62 else (.5 if rng.randf() < .55 else 1.5))
func _ready() -> void: Ui.full(self); mouse_filter = MOUSE_FILTER_STOP
func _input(e: InputEvent) -> void:
	if ended: return
	if (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION) or (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_SPACE, KEY_J, KEY_ENTER]): tap(); get_viewport().set_input_as_handled()
func tap() -> void:
	ring_k = 1.0; var b: Dictionary = {}; for n in notes: if n.s == 0 and absf(n.t - t) < GOOD and (b.is_empty() or absf(n.t - t) < absf(b.t - t)): b = n
	if b.is_empty(): Sfx.play("tick", -10); return
	if b.k == "thorn": b.s = 3; got = maxf(0, got - 1.0); streak = 0; Sfx.play("deny"); Sfx.haptic(60); _pop("Thorn", Ui.BLOOD); struck.emit(false); return
	var w := 3.0 if b.k == "bolt" else 1.0; var p := absf(b.t - t) < PERFECT; b.s = 1; got += w * (1.0 if p else .6); streak += 1; Sfx.play("link%d" % (mini(streak, 9) / 3 % 3), -4, 1.0 + minf(streak, 12) * .02, 0); Sfx.haptic(12); _pop("Perfect" if p else "Good", Ui.AMBER if p else Ui.BONE); struck.emit(true)
func _pop(s: String, c: Color) -> void: pops.append({"s": s, "c": c, "a": 0.0})
func score() -> float: return clampf(got / maxf(1, total), 0, 1)
func _process(d: float) -> void:
	t += d; ring_k = move_toward(ring_k, 0, d * 5)
	for n in notes:
		if n.s == 0 and auto and n.k != "thorn" and t >= n.t + err: tap()
		if n.s == 0 and t > n.t + GOOD: n.s = 2; if n.k != "thorn": streak = 0; _pop("Miss", Ui.DIM)
	for p in pops: p.a += d
	pops = pops.filter(func(p): return p.a < .6)
	if not ended and t > notes[-1].t + .5: ended = true; ended_t = 0
	if ended: ended_t += d; if ended_t > .7 and ended_t - d <= .7: done.emit(score())
	queue_redraw()
func _draw() -> void:
	var w := size.x; var y := size.y * .70; var x0 := w * .26; var x1 := w * .95; draw_rect(Rect2(0, y - 120, w, 240), Color(Ui.INK, .80)); draw_line(Vector2(0, y - 120), Vector2(w, y - 120), Color(col, .6), 2); draw_line(Vector2(0, y + 120), Vector2(w, y + 120), Color(col, .6), 2)
	var pts := PackedVector2Array(); for i in 41: var k := i / 40.0; pts.append(Vector2(lerpf(x0, x1, k), y + sin(k * 9 + t * 1.6) * 5 * sin(k * PI)))
	draw_polyline(pts, Color(Ui.BONE, .35), 2, true)
	for n in notes:
		var k: float = (n.t - t) / TRAVEL; if n.s != 0 or k > 1.05 or k < -.12: continue
		var p := Vector2(lerpf(x0, x1, k), y + sin(k * 9 + t * 1.6) * 5 * sin(clampf(k, 0, 1) * PI)); var a := clampf((1.05 - k) * 6, 0, 1)
		match n.k:
			"disc": draw_circle(p, 25, Color(col, .9 * a)); draw_arc(p, 25, 0, TAU, 32, Color(Ui.BONE, a), 3, true); draw_circle(p, 9, Color(Ui.INK, .6 * a))
			"bolt": draw_circle(p, 33, Color(Ui.ICE, .95 * a)); draw_arc(p, 33, 0, TAU, 32, Color(1, 1, 1, a), 4, true); draw_colored_polygon(PackedVector2Array([p + Vector2(4, -20), p + Vector2(-12, 4), p + Vector2(-1, 4), p + Vector2(-5, 20), p + Vector2(12, -5), p + Vector2(1, -5)]), Color(Ui.INK, a))
			"thorn": for i in 8: var v := Vector2.from_angle(i * TAU / 8 + t); draw_line(p + v * 12, p + v * 32, Color(Ui.BLOOD, a), 6, true)
			_: pass
		if n.k == "thorn": draw_circle(p, 16, Color(Ui.BLOOD.darkened(.4), a))
	var c := Vector2(x0, y); draw_arc(c, 42 + ring_k * 10, 0, TAU, 48, Color(1, .97, .9, .95), 6, true); draw_arc(c, 54 + ring_k * 14, 0, TAU, 48, Color(col, .4), 3, true)
	for p in pops: var k: float = p.a / .6; draw_string(Ui.bold, c + Vector2(-100, -66 - k * 30), p.s, HORIZONTAL_ALIGNMENT_CENTER, 200, 30, Color(p.c, 1 - k))
	var bw := w * .5; var bx := w * .25; var by := y - 176; var v := clampf((from + power * score()) / 100.0, 0, 1); draw_rect(Rect2(bx - 3, by - 3, bw + 6, 28), Color(0, 0, 0, .7)); draw_rect(Rect2(bx, by, bw, 22), Color("2a1f17")); draw_rect(Rect2(bx, by, bw * v, 22), col if v < 1 else Color.WHITE.lerp(col, .5 + .5 * sin(t * 14))); draw_rect(Rect2(bx, by, bw * from / 100.0, 22), Color(0, 0, 0, .25))
	draw_string_outline(Ui.display, Vector2(bx, by - 14), title, HORIZONTAL_ALIGNMENT_LEFT, bw, 34, 6, Color(0, 0, 0, .7)); draw_string(Ui.display, Vector2(bx, by - 14), title, HORIZONTAL_ALIGNMENT_LEFT, bw, 34, Ui.BONE); draw_string_outline(Ui.bold, Vector2(bx, by - 14), "%s %d%%" % [word, int(v * 100)], HORIZONTAL_ALIGNMENT_RIGHT, bw, 28, 6, Color(0, 0, 0, .7)); draw_string(Ui.bold, Vector2(bx, by - 14), "%s %d%%" % [word, int(v * 100)], HORIZONTAL_ALIGNMENT_RIGHT, bw, 28, col)
	if t < 1.2: draw_string(Ui.body, Vector2(0, y + 98), "Tap when a disc reaches the ring. Bolts count triple. Leave the thorns.", HORIZONTAL_ALIGNMENT_CENTER, w, 26, Color(Ui.BONE, clampf((1.2 - t) * 3, 0, 1)))
