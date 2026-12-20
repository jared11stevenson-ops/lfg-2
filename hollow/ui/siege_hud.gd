class_name SiegeHud
extends Control
## Night Siege HUD, its own layer over the normal HUD (which it leaves alone):
## a night plate top-centre (phase, wave, hearth, gates), The Knocker's plate, wave/dusk banners,
## edge arrows toward gates under attack, the touch-first prep build mode (overhead view, glowing ward
## marks: tap one -> a small radial of ward kinds with their cost; READY) and the dawn card.
## Drawn immediate-mode in 2340x1080 canvas space, styled with UiTheme/Widgets.

var siege: Siege
var m := {"l": 60.0, "r": 60.0, "t": 34.0, "b": 34.0}
var serif: Font
var _t := 0.0
var _sel := -1                  # selected ward spot (prep)
var _radial: Array = []         # [kind, centre, r]
var _buttons: Array = []        # [id, Rect2]
var _banner := ""
var _banner_sub := ""
var _banner_t := 0.0
var _banner_col := Color(1, 0.7, 0.45)
var _hearth_lag := 1.0
var _boss_lag := 1.0
var _press := ""
var _hint_t := 0.0

const KINDS := ["salt", "caltrops", "brazier"]

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	serif = UiTheme.serif()
	m = UiTheme.safe_margins(get_viewport(), 60.0)
	if siege:
		siege.phase_changed.connect(_on_phase)
		siege.wave_started.connect(_on_wave)
		_on_phase(siege.phase)

func _on_phase(p: String) -> void:
	match p:
		"dusk":
			_show_banner("NIGHT IS COMING", "The bell rings. The milepost is shut until dawn.", Color(1, 0.7, 0.45))
		"prep":
			_show_banner("SET THE WARDS", "Tap a glowing mark to place a ward · READY when you are", UiTheme.GOLD)
			_banner_t = 2.2
			_hint_t = 9.0
		"lull":
			_show_banner("A LULL", "Wave %d of %d is coming" % [siege.wave + 1, siege.waves], UiTheme.BONE)
		"dawn":
			_sel = -1
			_show_banner("DAWN" if siege.won else "THE FIRE IS OUT", siege.dawn_line(), Color(1, 0.88, 0.6) if siege.won else Color(0.95, 0.3, 0.25))
	_update_filter()

func _on_wave(i: int) -> void:
	var last = i == siege.waves
	if last and siege.boss_night:
		_show_banner("THE KNOCKER", "Bring it into the light. Only lit ground can hurt it.", Color(0.85, 0.82, 1.0))
	else:
		_show_banner("WAVE %d" % i, "The last before dawn" if last else "They come for the palisade, then the fire", Color(1, 0.5, 0.38))

func _show_banner(a: String, b: String, c: Color) -> void:
	_banner = a; _banner_sub = b; _banner_col = c; _banner_t = 3.2

func _update_filter() -> void:
	var want = siege != null and (siege.phase == "prep" or siege.phase == "dawn")
	mouse_filter = Control.MOUSE_FILTER_STOP if want else Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	_t += dt
	_banner_t = maxf(0.0, _banner_t - dt)
	_hint_t = maxf(0.0, _hint_t - dt)
	if siege == null or not is_instance_valid(siege):
		queue_free(); return
	if siege.hearth and is_instance_valid(siege.hearth):
		var f = clampf(siege.hearth.hp / maxf(1.0, siege.hearth.max_hp), 0, 1)
		_hearth_lag = f if f > _hearth_lag else move_toward(_hearth_lag, f, dt * 0.3)
	if siege.boss and is_instance_valid(siege.boss):
		var bf = clampf(siege.boss.hp / maxf(1.0, siege.boss.max_hp), 0, 1)
		_boss_lag = bf if bf > _boss_lag else move_toward(_boss_lag, bf, dt * 0.25)
	_update_filter()
	# hide the normal HUD's touch cluster pressure: nothing to do; just redraw
	queue_redraw()

# ====================================================================== drawing
func _draw() -> void:
	if siege == null or not is_instance_valid(siege): return
	_buttons = []
	var vs = get_viewport_rect().size
	var W = vs.x; var H = vs.y
	if siege.phase == "prep":
		_draw_prep(W, H)
	if siege.phase != "done":
		_draw_plate(W)
		if siege.phase in ["wave", "lull"]:
			_draw_boss(W)
			_draw_arrows(W, H)
	if _banner_t > 0.0 and siege.phase != "dawn":
		_draw_banner(W, H)
	if siege.phase == "dawn":
		_draw_dawn(W, H)

func _draw_plate(W: float) -> void:
	var cx = W * 0.42
	var bw = 600.0
	var rc = Rect2(cx - bw * 0.5, m.t + 6, bw, 150)
	var accent = Color(0.55, 0.5, 0.95) if siege.boss_night else UiTheme.GOLD_DIM
	draw_style_box(UiTheme.panel_box(Color(0.035, 0.03, 0.05, 0.78), Color(accent, 0.7), 18, 2, 0, 12), rc)
	var title = "NIGHT %s" % _roman(siege.night_no)
	if siege.boss_night: title += "  ·  BOSS NIGHT"
	Widgets.text(self, rc.position + Vector2(22, 40), title, 30, Color(0.8, 0.78, 1.0) if siege.boss_night else UiTheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, serif, 5)
	var line = ""
	match siege.phase:
		"dusk": line = "Dusk"
		"prep": line = "Set the wards  %d s" % int(ceil(siege.phase_t))
		"wave": line = "Wave %d of %d  ·  %d left" % [siege.wave, siege.waves, siege.alive_count()]
		"lull": line = "Lull  %d s" % int(ceil(siege.phase_t))
		"dawn": line = "Dawn"
	Widgets.text(self, rc.position + Vector2(22, 40), line, 26, UiTheme.BONE, HORIZONTAL_ALIGNMENT_RIGHT, bw - 44, null, 4)
	# hearth bar
	var hb = Rect2(rc.position.x + 92, rc.position.y + 62, bw - 116, 22)
	var hf = clampf(siege.hearth.hp / maxf(1.0, siege.hearth.max_hp), 0, 1) if siege.hearth else 0.0
	draw_rect(hb, Color(0, 0, 0, 0.7))
	draw_rect(Rect2(hb.position, Vector2(hb.size.x * _hearth_lag, hb.size.y)), Color(1, 0.9, 0.7, 0.45))
	var hot = UiTheme.EMBER.lerp(Color(0.85, 0.12, 0.08), clampf((0.45 - hf) / 0.35, 0, 1))
	draw_rect(Rect2(hb.position, Vector2(hb.size.x * hf, hb.size.y)), hot)
	draw_rect(Rect2(hb.position, Vector2(hb.size.x * hf, 6)), Color(1, 0.85, 0.5, 0.4))
	draw_rect(hb, Color(UiTheme.GOLD_DIM, 0.8), false, 2.0)
	_flame(Vector2(rc.position.x + 52, hb.get_center().y + 2), 17.0, hot.lightened(0.2))
	Widgets.text(self, Vector2(hb.position.x + 10, hb.end.y - 3), "HEARTH", 18, Color(1, 0.95, 0.85, 0.9), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)
	if hf < 0.3 and siege.phase == "wave" and fmod(_t, 0.8) < 0.5:
		Widgets.text(self, Vector2(hb.position.x, hb.end.y - 3), "THE FIRE IS FAILING", 18, Color(1, 0.6, 0.5), HORIZONTAL_ALIGNMENT_RIGHT, hb.size.x - 10, null, 3)
	# gates and survivors
	var gy = rc.position.y + 118
	var x = rc.position.x + 24
	for gi in siege.gates.size():
		var f = siege.gate_frac(gi)
		var breached = siege.gate_breached(gi)
		var col = Color(0.95, 0.3, 0.25) if breached else UiTheme.TEAL.lerp(UiTheme.EMBER, 1.0 - f)
		_gate_icon(Vector2(x + 18, gy), 16.0, col, breached)
		Widgets.text(self, Vector2(x + 50, gy + 9), ["I", "II", "III", "IV"][mini(gi, 3)] + (" open" if breached else " %d%%" % int(f * 100)), 20, col.lightened(0.25), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)
		x += 128
	var up = 0
	for s in siege.survivors:
		if s.alive: up += 1
	Widgets.text(self, Vector2(rc.position.x, gy + 9), "Survivors %d/%d" % [up, siege.survivors.size()], 20, UiTheme.BONE_DIM if up == siege.survivors.size() else Color(1, 0.6, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, bw - 22, null, 3)

func _draw_boss(W: float) -> void:
	var b = siege.boss
	if b == null or not is_instance_valid(b) or not b.alive: return
	var cx = W * 0.42; var bw = 600.0
	var y = m.t + 168
	var plate = Rect2(cx - bw * 0.5, y, bw, 98)
	draw_style_box(UiTheme.panel_box(Color(0.03, 0.025, 0.04, 0.8), Color(0.6, 0.58, 0.9, 0.6), 16, 2, 0, 10), plate)
	Widgets.text(self, plate.position + Vector2(0, 34), "THE KNOCKER", 30, Color(0.9, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER, bw, serif, 6)
	var rc = Rect2(plate.position.x + 24, plate.position.y + 48, bw - 48, 16)
	var f = clampf(b.hp / maxf(1.0, b.max_hp), 0, 1)
	draw_rect(rc, Color(0, 0, 0, 0.7))
	draw_rect(Rect2(rc.position, Vector2(rc.size.x * _boss_lag, rc.size.y)), Color(0.9, 0.9, 1.0, 0.45))
	draw_rect(Rect2(rc.position, Vector2(rc.size.x * f, rc.size.y)), Color(0.5, 0.45, 0.8))
	draw_rect(rc, Color(0.6, 0.58, 0.9, 0.7), false, 1.5)
	var lit = b.dmg_taken_mult >= 0.9
	var txt = "IN THE LIGHT — STRIKE" if lit else "IN SHADOW — lure it into the light"
	var col = Color(1, 0.85, 0.5, 0.75 + 0.25 * sin(_t * 6.0)) if lit else Color(0.7, 0.72, 0.9, 0.85)
	Widgets.text(self, plate.position + Vector2(0, 90), txt, 20, col, HORIZONTAL_ALIGNMENT_CENTER, bw, null, 4)

## Arrows at the screen edge toward gates that are being hit or are open with creatures inside.
func _draw_arrows(W: float, H: float) -> void:
	var cam = get_viewport().get_camera_3d()
	if cam == null: return
	var ctr = Vector2(W, H) * 0.5
	for gi in siege.gates.size():
		var g: Vector3 = siege.gates[gi]
		var hot = false
		for e in siege.enemies:
			if is_instance_valid(e) and e.alive and e.siege_gate == gi and e.global_position.distance_to(g) < 9.0: hot = true; break
		if not hot: continue
		var behind = cam.is_position_behind(g)
		var sp = cam.unproject_position(g)
		if not behind and Rect2(Vector2(80, 80), Vector2(W - 160, H - 160)).has_point(sp): continue
		var dir = (sp - ctr).normalized()
		if behind: dir = -dir
		var k = minf((W * 0.5 - 110) / maxf(absf(dir.x), 0.001), (H * 0.5 - 110) / maxf(absf(dir.y), 0.001))
		var p = ctr + dir * k
		var col = Color(1, 0.4, 0.3, 0.7 + 0.3 * sin(_t * 5.0))
		var a = dir.angle()
		var pts = PackedVector2Array([p + Vector2(34, 0).rotated(a), p + Vector2(-18, 22).rotated(a), p + Vector2(-8, 0).rotated(a), p + Vector2(-18, -22).rotated(a)])
		draw_colored_polygon(pts, col)
		Widgets.text_c(self, p - dir * 46, ["I", "II", "III", "IV"][mini(gi, 3)], 24, col, serif, 4)

func _draw_banner(W: float, H: float) -> void:
	var a = clampf(_banner_t / 0.5, 0, 1) * clampf((3.2 - _banner_t) / 0.3, 0, 1)
	var y = H * 0.34
	var band = Rect2(0, y - 90, W, 170)
	draw_rect(band, Color(0, 0, 0, 0.42 * a))
	Widgets.text(self, Vector2(0, y + 10), _banner, 84, Color(_banner_col, a), HORIZONTAL_ALIGNMENT_CENTER, W, serif, 10)
	Widgets.text(self, Vector2(0, y + 62), _banner_sub, 30, Color(UiTheme.BONE, a * 0.9), HORIZONTAL_ALIGNMENT_CENTER, W, null, 5)

# ---------------------------------------------------------------- prep / build mode
func _spot_screen(i: int) -> Vector2:
	var cam = get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(siege.spots[i]): return Vector2(-999, -999)
	return cam.unproject_position(siege.spots[i] + Vector3(0, 0.2, 0))

func _draw_prep(W: float, H: float) -> void:
	# darken the edges so the marks pop
	var pulse = 0.5 + 0.5 * sin(_t * 3.0)
	for i in siege.spots.size():
		var sp = _spot_screen(i)
		if sp.x < -500: continue
		var w = siege.ward_at(i)
		var r = 44.0
		if w.is_empty():
			draw_circle(sp, r + 14 + pulse * 6, Color(1, 0.75, 0.35, 0.10 + 0.08 * pulse), true, -1.0, true)
			draw_arc(sp, r, 0, TAU, 48, Color(1, 0.8, 0.45, 0.65 + 0.3 * pulse), 4.0, true)
			draw_arc(sp, r * 0.55, 0, TAU, 32, Color(1, 0.8, 0.45, 0.35), 2.0, true)
		else:
			var col = Color.html(Siege.ward_def(w.kind).get("color", "#ffffff"))
			Widgets.disc(self, sp, r, Color(0.06, 0.05, 0.05, 0.85), col, 4.0)
			_ward_icon(w.kind, sp, r * 0.6, col.lightened(0.2))
			if w.free: Widgets.text_c(self, sp + Vector2(0, r + 22), "Forge", 18, Color(0.8, 0.85, 0.9), null, 3)
		if i == _sel:
			draw_arc(sp, r + 10, 0, TAU, 48, Color(1, 0.95, 0.8), 5.0, true)
	# radial for the selected mark
	_radial = []
	if _sel >= 0:
		var c = _spot_screen(_sel)
		var w2 = siege.ward_at(_sel)
		if w2.is_empty():
			var angs = [-150.0, -90.0, -30.0]
			if c.y < 330: angs = [150.0, 90.0, 30.0]
			for k in KINDS.size():
				var kind: String = KINDS[k]
				var pos = c + Vector2.RIGHT.rotated(deg_to_rad(angs[k])) * 175.0
				pos = pos.clamp(Vector2(110, 110), Vector2(W - 110, H - 110))
				_radial.append([kind, pos, 82.0])
				var ok = siege.can_place(kind)
				var wd = Siege.ward_def(kind)
				var col = Color.html(wd.get("color", "#ffffff"))
				Widgets.disc(self, pos, 82.0, Color(0.06, 0.05, 0.05, 0.92), col if ok else Color(UiTheme.ASH, 0.7), 4.0)
				_ward_icon(kind, pos + Vector2(0, -14), 30.0, col.lightened(0.2) if ok else Color(UiTheme.ASH, 0.8))
				Widgets.text_c(self, pos + Vector2(0, 30), str(wd.get("name", kind)), 20, UiTheme.BONE if ok else UiTheme.ASH, null, 3)
				Widgets.text_c(self, pos + Vector2(0, 56), _cost_str(wd.get("cost", {})), 19, UiTheme.GOLD if ok else Color(0.85, 0.4, 0.35), null, 3)
			# description of what each does, under the radial cluster
			var dy = c.y + 130 if angs[0] < 0 else c.y - 300
			var desc = Rect2(clampf(c.x - 520, 20, W - 1060), clampf(dy, 200, H - 200), 1040, 0)
			var lines = []
			for kind in KINDS: lines.append("%s — %s" % [Siege.ward_def(kind).get("name", kind), Siege.ward_def(kind).get("desc", "")])
			var bx = Rect2(desc.position - Vector2(0, 34), Vector2(1040, 34 + 36 * lines.size()))
			draw_style_box(UiTheme.panel_box(Color(0.03, 0.025, 0.03, 0.82), Color(UiTheme.GOLD_DIM, 0.4), 14, 1, 0, 8), bx)
			for li in lines.size():
				Widgets.text(self, desc.position + Vector2(18, li * 36 - 6), lines[li], 21, UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_LEFT, 1010, null, 0)
		else:
			var pos2 = c + Vector2(0, -150 if c.y > 330 else 150)
			_radial.append(["remove", pos2, 74.0])
			Widgets.disc(self, pos2, 74.0, Color(0.08, 0.04, 0.04, 0.92), Color(0.85, 0.35, 0.3), 4.0)
			Icons.draw(self, "close", pos2 + Vector2(0, -12), 22, UiTheme.BONE)
			Widgets.text_c(self, pos2 + Vector2(0, 30), "Take up" if not w2.free else "Clear", 21, UiTheme.BONE, null, 3)
			if not w2.free: Widgets.text_c(self, pos2 + Vector2(0, 54), "refund", 17, UiTheme.BONE_DIM, null, 3)
	# materials (bottom-left)
	var mr = Rect2(m.l, H - m.b - 120, 760, 110)
	draw_style_box(UiTheme.panel_box(Color(0.035, 0.03, 0.04, 0.8), Color(UiTheme.GOLD_DIM, 0.5), 18, 2, 0, 10), mr)
	var x = mr.position.x + 30
	for k in ["salt", "iron", "timber"]:
		var mat: Dictionary = Data.items.materials.get(k, {})
		var col = Color.html(mat.get("color", "#cccccc"))
		draw_colored_polygon(PackedVector2Array([Vector2(x + 18, mr.position.y + 34), Vector2(x + 32, mr.position.y + 54), Vector2(x + 18, mr.position.y + 74), Vector2(x + 4, mr.position.y + 54)]), col)
		Widgets.text(self, Vector2(x + 44, mr.position.y + 66), "%d" % int(Game.profile.mats.get(k, 0)), 36, UiTheme.BONE, HORIZONTAL_ALIGNMENT_LEFT, -1, serif, 5)
		Widgets.text(self, Vector2(x + 44, mr.position.y + 94), str(mat.get("name", k)), 19, UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)
		x += 190
	var st = Siege.state()
	Widgets.text(self, Vector2(x + 4, mr.position.y + 66), "%d" % int(st.get("marks", 0)), 36, Color(0.8, 0.78, 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1, serif, 5)
	Widgets.text(self, Vector2(x + 4, mr.position.y + 94), "Siege Marks", 19, UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)
	# READY + fortify (bottom-right)
	var rb = Rect2(W - m.r - 440, H - m.b - 150, 440, 140)
	_button("ready", rb, "READY", "Ring the bell", true)
	var fcost = int(Siege.data().get("fortify", {}).get("marks", 2))
	var fb = Rect2(rb.position.x - 380, rb.position.y + 22, 350, 118)
	if siege.fortified: _button("", fb, "Hearth banked", "+35% fire tonight", false, true)
	else: _button("fortify" if int(st.get("marks", 0)) >= fcost else "", fb, "Bank the hearth", "%d Siege Marks" % fcost, false, int(st.get("marks", 0)) < fcost)
	if _hint_t > 0.0 and _sel < 0:
		var a = clampf(_hint_t, 0, 1)
		Widgets.text(self, Vector2(0, H - m.b - 180), "Tap a glowing mark to set a ward. Wards near the gates meet the dead first.", 28, Color(UiTheme.BONE, a), HORIZONTAL_ALIGNMENT_CENTER, W, null, 5)

func _button(id: String, r: Rect2, label: String, sub: String, primary: bool, dim: bool = false) -> void:
	var pressed = _press == id and id != ""
	var bg = Color(0.42, 0.22, 0.07, 0.95) if primary else Color(0.06, 0.05, 0.05, 0.85)
	if pressed: bg = bg.lightened(0.15)
	var sb = UiTheme.pill_box(bg, Color(1, 0.8, 0.45) if primary else Color(UiTheme.GOLD_DIM, 0.4 if dim else 0.85), 28, 0, 0)
	sb.border_width_left = 3; sb.border_width_right = 3; sb.border_width_top = 3; sb.border_width_bottom = 3
	draw_style_box(sb, r)
	var a = 0.45 if dim else 1.0
	Widgets.text(self, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + (6 if sub == "" else -2)), label, 46 if primary else 32, Color(1, 0.93, 0.75, a) if primary else Color(UiTheme.BONE, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, serif, 6)
	if sub != "": Widgets.text(self, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 36), sub, 21, Color(UiTheme.BONE_DIM, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, null, 3)
	if id != "": _buttons.append([id, r])

func _cost_str(c: Dictionary) -> String:
	var parts = []
	for k in c: parts.append("%d %s" % [int(c[k]), str(Data.items.materials.get(k, {}).get("name", k))])
	return " + ".join(parts)

# ---------------------------------------------------------------- dawn card
func _draw_dawn(W: float, H: float) -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.45))
	var cw = 1260.0
	var rc = Rect2((W - cw) * 0.5, H * 0.14, cw, 700)
	var won = siege.won
	draw_style_box(UiTheme.panel_box(Color(0.045, 0.035, 0.04, 0.95), Color(UiTheme.GOLD if won else UiTheme.BLOOD, 0.8), 26, 2, 0, 24), rc)
	var head = "THE NIGHT IS HELD" if won else ("THE FIRE WENT OUT" if siege.lost_reason == "hearth" else "YOU FELL IN THE DARK")
	Widgets.text(self, rc.position + Vector2(0, 104), head, 72, Color(1, 0.86, 0.55) if won else Color(0.92, 0.3, 0.25), HORIZONTAL_ALIGNMENT_CENTER, cw, serif, 8)
	Widgets.text(self, rc.position + Vector2(0, 160), siege.dawn_line(), 28, UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_CENTER, cw, null, 4)
	var y = rc.position.y + 240
	var tl = siege.tally
	var rows = []
	rows.append(["Night %s%s" % [_roman(siege.night_no), "  ·  boss night" if siege.boss_night else ""], "Waves %d of %d  ·  %d killed" % [mini(siege.wave, siege.waves), siege.waves, int(tl.kills)]])
	if won:
		rows.append(["Silver", "+%d" % int(tl.silver)])
		rows.append(["Materials", _mats_str(tl.mats)])
		rows.append(["Siege Marks", "+%d  (now %d)" % [int(tl.marks), int(Siege.state().marks)]])
		if not tl.item.is_empty():
			rows.append(["The Knocker left", str(tl.item.get("name", "something"))])
	else:
		rows.append(["Lost in the dark", _mats_str(tl.lost_mats) if not tl.lost_mats.is_empty() else "nothing"])
		if tl.shaken != "":
			rows.append(["Shaken", "%s will not work until you return from the next road" % str(Data.survivors[tl.shaken].name)])
		rows.append(["Kept", "every item you carry"])
	for r in rows:
		Widgets.text(self, Vector2(rc.position.x + 90, y), r[0], 30, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 380, serif, 4)
		var col = Items.rarity_color(tl.item.rarity) if r[0] == "The Knocker left" else UiTheme.BONE
		Widgets.text(self, Vector2(rc.position.x + 470, y), r[1], 28, col, HORIZONTAL_ALIGNMENT_LEFT, cw - 560, null, 3)
		y += 62
	var bw = 520.0
	_button("continue", Rect2(rc.position.x + (cw - bw) * 0.5, rc.end.y - 150, bw, 116), "Greet the morning" if won else "Rise", "", true)

func _mats_str(d: Dictionary) -> String:
	var parts = []
	for k in d: parts.append("%d %s" % [int(d[k]), str(Data.items.materials.get(k, {}).get("name", k))])
	return ", ".join(parts) if not parts.is_empty() else "none"

# ---------------------------------------------------------------- input
func _gui_input(e: InputEvent) -> void:
	if siege == null: return
	var pos := Vector2.ZERO
	var down := false
	var up := false
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		pos = e.position; down = e.pressed; up = not e.pressed
	elif e is InputEventScreenTouch:
		return   # touches arrive as emulated mouse clicks
	else:
		return
	accept_event()
	if down:
		_press = _hit_button(pos)
		return
	if not up: return
	var b = _hit_button(pos)
	_press = ""
	if b != "":
		_on_button(b); return
	if siege.phase != "prep": return
	tap(pos)

func _hit_button(pos: Vector2) -> String:
	for b in _buttons:
		if b[1].has_point(pos): return b[0]
	return ""

## A tap in build mode: radial option, a ward mark, or empty ground (closes the radial).
func tap(pos: Vector2) -> void:
	for r in _radial:
		if pos.distance_to(r[1]) <= r[2]:
			if r[0] == "remove":
				siege.remove_ward(_sel)
				Sfx.play("click")
			elif siege.place_ward(_sel, r[0]):
				Fx.burst(siege.spots[_sel] + Vector3(0, 0.4, 0), Color.html(Siege.ward_def(r[0]).get("color", "#ffffff")), 14, 3)
			else:
				Game.msg("Not enough materials for that ward.", Color(1, 0.6, 0.4))
				Sfx.play("click", -6, 0.7)
				return
			_sel = -1
			return
	var best = -1; var bd = 80.0
	for i in siege.spots.size():
		var sp = _spot_screen(i)
		var d = sp.distance_to(pos)
		if d < bd: bd = d; best = i
	if best >= 0:
		_sel = best if _sel != best else -1
		Sfx.play("click", -4)
	else:
		_sel = -1

func _on_button(id: String) -> void:
	Sfx.play("click")
	match id:
		"ready":
			_sel = -1
			siege.ready_up()
		"fortify":
			siege.fortify()
		"continue":
			siege.close()

# ---------------------------------------------------------------- little drawings
func _roman(n: int) -> String:
	var r = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]
	return r[n - 1] if n >= 1 and n <= r.size() else str(n)

func _flame(c: Vector2, r: float, col: Color) -> void:
	var f = 1.0 + 0.08 * sin(_t * 9.0)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.25 * f), c + Vector2(r * 0.7, -r * 0.1), c + Vector2(r * 0.5, r * 0.6), c + Vector2(0, r * 0.8), c + Vector2(-r * 0.5, r * 0.6), c + Vector2(-r * 0.7, -r * 0.1)]), col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.45 * f), c + Vector2(r * 0.32, r * 0.2), c + Vector2(0, r * 0.62), c + Vector2(-r * 0.32, r * 0.2)]), Color(1, 0.95, 0.75, 0.9))

func _gate_icon(c: Vector2, r: float, col: Color, open: bool) -> void:
	for i in 4:
		var x = c.x - r + i * r * 0.66
		var h = r * (1.6 if not (open and i in [1, 2]) else 0.6)
		draw_colored_polygon(PackedVector2Array([Vector2(x, c.y + r * 0.8), Vector2(x, c.y + r * 0.8 - h), Vector2(x + r * 0.25, c.y + r * 0.8 - h - r * 0.3), Vector2(x + r * 0.5, c.y + r * 0.8 - h), Vector2(x + r * 0.5, c.y + r * 0.8)]), col)

func _ward_icon(kind: String, c: Vector2, r: float, col: Color) -> void:
	match kind:
		"salt":
			var pts = PackedVector2Array()
			for i in 13:
				var x = lerpf(-r, r, i / 12.0)
				pts.append(c + Vector2(x, sin(i * 1.1) * r * 0.18 + r * 0.25))
			draw_polyline(pts, col, 5.0, true)
			for g in [Vector2(-0.5, -0.3), Vector2(0.05, -0.55), Vector2(0.55, -0.25), Vector2(-0.15, -0.05)]:
				draw_rect(Rect2(c + g * r - Vector2(4, 4), Vector2(8, 8)), col)
		"caltrops":
			for k in 4:
				var a = PI / 4 + k * PI / 2
				draw_colored_polygon(PackedVector2Array([c + Vector2(cos(a), sin(a)) * r, c + Vector2(cos(a + 0.5), sin(a + 0.5)) * r * 0.22, c + Vector2(cos(a - 0.5), sin(a - 0.5)) * r * 0.22]), col)
			draw_circle(c, r * 0.18, col, true, -1.0, true)
		"brazier":
			_flame(c + Vector2(0, -r * 0.15), r * 0.7, col)
			draw_rect(Rect2(c + Vector2(-r * 0.6, r * 0.45), Vector2(r * 1.2, r * 0.22)), Color(0.55, 0.5, 0.45))
			draw_line(c + Vector2(-r * 0.4, r * 0.67), c + Vector2(-r * 0.55, r), Color(0.55, 0.5, 0.45), 4.0)
			draw_line(c + Vector2(r * 0.4, r * 0.67), c + Vector2(r * 0.55, r), Color(0.55, 0.5, 0.45), 4.0)
