class_name Ending
extends Node
## v1.0 ending: an in-engine cinematic staged on the Dawn Road's field (letterbox, five shots, narration in
## the game's voice, ~66 s), then the credits roll over the last shot. Respects Game.settings.reduced_motion
## (gentler camera moves) and text_scale. Skippable to the credits, and the credits to the end.

const LEN := 66.0
## [start, end] of each shot; cuts between them.
const SHOTS := [[0.0, 13.0], [13.0, 23.0], [23.0, 37.0], [37.0, 50.0], [50.0, LEN + 60.0]]

var road   # DawnRoad
var cam: Camera3D
var t := 0.0
var F := {}
var lines: Array = []        # {t, text, who}
var reduced := false
var layer: CanvasLayer
var _over: Control
var _skip: Button
var credits: Credits = null
var credits_started := false
var credits_done := false
var _keepers: Array = []     # watchers at the treeline (shot D)
var _keepers_turned := false
var _done := false

func start(r) -> void:
	road = r
	F = road.end_frame()
	reduced = bool(Game.settings.get("reduced_motion", false))
	var st = Story.find(get_tree())
	if st: lines = st.ending_lines()
	cam = Camera3D.new(); cam.fov = 46.0
	road.add_child(cam)
	cam.current = true
	cam.global_transform = _shot_xf(0.0)
	layer = CanvasLayer.new(); layer.layer = 7
	road.add_child(layer)
	_over = Control.new(); _over.set_anchors_preset(Control.PRESET_FULL_RECT); _over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	layer.add_child(_over)
	_skip = Button.new(); _skip.text = "Skip  ›"
	_skip.add_theme_font_override("font", UiTheme.serif()); _skip.add_theme_font_size_override("font_size", 34)
	_skip.add_theme_stylebox_override("normal", UiTheme.pill_box(Color(0, 0, 0, 0.35), Color(UiTheme.GOLD_DIM, 0.5), 30, 30, 10))
	_skip.add_theme_stylebox_override("hover", UiTheme.pill_box(Color(0.2, 0.12, 0.05, 0.6), UiTheme.GOLD, 30, 30, 10))
	_skip.add_theme_stylebox_override("pressed", UiTheme.pill_box(Color(0.3, 0.18, 0.06, 0.7), UiTheme.GOLD, 30, 30, 10))
	_skip.add_theme_color_override("font_color", Color(UiTheme.BONE, 0.8))
	_skip.pressed.connect(func(): Sfx.play("click"); skip())
	layer.add_child(_skip)
	var m = UiTheme.safe_margins(road.get_viewport(), 50.0)
	var vs: Vector2 = road.get_viewport().get_visible_rect().size
	_skip.position = Vector2(vs.x - m.r - 230, m.t + 10); _skip.custom_minimum_size = Vector2(210, 78)
	_stage_keepers()
	if Sfx.has_method("_set_music"): Sfx._set_music("mus_ending", 2.5)

## Three of the Watchers wait where the trees end. In shot D they turn and go back into the dark.
func _stage_keepers() -> void:
	var w: Vector3 = F.wood
	var rt: Vector3 = F.right
	var fwd: Vector3 = F.fwd
	var i := 0
	for off in [-9.0, 7.5, 13.0]:
		var cid := "averted_face" if i != 1 else "weeping_statue"
		i += 1
		if not Data.creatures.has(cid): continue
		var rig: Rig = Models.build(Data.creatures[cid].model)
		road.add_child(rig)
		rig.position = w + rt * off + fwd * 1.5
		rig.rotation.y = atan2(-fwd.x, -fwd.z)   # facing out over the field
		_keepers.append({"rig": rig, "base": rig.position, "yaw": rig.rotation.y, "t": -1.0 - i * 0.6})

func skip() -> void:
	if not credits_started: _start_credits()

func _start_credits() -> void:
	credits_started = true
	t = maxf(t, LEN)
	_skip.visible = false
	credits = Credits.roll(layer, _on_credits_done, true)

func _on_credits_done() -> void:
	credits_done = true
	_finish()

func _finish() -> void:
	if _done: return
	_done = true
	if road and road.has_method("finish"): road.finish()

## Screenshot/test helper.
func seek(at: float) -> void:
	t = at
	_tick_people(0.0)
	cam.global_transform = _shot_xf(t)
	_over.queue_redraw()

func _process(dt: float) -> void:
	if _done: return
	t += dt
	if not credits_started and t >= LEN: _start_credits()
	cam.global_transform = _shot_xf(t)
	_tick_people(dt)
	_over.queue_redraw()

func _tick_people(dt: float) -> void:
	# you walk up to your place in the middle of the line, then stand and look at the morning
	var p: Player = road.player
	if is_instance_valid(p):
		var d: Vector3 = F.base - p.global_position; d.y = 0
		if d.length() > 0.35 and t < 20.0:
			var dv := d.normalized()
			p.bot_move = Vector2(dv.x, dv.z)
		else:
			p.bot_move = Vector2.ZERO
			if t > 3.0 and p.rig: p.face(F.fwd, dt, 2.0)
	for k in _keepers:
		var rig: Rig = k.rig
		if not is_instance_valid(rig): continue
		var lt: float = t - 39.5 - float(k.t) - 1.0
		if lt < 0.0:
			rig.tick(dt, 0.0); continue
		var k2 := smoothstep(0.0, 2.2, lt)
		rig.rotation.y = lerp_angle(float(k.yaw), float(k.yaw) + PI, k2)
		var away := Vector3(-sin(rig.rotation.y), 0, -cos(rig.rotation.y))
		var wk := clampf((lt - 2.0) / 6.0, 0.0, 1.0)
		rig.position = k.base + away * 6.0 * wk
		rig.tick(dt, 1.4 if wk > 0.0 and wk < 1.0 else 0.0, 4.0)
		if wk >= 1.0: rig.visible = false

# ------------------------------------------------------------------ cameras
func _look(from: Vector3, to: Vector3) -> Transform3D:
	return Transform3D(Basis(), from).looking_at(to, Vector3.UP)

func _shot_xf(tt: float) -> Transform3D:
	var B: Vector3 = F.base; var f: Vector3 = F.fwd; var r: Vector3 = F.right
	var S: Vector3 = F.sign; var W: Vector3 = F.wood
	var U := Vector3.UP
	var si := 0
	for i in SHOTS.size():
		if tt >= SHOTS[i][0]: si = i
	var k := clampf((tt - SHOTS[si][0]) / (SHOTS[si][1] - SHOTS[si][0]), 0.0, 1.0)
	if si == SHOTS.size() - 1: k = clampf((tt - SHOTS[si][0]) / 16.0, 0.0, 1.0) + maxf(0.0, tt - LEN) * 0.004
	k = k * k * (3.0 - 2.0 * k) if k <= 1.0 else k
	var m := 0.35 if reduced else 1.0   # reduced motion: shorter moves
	var a: Transform3D; var b: Transform3D
	match si:
		0:   # behind the group as they come out into the field, rising toward the sun
			a = _look(B - f * 11.0 + U * 2.0 + r * 1.6, B + f * 30.0 + U * 3.5)
			b = _look(B - f * 7.5 + U * 4.2 + r * 0.6, B + f * 30.0 + U * 2.0)
		1:   # the sign, from low, the light behind it
			a = _look(S - f * 3.4 - r * 1.6 + U * 1.0, S + U * 2.25)
			b = _look(S - f * 2.5 - r * 1.0 + U * 1.25, S + U * 2.3)
		2:   # along their faces, the dark wood behind them
			a = _look(B + f * 4.2 - r * 5.0 + U * 1.55, B - r * 2.0 + U * 1.35)
			b = _look(B + f * 4.2 + r * 5.0 + U * 1.55, B + r * 2.0 + U * 1.35)
		3:   # back toward the treeline over their shoulders
			a = _look(B + f * 8.0 - r * 5.0 + U * 2.6, W + U * 2.2)
			b = _look(B + f * 6.5 - r * 3.0 + U * 2.3, W + U * 2.0)
		_:   # crane up over the field into the morning
			a = _look(B - f * 5.0 + U * 2.0, B + f * 24.0 + U * 3.0)
			b = _look(B - f * 14.0 + U * 10.0 + r * 3.0, B + f * 16.0 + U * 0.5)
	var kk: float = minf(k, 1.0) * m
	var xf := a.interpolate_with(b, kk)
	if k > 1.0: xf.origin += U * (k - 1.0) * 6.0   # the credits drift
	return xf

# ------------------------------------------------------------------ letterbox, narration, fades
func _draw_over() -> void:
	var vs: Vector2 = _over.size
	var barh := vs.y * 0.115 * clampf(t / 2.0, 0.0, 1.0)
	if credits_started: barh = vs.y * 0.115 * clampf(1.0 - (t - LEN) / 3.0, 0.0, 1.0)
	_over.draw_rect(Rect2(0, 0, vs.x, barh), Color(0, 0, 0, 1))
	_over.draw_rect(Rect2(0, vs.y - barh, vs.x, barh), Color(0, 0, 0, 1))
	# dip to black between some shots (softer in reduced motion) and into the credits
	var dip := 0.0
	for c in [13.0, 23.0, 37.0, 50.0]:
		var d := absf(t - c)
		if d < 0.6: dip = maxf(dip, 1.0 - d / 0.6)
	if reduced: dip *= 0.5
	if t > LEN - 4.0 and t < LEN + 2.0: dip = maxf(dip, clampf(1.0 - absf(t - LEN) / 2.0, 0.0, 1.0) * 0.85)
	if t < 1.2: dip = maxf(dip, 1.0 - t / 1.2)
	if dip > 0.0: _over.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, dip))
	if credits_started: return
	var ts := float(Game.settings.get("text_scale", 1.0))
	var f := UiTheme.serif()
	for ln in lines:
		var t0: float = ln.t
		var dur: float = ln.get("dur", 6.0)
		var lt := t - t0
		if lt < 0.0 or lt > dur: continue
		var a := clampf(lt / 0.9, 0.0, 1.0) * clampf((dur - lt) / 0.9, 0.0, 1.0)
		var verse: bool = ln.get("who", "") == "voice"
		var fs := int((40.0 if not verse else 42.0) * ts)
		var w := minf(vs.x * 0.74, 1700.0)
		var rows := DawnRoad._wrap(f, str(ln.text), fs, w)
		var y := vs.y - maxf(barh, vs.y * 0.08) - fs * 0.5 - (rows.size() - 1) * fs * 1.3
		if barh > fs * 2.2: y = vs.y - barh * 0.5 - (rows.size() - 1) * fs * 0.65
		var col: Color = Color(1.0, 0.86, 0.6) if verse else UiTheme.BONE
		for row in rows:
			Widgets.text(_over, Vector2((vs.x - w) * 0.5, y + fs * 0.35), row, fs, Color(col, a), HORIZONTAL_ALIGNMENT_CENTER, w, f, 6)
			y += fs * 1.3
		if verse and str(ln.get("ref", "")) != "":
			Widgets.text(_over, Vector2((vs.x - w) * 0.5, y - fs * 0.1), "— " + str(ln.ref), int(fs * 0.6), Color(UiTheme.BONE_DIM, a), HORIZONTAL_ALIGNMENT_CENTER, w, f, 4)
