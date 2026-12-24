class_name Hud extends Control
# Fight overlay, drawn in one pass: health, guard and fury bars, clock, combo counters and announcements.
var F: Fight
var inset := 0.0
var combos := [[0, 0.0, 0.0], [0, 0.0, 0.0]] # hits, damage, seconds left
var pops := [["", 0.0], ["", 0.0]]
var no := [0.0, 0.0]
var big_ := ["", 0.0, 1.0, false]
var card_ := ["", "", 0.0, 0]
var ult_ := ["", 0.0]
func _ready() -> void: mouse_filter = MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(PRESET_FULL_RECT)
func combo(s: int, n: int, d: float) -> void: combos[s] = [n, d, 1.25]
func pop(m: String, s: int) -> void: pops[s] = [m, 1.1]
func nope(s: int) -> void: no[s] = .3; Snd.play("no")
func big(m: String, ko := false) -> void: big_ = [m, 2.4 if ko else 1.05, 2.4 if ko else 1.05, ko]
func card(f: Fighter) -> void: card_ = [f.name, str(f.o.boss) if f.o.get("boss") else "Level %d %s" % [f.o.get("lv", 1), UI.kin(f.key)], 1.05, f.side]
func ult(f: Fighter) -> void: ult_ = [f.beast.sp_.ult, 1.25]
func clear() -> void: for i in 2: combos[i][2] = 0.0; pops[i][1] = 0.0
func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	for i in 2: combos[i][2] -= dt; pops[i][1] -= dt; no[i] -= dt
	big_[1] -= dt; card_[2] -= dt; ult_[1] -= dt; queue_redraw()
func _skew(x: float, y: float, w: float, h: float, c: Color, sk := 9.0) -> void: if w > .5: draw_colored_polygon(PackedVector2Array([Vector2(x + sk, y), Vector2(x + w + sk, y), Vector2(x + w, y + h), Vector2(x, y + h)]), c)
func _text(p: Vector2, s: String, f: Font, sz: int, c: Color, align := 0, sh := Color(0, 0, 0, .55), off := 3.0) -> void:
	var w := f.get_string_size(s, 0, -1, sz).x; p.x -= w * align * .5; draw_string(f, p + Vector2(0, off), s, 0, -1, sz, Color(sh, sh.a * c.a)); draw_string(f, p, s, 0, -1, sz, c)
func _draw() -> void:
	if F == null: return
	var W := size.x; var pad := 30 + inset; var bw := W / 2 - 74 - pad; var ink := UI.INK
	for i in 2:
		var a := F.f[i]; var L := i == 0; var x := pad if L else W / 2 + 74; var sk := 9.0 if L else -9.0; var h := clampf(a.hp / a.vmax, 0, 1); var lg := clampf(a.lag / a.vmax, 0, 1)
		_text(Vector2(x + 6 if L else x + bw - 6, 44), a.name, UI.display, 28, ink, 0 if L else 2)
		for k in 2: var q := (x + bw - 24 - k * 28) if L else (x + 4 + k * 28); _skew(q - 2, 22, 22, 22, ink, sk * .6); _skew(q + 1, 25, 16, 16, UI.GOLD if k < a.wins else UI.DEEPER, sk * .5)
		_skew(x - 3, 53, bw + 6, 36, ink, sk); _skew(x, 56, bw, 30, UI.DEEPER, sk)
		_skew(x + bw * (1 - lg) if L else x, 56, bw * lg, 30, UI.HOT, sk); var hx := x + bw * (1 - h) if L else x; _skew(hx, 56, bw * h, 30, Color("#e8602a") if h < .28 else Color("#e89a1e"), sk); _skew(hx + sk * .5, 56, bw * h, 15, Color("#ff9a6a") if h < .28 else UI.GOLD.lightened(.25), sk * .5)
		var gw := bw * .6; var g := a.grd / 100; _skew(x + bw - gw if L else x, 95, gw, 10, Color(UI.DEEPER, .8), sk * .3); _skew(x + bw - gw * g if L else x, 95, gw * g, 10, Color("#ff705a") if g < .3 else UI.SKY, sk * .3)
		var full := a.fury >= 100; var fy := a.fury / 100; var fx := x + bw - gw if L else x; _skew(fx - 2, 110, gw + 4, 20, UI.HOT if no[i] > 0 else ink, sk * .6); _skew(fx, 112, gw, 16, UI.DEEPER, sk * .5); _skew(fx + gw * (1 - fy) if L else fx, 112, gw * fy, 16, Color("#ffb040").lerp(Color("#fff0a0"), .5 + .5 * sin(Time.get_ticks_msec() * .012)) if full else Color("#3fc0bc"), sk * .5)
		if not full:
			for k in [1, 2]: var q: float = k * Fighter.FURY_COST / 100; draw_rect(Rect2(fx + gw * (1 - q) if L else fx + gw * q, 112, 3, 16), UI.DEEPER)
		else: _text(Vector2(fx + gw / 2, 152), "Ultimate ready", UI.bold, 20, UI.GOLD, 1)
		var ex := pad + 10 if L else W - pad - 10; var al := 0 if L else 2; var C: Array = combos[i]
		if C[2] > 0: var e := clampf(C[2] * 4, 0, 1); var z := int(66 * (1 + .3 * clampf((C[2] - 1.12) / .13, 0, 1))); _text(Vector2(ex, 270), "%d hits" % C[0], UI.display, z, Color(ink, e), al, Color("#7a2412"), 5); _text(Vector2(ex, 304), "%d damage" % roundi(C[1]), UI.bold, 24, Color(ink, e), al)
		if pops[i][1] > 0: _text(Vector2(ex, 196), pops[i][0], UI.display, 32, Color(UI.GOLD, clampf(pops[i][1] * 5, 0, 1)), al)
	_text(Vector2(W / 2, 84), str(F.time), UI.display, 52, ink, 1)
	if big_[1] > 0:
		var q: float = big_[2] - big_[1]; var z := lerpf(1.7, 1, clampf(q / .15, 0, 1)); var a := clampf(q / .12, 0, 1) * clampf(big_[1] * 5, 0, 1); _text(Vector2(W / 2, size.y * .5), big_[0], UI.display, int(128 * z), Color(Color("#ffe089") if big_[3] else ink, a), 1, Color("#7a2412"), 8)
	if card_[2] > 0: var a := clampf((1.05 - card_[2]) * 6, 0, 1) * clampf(card_[2] * 6, 0, 1); var R: bool = card_[3] == 1; var x := W - pad - 30 if R else pad + 30.0; x += (1 - a) * (50 if R else -50); _text(Vector2(x, size.y * .80), card_[0], UI.display, 84, Color(ink, a), 2 if R else 0, Color("#7a2412"), 6); _text(Vector2(x, size.y * .80 + 40), card_[1], UI.bold, 26, Color(ink, a), 2 if R else 0)
	if ult_[1] > 0: var a := clampf((1.25 - ult_[1]) * 6, 0, 1) * clampf(ult_[1] * 5, 0, 1); _text(Vector2(W / 2, size.y * .86), ult_[0], UI.display, 78, Color(ink, a), 1, Color("#7a2412"), 6)
