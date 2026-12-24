class_name UI extends CanvasLayer
# Every menu and panel. Sizes assume a phone: the canvas is 720 units tall, so touch targets start at 76.
const INK := Color("#f7ecd4")
const DIM := Color("#b9c4b0")
const DEEP := Color("#12342d")
const DEEPER := Color("#0a211d")
const HOT := Color("#e8432a")
const GOLD := Color("#f4b82e")
const SKY := Color("#74cfd6")
const GOOD := Color("#bfe08a")
const BAD := Color("#ff8a6a")
static var display: Font
static var body: Font
static var bold: Font
var app: Node
var root := Control.new()
var screens := {}
var hud := Hud.new()
var touch := TouchPad.new()
var veil := ColorRect.new()
var veil_t := Label.new()
var veil_s := Label.new()
var veil_to := 1.0
var over := ColorRect.new()
var sheet_: Control
var sheet_locked := false
var toasts := VBoxContainer.new()
var menu_b: Button
var bars := {}
var plate := {}
var purse := HBoxContainer.new()
var dock := HBoxContainer.new()
var bar := PanelContainer.new()
var bar_t := Label.new()
var bar_b: Button
var ring_c := Control.new()
var ring_v := 0.0
var ring_h: Array[int] = []
var sig := ""
var home_for: Node
var dock_b := {}
var chip_d: Label
var chip_c: Label
var purse_l: HBoxContainer
var inset := 0.0
var choose := {}

static func fonts() -> void:
	if display: return
	display = load("res://assets/fonts/dela.woff2"); body = load("res://assets/fonts/archivo600.woff2"); bold = load("res://assets/fonts/archivo800.woff2")
static func box(c: Color, sk := 0.0, px := 24, py := 10) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = c; s.skew = Vector2(sk, 0); s.content_margin_left = px; s.content_margin_right = px; s.content_margin_top = py; s.content_margin_bottom = py; return s
static func label(t: String, sz := 24, c := INK, f: Font = null, wrap := false) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", c); l.add_theme_font_override("font", f if f else body); if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
func btn(t: String, f: Callable, kind := "", w := 0) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(w, 76); b.add_theme_font_override("font", bold); b.add_theme_font_size_override("font_size", 25); var c: Color = {"": Color("#1b483e"), "hot": HOT, "on": INK, "ghost": Color(DEEPER, .86), "want": Color("#7a3414"), "dark": Color(DEEPER, .88)}.get(kind, Color("#1b483e")); var tc := DEEPER if kind == "on" else INK
	for s in [["normal", c], ["hover", c], ["pressed", c.lightened(.18)], ["disabled", Color(c, .4)]]: b.add_theme_stylebox_override(s[0], box(s[1], .1))
	for s in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(s, tc)
	b.add_theme_color_override("font_disabled_color", Color(tc, .5)); b.pressed.connect(func() -> void: if not app.busy: Snd.play("ui"); Store.buzz(8); f.call()); return b
static func row(gap := 12) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", gap); return h
static func col(gap := 10) -> VBoxContainer: var v := VBoxContainer.new(); v.add_theme_constant_override("separation", gap); return v
static func flow() -> HFlowContainer: var h := HFlowContainer.new(); h.add_theme_constant_override("h_separation", 10); h.add_theme_constant_override("v_separation", 10); return h
static func clear(n: Node) -> void: for k in n.get_children(): n.remove_child(k); k.queue_free()
static func pin(c: Control, p: int, off := Rect2()) -> void: c.set_anchors_and_offsets_preset(p); c.position += off.position

func _init() -> void: fonts()
func setup(a: Node) -> void:
	app = a; root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root); over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); over.mouse_filter = Control.MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/screen.gdshader"); over.material = m; root.add_child(over)
	for k in ["title", "choose", "care", "hud"]: var s := Control.new(); s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); s.mouse_filter = Control.MOUSE_FILTER_IGNORE; s.visible = false; root.add_child(s); screens[k] = s
	screens.hud.add_child(hud); screens.hud.add_child(touch); _care_build(); _ring_build(); menu_b = btn("", func() -> void: app.pause(), "dark", 76); menu_b.icon = load("res://assets/icons/menu.svg"); menu_b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER; menu_b.expand_icon = true; root.add_child(menu_b)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE; toasts.add_theme_constant_override("separation", 8); toasts.z_index = 20; root.add_child(toasts); veil.color = DEEPER; veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); veil.z_index = 50; root.add_child(veil); var v := col(6); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); v.alignment = BoxContainer.ALIGNMENT_CENTER; veil.add_child(v)
	for q in [[veil_t, 54, INK, display], [veil_s, 26, DIM, body]]: q[0].add_theme_font_size_override("font_size", q[1]); q[0].add_theme_color_override("font_color", q[2]); q[0].add_theme_font_override("font", q[3]); q[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(q[0])
	Store.toast.connect(toast); layout(); get_viewport().size_changed.connect(layout)
# Keep everything clear of notches and rounded corners.
func layout() -> void:
	var win := DisplayServer.window_get_size(); inset = 0
	if OS.has_feature("mobile") and win.x > 0: var safe := DisplayServer.get_display_safe_area(); inset = clampf(maxf(safe.position.x, win.x - safe.end.x) * root.get_viewport_rect().size.x / win.x, 0, 120)
	var W := root.get_viewport_rect().size; hud.inset = inset; touch.inset = Vector2(inset, 0); plate.box.position = Vector2(20 + inset, 18); purse.position = Vector2(W.x - 108 - inset - purse.size.x, 18); menu_b.position = Vector2(W.x - 96 - inset, 18); dock.size.x = 0; bar.reset_size(); toasts.position = Vector2(W.x / 2 - 380, 108); toasts.size = Vector2(760, 0)
	menu_b.modulate.a = 1.0
	if app and app.mode == "fight": menu_b.position = Vector2(W.x / 2 - 38, 100); menu_b.modulate.a = .7
	ring_c.position = W / 2 + Vector2(0, -40)
func _process(dt: float) -> void:
	veil.modulate.a = move_toward(veil.modulate.a, veil_to, dt * 3.4); veil.visible = veil.modulate.a > .01; veil.mouse_filter = Control.MOUSE_FILTER_STOP if veil_to > .5 else Control.MOUSE_FILTER_IGNORE; var W := root.get_viewport_rect().size
	if dock.is_visible_in_tree(): dock.position = Vector2((W.x - dock.size.x) / 2, W.y - dock.size.y - 18)
	if purse.is_visible_in_tree(): purse.position.x = W.x - 108 - inset - purse.size.x
	if bar.is_visible_in_tree(): bar.position = Vector2((W.x - bar.size.x) / 2, W.y - bar.size.y - 26)
	if ring_c.is_visible_in_tree(): ring_c.queue_redraw()
func screen(dark: float, flash: float) -> void: (over.material as ShaderMaterial).set_shader_parameter("dark", dark); (over.material as ShaderMaterial).set_shader_parameter("flash", flash)
func view(k: String) -> void:
	for s in screens: screens[s].visible = s == k
	menu_b.visible = k in ["care", "hud"]; touch.visible = app.touch; touch.reset(); layout()
func fade(on: float, t := "", s := "") -> void: veil_to = on; if on > 0: veil_t.text = t; veil_s.text = s
func toast(m: String, k := "") -> void:
	if toasts.get_child_count() > 2: toasts.get_child(0).free()
	var p := PanelContainer.new(); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; p.add_theme_stylebox_override("panel", box(HOT if k == "bad" else GOOD if k == "good" else INK, .1, 26, 12)); p.add_child(label(m, 24, INK if k == "bad" else DEEPER, bold)); toasts.add_child(p); var tw := p.create_tween(); p.modulate.a = 0; tw.tween_property(p, "modulate:a", 1.0, .15); tw.tween_interval(4.4 if k == "bad" else 3.0); tw.tween_property(p, "modulate:a", 0.0, .25); tw.tween_callback(p.queue_free)

# ---------- Sheets ----------
func sheet(title: String, parts: Array, buttons: Array, w := 820, locked := false, scroll := 0) -> void:
	close(false); sheet_locked = locked; sheet_ = ColorRect.new(); (sheet_ as ColorRect).color = Color("#06151299"); sheet_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(sheet_); root.move_child(sheet_, veil.get_index()); root.move_child(toasts, veil.get_index())
	sheet_.gui_input.connect(func(e: InputEvent) -> void: if e is InputEventMouseButton and e.pressed and not sheet_locked: close.call_deferred())
	var W := root.get_viewport_rect().size; var p := PanelContainer.new(); var sb := box(DEEP, 0, 32, 24); sb.border_width_top = 8; sb.border_color = HOT; p.add_theme_stylebox_override("panel", sb); sheet_.add_child(p); var v := col(14); p.add_child(v); v.add_child(label(title, 40, INK, display)); w = mini(w, int(W.x - 60 - inset * 2))
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.scroll_deadzone = 12; var b := col(12); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.x = w - 80; sc.add_child(b); v.add_child(sc); for q in parts: b.add_child(q)
	var r := flow(); for q in buttons: r.add_child(q)
	v.add_child(r); p.custom_minimum_size.x = w
	var fit := func() -> void:
		if not is_instance_valid(sc): return
		sc.custom_minimum_size.y = minf(b.get_combined_minimum_size().y, W.y - 240 - maxf(0, r.get_combined_minimum_size().y - 76)); p.reset_size(); p.position = (W - p.size) / 2; if scroll: sc.scroll_vertical = scroll
	fit.call(); _refit(sheet_, fit)
func _refit(holder, fit: Callable) -> void: # text sizes are only final a frame or two later
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(holder): return
		fit.call()
func scroll_pos() -> int:
	if sheet_: for n in sheet_.find_children("*", "ScrollContainer", true, false): return n.scroll_vertical
	return 0
func close(resume := true) -> void:
	if sheet_: sheet_.queue_free(); root.remove_child(sheet_); sheet_ = null
	if resume: app.paused = false; touch.reset()
func para(t: String, c := Color("#dbe0c8"), sz := 24) -> Label: return label(t, sz, c, body, true)
func item(title: String, sub: String, sc: Color, btns: Array) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(DEEPER, 0, 18, 8)); var h := row(10); p.add_child(h); var v := col(0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(label(title, 25, INK, bold)); v.add_child(label(sub, 21, sc, body, true)); h.add_child(v); for b in btns: h.add_child(b)
	return p

# ---------- Title and choosing ----------
func title() -> void:
	var s: Control = screens.title; clear(s); var v := col(10); v.alignment = BoxContainer.ALIGNMENT_CENTER; s.add_child(v); v.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); v.offset_left = 56 + inset; var h := label("Tooth\nand Tend", 88, INK, display); h.add_theme_constant_override("line_spacing", -22); h.add_theme_color_override("font_shadow_color", Color("#7a2412")); h.add_theme_constant_override("shadow_offset_y", 6); v.add_child(h); var p := label("Raise them. Feed them. Fight beside them.\nForget them and they die.", 23, INK, bold); p.add_theme_color_override("font_shadow_color", Color("#2a0c06")); p.add_theme_constant_override("shadow_offset_y", 2); v.add_child(p)
	var d := Store.load_save(); var L := [["Continue" if d.beasts.size() else "Return to the sanctuary", app.resume_game, "hot"]] if d.size() else []; L.append(["New game", app.new_game, "ghost" if d.size() else "hot"]); L.append(["Quick fight", func() -> void: app.versus(false), "ghost"]); if Input.get_connected_joypads().size() or not OS.has_feature("mobile"): L.append(["Two players", func() -> void: app.versus(true), "ghost"])
	L.append(["Options", options, "ghost"]); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); v.add_child(g); for q in L: g.add_child(btn(q[0], q[1], q[2], 270))
func choosing(kind: String) -> void:
	var s: Control = screens.choose; clear(s); choose = {}; var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(Color(DEEPER, .9), 0, 26, 20)); p.position = Vector2(24 + inset, 24); p.custom_minimum_size = Vector2(480, 0); s.add_child(p); var v := col(8); p.add_child(v); choose.name = label("", 36, INK, display); v.add_child(choose.name); choose.blurb = para("", DIM, 22); choose.blurb.custom_minimum_size.y = 84; v.add_child(choose.blurb)
	for k in ["Toughness", "Power", "Speed"]: var h := row(); var l := label(k, 21); l.custom_minimum_size.x = 118; h.add_child(l); var b := _bar(GOLD, 12); h.add_child(b); choose[k] = b; v.add_child(h)
	v.add_child(label("Name", 21, INK, bold)); var h := row(8); var e := LineEdit.new(); e.max_length = 14; e.custom_minimum_size = Vector2(0, 72); e.size_flags_horizontal = Control.SIZE_EXPAND_FILL; e.add_theme_font_override("font", bold); e.add_theme_font_size_override("font_size", 27); e.add_theme_color_override("font_color", DEEPER); e.add_theme_color_override("caret_color", DEEPER); for q in ["normal", "focus"]: e.add_theme_stylebox_override(q, box(INK, 0, 18, 6))
	choose.input = e; h.add_child(e); h.add_child(btn("Other", func() -> void: e.text = Store.NAMES.pick_random())); v.add_child(h); var g := row(8); choose.go = btn("Take them home", app.confirm_choice, "hot"); choose.go.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(choose.go); if kind != "stray": g.add_child(btn("Back", app.leave_choice))
	v.add_child(g); var f := row(8); choose.list = {}; s.add_child(f)
	for k in Data.SPECIES:
		var ok: bool = k in Store.s.unlocked; var why := ""; for c in Data.CIRCUIT: if c.get("unlock") == k: why = "Beat " + c.name
		var b := btn(Data.SPECIES[k].name + ("\n%d coins" % Data.SPECIES[k].price if ok and kind == "adopt" else "\n" + why if not ok else ""), func() -> void: app.choose_species(k)); b.disabled = not ok; b.add_theme_font_size_override("font_size", 21); b.custom_minimum_size.y = 84; choose.list[k] = b; f.add_child(b)
	var fit := func() -> void: if is_instance_valid(f): var W := root.get_viewport_rect().size; f.position = Vector2(maxf((W.x - f.size.x) / 2, 8), W.y - f.size.y - 16)
	fit.call(); _refit(f, fit)
func _bar(c: Color, h: int) -> ProgressBar: var b := ProgressBar.new(); b.show_percentage = false; b.custom_minimum_size = Vector2(60, h); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.add_theme_stylebox_override("background", box(Color(1, 1, 1, .13), 0, 0, 0)); b.add_theme_stylebox_override("fill", box(c, 0, 0, 0)); return b

# ---------- Sanctuary ----------
func _care_build() -> void:
	var s: Control = screens.care; var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(Color(DEEPER, .88), 0, 22, 14)); p.custom_minimum_size.x = 350; p.mouse_filter = Control.MOUSE_FILTER_IGNORE; s.add_child(p); plate.box = p; var v := col(3); p.add_child(v); plate.name = label("", 32, INK, display); v.add_child(plate.name); var h := row(); plate.mood = label("", 21, GOOD, bold); plate.mood.size_flags_horizontal = Control.SIZE_EXPAND_FILL; plate.lv = label("", 21, DIM); h.add_child(plate.mood); h.add_child(plate.lv); v.add_child(h)
	for q in [["hp", "Health"]] + Store.NEEDS: var r := row(10); var l := label(q[1], 21); l.custom_minimum_size.x = 88; r.add_child(l); var b := _bar(GOOD, 20 if q[0] == "hp" else 12); r.add_child(b); r.custom_minimum_size.y = 32 if q[0] == "hp" else 27; v.add_child(r); bars[q[0]] = [l, b]
	purse.add_theme_constant_override("separation", 8); s.add_child(purse); dock.add_theme_constant_override("separation", 8); s.add_child(dock); bar.add_theme_stylebox_override("panel", box(Color(DEEPER, .94), 0, 24, 10)); bar.visible = false; s.add_child(bar); h = row(20); bar.add_child(h); bar_t = label("", 25, INK, bold); h.add_child(bar_t); bar_b = btn("Done", func() -> void: app.home.end(), "hot"); h.add_child(bar_b)
func care() -> void:
	var s := Store.s; var b := Store.cur(); if b.is_empty() or app.mode != "care": return
	var n: Dictionary = b.need; var m := Store.mood(b); plate.name.text = b.name; plate.mood.text = m[0]; plate.mood.add_theme_color_override("font_color", [GOOD, GOLD, Color("#ff9a4a"), Color("#ff705a")][m[1]]); plate.lv.text = "Level %d" % b.lv
	for k in bars: var v: float = b.hp if k == "hp" else n[k]; bars[k][1].value = v; (bars[k][1].get_theme_stylebox("fill") as StyleBoxFlat).bg_color = HOT if v < 22 else GOLD if v < 45 else Color("#9ccc6a"); bars[k][0].add_theme_color_override("font_color", BAD if v < 22 else INK)
	var hr := int(s.tod * 24); var part := "night" if hr < 5 or hr > 20 else "dawn" if hr < 9 else "day" if hr < 17 else "dusk"
	# Buttons persist and are only recoloured, so a tap is never lost to a refresh.
	if home_for != app.home: home_for = app.home; sig = ""; _dock_build()
	chip_d.text = "Day %d, %s" % [s.day, part]; chip_c.text = "%d coins" % s.coins; dock_b.heal.text = "Heal ×%d" % s["items"].med
	for q in [["food", n.food < 30], ["water", n.water < 30], ["groom", n.clean < 30], ["play", n.joy < 30], ["rest", n.rest < 30], ["heal", b.sick or b.hp < 45]]:
		var bg := Color("#7a3414") if q[1] else Color(DEEPER, .88); for st in ["normal", "hover"]: (dock_b[q[0]].get_theme_stylebox(st) as StyleBoxFlat).bg_color = bg
	var g := str(s.active, s.beasts.map(func(x): return [x.id, Store.mood(x)[1] == 3])); if g == sig: return
	sig = g; clear(purse_l)
	if s.beasts.size() > 1: for i in s.beasts.size(): purse_l.add_child(btn(s.beasts[i].name, func() -> void: app.home.pick(i), "on" if i == s.active else "hot" if Store.mood(s.beasts[i])[1] == 3 else "dark"))
	purse.reset_size()
func _dock_build() -> void:
	clear(purse); var chip := PanelContainer.new(); chip.add_theme_stylebox_override("panel", box(Color(DEEPER, .88), .1, 20, 8)); chip.mouse_filter = Control.MOUSE_FILTER_IGNORE; var h := row(18); chip.add_child(h); chip_d = label("", 24, INK, bold); chip_c = label("", 24, GOLD, bold); h.add_child(chip_d); h.add_child(chip_c); purse.add_child(chip); purse_l = row(8); purse.add_child(purse_l); purse.add_child(btn("Stable", stable, "dark"))
	clear(dock); dock_b.clear(); var H: Sanctuary = app.home
	for q in [["food", "Feed", pantry], ["water", "Water", H.water], ["groom", "Groom", H.begin.bind("groom")], ["play", "Play", H.begin.bind("play")], ["rest", "Sleep", H.sleep], ["heal", "Heal ×1", H.heal], ["train", "Train", train], ["forage", "Forage", H.forage]]:
		var f: Callable = q[2]; var go := func() -> void: if not H.locked: f.call()
		var k := btn(q[1], go, "dark", 104); k.custom_minimum_size.y = 104; k.icon = load("res://assets/icons/%s.svg" % q[0]); k.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER; k.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP; k.add_theme_constant_override("icon_max_width", 42); k.add_theme_font_size_override("font_size", 21); dock.add_child(k); dock_b[q[0]] = k
		for st in ["normal", "hover", "pressed", "disabled"]: var x: StyleBox = k.get_theme_stylebox(st); x.content_margin_left = 6; x.content_margin_right = 6
	var enter := func() -> void: if not H.locked: circuit(mini(Store.s.circuit, 11))
	var fb := btn("Fight", enter, "hot", 170); fb.add_theme_font_override("font", display); fb.add_theme_font_size_override("font_size", 32); dock.add_child(fb); dock.reset_size()
func mode(t: String, b := "") -> void: bar.visible = t != ""; dock.visible = t == ""; bar_t.text = t; bar_b.text = b; bar.reset_size()
func _ring_build() -> void:
	screens.care.add_child(ring_c); ring_c.visible = false; ring_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring_c.draw.connect(func() -> void:
		ring_c.draw_arc(Vector2.ZERO, 62, 0, TAU, 64, GOLD, 12, true); ring_c.draw_arc(Vector2.ZERO, maxf(10, lerpf(150, 62, ring_v)), 0, TAU, 64, INK, 6, true)
		for i in 5: ring_c.draw_circle(Vector2((i - 2) * 38, 196), 13, Color(DEEPER, .8) if i >= ring_h.size() else [Color("#8a4a3a"), INK, GOLD][ring_h[i]]))
func ring(on: bool) -> void: ring_c.visible = on; ring_h.clear(); ring_v = 0
func ring_set(v: float) -> void: ring_v = v
func ring_hit(q: int, n: int) -> void: if ring_h.size() < n: ring_h.append(q)

func pantry() -> void:
	var s := Store.s; var b := Store.cur(); var L := []
	var buy := func(k: String, c: int) -> void: if s.coins >= c: s.coins -= c; s["items"][k] += 1; Snd.play("coin"); Store.save(); care(); pantry()
	for k in Store.FOODS: var c: int = Store.FOODS[k][1]; var y: bool = k in Data.SPECIES[b.key].likes; var x := btn("Buy, %d" % c, buy.bind(k, c)); x.disabled = s.coins < c; var g := btn("Feed", func() -> void: close(); app.home.feed(k), "hot"); g.disabled = s["items"][k] < 1; L.append(item("%s, %d left" % [Store.FOODS[k][0], s["items"][k]], b.name + " loves this" if y else "Filling, not a favourite", GOOD if y else DIM, [x, g]))
	var m := btn("Buy, %d" % Store.MED_COST, buy.bind("med", Store.MED_COST)); m.disabled = s.coins < Store.MED_COST; L.append(item("Medicine, %d left" % s["items"].med, "Cures infection and restores 45 health", DIM, [m])); sheet("Pantry", L, [btn("Close", close), label("   You have %d coins" % s.coins, 25, GOLD, bold)], 860, false, scroll_pos())
func train() -> void:
	var b := Store.cur(); var L := [para("Five strikes at the post. Costs rest, food and water. Each skill can reach %d at level %d." % [b.lv * 3 + 3, b.lv])]
	for k in Store.TRAIN: L.append(item("%s %d" % [Store.TRAIN[k][0], b.st[k]], Store.TRAIN[k][1], DIM, [btn("Drill", func() -> void: close(); app.home.begin("train", k), "hot")]))
	sheet("Train " + b.name, L, [btn("Close", close)], 820)
func stable() -> void:
	var s := Store.s; if app.home.locked: return
	var L := [para("Up to three animals can live here. They all get hungry at the same time.")]
	for i in s.beasts.size(): var x: Dictionary = s.beasts[i]; var g := btn("With you" if i == s.active else "Go to", func() -> void: close(); app.home.pick(i)); g.disabled = i == s.active; L.append(item("%s, level %d" % [x.name, x.lv], "%s. %s. %d won, %d lost." % [Data.SPECIES[x.key].name, Store.mood(x)[0], x.wins, x.losses], DIM, [g]))
	if s.fallen.size(): L.append(label("Remembered", 27, INK, bold))
	for i in mini(6, s.fallen.size()): var f: Dictionary = s.fallen[-1 - i]; L.append(para("%s, level %d %s. %s. Lost to %s." % [f.name, f.lv, kin(f.key), plural(f.days, "day"), f.cause], DIM, 22))
	var B := [btn("Close", close)]; if s.beasts.size() < 3: B.push_front(btn("Adopt an animal", func() -> void: app.to_choose("adopt"), "hot"))
	sheet("Stable", L, B, 860)
static func kin(k: String) -> String: return Data.SPECIES[k].name if k in ["tiger", "lion"] else Data.SPECIES[k].name.to_lower()
static func plural(n: int, w: String) -> String: return "%d %s%s" % [n, w, "" if n == 1 else "s"]
func circuit(i: int) -> void:
	var s := Store.s; var b := Store.cur(); var o: Dictionary = Data.CIRCUIT[i]; var c := Store.cond(b); var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 8); var C := ["#e8935a", "#b9dbe2", "#a5c466", "#e0623c"]
	for r in 4:
		var p := PanelContainer.new(); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.add_theme_stylebox_override("panel", box(Color(C[r]), 0, 12, 10)); var v := col(6); p.add_child(v); v.add_child(label(Data.PLACES[Data.CIRCUIT[r * 3].place].name, 22, Color("#1c0d06"), bold)); var h := row(6); v.add_child(h); g.add_child(p)
		for k in 3:
			var n := r * 3 + k; var won: bool = n < s.circuit and n != i; var x := btn("Boss" if k == 2 else str(k + 1), circuit.bind(n), "on" if n == i else ""); x.disabled = n > s.circuit; x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for st in ["normal", "hover", "pressed", "disabled"]:
				var z: StyleBoxFlat = x.get_theme_stylebox(st); z.skew = Vector2.ZERO; z.content_margin_left = 4; z.content_margin_right = 4
				if n == i: z.bg_color = DEEPER
				else: z.bg_color = Color("#fff6e0c0") if won else Color(0, 0, 0, .55 if n == s.circuit else .22)
			for q in ["font_color", "font_hover_color", "font_pressed_color"]: x.add_theme_color_override(q, Color("#1c0d06") if won else INK)
			h.add_child(x)
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(DEEPER, 0, 22, 14)); var h := row(20); p.add_child(h); var a := col(2); var d := col(2); for q in [a, d]: q.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(q)
	a.add_child(label(b.name, 30, INK, display)); a.add_child(label("Level %d %s" % [b.lv, kin(b.key)], 22, DIM)); var why := false
	for q in [["Hungry", "attack", c.atk], ["Sick" if b.sick else "Thirsty", "defence", c.def], ["Tired", "speed", c.spd], ["Low spirits", "fury", c.fury], ["Hurt", "starting health", c.start]]: if q[2] < .97: why = true; a.add_child(label("%s: %d%% less %s" % [q[0], roundi((1 - q[2]) * 100), q[1]], 22, BAD))
	if not why: a.add_child(label("In top condition", 22, GOOD))
	if b.bond >= 70: a.add_child(label("Will get back up once for you", 22, GOOD))
	d.add_child(label(o.name, 30, INK, display)); d.add_child(label("Level %d %s" % [o.lv, kin(o.key)], 22, DIM)); if o.get("boss"): d.add_child(label(o.boss, 22, GOLD, body, true))
	d.add_child(label("%d coins%s" % [Store.pay(i), ", rematch" if i < s.circuit else ""], 22, GOOD)); var L := [g, p]; if b.hp < 38: L.append(para("%s is badly hurt. Losing this fight could be fatal." % b.name, BAD))
	sheet("The circuit", L, [btn("Enter the ring", func() -> void: close(); app.circuit_fight(i), "hot"), btn("Not yet", close)], 980)
func options() -> void:
	var L := []; var tg := func(k: String) -> void: Store.prefs[k] = not Store.prefs[k]; Store.save_prefs(); options()
	var h := flow(); for q in [["sfx", "Effects"], ["music", "Music"], ["vib", "Vibration"]]: h.add_child(btn("%s %s" % [q[1], "on" if Store.prefs[q[0]] else "off"], tg.bind(q[0]), "on" if Store.prefs[q[0]] else ""))
	L.append(h); L.append(label("Picture quality", 25, INK, bold)); h = flow(); var N := ["Auto", "High", "Medium", "Low"]
	for i in 4: h.add_child(btn(N[i], func() -> void: Store.prefs.quality = i; Store.save_prefs(); app.apply_quality(); options(), "on" if Store.prefs.quality == i else ""))
	L.append(h); L.append(label("How to fight", 25, INK, bold)); L.append(para(app.help())); var fight: bool = app.mode == "fight"; var B := [btn("Back" if app.mode == "title" else "Resume", close, "hot")]
	if fight: B.append(btn("Forfeit" if app.fight_opt.has("circuit") else "Leave the fight", app.forfeit))
	elif app.mode == "care": B.append(btn("Title screen", app.to_title))
	app.paused = true; sheet("Options" if app.mode == "title" else "Paused", L, B, 900, false, scroll_pos())
