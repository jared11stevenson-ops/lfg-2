class_name TouchControls
extends Control
## On-screen controls for phones and tablets: a floating move stick on the left, hold buttons (strike, dodge, special, graze, gather) on the right,
## and a row of tap buttons for the panels. Multi-touch: every finger is tracked by index. Drawn in code, no art needed.
var play: Node
var stick_id := -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
const STICK_R := 90.0
## Run 37: a finger dragged up or down on the open Journal or People panel scrolls it (the walking stick does not start). Pixels of drag per scroll step.
const SWIPE_STEP := {"journal": 28.0, "people": 40.0}
var swipe_id := -1
var swipe_acc := 0.0
## Run 41: a finger on the open Hall. A tap on a tab or a row acts when the finger LIFTS on the same one without having moved (so a swipe that starts on a chosen row cannot buy or change anything);
## a drag scrolls the list, 48 px = one row.
const HALL_ROW_PX := 48.0
const HALL_SLOP := 12.0
var hall_id := -1
var hall_target := {}
var hall_start := Vector2.ZERO
var hall_moved := false
var hall_acc := 0.0
var btns: Array = []        # {id, label, rect, kind: "hold"|"tap"|"use", finger}

# ------------------------------------------------------------------ WP3: the MENU drawer (phone strip only, PhoneHud.on)
var menu_open := false
## The old button ids the context button USE stands for (tests, the bot and the tutorial spotlight still ask for them by name).
const USE_IDS := ["graze", "gather", "act", "mate", "trade", "search", "eat"]
## The drawer's rows, grouped: [group, id, label]. An id is a PlayScene.do_action id, except pause (the pause menu: settings, save, quit) and fx (Settings.safe_mode).
const MENU := [
	["Your life", "journal", "Journal"], ["Your life", "bloodline", "Bloodline"], ["Your life", "craft", "Craft"], ["Your life", "help", "Help"],
	["Your people", "people", "Your kind"], ["Your people", "diplomacy", "Diplomacy"], ["Your people", "oracle", "Oracle"],
	["World", "map", "Minimap"], ["World", "hall", "Hall"], ["World", "snap", "Snapshot"],
	["Time", "slower", "Slower  -"], ["Time", "faster", "Faster  +"], ["Time", "pause", "Pause · Settings"], ["Time", "fx", "Effects"],
]
const MENU_ROW_H := 52.0
const GROUP_COL := {"Your life": Color(0.95, 0.65, 0.3), "Your people": Color(0.55, 0.8, 1.0), "World": Color(0.55, 0.9, 0.55), "Time": Color(0.85, 0.75, 1.0)}
## Rows that stay open after a tap (a toggle or a step you may want twice); every other row closes the drawer.
const MENU_STAYS := ["slower", "faster", "map", "fx"]

func set_menu(open: bool) -> void:
	menu_open = open
	z_index = 5 if open else 0          # over the nemesis plate and feud ticker (same canvas layer, added later), seen at 1920x1080 / 1024 view
	if open:
		for b in btns:          # fingers on the action buttons let go: the drawer covers them
			if b["finger"] != -1 and b["kind"] != "tap": b["finger"] = -1
		Touch.held.clear()
	queue_redraw()

## The drawer's rectangle: the action side of the screen, full height (inside the notch insets).
func menu_rect() -> Rect2:
	var s := _vs(); var m := _safe()
	var w := minf(480.0, s.x * 0.46)
	var x0 := m.x if Settings.lefty else s.x - w - m.z
	return Rect2(x0, m.y, w, s.y - m.y - m.w)

## Whether a drawer row makes sense right now: Diplomacy and the Oracle only once the player's kind has founded a people.
func menu_row_shown(id: String) -> bool:
	if id in ["diplomacy", "oracle"]:
		if play == null or not is_instance_valid(play) or play.sim == null: return false
		return not Doctrine.players_civ(play.sim, play.player_sp).is_empty()
	return true

func menu_label(id: String, label: String) -> String:
	if play == null or not is_instance_valid(play): return label
	match id:
		"map": return "Minimap: %s" % ("on" if play.show_minimap else "off")
		"fx": return "Effects: %s" % ("light" if Settings.safe_mode else "full")
		"faster", "slower": return "%s  (x%d)" % [label, int(PlayScene.SPEEDS[play.speed_idx])]
	return label

## [{id, label, group, rect}] for the rows shown now, two columns, in MENU order.
func menu_rows() -> Array:
	var mr := menu_rect()
	var out: Array = []
	var col_w := (mr.size.x - 36.0) * 0.5
	var i := 0
	for e in MENU:
		if not menu_row_shown(str(e[1])): continue
		var r := Rect2(mr.position.x + 12.0 + float(i % 2) * (col_w + 12.0), mr.position.y + 84.0 + float(i / 2) * (MENU_ROW_H + 8.0), col_w, MENU_ROW_H)
		out.append({"id": e[1], "label": menu_label(str(e[1]), str(e[2])), "group": e[0], "rect": r})
		i += 1
	return out

## A finger went down while the drawer is open. On a row: do it. On the MENU button: close. Anywhere else off the drawer: close (the touch is used up).
func _menu_press(p: Vector2) -> bool:
	var mb := button_center("menu")
	if mb.x >= 0.0 and p.distance_to(mb) <= 42.0: set_menu(false); return true
	for row in menu_rows():
		if (row["rect"] as Rect2).has_point(p):
			menu_do(str(row["id"])); return true
	if not menu_rect().has_point(p): set_menu(false)
	return true

func menu_do(id: String) -> void:
	if play == null or not is_instance_valid(play): return
	if not id in MENU_STAYS: set_menu(false)
	match id:
		"pause": _send_key(KEY_ESCAPE)
		"fx": Settings.safe_mode = not Settings.safe_mode; Settings.save_all()
		_: play.do_action(id)

const USE_TAP_MS := 450          # generous: a slow phone (or xvfb at ~7 fps) stretches a quick tap
var _use_t0 := 0
## The context button lifted: a short tap does the ACT verb if there is one.
func _use_release() -> void:
	if play == null or not is_instance_valid(play) or not play.death_card.is_empty(): return
	if Time.get_ticks_msec() - _use_t0 > USE_TAP_MS: return
	var cu: Dictionary = play.aaa.context() if play.aaa != null else {}
	if not cu.is_empty(): play.do_action(str(cu["id"]))

## The bag has room for one more material (the EAT button also gathers then).
func _bag_room() -> bool:
	return play != null and is_instance_valid(play) and is_instance_valid(play.player) and play.player.inv_count() < play.player.carry_cap()

## What the context button says now: the ACT verb when there is something to do here, else EAT.
func use_label() -> String:
	var cx: Dictionary = play.aaa.context() if (play != null and is_instance_valid(play) and play.aaa != null) else {}
	if cx.is_empty(): return "EAT"
	match str(cx["id"]):
		"secrete": return "SILK" if "silk" in str(cx["label"]) else "WAX"
	return str(cx["id"]).to_upper()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS

var _sig := ""
func _process(dt: float) -> void:
	var sig := "%s%.2f" % [str(Settings.lefty), Settings.touch_scale]
	if sig != _sig: _sig = sig; _layout()               # the options changed: rebuild the layout
	visible = not (play != null and is_instance_valid(play) and play.photo_hide)
	if menu_open and (_panel_id() != "" or _modal_open() or (play != null and is_instance_valid(play) and not play.death_card.is_empty())): set_menu(false)
	if PhoneHud.on and not _map_set and play != null and is_instance_valid(play) and play.sim != null:
		_map_set = true; play.show_minimap = false          # the phone strip starts without the minimap (MENU > Minimap turns it on)
	_since_draw += dt
	var h := state_sig()
	if h != _draw_sig or _since_draw >= 0.5:          # the circles and their labels cost several ms of text shaping per redraw: only redraw when something they show has changed
		_draw_sig = h; _since_draw = 0.0; queue_redraw()

var _draw_sig := 0
var _map_set := false
var _since_draw := 0.0
## A cheap number that changes whenever the picture the buttons draw changes: which are held, which panel / card / menu hides them, whether ACT shows, the stick and the options.
## (Layout changes and finger events call queue_redraw themselves.)
func state_sig() -> int:
	var h := 17
	h = h * 31 + (1 if _modal_open() else 0)
	h = h * 31 + _panel_id().hash()
	h = h * 31 + (1 if play != null and is_instance_valid(play) and not play.death_card.is_empty() else 0)
	h = h * 31 + _pick_count()
	h = h * 31 + (1 if play != null and is_instance_valid(play) and play.aaa != null and not play.aaa.context().is_empty() else 0)
	h = h * 31 + stick_id
	h = h * 31 + (1 if menu_open else 0)
	if PhoneHud.on and play != null and is_instance_valid(play) and play.aaa != null: h = h * 31 + str(play.aaa.context().get("id", "")).hash()
	h = h * 31 + int(Settings.touch_opacity * 100.0)
	h = h * 31 + (1 if Touch.active else 0)
	for b in btns: h = h * 31 + (1 if b["finger"] != -1 else 0)
	return h

func _ready() -> void:
	_layout()
	get_viewport().size_changed.connect(_layout)

var test_view := Vector2.ZERO        # tests: lay out for this screen size instead of the viewport's
func _vs() -> Vector2:
	if test_view != Vector2.ZERO: return test_view
	return get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)

func _layout() -> void:
	var s := _vs()
	btns.clear()
	var r := 56.0 * Settings.touch_scale
	var m := _safe()
	if PhoneHud.on:
		_layout_strip(s, r, m); _layout_pad(s, m); queue_redraw(); return
	var bx := s.x - 150.0 - (m.x if Settings.lefty else m.z)         # the hold cluster sits on the thumb's side (mirrored below), so it clears that side's notch
	var by := s.y - 100.0 - m.w          # low enough that the cluster clears the three rows of tap buttons even on a 576 px tall phone view
	# hold buttons, thumb-arc on the right
	_add("strike", "STRIKE", Vector2(bx, by), r * 1.25, "hold")
	_add("dodge", "DODGE", Vector2(bx - 135, by + 30), r * 0.85, "hold")
	_add("ability", "SPECIAL", Vector2(bx + 5, by - 122), r * 0.85, "tap")          # one press = one use (like the Q key); it was a "hold" button, which nothing read, so SPECIAL did nothing on a phone
	_add("graze", "EAT", Vector2(bx - 120, by - 105), r * 0.7, "hold")
	_add("gather", "GATHER", Vector2(bx - 225, by - 55), r * 0.7, "hold")
	_add("act", "ACT", Vector2(bx - 250, by + 45), r * 0.85, "tap")          # the adaptive context button: only shown when there is something to do here
	if Settings.lefty:
		for b in btns: b["c"] = Vector2(s.x - b["c"].x, b["c"].y)
	# tap buttons along the top right
	var ids := [["mate", "MATE"], ["craft", "CRAFT"], ["trade", "TRADE"], ["search", "SEARCH"], ["help", "?"], ["pause", "II"]]
	var x := s.x - 12.0 - m.z
	for i in ids.size():
		x -= 74.0
		_add(ids[i][0], ids[i][1], Vector2(x + 31, 138 + m.y), 31.0, "tap")
	var ids2 := [["journal", "LOG"], ["people", "FOLK"], ["diplomacy", "DIPLO"], ["oracle", "ORACLE"], ["bloodline", "BLOOD"], ["slower", "-"], ["faster", "+"]]
	x = s.x - 12.0 - m.z
	for i in ids2.size():
		x -= 74.0
		_add(ids2[i][0], ids2[i][1], Vector2(x + 31, 205 + m.y), 31.0, "tap")
	var ids3 := [["hall", "HALL"], ["map", "MAP"], ["snap", "SNAP"]]
	x = s.x - 12.0 - m.z
	for i in ids3.size():
		x -= 74.0
		_add(ids3[i][0], ids3[i][1], Vector2(x + 31, 272 + m.y), 31.0, "tap")
	_layout_pad(s, m)
	queue_redraw()

## WP3 phone strip: four thumb buttons on the action side (STRIKE, DODGE, SPECIAL and the context button USE = EAT / MATE / TRADE / SEARCH / SILK) and ONE MENU button
## in the top corner on the same side. Every panel / time / map / snap button lives in the MENU drawer (see MENU). Left-handed: everything mirrored.
## Evidence for keeping DODGE apart (tools/touch_bot.gd MULTI line): stick + STRIKE + DODGE are held by three fingers at once, so DODGE cannot share STRIKE's button.
func _layout_strip(s: Vector2, r: float, m: Vector4) -> void:
	var bx := s.x - 120.0 - (m.x if Settings.lefty else m.z)
	var by := s.y - 110.0 - m.w
	_add("strike", "STRIKE", Vector2(bx, by), r * 1.25, "hold")
	_add("dodge", "DODGE", Vector2(bx - 150, by + 40), r * 0.9, "hold")
	_add("ability", "SPECIAL", Vector2(bx + 10, by - 150), r * 0.9, "tap")
	_add("use", "EAT", Vector2(bx - 130, by - 110), r * 0.95, "use")
	_add("menu", "MENU", Vector2(s.x - 46.0 - (m.x if Settings.lefty else m.z), 46.0 + m.y), 32.0, "tap")
	if Settings.lefty:
		for b in btns: b["c"] = Vector2(s.x - b["c"].x, b["c"].y)

func _layout_pad(s: Vector2, m: Vector4) -> void:
	# panel pad: only drawn/active while a panel is open
	var pad := [["pk_left", "<", KEY_LEFT], ["pk_right", ">", KEY_RIGHT], ["pk_up", "UP", KEY_UP], ["pk_down", "DOWN", KEY_DOWN], ["pk_1", "1", KEY_1], ["pk_2", "2", KEY_2], ["pk_3", "3", KEY_3], ["pk_4", "4", KEY_4], ["pk_5", "5", KEY_5], ["pk_tab", "TAB", KEY_TAB], ["pk_enter", "OK", KEY_ENTER], ["pk_close", "CLOSE", 0]]
	for i in pad.size():
		_add(pad[i][0], pad[i][1], Vector2(s.x * 0.5 - 366 + i * 66, s.y - 40 - m.w), 31.0, "tap")
	# doctrine / death-card choices
	# (left of ACT, which sits right of centre; mirrored for the left-handed layout so the two never overlap)
	for i in 3: _add("pick%d" % i, str(i + 1), Vector2((s.x * 0.5 + 10.0 if Settings.lefty else s.x * 0.5 - 190.0) + i * 90.0, s.y - 70), 34.0, "tap")

## Notch / rounded-corner insets in view units: (left, top, right, bottom). Zero where the OS reports no cut-outs (see Touch.safe_insets).
func _safe() -> Vector4:
	return Touch.safe_insets(_vs())

func _panel_id() -> String:
	if play == null or not is_instance_valid(play): return ""
	return play.open_panel_id()

## Screen position of a control for the tutorial spotlight, or (-1,-1).
func button_center(id: String) -> Vector2:
	if id == "stick": return Vector2(_vs().x - 150.0 if Settings.lefty else 150.0, _vs().y - 150.0)
	for b in btns: if b["id"] == id: return b["c"]
	if PhoneHud.on:
		if id in USE_IDS: return button_center("use")
		if id == "pause" and not menu_open: return button_center("menu")
		for row in menu_rows(): if row["id"] == id: return (row["rect"] as Rect2).get_center() if menu_open else button_center("menu")
	return Vector2(-1, -1)

func _add(id: String, label: String, c: Vector2, rad: float, kind: String) -> void:
	btns.append({"id": id, "label": label, "c": c, "r": rad, "kind": kind, "finger": -1})

func _craft_open() -> bool:
	return play != null and is_instance_valid(play) and play.craft_ui != null

## A menu, the craft screen or the pause menu is up: the game buttons are hidden and cannot be pressed (they would sit half under the window and fire behind it).
func _modal_open() -> bool:
	return _craft_open() or (is_inside_tree() and get_tree().paused)

## How many heir (death card) or doctrine (offer) choices there are right now: the numbered buttons beyond that are not shown.
func _pick_count() -> int:
	if play == null or not is_instance_valid(play): return 0
	if not play.death_card.is_empty(): return (play.death_card.get("heirs", []) as Array).size()
	var mine: Dictionary = Doctrine.players_civ(play.sim, play.player.sp) if is_instance_valid(play.player) else {}
	return (mine.get("offer", []) as Array).size()

## True while the numbered doctrine / heir buttons are on screen (right-handed they sit at the bottom left of centre, where the chronicle box is: the HUD narrows it then).
func pick_buttons_up() -> bool:
	return _pick_count() > 0 and not _modal_open() and _panel_id() == ""

## Run 38: which of the panel pad's buttons each full-screen panel uses (the keys its handler in PlayScene / Hall answers). A pad button not listed is not drawn and not pressable
## there: before, all 12 showed on every panel and a key the panel ignores fell through to the game (1 / 2 / 3 on the Journal picked a doctrine). CLOSE is always there.
## Checked against the real handlers in tests/test_pad_keys.gd. An unknown panel shows the whole pad.
const PAD_KEYS := {
	"hall": ["pk_left", "pk_right", "pk_up", "pk_down", "pk_tab", "pk_enter"],
	"journal": ["pk_left", "pk_right", "pk_up", "pk_down"],
	"diplomacy": ["pk_left", "pk_right", "pk_up", "pk_down", "pk_1", "pk_2", "pk_3", "pk_4", "pk_5", "pk_enter"],
	"bloodline": ["pk_up", "pk_down", "pk_enter"],
	"people": ["pk_up", "pk_down"],
	"oracle": [],
	"help": ["pk_tab"],
	# Run 42: the same panels while there is nothing to act on (see `_pad_panel`): only CLOSE.
	"diplomacy_none": [],
	"people_fits": [],
}
static func pad_shows(panel_id: String, id: String) -> bool:
	if id == "pk_close" or not PAD_KEYS.has(panel_id): return true
	return id in (PAD_KEYS[panel_id] as Array)

## Run 42: the key into PAD_KEYS for the panel as it is right now. Diplomacy with nobody to speak to (no people of your own yet, or no neighbour met: the panel only says so) and a People
## panel whose text already fits the screen (UP / DOWN had nothing to scroll) show only CLOSE; every other panel is its own id. Cheap: only looked at while a panel is open.
func _pad_panel() -> String:
	var pid := _panel_id()
	if pid == "" or play == null or not is_instance_valid(play): return pid
	if pid == "diplomacy" and play.sim != null:
		var mine: Dictionary = Doctrine.players_civ(play.sim, play.player_sp)
		if mine.is_empty() or Diplomacy.contacts(play.sim, mine).is_empty(): return "diplomacy_none"
	elif pid == "people" and play.people_max <= 0:
		return "people_fits"
	return pid

func _visible_btn(b: Dictionary) -> bool:
	if _modal_open(): return false
	var id: String = b["id"]
	if play != null and is_instance_valid(play) and play.get("ascent") != null and not id in ["strike", "dodge", "ability"] and not id.begins_with("pick") and not (id == "menu" and bool(play.ascent.life_mode)): return false          # (pause: the run HUD draws its own, top right)          # Ascent mode: only the fight buttons
	if menu_open and id != "menu": return false          # the drawer covers the action side
	var panel := _panel_id() != ""
	var dead: bool = play != null and is_instance_valid(play) and not play.death_card.is_empty()
	if id.begins_with("pk_"): return panel and pad_shows(_pad_panel(), id)
	if id.begins_with("pick"): return play != null and is_instance_valid(play) and not panel and int(id.substr(4)) < _pick_count()
	if dead: return false                       # the heir card is up: only the numbered buttons make sense
	if id == "act": return not panel and play != null and is_instance_valid(play) and play.aaa != null and not play.aaa.context().is_empty()
	return not panel          # hold and tap buttons are hidden (and not pressable) while a panel is open: only the panel pad shows

func _hit(p: Vector2) -> int:
	for i in btns.size():
		var b: Dictionary = btns[i]
		if not _visible_btn(b): continue
		if p.distance_to(b["c"]) <= float(b["r"]) + 10.0: return i
	return -1

## A tap on a tappable row of the open panel (the diplomacy rows). True when the tap was used.
func _panel_tap(p: Vector2) -> bool:
	if _modal_open() or _panel_id() == "" or play == null or not is_instance_valid(play) or play.hud == null: return false
	for tp in play.hud.panel_taps:
		if (tp["rect"] as Rect2).has_point(p - play.hud.position): return play.panel_tap(tp)
	return false

## What is under a finger on the open Hall: {"kind": "tab"|"row"|"none", "idx"} (a row's idx is its index in Hall.rows()), or {} when the Hall is not open / the point is off its panel.
func _hall_target(p: Vector2) -> Dictionary:
	if _modal_open() or play == null or not is_instance_valid(play) or not play.show_hall or play.hall == null: return {}
	var v := _vs()
	for i in Hall.TABS.size():
		if AaaLayer.hall_tab_rect(v, i).has_point(p): return {"kind": "tab", "idx": i}
	var h: Hall = play.hall
	for j in mini(h.rows().size() - h.scroll, Hall.visible_rows()):
		if AaaLayer.hall_row_rect(v, j).has_point(p): return {"kind": "row", "idx": h.scroll + j}
	return {"kind": "none", "idx": -1} if AaaLayer.hall_panel(v).has_point(p) else {}

## A finger goes down on the open Hall panel: nothing happens yet (see _hall_end); the touch is kept so it does not start the walking stick. True when the Hall took it.
func _hall_begin(finger: int, p: Vector2) -> bool:
	if hall_id != -1: return false
	var t := _hall_target(p)
	if t.is_empty(): return false
	hall_id = finger; hall_target = t; hall_start = p; hall_moved = false; hall_acc = 0.0
	return true

## The finger moved: past a small slop it is a swipe, and the list follows it (down = earlier rows).
func hall_drag(p: Vector2, dy: float) -> void:
	if play == null or not is_instance_valid(play) or not play.show_hall or play.hall == null: return
	if p.distance_to(hall_start) > HALL_SLOP: hall_moved = true
	hall_acc += dy
	if not hall_moved: return
	var n := int(hall_acc / HALL_ROW_PX)
	if n == 0: return
	hall_acc -= float(n) * HALL_ROW_PX
	(play.hall as Hall).scroll_by(-n)

## The finger lifted: if it never moved and is still on the tab or row it went down on, that is a tap (a tab switches, a row is chosen, a second tap on the chosen row does it).
func _hall_end(p: Vector2) -> void:
	var t := hall_target; var moved := hall_moved
	hall_id = -1; hall_target = {}; hall_moved = false; hall_acc = 0.0
	if moved or t.is_empty() or str(t["kind"]) == "none": return
	var now := _hall_target(p)
	if now.is_empty() or str(now["kind"]) != str(t["kind"]) or int(now["idx"]) != int(t["idx"]): return
	if str(t["kind"]) == "tab": play.hall.tap_tab(int(t["idx"]))
	else: play.hall_tap_row(int(t["idx"]))

## A tap on the potential-mate panel shows the next candidate (a keyboard player presses Z). True when the tap was used.
func _mate_tap(p: Vector2) -> bool:
	if _modal_open() or _panel_id() != "" or play == null or not is_instance_valid(play) or play.hud == null or not play.death_card.is_empty(): return false
	var r: Rect2 = play.hud.mate_rect
	if r.size == Vector2.ZERO or not r.has_point(p - play.hud.position): return false
	play.do_action("mate_next")
	return true

## A tap on a heir's row of the death card chooses that heir (the numbered buttons below the card do the same). True when the tap was used.
func _heir_tap(p: Vector2) -> bool:
	if _modal_open() or play == null or not is_instance_valid(play) or play.hud == null or play.death_card.is_empty(): return false
	var n := (play.death_card.get("heirs", []) as Array).size()
	for i in n:
		if Hud.death_row_rect(play.hud.size, i).has_point(p - play.hud.position):
			play.resolve_death(i)
			return true
	return false

func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var p: Vector2 = ev.position
		if ev.pressed:
			if menu_open and _menu_press(p): queue_redraw(); return
			if _hit(p) < 0 and (_mate_tap(p) or _panel_tap(p) or _heir_tap(p) or _hall_begin(ev.index, p)): return
			var i := _hit(p)
			if i >= 0:
				var b: Dictionary = btns[i]
				b["finger"] = ev.index
				_press(b)
			elif swipe_id == -1 and _swipe_panel() and not _beside_page(p):
				swipe_id = ev.index; swipe_acc = 0.0
			elif _panel_owns(p):
				pass          # a finger on an open panel's page (Oracle, Bloodline, Diplomacy, Help, a second finger on a swiping panel) is not the walking stick: a swipe to read would walk the animal
			elif stick_id == -1 and not _modal_open() and (p.x < _vs().x * 0.5) != Settings.lefty:
				stick_id = ev.index; stick_origin = p; stick_pos = p; Touch.move = Vector2.ZERO
		else:
			if ev.index == swipe_id: swipe_id = -1
			if ev.index == hall_id: _hall_end(p)
			if ev.index == stick_id:
				stick_id = -1; Touch.move = Vector2.ZERO
			for b in btns:
				if b["finger"] == ev.index:
					b["finger"] = -1
					if b["kind"] == "hold": Touch.held.erase(b["id"])
					if b["kind"] == "use": Touch.held.erase("graze"); Touch.held.erase("gather"); _use_release()
		queue_redraw()
	elif ev is InputEventScreenDrag and ev.index == swipe_id:
		swipe_by((ev as InputEventScreenDrag).relative.y)
	elif ev is InputEventScreenDrag and ev.index == hall_id:
		hall_drag((ev as InputEventScreenDrag).position, (ev as InputEventScreenDrag).relative.y)
	elif ev is InputEventScreenDrag and ev.index == stick_id:
		stick_pos = ev.position
		var d := stick_pos - stick_origin
		if d.length() > STICK_R: stick_origin = stick_pos - d.normalized() * STICK_R; d = stick_pos - stick_origin
		Touch.move = d / STICK_R if d.length() > 12.0 else Vector2.ZERO
		queue_redraw()

## Run 43: true when a full-screen panel is open and the point is on its page (the rectangle the HUD drew this frame). Off the page (the strips of world beside it) the stick still starts, so a
## player who opened the Journal in a fight can still run.
func _panel_owns(p: Vector2) -> bool:
	if _modal_open() or play == null or not is_instance_valid(play) or play.hud == null or _panel_id() == "": return false
	var hud: Hud = play.hud
	return hud.panel_area.size.x > 0.0 and hud.panel_area.has_point(p - hud.position)

## Run 43: true when the HUD has drawn the open panel's page and the point is off it (the strips of world beside the page). A swipe never starts there; the stick does.
## Unknown page (nothing drawn yet, as in tests that do not draw): false, so a swipe starts anywhere as before.
func _beside_page(p: Vector2) -> bool:
	if play == null or not is_instance_valid(play) or play.hud == null: return false
	var hud: Hud = play.hud
	return hud.panel_area.size.x > 0.0 and not hud.panel_area.has_point(p - hud.position)

## True while the open panel is one a swipe scrolls (the Journal or the People panel) and nothing else is on top of it.
func _swipe_panel() -> bool:
	if _modal_open() or play == null or not is_instance_valid(play) or not play.death_card.is_empty(): return false
	return SWIPE_STEP.has(_panel_id())

## A drag of `dy` px (view coordinates, down is positive) on that panel: the content follows the finger, one scroll step per SWIPE_STEP px (the rest is kept for the next move).
func swipe_by(dy: float) -> void:
	if not _swipe_panel(): return
	swipe_acc += dy
	var step: float = SWIPE_STEP[_panel_id()]
	var n := int(swipe_acc / step)
	if n == 0: return
	swipe_acc -= float(n) * step
	play.panel_scroll(n)

func _press(b: Dictionary) -> void:
	var id: String = b["id"]
	if b["kind"] == "hold": Touch.held[id] = true; return
	if play == null or not is_instance_valid(play): return
	if id == "menu": set_menu(not menu_open); return
	if b["kind"] == "use":
		# Held = EAT (it also gathers while the bag has room: the old GATHER button). A short tap while there is something to do here = ACT, done when the finger lifts
		# (see _use_release): found by tools/touch_bot.gd, where an ACT-on-press button paired with a nearby mate instead of eating, so EAT was unreachable near a mate.
		Touch.held["graze"] = true
		if _bag_room(): Touch.held["gather"] = true
		_use_t0 = Time.get_ticks_msec()
		return
	if id == "pause": _send_key(KEY_ESCAPE); return
	if id.begins_with("pk_"):
		if id == "pk_close":
			var pid := _panel_id()
			if pid != "": play.do_action(pid)
		else: _send_key({"pk_left": KEY_LEFT, "pk_right": KEY_RIGHT, "pk_up": KEY_UP, "pk_down": KEY_DOWN, "pk_1": KEY_1, "pk_2": KEY_2, "pk_3": KEY_3, "pk_4": KEY_4, "pk_5": KEY_5, "pk_tab": KEY_TAB, "pk_enter": KEY_ENTER}[id])
		return
	if id.begins_with("pick"):
		var n := int(id.substr(4))
		if not play.death_card.is_empty(): play.resolve_death(n)
		else: play._choose_doctrine(n)
		return
	if id == "act":
		var cx: Dictionary = play.aaa.context() if play.aaa != null else {}
		if not cx.is_empty() and play.death_card.is_empty(): play.do_action(str(cx["id"]))
		return
	if play.death_card.is_empty() and is_instance_valid(play.player): play.do_action(id)

func _send_key(code: int) -> void:
	var e := InputEventKey.new(); e.keycode = code as Key; e.pressed = true
	Input.parse_input_event(e)

func _offer() -> bool:
	if not is_instance_valid(play.player): return false
	var mine: Dictionary = Doctrine.players_civ(play.sim, play.player.sp)
	return not mine.is_empty() and not (mine.get("offer", []) as Array).is_empty()

func _draw() -> void:
	var f := ThemeDB.fallback_font
	if stick_id != -1:
		draw_circle(stick_origin, STICK_R, Color(1, 1, 1, 0.10))
		draw_arc(stick_origin, STICK_R, 0, TAU, 40, Color(1, 1, 1, 0.35), 2.0)
		draw_circle(stick_pos, 34.0, Color(1, 1, 1, 0.35))
	elif Touch.active and _panel_id() == "" and not _modal_open():
		var s := _vs()
		draw_arc(Vector2(s.x - 150 if Settings.lefty else 150.0, s.y - 150), STICK_R, 0, TAU, 40, Color(1, 1, 1, 0.15 * Settings.touch_opacity), 2.0)
	if menu_open: _draw_menu(f)
	for b in btns:
		var down: bool = b["finger"] != -1
		if not _visible_btn(b): continue
		var col := Color(1, 0.55, 0.3, 0.55 if down else 0.28) if (b["kind"] == "hold" or b["id"] == "ability") else Color(0.5, 0.8, 1, 0.55 if down else 0.25)
		var label: String = b["label"]
		if b["kind"] == "use":
			label = use_label()
			col = Color(1.0, 0.85, 0.3, 0.7 if down else 0.45) if label != "EAT" else Color(0.55, 0.9, 0.45, 0.55 if down else 0.3)
		if b["id"] == "menu":
			label = "CLOSE" if menu_open else "MENU"
			col = Color(0.2, 0.18, 0.3, 0.8 if menu_open else 0.55)
		if b["id"] == "act": col = Color(1.0, 0.85, 0.3, 0.7 if down else 0.45)
		col.a *= Settings.touch_opacity if b["id"] != "menu" else 1.0
		draw_circle(b["c"], b["r"], col)
		draw_arc(b["c"], b["r"], 0, TAU, 32, Color(1, 1, 1, 0.5 * Settings.touch_opacity), 2.0)
		var fs := 15 if b["r"] > 40 else 12
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, b["c"] + Vector2(-w * 0.5, fs * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9 * maxf(Settings.touch_opacity, 0.6)))
		if b["kind"] == "use" and label != "EAT": draw_string(f, b["c"] + Vector2(-40, 26), "hold: eat", HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color(1, 1, 1, 0.75))

## The MENU drawer: a dim over the world, the drawer on the action side, a header with the world's clock, then the rows (52 px tall, two columns, coloured by group).
func _draw_menu(f: Font) -> void:
	var s := _vs()
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.35))
	var mr := menu_rect()
	draw_rect(mr, Color(0.07, 0.06, 0.12, 0.94))
	draw_rect(mr, Color(0.78, 0.6, 0.22), false, 2.0)
	var hx := mr.position.x + 16.0 + (64.0 if Settings.lefty else 0.0)
	draw_string(f, Vector2(hx, mr.position.y + 34), "MENU", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.92, 0.75))
	if play != null and is_instance_valid(play) and play.sim != null:
		var sub := "Year %d · %s · time x%d" % [play.year(), play.season_name(), int(PlayScene.SPEEDS[play.speed_idx])]
		draw_string(f, Vector2(hx, mr.position.y + 60), sub, HORIZONTAL_ALIGNMENT_LEFT, mr.size.x - 110.0, 13, Color(0.85, 0.85, 0.95))
	for row in menu_rows():
		var r: Rect2 = row["rect"]
		var gc: Color = GROUP_COL.get(str(row["group"]), Color.WHITE)
		draw_rect(r, Color(gc.r * 0.25, gc.g * 0.25, gc.b * 0.25, 0.9))
		draw_rect(Rect2(r.position, Vector2(5, r.size.y)), gc)
		draw_rect(r, Color(gc.r, gc.g, gc.b, 0.6), false, 1.5)
		draw_string(f, r.position + Vector2(16, 22), str(row["label"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 22.0, 16, Color(1, 1, 1, 0.95))
		draw_string(f, r.position + Vector2(16, 42), str(row["group"]).to_lower(), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 22.0, 11, Color(gc.r, gc.g, gc.b, 0.85))
