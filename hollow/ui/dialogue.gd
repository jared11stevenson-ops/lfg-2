class_name Dialogue
extends CanvasLayer
## Story dialogue: framed live 3D portrait (the speaker's own model rendered close-up into a
## SubViewport), name plate, typewriter text, tap-to-continue, skip. Pauses play while open.
## `whisper()` is the non-blocking variant: a faint line from nobody, fading by itself.

const CPS := 52.0
var story
var lines: Array = []
var idx := -1
var shown := 0.0
var on_done: Callable
var _active := false
var _we_paused := false
var _t := 0.0
var _in := 0.0
var _last_tap := -1.0
var _spk := {}
var _port_a := 0.0

var root: Control
var canvas: Control
var text_lbl: Label
var port_box: Control
var port_tex: TextureRect
var svp: SubViewport
var cam: Camera3D
var rim: OmniLight3D
var stage: Node3D
var rigs := {}          # speaker key -> Rig
var cur_rig: Rig = null

# whisper
var w_text := ""
var w_t := -1.0
const W_DUR := 6.0

var r_panel := Rect2()
var r_port := Rect2()
var r_skip := Rect2()

func _ready() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	canvas = Control.new(); canvas.set_anchors_preset(Control.PRESET_FULL_RECT); canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_canvas)
	root.add_child(canvas)
	port_box = Control.new(); port_box.clip_contents = true; port_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(port_box)
	var bg = Control.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.draw.connect(_draw_port_bg.bind(bg))
	port_box.add_child(bg)
	port_tex = TextureRect.new(); port_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; port_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	port_box.add_child(port_tex)
	var over = Control.new(); over.set_anchors_preset(Control.PRESET_FULL_RECT); over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_over.bind(over))
	root.add_child(over)
	text_lbl = Label.new(); text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.add_theme_font_size_override("font_size", 40)
	text_lbl.add_theme_color_override("font_color", UiTheme.BONE)
	text_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	text_lbl.add_theme_constant_override("outline_size", 6)
	text_lbl.add_theme_constant_override("line_spacing", 8)
	root.add_child(text_lbl)
	root.visible = false

func active() -> bool:
	return _active

# ------------------------------------------------------------------ blocking scenes
func play(ls: Array, done: Callable = Callable()) -> void:
	if ls.is_empty():
		if done.is_valid(): done.call()
		return
	lines = ls; on_done = done; idx = -1
	_active = true
	_we_paused = not get_tree().paused
	get_tree().paused = true
	Game.paused_ui = true
	root.visible = true
	_in = 0.0
	w_t = -1.0
	Sfx.play("ui_open", -6)
	_next()

func _next() -> void:
	idx += 1
	if idx >= lines.size():
		_finish(); return
	var ln: Dictionary = lines[idx]
	var sp: Dictionary = story.speaker(str(ln.get("who", ""))) if story else {"name": "", "color": UiTheme.BONE}
	var key = str(ln.get("who", ""))
	if _spk.get("key", "") != key: _port_a = 0.0
	_spk = sp; _spk["key"] = key
	shown = 0.0
	text_lbl.text = str(ln.get("text", ""))
	text_lbl.visible_characters = 0
	var narr = sp.get("narration", false)
	text_lbl.add_theme_color_override("font_color", Color(0.95, 0.83, 0.58) if narr else UiTheme.BONE)
	text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if narr else HORIZONTAL_ALIGNMENT_LEFT
	text_lbl.add_theme_font_override("font", UiTheme.serif() if narr else ThemeDB.fallback_font)
	text_lbl.add_theme_font_size_override("font_size", 44 if narr else 40)
	_set_portrait(sp)
	if idx > 0: Sfx.play("paper", -10, randf_range(0.9, 1.1))

func _finish() -> void:
	_active = false
	root.visible = false
	_clear_portrait()
	if _we_paused:
		get_tree().paused = false
		Game.paused_ui = false
	_we_paused = false
	var cb = on_done
	on_done = Callable()
	if cb.is_valid(): cb.call()

func _tap() -> void:
	var now = Time.get_ticks_msec() * 0.001
	if now - _last_tap < 0.18: return
	_last_tap = now
	if idx < 0 or idx >= lines.size(): return
	if shown < text_lbl.text.length():
		shown = text_lbl.text.length(); text_lbl.visible_characters = -1
	else:
		_next()

func _input(e: InputEvent) -> void:
	if not _active: return
	var pos = null
	if e is InputEventScreenTouch and e.pressed: pos = e.position
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: pos = e.position
	if pos != null:
		var lp = root.get_global_transform_with_canvas().affine_inverse() * pos
		if r_skip.grow(20).has_point(lp):
			Sfx.play("click"); idx = lines.size(); _finish()
		else: _tap()
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE:
			idx = lines.size(); _finish()
		elif e.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_F, KEY_E]:
			_tap()
	elif e.is_action_pressed("interact"):
		_tap()
	get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ whisper
func whisper(t: String) -> void:
	if _active: return
	w_text = t; w_t = 0.0
	root.visible = true

# ------------------------------------------------------------------ portrait (live 3D)
func _ensure_stage() -> void:
	if svp: return
	svp = SubViewport.new()
	svp.size = Vector2i(400, 470)
	svp.own_world_3d = true
	svp.transparent_bg = true
	svp.msaa_3d = Viewport.MSAA_2X
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(svp)
	stage = Node3D.new(); svp.add_child(stage)
	var env = WorldEnvironment.new(); var e = Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.24, 0.3, 0.34); e.ambient_light_energy = 0.34   # v0.95 Ashen: cool blue-green shadow fill
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	Models.ashen_grade(e, null)
	env.environment = e; stage.add_child(env)
	var key = DirectionalLight3D.new(); key.light_color = Color(1.0, 0.84, 0.66); key.light_energy = 1.0   # warm lantern key
	key.rotation_degrees = Vector3(-28, 32, 0); stage.add_child(key)
	var fill = OmniLight3D.new(); fill.light_color = Color(0.55, 0.7, 0.78); fill.light_energy = 0.3; fill.omni_range = 4.0   # cool fill
	fill.position = Vector3(-1.2, 1.1, 1.4); stage.add_child(fill)
	rim = OmniLight3D.new(); rim.light_energy = 5.0; rim.omni_range = 4.5; rim.position = Vector3(-0.9, 2.2, -1.3)
	stage.add_child(rim)
	cam = Camera3D.new(); cam.fov = 19.0
	cam.position = Vector3(0.1, 1.94, 2.75); stage.add_child(cam)
	cam.look_at(Vector3(0, 1.76, 0))
	port_tex.texture = svp.get_texture()

func _rig_for(sp: Dictionary) -> Rig:
	var key: String = sp.get("key", "")
	if rigs.has(key) and is_instance_valid(rigs[key]): return rigs[key]
	var r: Rig = null
	if sp.has("survivor"):
		var sv: Dictionary = Data.survivors[sp.survivor]
		r = Models.build({"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": sv.color, "hair": "#3a2a1a", "eyes": "#201010"})
	elif sp.has("townsfolk"):
		var td: Dictionary = Town.npc_def(str(sp.townsfolk))
		if not td.is_empty(): r = Models.build(td)
	elif sp.has("player") and not Game.profile.is_empty():
		r = Models.player_rig(str(sp.player), Game.ch().get("equip", {}))
	if r == null: return null
	stage.add_child(r)
	r.rotation.y = PI + 0.32
	rigs[key] = r
	return r

func _set_portrait(sp: Dictionary) -> void:
	var want3d = sp.has("survivor") or sp.has("player") or sp.has("townsfolk")
	if not want3d:
		if cur_rig: cur_rig.visible = false
		cur_rig = null
		port_tex.visible = false
		return
	_ensure_stage()
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var r = _rig_for(sp)
	for k in rigs:
		if is_instance_valid(rigs[k]): rigs[k].visible = rigs[k] == r
	cur_rig = r
	port_tex.visible = r != null
	rim.light_color = Color(sp.get("color", UiTheme.GOLD)).lerp(Color(1, 0.9, 0.7), 0.35)

func _clear_portrait() -> void:
	for k in rigs:
		if is_instance_valid(rigs[k]): rigs[k].queue_free()
	rigs = {}; cur_rig = null
	if svp: svp.render_target_update_mode = SubViewport.UPDATE_DISABLED

# ------------------------------------------------------------------ frame
func _process(dt: float) -> void:
	_t += dt
	var vs = root.get_viewport_rect().size
	var m = UiTheme.safe_margins(root.get_viewport(), 56.0)
	var W = vs.x; var H = vs.y
	r_port = Rect2(m.l + 50, H - m.b - 452, 340, 410)
	r_panel = Rect2(r_port.end.x - 36, H - m.b - 286, W - m.r - 50 - (r_port.end.x - 36), 254)
	r_skip = Rect2(r_panel.end.x - 250, r_panel.position.y - 40, 200, 72)
	if w_t >= 0.0 and (Game.world == null or not is_instance_valid(Game.world)):
		w_t = W_DUR + 1.0
	if w_t >= 0.0:
		w_t += dt
		if w_t > W_DUR:
			w_t = -1.0
			if not _active: root.visible = false
	if _active:
		_in = minf(1.0, _in + dt * 5.0)
		_port_a = minf(1.0, _port_a + dt * 4.0)
		if shown < text_lbl.text.length():
			var before = int(shown)
			var ch = text_lbl.text.substr(before, 1)
			shown += dt * CPS * (0.35 if ch in [".", ",", "?", "!", "—"] else 1.0)
			text_lbl.visible_characters = int(shown)
		var narr = _spk.get("narration", false)
		var off = (1.0 - _in) * 40.0
		if narr:
			text_lbl.position = Vector2(r_panel.position.x - 100, r_panel.position.y + 64 + off)
			text_lbl.size = Vector2(r_panel.size.x + 200, 160)
		else:
			text_lbl.position = r_panel.position + Vector2(84, 66 + off)
			text_lbl.size = Vector2(r_panel.size.x - 170, 160)
		text_lbl.modulate.a = _in
		text_lbl.visible = true
		var has_port = port_tex.visible
		port_box.visible = has_port
		port_box.position = r_port.position + Vector2(10, 10 + off); port_box.size = r_port.size - Vector2(20, 20)
		port_tex.position = Vector2.ZERO; port_tex.size = port_box.size
		port_box.modulate.a = _in * _port_a
		if cur_rig and is_instance_valid(cur_rig): cur_rig.tick(dt, 0.0)
	else:
		text_lbl.visible = false
		port_box.visible = false
	for c in root.get_children():
		if c is Control and c != text_lbl and c != port_box: c.queue_redraw()
	if port_box.visible: port_box.get_child(0).queue_redraw()

func _draw_canvas() -> void:
	var vs = root.get_viewport_rect().size
	var W = vs.x; var H = vs.y
	if _active:
		var a = _in
		# lower-screen shade so the panel reads over any scene
		var steps = 14
		for i in steps:
			var y0 = H * 0.42 + (H * 0.58) * i / steps
			canvas.draw_rect(Rect2(0, y0, W, H * 0.58 / steps + 1), Color(0, 0, 0, 0.62 * a * pow(float(i + 1) / steps, 1.4)))
		canvas.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.18 * a))
		var off = (1.0 - a) * 40.0
		var pr = Rect2(r_panel.position + Vector2(0, off), r_panel.size)
		var col: Color = _spk.get("color", UiTheme.GOLD)
		var narr = _spk.get("narration", false)
		if narr:
			# narration: no frame, a gilt rule above and below the words
			var c = pr.get_center()
			for yy in [pr.position.y + 30, pr.end.y - 70]:
				canvas.draw_line(Vector2(c.x - 620, yy), Vector2(c.x - 40, yy), Color(UiTheme.GOLD, 0.55 * a), 2.0, true)
				canvas.draw_line(Vector2(c.x + 40, yy), Vector2(c.x + 620, yy), Color(UiTheme.GOLD, 0.55 * a), 2.0, true)
				_diamond(canvas, Vector2(c.x, yy), 9, Color(UiTheme.GOLD, a))
		else:
			canvas.draw_style_box(UiTheme.panel_box(Color(0.045, 0.036, 0.04, 0.93 * a), Color(UiTheme.GOLD_DIM, 0.85 * a), 26, 2, 0, 22), pr)
			canvas.draw_rect(Rect2(pr.position + Vector2(26, 4), Vector2(pr.size.x - 52, 3)), Color(col, 0.35 * a))
			# name plate
			var nm: String = _spk.get("name", "")
			if nm != "":
				var f = UiTheme.serif()
				var tw = f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
				var role: String = _spk.get("role", "")
				var rw = ThemeDB.fallback_font.get_string_size(role, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x if role != "" else 0.0
				var np = Rect2(pr.position + Vector2(64, -38), Vector2(tw + 64 + (rw + 30 if role != "" else 0), 70))
				canvas.draw_style_box(UiTheme.pill_box(Color(0.07, 0.05, 0.045, 0.98 * a), Color(col.lerp(UiTheme.GOLD, 0.4), 0.95 * a), 35, 0, 0), np)
				Widgets.text(canvas, np.position + Vector2(32, 49), nm, 40, Color(col.lerp(UiTheme.BONE, 0.55), a), HORIZONTAL_ALIGNMENT_LEFT, -1, f, 6)
				if role != "":
					Widgets.text(canvas, np.position + Vector2(32 + tw + 24, 46), role.to_upper(), 24, Color(UiTheme.BONE_DIM, a), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)
		if not narr:
			var r = Rect2(r_port.position + Vector2(0, off), r_port.size)
			canvas.draw_style_box(UiTheme.panel_box(Color(0.03, 0.025, 0.03, 0.97 * a), Color(0, 0, 0, 0), 20, 0, 0, 24), r)
		# continue chevron
		if shown >= text_lbl.text.length():
			var cc = Vector2(pr.end.x - 64, pr.end.y - 40 + 5 * sin(_t * 5.0))
			canvas.draw_colored_polygon(PackedVector2Array([cc + Vector2(-14, -8), cc + Vector2(14, -8), cc + Vector2(0, 8)]), Color(UiTheme.GOLD, a))
			Widgets.text(canvas, Vector2(pr.end.x - 420, pr.end.y - 26), "TAP TO CONTINUE" if Game.touch else "CLICK · SPACE", 22, Color(UiTheme.BONE_DIM, 0.75 * a), HORIZONTAL_ALIGNMENT_RIGHT, 320, null, 3)
		# page dots
		var n = 0 if narr else lines.size()
		for i in n:
			var dc = Vector2(pr.position.x + 92 + i * 26, pr.end.y - 34)
			canvas.draw_circle(dc, 6 if i == idx else 4, Color(UiTheme.GOLD if i <= idx else UiTheme.ASH, a * (1.0 if i <= idx else 0.6)), true, -1.0, true)
		# skip
		var sk = r_skip
		canvas.draw_style_box(UiTheme.pill_box(Color(0.07, 0.05, 0.045, 0.96 * a), Color(UiTheme.GOLD_DIM, 0.9 * a), 36, 0, 0), sk)
		Widgets.text(canvas, sk.position + Vector2(0, 47), "SKIP  ›", 28, Color(UiTheme.BONE_DIM, a), HORIZONTAL_ALIGNMENT_CENTER, sk.size.x, UiTheme.serif(), 4)
	if w_t >= 0.0 and not _active:
		_draw_whisper(W, H)

func _draw_port_bg(c: Control) -> void:
	var col: Color = _spk.get("color", UiTheme.GOLD)
	var sz = c.size
	var gc = Vector2(sz.x * 0.6, sz.y * 0.36)
	c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.035, 0.028, 0.032))
	for i in 10:
		c.draw_circle(gc, 300.0 - i * 28.0, Color(col.lerp(Color(1, 0.68, 0.38), 0.45), 0.05), true, -1.0, true)
	for i in 8:
		var k = float(i) / 8.0
		c.draw_rect(Rect2(0, sz.y * (0.62 + 0.38 * k), sz.x, sz.y * 0.05 + 1), Color(0, 0, 0, 0.08 + 0.06 * i))

func _draw_over(c: Control) -> void:
	if not _active: return
	var a = _in
	var off = (1.0 - a) * 40.0
	var narr = _spk.get("narration", false)
	if narr: return
	var col: Color = _spk.get("color", UiTheme.GOLD)
	var r = Rect2(r_port.position + Vector2(0, off), r_port.size)
	var inner = r.grow(-10)
	# back plate under the live render (drawn before? the render is transparent, so tint around it)
	if not port_tex.visible:
		_silhouette(c, inner, col, a)
	# frame
	c.draw_rect(inner, Color(0, 0, 0, 0.0), false)
	var fr = UiTheme.panel_box(Color(0, 0, 0, 0), Color(UiTheme.GOLD, 0.95 * a), 20, 4, 0, 0)
	fr.draw_center = false
	c.draw_style_box(fr, r)
	c.draw_rect(Rect2(inner.position.x, inner.end.y - 64, inner.size.x, 64), Color(0, 0, 0, 0.0))
	for cp in [r.position + Vector2(18, 18), Vector2(r.end.x - 18, r.position.y + 18), Vector2(r.position.x + 18, r.end.y - 18), r.end - Vector2(18, 18)]:
		_diamond(c, cp, 8, Color(UiTheme.GOLD, a))
	# colour bar under the portrait
	c.draw_rect(Rect2(r.position.x + 30, r.end.y - 6, r.size.x - 60, 4), Color(col, 0.8 * a))

func _silhouette(c: Control, r: Rect2, col: Color, a: float) -> void:
	var cx = r.get_center().x
	var steps = 10
	for i in steps:
		var y0 = r.position.y + r.size.y * i / steps
		c.draw_rect(Rect2(r.position.x, y0, r.size.x, r.size.y / steps + 1), Color(0.03, 0.03, 0.05, 0.95 * a).lerp(Color(col.darkened(0.7), 0.95 * a), float(i) / steps))
	var dark = Color(0.0, 0.0, 0.01, a)
	# hooded head and shoulders
	var pts = PackedVector2Array()
	var hc = Vector2(cx, r.position.y + r.size.y * 0.40)
	for i in 25:
		var ang = PI + PI * i / 24.0
		pts.append(hc + Vector2(cos(ang) * 78, sin(ang) * 96))
	pts.append(Vector2(cx + 84, hc.y + 40)); pts.append(Vector2(cx + 170, r.end.y)); pts.append(Vector2(cx - 170, r.end.y)); pts.append(Vector2(cx - 84, hc.y + 40))
	c.draw_colored_polygon(pts, dark)
	var glow = col.lightened(0.3)
	var flick = 0.75 + 0.25 * sin(_t * 3.1) * sin(_t * 1.7)
	for ex in [-24, 24]:
		var ep = hc + Vector2(ex, 8)
		for k in 4: c.draw_circle(ep, 26 - k * 5, Color(glow, 0.09 * a * flick), true, -1.0, true)
		c.draw_circle(ep, 6, Color(glow.lightened(0.4), a * flick), true, -1.0, true)

func _draw_whisper(W: float, H: float) -> void:
	var t = w_t
	var a = clampf(minf(t / 0.8, (W_DUR - t) / 1.2), 0.0, 1.0)
	var n = clampi(int(t * 30.0), 0, w_text.length())
	var s = w_text.substr(0, n)
	var y = H * 0.30
	var f = UiTheme.serif()
	var tw = f.get_string_size(w_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var hw = minf(tw * 0.5 + 120, W * 0.4)
	for sg in [-1, 1]:
		canvas.draw_line(Vector2(W * 0.5 + sg * 110, y - 48), Vector2(W * 0.5 + sg * hw * 0.7, y - 48), Color(0.62, 0.66, 0.82, 0.35 * a), 2.0, true)
	Widgets.text(canvas, Vector2(0, y - 40), "— A VOICE —", 22, Color(0.62, 0.66, 0.82, 0.7 * a), HORIZONTAL_ALIGNMENT_CENTER, W, null, 3)
	var jitter = Vector2(sin(t * 13.0) * 1.2, cos(t * 11.0) * 1.0)
	Widgets.text(canvas, Vector2(W * 0.5 - tw * 0.5, y + 16) + jitter, s, 40, Color(0.86, 0.88, 0.96, 0.92 * a), HORIZONTAL_ALIGNMENT_LEFT, -1, f, 6)

static func _diamond(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)
