class_name CouncilCards
extends Control
## The council card on screen (overhaul prototype, see sim/council.gd). One big parchment card over the dimmed world: who your people are, what is happening,
## and 2-3 big choice tiles whose effects are previewed as icon chips with numbers (the same numbers the simulation then applies). One thumb: tap a tile, or swipe
## the card left (first choice) / right (last choice). If nobody touches it, a 5 s bar runs out and the highlighted "let it ride" choice is taken. Touching the card's
## text holds the timer (reading time). After a choice, the chronicle of consequences shows what happened, and later consequences arrive as toasts.
var play: Node
const RIDE_S := 5.0
var ride_t := RIDE_S
var held := false
var _card_tick := -1
var _tile_rects: Array = []
var _card_rect := Rect2()
var _press := Vector2(-1, -1)
var _press_id := -99
var _strip: Array = []          # [{text, chips, t}] recent chronicle lines shown at the top after a choice
var _log_seen := 0
var force_view := Vector2.ZERO  # tests: lay out for this view size instead of the real one

const COL := {"wealth": Color(0.86, 0.66, 0.18), "pop": Color(0.3, 0.62, 0.3), "unrest": Color(0.75, 0.25, 0.2), "xp": Color(0.25, 0.42, 0.75), "wp": Color(0.6, 0.42, 0.7),
	"space": Color(0.2, 0.55, 0.7), "rel": Color(0.8, 0.45, 0.5), "rival_wp": Color(0.5, 0.35, 0.25), "meme": Color(0.45, 0.4, 0.65), "pact": Color(0.3, 0.55, 0.55),
	"doctrine": Color(0.55, 0.4, 0.15), "life": Color(0.75, 0.35, 0.55), "later": Color(0.45, 0.45, 0.45), "follow": Color(0.45, 0.45, 0.45),
	"food": Color(0.4, 0.6, 0.25), "research": Color(0.25, 0.42, 0.75), "trade": Color(0.3, 0.55, 0.55), "atk": Color(0.7, 0.25, 0.2), "def": Color(0.45, 0.45, 0.55), "expand": Color(0.55, 0.5, 0.3)}
const BODY_COL := {"flier": Color(0.35, 0.5, 0.75), "burrower": Color(0.5, 0.35, 0.2), "swimmer": Color(0.2, 0.55, 0.6), "walker": Color(0.45, 0.55, 0.25)}

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	UiKit.fit_safe(self)

func _sim() -> EcoSim: return play.sim if play != null and is_instance_valid(play) else null

func card() -> Dictionary:
	var sim := _sim()
	if sim == null or not Council.enabled(sim): return {}
	var civ := Council.people(sim)
	if civ.is_empty(): return {}
	return Council.state(civ)["cur"]

func is_open() -> bool: return not card().is_empty()

func _process(dt: float) -> void:
	var sim := _sim()
	if sim == null: return
	var civ := Council.people(sim)
	if civ.is_empty(): return
	var c: Dictionary = Council.state(civ)["cur"]
	if not c.is_empty():
		if int(c["tick"]) != _card_tick:
			_card_tick = int(c["tick"]); ride_t = RIDE_S; held = false
			if play.get("sfx") != null and play.has_method("_stinger"): play._stinger("offer")
		if not held: ride_t -= dt
		if ride_t <= 0.0: pick(int(c["ride"]), "rode")
	# the chronicle of consequences: new log lines (choices and delayed consequences) scroll in at the top
	var lg: Array = Council.state(civ)["log"]
	if lg.size() < _log_seen: _log_seen = 0
	while _log_seen < lg.size():
		var e: Dictionary = lg[_log_seen]; _log_seen += 1
		_strip.append({"text": str(e["text"]), "chips": e["chips"], "t": 7.0})
		if _strip.size() > 3: _strip.pop_front()
	for s in _strip: s["t"] = float(s["t"]) - dt
	_strip = _strip.filter(func(s): return float(s["t"]) > 0.0)
	queue_redraw()

func pick(i: int, how: String = "chose") -> void:
	var sim := _sim()
	if sim == null: return
	var civ := Council.people(sim)
	if civ.is_empty(): return
	Council.choose(sim, civ, i, how)
	_card_tick = -1
	if play.has_method("note_action"): play.note_action("council")

func _view() -> Vector2: return force_view if force_view != Vector2.ZERO else size

# ------------------------------------------------------------------ layout (shared by drawing and tapping)
func layout(c: Dictionary) -> Dictionary:
	var v := _view()
	var w: float = minf(v.x - 24.0, 980.0)
	var cr := Rect2((v.x - w) * 0.5, 10.0, w, v.y - 20.0)
	var n: int = (c["choices"] as Array).size()
	var gap := 12.0
	var th: float = clampf(cr.size.y * 0.46, 170.0, 260.0)
	var tw: float = (cr.size.x - 32.0 - gap * float(n - 1)) / float(n)
	var tiles: Array = []
	for i in n: tiles.append(Rect2(cr.position.x + 16.0 + float(i) * (tw + gap), cr.end.y - th - 46.0, tw, th))
	return {"card": cr, "tiles": tiles, "bar": Rect2(cr.position.x + 16.0, cr.end.y - 32.0, cr.size.x - 32.0, 20.0)}

# ------------------------------------------------------------------ input: tap a tile, swipe the card, hold to read
func _input(ev: InputEvent) -> void:
	if not is_open() or not visible: return
	var pos := Vector2(-1, -1); var down := false; var up := false; var id := 0
	if ev is InputEventScreenTouch:
		pos = ev.position - global_position; down = ev.pressed; up = not ev.pressed; id = ev.index
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not Touch.active:
		pos = ev.position - global_position; down = ev.pressed; up = not ev.pressed; id = -1
	elif ev is InputEventScreenDrag or ev is InputEventMouseMotion:
		get_viewport().set_input_as_handled(); return
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var k: int = ev.keycode
		var c0 := card()
		if k >= KEY_1 and k <= KEY_3 and k - KEY_1 < (c0["choices"] as Array).size(): pick(k - KEY_1); get_viewport().set_input_as_handled()
		elif k == KEY_SPACE or k == KEY_ENTER: pick(int(c0["ride"]), "rode"); get_viewport().set_input_as_handled()
		return
	else: return
	get_viewport().set_input_as_handled()          # while a card is up the world underneath does not take touches
	tap_at(pos, down, up, id)

## Testable entry: a finger goes down (down=true) or lifts (up=true) at pos (this node's coordinates).
func tap_at(pos: Vector2, down: bool, up: bool, id: int = 0) -> void:
	var c := card()
	if c.is_empty(): return
	var L := layout(c)
	if down:
		_press = pos; _press_id = id
		held = (L["card"] as Rect2).has_point(pos) and _tile_at(L, pos) < 0          # a thumb resting on the text holds the timer
		return
	if up and _press_id == id:
		held = false
		var dx := pos.x - _press.x
		var n: int = (c["choices"] as Array).size()
		if absf(dx) > 110.0 and absf(pos.y - _press.y) < 120.0:
			pick(0 if dx < 0.0 else n - 1); _press = Vector2(-1, -1); return
		var t := _tile_at(L, pos)
		if t >= 0 and t == _tile_at(L, _press): pick(t)
		_press = Vector2(-1, -1)

func _tile_at(L: Dictionary, p: Vector2) -> int:
	for i in (L["tiles"] as Array).size():
		if (L["tiles"][i] as Rect2).has_point(p): return i
	return -1

# ------------------------------------------------------------------ drawing
func _draw() -> void:
	var f := ThemeDB.fallback_font
	var c := card()
	if not c.is_empty(): _draw_card(f, c)
	elif not _strip.is_empty(): _draw_strip(f)

func _draw_strip(f: Font) -> void:
	var v := _view()
	var w: float = minf(v.x - 40.0, 760.0)
	var y := 64.0
	for s in _strip:
		var a: float = clampf(float(s["t"]) / 1.0, 0.0, 1.0)
		var r := Rect2((v.x - w) * 0.5, y, w, 44.0)
		draw_rect(r, Color(0.1, 0.07, 0.12, 0.78 * a))
		draw_rect(r, Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, a), false, 1.5)
		draw_string(f, r.position + Vector2(12, 18), str(s["text"]), HORIZONTAL_ALIGNMENT_LEFT, w - 24, 15, Color(0.97, 0.9, 0.7, a))
		draw_string(f, r.position + Vector2(12, 37), "  ·  ".join(PackedStringArray((s["chips"] as Array).slice(0, 5))), HORIZONTAL_ALIGNMENT_LEFT, w - 24, 13, Color(0.85, 0.85, 0.8, a))
		y += 50.0

func _draw_card(f: Font, c: Dictionary) -> void:
	var sim := _sim(); var civ := Council.people(sim)
	var L := layout(c)
	var cr: Rect2 = L["card"]
	draw_rect(Rect2(-position, get_viewport_rect().size), Color(0.04, 0.03, 0.1, 0.55))
	UiKit.panel(self, cr, 0.98)
	var bc: Color = BODY_COL.get(str(c.get("body", "walker")), UiKit.GOLD)
	draw_rect(Rect2(cr.position + Vector2(8, 8), Vector2(cr.size.x - 16, 6)), bc)
	# emblem
	var em := cr.position + Vector2(58, 64)
	_emblem(em, 38.0, str(c["type"]), bc)
	draw_string(f, cr.position + Vector2(110, 54), str(c["title"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, cr.size.x - 130, 30, UiKit.INK)
	var lz := Council.lens(sim, civ)
	draw_string(f, cr.position + Vector2(112, 80), "Council of %s · %s · %s, %s" % [str(civ.get("name", "?")), str(lz["kind"]), str(lz["body"]), Tongue.NAMES.get(str(lz["sense"]), "")], HORIZONTAL_ALIGNMENT_LEFT, cr.size.x - 130, 14, UiKit.RUST)
	var tile_top: float = (L["tiles"][0] as Rect2).position.y
	var body_h: float = tile_top - (cr.position.y + 116.0) - 6.0
	draw_multiline_string(f, cr.position + Vector2(24, 134), str(c["text"]), HORIZONTAL_ALIGNMENT_LEFT, cr.size.x - 48, 19, maxi(1, int(body_h / 24.0)), UiKit.INK, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
	var ch: Array = c["choices"]
	for i in ch.size():
		var r: Rect2 = L["tiles"][i]
		var ride: bool = i == int(c["ride"])
		draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(0, 0, 0, 0.25))
		draw_rect(r, Color(1.0, 0.96, 0.82) if ride else Color(0.97, 0.92, 0.8))
		draw_rect(r, UiKit.GOLD if ride else UiKit.INK, false, 4.0 if ride else 2.0)
		draw_string(f, r.position + Vector2(12, 30), str(ch[i]["label"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 20, UiKit.INK)
		draw_string(f, r.position + Vector2(12, 52), str(ch[i]["why"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 13, UiKit.INK.lightened(0.3))
		var chips := Council.chips(sim, Council.preview(sim, civ, ch[i]))
		var y := r.position.y + 64.0
		for k in mini(chips.size(), int((r.size.y - 70.0) / 27.0)):
			_chip(f, Vector2(r.position.x + 10, y), r.size.x - 20, chips[k])
			y += 27.0
	# the let-it-ride bar
	var bar: Rect2 = L["bar"]
	var fr: float = clampf(ride_t / RIDE_S, 0.0, 1.0)
	draw_rect(bar, Color(0.2, 0.15, 0.2, 0.25))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * fr, bar.size.y)), Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.85))
	var msg := ("Holding while you read" if held else "Let it ride in %d s: %s" % [int(ceil(ride_t)), str(ch[int(c["ride"])]["label"])]) + Touch.say("   ·   tap a choice or swipe  ◀ first / last ▶")
	draw_string(f, bar.position + Vector2(8, 15), msg, HORIZONTAL_ALIGNMENT_LEFT, bar.size.x - 16, 13, UiKit.INK)

func _chip(f: Font, p: Vector2, w: float, chip: Array) -> void:
	var key: String = chip[0]; var sgn: int = chip[2]
	var col: Color = COL.get(key, Color(0.4, 0.4, 0.4))
	var bg := Color(0.3, 0.6, 0.3, 0.16) if sgn > 0 else (Color(0.75, 0.25, 0.2, 0.16) if sgn < 0 else Color(0.4, 0.4, 0.4, 0.12))
	draw_rect(Rect2(p, Vector2(w, 23)), bg)
	_icon(p + Vector2(12, 11.5), 8.5, key, col)
	draw_string(f, p + Vector2(26, 17), str(chip[1]), HORIZONTAL_ALIGNMENT_LEFT, w - 30, 14, UiKit.INK if sgn >= 0 else UiKit.RUST)

## Tiny drawn icons (no font glyphs needed): coin, folk, flame, book, tower, rocket, hands, seal...
func _icon(c: Vector2, r: float, key: String, col: Color) -> void:
	match key:
		"wealth": draw_circle(c, r, col); draw_circle(c, r * 0.55, col.darkened(0.25))
		"pop", "food": draw_circle(c + Vector2(-r * 0.45, -r * 0.2), r * 0.42, col); draw_circle(c + Vector2(r * 0.45, -r * 0.2), r * 0.42, col); draw_rect(Rect2(c + Vector2(-r, r * 0.2), Vector2(2 * r, r * 0.7)), col)
		"unrest", "atk": draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, r), c + Vector2(-r * 0.8, r)]), col)
		"xp", "research": draw_rect(Rect2(c - Vector2(r, r * 0.7), Vector2(r * 2, r * 1.4)), col); draw_line(c + Vector2(0, -r * 0.7), c + Vector2(0, r * 0.7), Color(1, 1, 1, 0.8), 1.5)
		"wp", "rival_wp", "def": draw_rect(Rect2(c - Vector2(r * 0.5, r), Vector2(r, r * 2)), col); draw_rect(Rect2(c - Vector2(r, -r * 0.4), Vector2(r * 2, r * 0.6)), col)
		"space": draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.5, r * 0.6), c + Vector2(-r * 0.5, r * 0.6)]), col); draw_circle(c + Vector2(0, r * 0.8), r * 0.3, Color(0.9, 0.5, 0.2))
		"rel", "pact", "trade": draw_circle(c + Vector2(-r * 0.4, 0), r * 0.6, col); draw_circle(c + Vector2(r * 0.4, 0), r * 0.6, col.lightened(0.25))
		"life": draw_circle(c, r * 0.75, col); draw_circle(c + Vector2(0, -r * 0.15), r * 0.3, Color(1, 1, 1, 0.85))
		"later", "follow": draw_arc(c, r * 0.9, 0, TAU, 16, col, 2.0); draw_line(c, c + Vector2(0, -r * 0.6), col, 2.0); draw_line(c, c + Vector2(r * 0.5, 0), col, 2.0)
		_: draw_circle(c, r * 0.8, col)

func _emblem(c: Vector2, r: float, tp: String, bc: Color) -> void:
	draw_circle(c, r + 4.0, UiKit.INK)
	draw_circle(c, r, bc.lightened(0.35))
	var ink := UiKit.INK
	match tp:
		"drought", "bounty":
			for k in 8:
				var a := TAU * k / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.5, c + Vector2(cos(a), sin(a)) * r * 0.85, ink, 3.0)
			draw_circle(c, r * 0.38, Color(0.95, 0.7, 0.2) if tp == "drought" else Color(0.5, 0.75, 0.3))
		"plague":
			for k in 5: draw_circle(c + Vector2(cos(k * 1.3), sin(k * 1.9)) * r * 0.45, r * 0.16, Color(0.45, 0.6, 0.2))
		"ultimatum", "border_clash", "reckoning":
			draw_line(c + Vector2(-r, -r) * 0.6, c + Vector2(r, r) * 0.6, ink, 5.0); draw_line(c + Vector2(r, -r) * 0.6, c + Vector2(-r, r) * 0.6, ink, 5.0)
		"space_race", "omen":
			var pts := PackedVector2Array()
			for k in 10:
				var a2 := TAU * k / 10.0 - PI / 2.0
				pts.append(c + Vector2(cos(a2), sin(a2)) * r * (0.75 if k % 2 == 0 else 0.32))
			draw_colored_polygon(pts, Color(0.98, 0.9, 0.5)); var closed := pts.duplicate(); closed.append(pts[0]); draw_polyline(closed, ink, 2.0)
		"tongue_split", "new_tongue":
			for k in 3: draw_arc(c + Vector2(-r * 0.3, 0), r * (0.25 + 0.2 * k), -0.9, 0.9, 10, ink, 3.0)
		"wonder_race":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.75), c + Vector2(r * 0.6, r * 0.55), c + Vector2(-r * 0.6, r * 0.55)]), Color(0.85, 0.75, 0.5)); draw_line(c + Vector2(-r * 0.7, r * 0.55), c + Vector2(r * 0.7, r * 0.55), ink, 3.0)
		"age_turn":
			draw_arc(c, r * 0.6, PI, TAU, 16, ink, 4.0); draw_line(c + Vector2(-r * 0.8, 0), c + Vector2(r * 0.8, 0), ink, 3.0)
			for k in 5:
				var a3 := PI + PI * (k + 0.5) / 5.0
				draw_line(c + Vector2(cos(a3), sin(a3)) * r * 0.7, c + Vector2(cos(a3), sin(a3)) * r * 0.95, ink, 2.5)
		_:
			draw_circle(c, r * 0.3, ink)
