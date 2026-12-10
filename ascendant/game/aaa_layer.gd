class_name AaaLayer
extends Control
## Everything the AAA pass draws over the world and under the touch buttons: world-event weather, hurt vignette, attack telegraphs, off-screen markers, status chips,
## combo counter, context prompt, minimap, toasts, banners, tutorial spotlight, and the Hall. All CPU-drawn (works in safe mode); nothing here runs at boot.
var play: PlayScene
var _mk_t := 0.0
var _markers: Array = []
var _mate_box := false          # the potential-mate box is up (set with the marker refresh): arrows keep clear of it
var _ctx: Dictionary = {}
var _ctx_t := 0.0
const INK := Color(0.16, 0.12, 0.2)
const PARCH := Color(0.93, 0.87, 0.72)
const GOLD := Color(0.78, 0.6, 0.22)

func _ready() -> void:
	UiKit.fit(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	if play == null or play.sim == null or play.backdrop: return
	_mk_t -= dt; _ctx_t -= dt
	if _mk_t <= 0.0:
		_mk_t = 0.4; _markers = Markers.compute(play)
		_mate_box = is_instance_valid(play.player) and not play.mate_candidates(play.player).is_empty()
	if _ctx_t <= 0.0: _ctx_t = 0.25; _ctx = ContextAction.pick(play)
	queue_redraw()

func context() -> Dictionary: return _ctx

func _w2s(wp: Vector2) -> Vector2:
	return (wp - play.cam.position) * play.cam.zoom + size * 0.5

func _draw() -> void:
	if play == null or play.sim == null or play.backdrop or play.photo_hide or play.feel == null: return
	var f := ThemeDB.fallback_font
	_draw_weather()
	_draw_vignette()
	var panel_open: bool = play.open_panel_id() != ""          # a full-screen panel covers the world: no markers, chips, minimap or spotlight on top of its text
	if is_instance_valid(play.player) and play.death_card.is_empty() and not panel_open:
		_draw_telegraphs()
		_draw_markers()
		_draw_status(f)
		if not get_tree().paused: _draw_prompt(f)
		if play.get("ascent") == null: _draw_minimap()          # Ascent mode: no sandbox minimap
	if not get_tree().paused:                                   # a toast or banner would freeze behind the pause menu
		_draw_toasts(f)
		_draw_banners(f)
	if not panel_open and not get_tree().paused and play.death_card.is_empty(): _draw_spotlight(f)
	if play.show_hall: _draw_hall(f)

# ------------------------------------------------------------------ world events
func _draw_weather() -> void:
	var we: WorldEvents = play.wevents
	if we.current == "": return
	var dk := we.darkness()
	if dk > 0.0: draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.08, dk))
	var t := Time.get_ticks_msec() * 0.001
	match we.current:
		"storm":
			for i in 70:
				var x := fposmod(float(i) * 97.0 + t * 260.0, size.x + 200.0) - 100.0
				var y := fposmod(float(i) * 53.0 + t * 700.0, size.y + 80.0) - 40.0
				draw_line(Vector2(x, y), Vector2(x - 12, y + 26), Color(0.75, 0.85, 1.0, 0.35), 1.5)
		"bloom":
			for i in 26:
				var x := fposmod(float(i) * 131.0 + t * 40.0, size.x)
				var y := fposmod(float(i) * 71.0 + t * 55.0 + sin(t + float(i)) * 20.0, size.y)
				draw_circle(Vector2(x, y), 3.0, Color(1.0, 0.75, 0.85, 0.55))
		"heat":
			var a := 0.10 + 0.04 * sin(t * 2.0)
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.55, 0.1, a))
		"eclipse":
			var c := size * 0.5 + Vector2(0, -size.y * 0.28)
			draw_arc(c, 46.0, 0, TAU, 40, Color(1.0, 0.9, 0.6, 0.5 * clampf(dk * 2.0, 0.0, 1.0)), 3.0)

# ------------------------------------------------------------------ hurt vignette, heartbeat, damage direction
func _edge_quad(a: Vector2, b: Vector2, dv: Vector2, col: Color) -> void:
	var clear := Color(col.r, col.g, col.b, 0.0)
	draw_polygon(PackedVector2Array([a, b, b + dv, a + dv]), PackedColorArray([col, col, clear, clear]))

func _draw_vignette() -> void:
	var fl: Feel = play.feel
	var low := 0.0
	if is_instance_valid(play.player): low = fl.low_hp_amount(play.player.hp / maxf(play.player.hp_max, 0.01))
	var amt := maxf(fl.hurt_flash * 0.6, low * (0.22 + 0.3 * fl.beat_pulse))
	if amt <= 0.01: return
	var col := Color(0.8, 0.05, 0.05, amt)
	var d := 110.0 + 90.0 * amt
	_edge_quad(Vector2.ZERO, Vector2(size.x, 0), Vector2(0, d), col)
	_edge_quad(Vector2(0, size.y), size, Vector2(0, -d), col)
	_edge_quad(Vector2.ZERO, Vector2(0, size.y), Vector2(d, 0), col)
	_edge_quad(Vector2(size.x, 0), size, Vector2(-d, 0), col)
	if fl.hurt_flash > 0.05:
		var dir := Vector2.from_angle(fl.hurt_dir)
		var tip := size * 0.5 + dir * minf(size.x, size.y) * 0.42
		var side := dir.orthogonal() * 26.0
		draw_polygon(PackedVector2Array([tip + dir * 22.0, tip + side, tip - side]), PackedColorArray([Color(1, 0.3, 0.25, fl.hurt_flash), Color(1, 0.3, 0.25, fl.hurt_flash * 0.5), Color(1, 0.3, 0.25, fl.hurt_flash * 0.5)]))

# ------------------------------------------------------------------ enemy wind-up rings
func _draw_telegraphs() -> void:
	var p: Critter = play.player
	for c in play.critters:
		var o: Critter = c
		if not is_instance_valid(o) or o == p or o.windup <= 0.0: continue
		if o.position.distance_to(p.position) > 520.0: continue
		var sp := _w2s(o.position)
		var reach := (float(o.ph["L"]) * 0.62 * o.body_scale() + o.radius() + 10.0) * play.cam.zoom.x
		var prog := clampf(1.0 - o.windup / 0.45, 0.0, 1.0)
		var col := Color(1.0, 0.3, 0.2, 0.25 + 0.55 * prog)
		draw_arc(sp, reach, o.heading - 0.9, o.heading + 0.9, 18, col, 3.0)
		draw_line(sp, sp + Vector2.from_angle(o.heading) * reach, col, 2.0)

## The notch insets the HUD is already using (zero on a desktop): (left, top, right, bottom).
func _insets() -> Vector4:
	if play.hud == null or not Touch.active: return Vector4.ZERO
	return Vector4(play.hud.position.x, play.hud.position.y, size.x - play.hud.position.x - play.hud.size.x, size.y - play.hud.position.y - play.hud.size.y)

# ------------------------------------------------------------------ off-screen markers
func _draw_markers() -> void:
	var p: Critter = play.player
	for m in _markers:
		var e := Markers.edge(m["pos"], play.cam.position, play.cam.zoom.x, size, 36.0, _insets())
		if e.is_empty(): continue
		var col := Markers.color(str(m["kind"]))
		var ang: float = e["angle"]; var pos: Vector2 = e["pos"]
		if _mate_box: pos = Markers.clear_of(pos, Hud.mate_panel_rect(size.x))
		var dir := Vector2.from_angle(ang)
		draw_polygon(PackedVector2Array([pos + dir * 12.0, pos - dir * 8.0 + dir.orthogonal() * 8.0, pos - dir * 8.0 - dir.orthogonal() * 8.0]), PackedColorArray([col, col, col]))
		if str(m["kind"]) == "threat": draw_arc(pos, 15.0, 0, TAU, 16, Color(col.r, col.g, col.b, 0.5), 2.0)

# ------------------------------------------------------------------ status chips and combo
func _draw_status(f: Font) -> void:
	var p: Critter = play.player
	var x := 324.0
	for s in Status.list(p, play.feel.combo).slice(0, 3):
		var w := f.get_string_size(str(s["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 14.0
		var r := Rect2(x, 112.0, w, 20.0)
		draw_rect(r, Color(0.08, 0.06, 0.12, 0.75)); draw_rect(r, s["color"], false, 1.5)
		draw_string(f, r.position + Vector2(7, 14), str(s["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, s["color"])
		x += w + 6.0
	if play.feel.combo >= 2:
		var sp := _w2s(p.position) + Vector2(34, -64)
		var pop := 1.0 + 0.25 * clampf(play.feel.combo_t - (Feel.COMBO_WINDOW - 0.25), 0.0, 0.25) * 4.0
		draw_string(f, sp, "x%d" % play.feel.combo, HORIZONTAL_ALIGNMENT_LEFT, -1, int(22.0 * pop), Color(1.0, 0.85, 0.35, clampf(play.feel.combo_t, 0.0, 1.0)))

# ------------------------------------------------------------------ context prompt
func _draw_prompt(f: Font) -> void:
	if play.get("ascent") != null: return          # a run: no ACT prompts (mate, trade...) over the fight
	if _ctx.is_empty() or play.open_panel_id() != "": return          # a panel is open: the prompt would be drawn over its text
	var txt := ("ACT: %s" % _ctx["label"]) if Touch.active else ("[%s] %s" % [Keys.label(str(_ctx["id"])), _ctx["label"]])
	var sp := _w2s(play.player.position) + Vector2(0, -56)
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 20.0
	var r := Rect2(sp.x - w * 0.5, sp.y - 18.0, w, 24.0)
	if Touch.active and play.touch != null and is_instance_valid(play.touch):
		var circles: Array = []
		for b in play.touch.btns: if b["id"] != "stick": circles.append([b["c"], float(b["r"])])
		r = prompt_clear_of(r, circles, size.x)
	draw_rect(r, Color(0.08, 0.06, 0.12, 0.8)); draw_rect(r, GOLD, false, 1.5)
	draw_string(f, r.position + Vector2(10, 17), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.95, 0.8))

## The prompt hangs over the player, which on a narrow phone view is right where the "+" / "-" speed buttons are: slide it sideways, away from the middle of whichever button
## it would overlap (circles = [[centre, radius], ...] in the same coordinates), and keep it on screen. Found by looking at the 1024-wide view: "ACT: Pair with a mate" ran through "+".
static func prompt_clear_of(r: Rect2, circles: Array, view_w: float) -> Rect2:
	for cr in circles:
		var c: Vector2 = cr[0]; var rad: float = float(cr[1]) + 4.0
		var box := Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0)
		if not r.intersects(box): continue
		if c.x >= r.position.x + r.size.x * 0.5: r.position.x = box.position.x - r.size.x - 2.0
		else: r.position.x = box.end.x + 2.0
	r.position.x = clampf(r.position.x, 4.0, maxf(4.0, view_w - r.size.x - 4.0))
	return r

# ------------------------------------------------------------------ minimap
func _draw_minimap() -> void:
	if not play.show_minimap: return
	var R := 140.0
	var o := Vector2(14.0, 262.0) + (play.hud.position if play.hud != null else Vector2.ZERO)          # clear of a notch: the HUD is already inset by it
	if Touch.active and Settings.lefty: o = Vector2(size.x - 14.0 - R - _insets().z, 312.0)             # left-handed: the SPECIAL button sits where it would be, so it goes under the top-right buttons
	var c := o + Vector2(R, R) * 0.5
	draw_rect(Rect2(o, Vector2(R, R)), Color(0.05, 0.07, 0.1, 0.72)); draw_rect(Rect2(o, Vector2(R, R)), GOLD, false, 1.5)
	var span := 1800.0
	var k := R * 0.5 / span
	var p: Critter = play.player
	for cr in play.critters:
		var q: Critter = cr
		if not is_instance_valid(q) or q == p: continue
		var d := (q.position - p.position) * k
		if absf(d.x) > R * 0.5 - 2.0 or absf(d.y) > R * 0.5 - 2.0: continue
		var col := Color(0.4, 0.85, 0.5, 0.8)
		if q.sp == p.sp: col = Color(0.5, 0.7, 1.0, 0.9)
		elif q.carniv >= 0.5 and q.mass >= p.mass * 0.6: col = Color(1.0, 0.35, 0.3, 0.95)
		draw_rect(Rect2(c + d - Vector2(1.5, 1.5), Vector2(3, 3)), col)
	for m in _markers:
		var d2: Vector2 = (m["pos"] - p.position) * k
		if absf(d2.x) > R * 0.5 - 3.0 or absf(d2.y) > R * 0.5 - 3.0: continue
		var mc := Markers.color(str(m["kind"]))
		if str(m["kind"]) in ["ruin", "people"]: draw_rect(Rect2(c + d2 - Vector2(3, 3), Vector2(6, 6)), mc)
		elif str(m["kind"]) == "mate": draw_circle(c + d2, 3.0, mc)
	draw_polygon(PackedVector2Array([c + Vector2.from_angle(p.heading) * 6.0, c + Vector2.from_angle(p.heading + 2.5) * 4.0, c + Vector2.from_angle(p.heading - 2.5) * 4.0]), PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE]))

# ------------------------------------------------------------------ toasts and banners
## Where the toast stack starts and how many show. A desktop view is 720 high and the stack sits low in the middle; a phone view is 576 high, so the same stack landed on the teaching
## hint box and then on the player. Phones: start above the tallest hint box and show the newest two (found by staging every overlay at once at 1024 x 576).
static func toast_plan(view_h: float, touch: bool) -> Vector2:
	if touch: return Vector2(view_h - 228.0, 2.0)
	return Vector2(view_h - 196.0, 4.0)

## Phones: a season / era / world-event banner has no free full-width band on a 576-high view (the one at 36 % of the height ran through the First steps box, the Time label and the BLOOD button, found
## in run 28), so on a phone banners ride in the toast stack, which is the free space between the player and the teaching hint box. Which entries show, bottom of the stack first: the newest
## banners, then the newest toasts, at most `max_n` in all. Each entry is [0 for a banner or 1 for a toast, index into that list].
static func stack_order(banner_n: int, toast_n: int, max_n: int) -> Array:
	var out: Array = []
	for i in range(banner_n - 1, -1, -1):
		if out.size() < max_n: out.append([0, i])
	for i in range(toast_n - 1, -1, -1):
		if out.size() < max_n: out.append([1, i])
	return out

func _draw_toasts(f: Font) -> void:
	var plan := toast_plan(size.y, Touch.active)
	var y := plan.x
	for e in stack_order(play.banners.items.size() if Touch.active else 0, play.toasts.items.size(), int(plan.y)):
		var is_banner: bool = int(e[0]) == 0
		var it: Dictionary = play.banners.items[int(e[1])] if is_banner else play.toasts.items[int(e[1])]
		var a := Toasts.alpha(it)
		var col := Toasts.color(str(it["kind"]))
		var fsz := 18 if is_banner else 14
		var h := 32.0 if is_banner else 26.0
		var w := minf(f.get_string_size(str(it["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x + 28.0, size.x - 40.0)
		var r := Rect2(size.x * 0.5 - w * 0.5, y - (6.0 if is_banner else 0.0), w, h)          # a banner is 6 px taller than a toast and grows upward, so its bottom edge matches
		draw_rect(r, Color(0.05, 0.04, 0.12, 0.78 * a)); draw_rect(r, Color(col.r, col.g, col.b, a), false, 1.5)
		draw_string(f, r.position + Vector2(14, 22 if is_banner else 18), str(it["text"]), HORIZONTAL_ALIGNMENT_LEFT, w - 20.0, fsz, Color(col.r, col.g, col.b, a))
		y -= 36.0 if is_banner else 30.0

func _draw_banners(f: Font) -> void:
	if Touch.active: return          # phones: banners are drawn in the toast stack (_draw_toasts)
	var y := size.y * 0.36
	for it in play.banners.items:
		var a := Toasts.alpha(it)
		var col := Toasts.color(str(it["kind"]))
		var band := Rect2(0, y - 34.0, size.x, 52.0)
		draw_rect(band, Color(0.04, 0.03, 0.1, 0.55 * a))
		draw_string(f, Vector2(0, y), str(it["text"]), HORIZONTAL_ALIGNMENT_CENTER, size.x, 30, Color(col.r, col.g, col.b, a))
		y += 60.0

# ------------------------------------------------------------------ tutorial spotlight (touch)
func _draw_spotlight(f: Font) -> void:
	if play.get("ascent") != null: return          # Ascent mode: no first-steps tutorial ring
	if not Touch.active or play.touch == null or not is_instance_valid(play.player): return
	var id := TouchTutorial.target(play.acted, play.play_seconds)
	if id == "": return
	var c: Vector2 = play.touch.button_center(id)
	if c.x < 0.0: return
	var t := Time.get_ticks_msec() * 0.004
	for i in 2:
		draw_arc(c, 54.0 + 8.0 * sin(t + float(i) * 1.6) + float(i) * 10.0, 0, TAU, 32, Color(1, 0.9, 0.4, 0.6 - 0.25 * float(i)), 3.0)
	# the stick's ring sits right under the minimap: its label goes inside the ring there; every other button keeps it above
	draw_string(f, c + (Vector2(-60, 5) if id == "stick" else Vector2(-60, -76)), "Try this", HORIZONTAL_ALIGNMENT_CENTER, 120, 15, Color(1, 0.92, 0.5))

# ------------------------------------------------------------------ the Hall
## The Hall's rectangles, shared by the drawing and by taps (`TouchControls._hall_begin` / `_hall_end`). On a phone the tabs and rows are 48 px tall (run 35); a computer keeps the old 34.
static func hall_panel(view: Vector2) -> Rect2:
	return UiKit.phone_fit(Rect2(view.x * 0.5 - 380, 40, 760, view.y - 80), view)

static func hall_tab_rect(view: Vector2, i: int) -> Rect2:
	var pr := hall_panel(view)
	return Rect2(pr.position + Vector2(24 + i * 144.0, 12.0 if Touch.active else 18.0), Vector2(140, 48 if Touch.active else 34))

## `j` is the row's place in the window that is showing (0 = the first visible row).
static func hall_row_rect(view: Vector2, j: int) -> Rect2:
	var pr := hall_panel(view)
	if Touch.active: return Rect2(pr.position.x + 24, pr.position.y + 92.0 + j * 48.0, pr.size.x - 48, 48)
	return Rect2(pr.position.x + 24, pr.position.y + 92.0 + j * 38.0, pr.size.x - 48, 34)

func _draw_hall(f: Font) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.1, 0.55))
	var pr := hall_panel(size)
	UiKit.panel(self, pr, 0.98)
	var h: Hall = play.hall
	var ph := Touch.active
	for i in Hall.TABS.size():
		var r := hall_tab_rect(size, i)
		draw_rect(r, Color(GOLD.r, GOLD.g, GOLD.b, 0.9 if i == h.tab else 0.25)); draw_rect(r, INK, false, 1.5)
		draw_string(f, r.position + Vector2(0, 31 if ph else 23), Hall.TABS[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, UiKit.fs(14), INK)
	draw_string(f, pr.position + Vector2(24, 76), "Legacy marks: %d" % Profile.marks(), HORIZONTAL_ALIGNMENT_LEFT, 300, UiKit.fs(14), UiKit.RUST)
	var rows: Array = h.rows()
	var vis := Hall.visible_rows()
	if ph and rows.size() > vis: draw_string(f, pr.position + Vector2(pr.size.x - 24.0 - 330.0, 76), "%d-%d of %d · swipe or UP / DOWN for more" % [h.scroll + 1, mini(rows.size(), h.scroll + vis), rows.size()], HORIZONTAL_ALIGNMENT_RIGHT, 330, UiKit.fs(13), INK.lightened(0.3))          # the window is 7 rows: say there are more
	for i in range(h.scroll, mini(rows.size(), h.scroll + vis)):
		var row: Dictionary = rows[i]
		var rr := hall_row_rect(size, i - h.scroll)
		if ph: rr = rr.grow(-2.0)          # the rows touch each other as targets; the drawing is inset so they still look separate
		if i == h.sel: draw_rect(rr, Color(GOLD.r, GOLD.g, GOLD.b, 0.5 if i == h.armed else 0.28)); draw_rect(rr, GOLD, false, 2.5 if i == h.armed else 1.5)
		var on: bool = row["on"]
		draw_string(f, rr.position + Vector2(10, 29 if ph else 23), ("* " if on and h.tab != 4 else "  ") + str(row["title"]), HORIZONTAL_ALIGNMENT_LEFT, 300, UiKit.fs(15), INK if on or h.tab == 4 or h.tab == 2 else INK.lightened(0.45))
		draw_string(f, rr.position + Vector2(330, 28 if ph else 22), str(row["sub"]), HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 340, UiKit.fs(13), INK.lightened(0.2))
	var hint := "Tap a tab or a row · tap a row again (or OK) to buy or change · CLOSE" if ph else "Left/Right tabs · Up/Down · Enter buys or changes · H closes"
	if ph and h.armed >= 0 and h.armed < rows.size() and h.tab in [2, 4] and not (h.tab == 2 and bool(rows[h.armed]["on"])): hint = "Tap it again, or OK, to %s" % ("buy" if h.tab == 2 else "change")          # an owned perk has nothing to buy
	draw_string(f, pr.position + Vector2(24, pr.size.y - 14), hint, HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 48, UiKit.fs(12), INK.lightened(0.3))
