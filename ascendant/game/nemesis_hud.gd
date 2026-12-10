class_name NemesisHud
extends Control
## The Nemesis HUD (phone first): the tensest rival's name plate with rank stars and a grudge-tension meter (top centre), a pulsing "IT IS HUNTING YOU"
## warning, edge arrows to rivals off screen, the feud chronicle ticker, and the slay / maim / spare / recruit choice (48 px+ thumb buttons).
var nl: NemesisLayer
var _btns: Array = []           # [{rect, choice}] this frame's choice buttons
const RED := Color(0.92, 0.2, 0.22)

func _process(_dt: float) -> void:
	queue_redraw()

func _input(ev: InputEvent) -> void:
	if nl == null or nl.pending < 0 or _btns.is_empty(): return
	var pos := Vector2(-1, -1)
	if ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed: pos = (ev as InputEventScreenTouch).position
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed: pos = (ev as InputEventMouseButton).position
	if pos.x < 0.0: return
	for b in _btns:
		if (b["rect"] as Rect2).has_point(pos):
			nl.choose(str(b["choice"])); get_viewport().set_input_as_handled(); return

## The biggest font size (between lo and hi) at which `text` fits `width` on one line: draw_string cuts a long name off ("SONAR BANE OF THE LINE OF FA") rather than shrinking it.
static func fit_size(f: Font, text: String, width: float, hi: int, lo: int) -> int:
	var sz := hi
	while sz > lo and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > width: sz -= 1
	return sz

func _to_screen(wp: Vector2, vs: Vector2) -> Vector2:
	var cam := nl.play.cam
	return (wp - cam.get_screen_center_position()) * cam.zoom + vs * 0.5

func _draw() -> void:
	_btns.clear()
	if nl == null or nl.play == null or nl.play.backdrop or not is_instance_valid(nl.play.cam): return
	var vs := get_viewport_rect().size
	var f := ThemeDB.fallback_font
	var p := nl._player()
	var t := nl.clock
	if not nl.play.death_card.is_empty() or nl.play.open_panel_id() != "": return     # the death card and full-screen panels tell the feud themselves
	# the free column between the status panel (left) and the phone button grid (right) on a 1152x576 view
	var colx := clampf(vs.x * 0.28, 322.0, vs.x * 0.5 - 180.0); var colw := minf(360.0, vs.x - 2.0 * colx)
	# edge arrows for rivals whose body is off screen
	if p:
		for n in nl.reg.active():
			var c := nl.body(int(n["nid"]))
			if c == null: continue
			var e := Markers.edge(c.position, nl.play.cam.get_screen_center_position(), nl.play.cam.zoom.x, vs, 52.0)
			if e.is_empty(): continue
			var ep: Vector2 = Markers.clear_of(e["pos"], Rect2(colx, 64.0, colw, 100.0)); var a: float = e["angle"]
			var tip := ep + Vector2.RIGHT.rotated(a) * 20.0
			draw_colored_polygon(PackedVector2Array([tip, ep + Vector2.RIGHT.rotated(a + 2.4) * 16.0, ep + Vector2.RIGHT.rotated(a - 2.4) * 16.0]), RED)
			draw_circle(ep, 13.0, Color(0.1, 0.02, 0.03, 0.85)); draw_arc(ep, 13.0, 0.0, TAU, 24, RED, 2.5)
			draw_string(f, ep + Vector2(-6, 6), "☠", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.85, 0.8))
			var lbl := "%s %dm" % [n["name"], int(c.position.distance_to(p.position) / 10.0)]
			var lp := ep + Vector2(-60, 32 if ep.y < vs.y * 0.5 else -22)
			draw_string_outline(f, lp, lbl, HORIZONTAL_ALIGNMENT_CENTER, 120, 14, 4, Color(0, 0, 0, 0.85))
			draw_string(f, lp, lbl, HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Color(1, 0.75, 0.7))
	# the name plate of the tensest rival
	var n0 := nl.focus_rival()
	if not n0.is_empty():
		var w := colw; var x := colx; var y := 64.0
		var c0 := nl.body(int(n0["nid"]))
		var dist := c0.position.distance_to(p.position) if (c0 and p) else -1.0
		var ten := Nemesis.tension(n0, dist)
		draw_rect(Rect2(x, y, w, 62), Color(0.08, 0.02, 0.03, 0.78))
		draw_rect(Rect2(x, y, w, 62), Color(RED, 0.9), false, 2.0)
		var nm := Nemesis.full_name(n0).to_upper()
		draw_string(f, Vector2(x + 10, y + 22), nm, HORIZONTAL_ALIGNMENT_LEFT, w - 90, fit_size(f, nm, w - 90, 17, 10), Color(1, 0.86, 0.8))
		draw_string(f, Vector2(x + w - 80, y + 22), "★".repeat(int(n0["rank"])) + "☆".repeat(Nemesis.MAX_RANK - int(n0["rank"])), HORIZONTAL_ALIGNMENT_RIGHT, 72, 15, Color(1, 0.75, 0.3))
		var sub := "%s · %s" % [n0["sp_name"], ", ".join((n0["behaviours"] as Array).map(func(b): return str(Nemesis.BEHAVIOUR_NAMES.get(b, b))))]
		if not (n0["scars"] as Array).is_empty(): sub += " · " + str((n0["scars"] as Array)[-1])
		draw_string(f, Vector2(x + 10, y + 40), sub, HORIZONTAL_ALIGNMENT_LEFT, w - 20, fit_size(f, sub, w - 20, 12, 9), Color(0.95, 0.8, 0.75, 0.9))
		draw_string(f, Vector2(x + 10, y + 56), "GRUDGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.6, 0.55))
		var bx := x + 70; var bw := w - 80
		draw_rect(Rect2(bx, y + 47, bw, 9), Color(0.25, 0.06, 0.07))
		draw_rect(Rect2(bx, y + 47, bw * ten, 9), Color(1.0, 0.25 + 0.5 * (1.0 - ten), 0.2))
	# hunted warning
	if nl.is_hunting_player():
		var pulse := 0.55 + 0.45 * sin(t * 6.0)
		var msg := "IT IS HUNTING YOU"
		if not n0.is_empty() and nl.body(int(n0["nid"])) == null: msg = "%s IS COMING FOR YOUR LINE" % str(n0["name"]).to_upper()
		var wy := 132.0
		var fsz := fit_size(f, msg, colw, 20, 11)
		draw_rect(Rect2(colx, wy, colw, 32), Color(0.5, 0.0, 0.02, 0.55 * pulse))
		draw_string_outline(f, Vector2(colx, wy + 23), msg, HORIZONTAL_ALIGNMENT_CENTER, colw, fsz, 6, Color(0, 0, 0, 0.9))
		draw_string(f, Vector2(colx, wy + 23), msg, HORIZONTAL_ALIGNMENT_CENTER, colw, fsz, Color(1.0, 0.3 + 0.3 * pulse, 0.25))
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0.6, 0.0, 0.0, 0.06 * pulse))       # a faint red pulse at the screen edge
	# the feud chronicle ticker
	if not nl.ticker.is_empty():          # the latest feud line, under the plate, wrapped to the column
		var it: Dictionary = nl.ticker[nl.ticker.size() - 1]
		var al := clampf(float(it["t"]) / 1.5, 0.0, 1.0)
		var s := "❧ " + str(it["text"])
		draw_multiline_string_outline(f, Vector2(colx, 186.0), s, HORIZONTAL_ALIGNMENT_CENTER, colw, 14, 3, 5, Color(0, 0, 0, 0.8 * al))
		draw_multiline_string(f, Vector2(colx, 186.0), s, HORIZONTAL_ALIGNMENT_CENTER, colw, 14, 3, Color(1.0, 0.88, 0.75, al))
	# the choice over a beaten rival
	if nl.pending >= 0:
		var n := nl.reg.get_n(nl.pending)
		if n.is_empty(): return
		var ch := ["slay", "maim", "spare"]
		if Nemesis.recruitable(n): ch.append("recruit")
		var labels := {"slay": "Slay", "maim": "Maim", "spare": "Spare", "recruit": "Recruit"}
		var bw2 := 150.0; var gap := 14.0; var tot := ch.size() * bw2 + (ch.size() - 1) * gap
		var bx0 := vs.x * 0.5 - tot * 0.5; var by := vs.y * 0.5 + 40.0
		draw_rect(Rect2(bx0 - 16, by - 50, tot + 32, 130), Color(0.06, 0.02, 0.02, 0.85))
		draw_string(f, Vector2(bx0 - 16, by - 22), "%s lies beaten at your feet" % Nemesis.full_name(n), HORIZONTAL_ALIGNMENT_CENTER, tot + 32, 18, Color(1, 0.85, 0.8))
		for i in ch.size():
			var r := Rect2(bx0 + i * (bw2 + gap), by, bw2, 60)
			_btns.append({"rect": r, "choice": ch[i]})
			draw_rect(r, Color(0.45, 0.08, 0.08) if ch[i] == "slay" else Color(0.2, 0.15, 0.12))
			draw_rect(r, Color(1, 0.7, 0.5), false, 2.0)
			draw_string(f, Vector2(r.position.x, r.position.y + 38), str(labels[ch[i]]), HORIZONTAL_ALIGNMENT_CENTER, bw2, 20, Color(1, 0.95, 0.9))
		draw_string(f, Vector2(bx0 - 16, by + 76), "it will be spared in %d s" % int(ceil(nl.pending_t)), HORIZONTAL_ALIGNMENT_CENTER, tot + 32, 12, Color(0.9, 0.8, 0.75, 0.8))
