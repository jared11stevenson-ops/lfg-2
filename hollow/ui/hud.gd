class_name Hud
extends Control
## In-run HUD, drawn immediate-mode in 2340x1080 canvas space:
## life orb + spirit arc + XP (top-left), dread gauge + boss plate (top-centre), framed minimap +
## run card (top-right), skill bar + flasks (bottom, desktop only — the touch layer draws its own
## cluster), interact pill, toast cards, buff chips, level-up banner, low-life edge pulse.

var toasts: VBoxContainer
var banner_ctl: Control
var feel: FeelDirector
var vignette: ColorRect
var _vmat: ShaderMaterial
var mini_tex: ImageTexture
var _mini_t := 0.0
var _boss_lag := 1.0
var _life_lag := 1.0
var _last_hp := -1.0
var _hurt := 0.0
var _t := 0.0
var _banner := ""
var _banner_sub := ""
var _banner_col := Color(1, 0.85, 0.5)
var _boss_seen = null
var _banner_t := 0.0
var _prompt := ""
var _prompt_a := 0.0
var m := {"l": 60.0, "r": 60.0, "t": 34.0, "b": 34.0}
var serif: Font
var font: Font
# story goal card (chapter / step), completion flash, chapter banner
var story: Story = null
var _goal_flash := 0.0
var _goal_done_text := ""
var _goal_done_head := ""
var _goal_in := 1.0
var _ch_t := 0.0
var _ch_delay := 0.0
var _ch_idx := 0
var goal_rect := Rect2()
# v0.95 feat toast (Endless.toasts queue) and curse chips
var _feat_id := ""
var _feat_t := 0.0
const FEAT_DUR := 4.6
# v1.0 settings: boss phase (haptics), fps counter
var _boss_phase := -1
var _fps_s := 60.0

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float danger = 0.0;
uniform float hurt = 0.0;
uniform float base = 0.3;
uniform float motion = 1.0;   // v1.0 reduced motion: 0 = the danger edge holds steady instead of beating
void fragment() {
	vec2 q = (SCREEN_UV - 0.5) * vec2(1.55, 1.2);
	float d = length(q);
	float v = smoothstep(0.32, 0.9, d);
	float beat = mix(0.35, pow(0.5 + 0.5 * sin(TIME * 5.2), 3.0), motion);
	float red = clamp(danger * (0.65 + 0.55 * beat) + hurt, 0.0, 1.0);
	vec3 col = mix(vec3(0.0, 0.0, 0.01), vec3(0.45, 0.0, 0.02), red);
	float a = v * base + smoothstep(0.38, 0.95, d) * red * 0.7;
	COLOR = vec4(col, clamp(a, 0.0, 0.75));
}
"""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	serif = UiTheme.serif(); font = ThemeDB.fallback_font
	Game.toast.connect(_on_toast)
	if Game.has_signal("level_up"): Game.level_up.connect(_on_level)
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh = Shader.new(); sh.code = VIGNETTE_SHADER
	_vmat = ShaderMaterial.new(); _vmat.shader = sh
	vignette.material = _vmat
	vignette.show_behind_parent = true
	add_child(vignette)
	toasts = VBoxContainer.new()
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.add_theme_constant_override("separation", 10)
	add_child(toasts)
	feel = FeelDirector.new(); add_child(feel)
	banner_ctl = Control.new(); banner_ctl.set_anchors_preset(Control.PRESET_FULL_RECT); banner_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_ctl.draw.connect(func():
		var vs = size
		if _banner_t > 0.0:
			_draw_banner_on(banner_ctl, vs.x, vs.y)
		if _ch_t > 0.0 and _ch_delay <= 0.0:
			_draw_chapter_on(banner_ctl, vs.x, vs.y))
	add_child(banner_ctl)
	story = Story.find(get_tree())
	if story:
		story.step_done.connect(_on_step_done)
		story.chapter_started.connect(_on_chapter)
	if Game.world is Dungeon and not Game.autotest:
		var dw = Game.world
		_banner = str(dw.road.name).to_upper()
		_banner_sub = "%s  ·  Tier %d" % [Data.biomes[dw.road.biome].name if Data.biomes.has(dw.road.biome) else "", dw.tier]
		_banner_col = Color.html(Data.biomes[dw.road.biome].get("light", "#ffcc88")).lerp(UiTheme.BONE, 0.3) if Data.biomes.has(dw.road.biome) else UiTheme.BONE
		_banner_t = 2.6

func _on_step_done(ch: int, step: int, goal: String) -> void:
	var n = 0
	if story and ch < story.chapters().size(): n = story.chapters()[ch].steps.size()
	_goal_done_head = "CHAPTER %d  ·  %d OF %d" % [ch + 1, step + 1, n]
	_goal_done_text = goal; _goal_flash = 1.0; _goal_in = 0.0

func _on_chapter(ch: int) -> void:
	if story == null or story.silent(): return
	_ch_idx = ch; _ch_delay = 1.4; _ch_t = 4.2

func _on_level(lv: int) -> void:
	_banner = "LEVEL %d" % lv; _banner_sub = "A Path opens" if lv == 12 else "A point awaits on the Tree"; _banner_col = Color(1, 0.85, 0.5); _banner_t = 2.6

func _on_toast(text: String, color: Color) -> void:
	var pc = PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb = UiTheme.panel_box(Color(0.05, 0.04, 0.045, 0.97 if Game.settings.get("subtitle_bg", false) else 0.84), Color(color, 0.0), 14, 0, 14, 8)
	sb.border_width_left = 6; sb.border_color = Color(color, 0.95)
	sb.content_margin_left = 24; sb.content_margin_right = 24; sb.content_margin_top = 10; sb.content_margin_bottom = 10
	pc.add_theme_stylebox_override("panel", sb)
	var l = Label.new(); l.text = text
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", color.lerp(UiTheme.BONE, 0.35))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(l)
	pc.custom_minimum_size = Vector2(minf(780, 80 + text.length() * 15.5), 0)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	toasts.add_child(pc)
	while toasts.get_child_count() > 5:
		var o = toasts.get_child(0); toasts.remove_child(o); o.queue_free()
	pc.modulate.a = 0.0
	var tw = pc.create_tween()
	tw.tween_property(pc, "modulate:a", 1.0, 0.18)
	tw.tween_interval(4.6); tw.tween_property(pc, "modulate:a", 0.0, 0.8); tw.tween_callback(pc.queue_free)

func _process(dt: float) -> void:
	_t += dt
	# v1.0 text size: menus grow by the full factor (content scale), the HUD by half of it (UiTheme.hud_scale)
	var hk = UiTheme.hud_scale() / maxf(0.5, UiTheme.text_scale())
	scale = Vector2(hk, hk)
	position = Vector2.ZERO; size = get_viewport_rect().size / hk
	m = UiTheme.safe_margins(get_viewport(), 56.0)
	toasts.position = Vector2(m.l, m.t + (384 if _comp() != null else 268))   # v0.9: below the companion plate
	toasts.size = Vector2(800, 400)
	var p: Player = Game.player
	if p == null or not is_instance_valid(p):
		queue_redraw(); return
	var frac = clampf(p.hp / maxf(1.0, p.max_hp), 0.0, 1.0)
	if _last_hp >= 0.0 and p.hp < _last_hp - p.max_hp * 0.04:
		_hurt = minf(0.55, _hurt + (_last_hp - p.hp) / p.max_hp * 2.0)
	_last_hp = p.hp
	_hurt = maxf(0.0, _hurt - dt * 1.4)
	_life_lag = frac if frac > _life_lag else move_toward(_life_lag, frac, dt * 0.6)
	_vmat.set_shader_parameter("danger", clampf((0.45 - frac) / 0.3, 0.0, 1.0) if p.alive else 0.6)
	var calm = Game.settings.get("reduced_motion", false)
	_vmat.set_shader_parameter("hurt", _hurt * (0.35 if calm else 1.0))
	_vmat.set_shader_parameter("motion", 0.0 if calm else 1.0)
	_banner_t = maxf(0.0, _banner_t - dt)
	_feat_t = maxf(0.0, _feat_t - dt)
	if _feat_t <= 0.0 and not Endless.toasts.is_empty():
		_feat_id = str(Endless.toasts.pop_front()); _feat_t = FEAT_DUR
	if _goal_flash > 0.0: _goal_flash = maxf(0.0, _goal_flash - dt / 1.9)
	elif _goal_in < 1.0: _goal_in = minf(1.0, _goal_in + dt * 3.0)
	if _ch_delay > 0.0: _ch_delay = maxf(0.0, _ch_delay - dt)
	elif _ch_t > 0.0: _ch_t = maxf(0.0, _ch_t - dt)
	var w = Game.world
	var np = ""
	if w and w.has_method("nearest_interactable") and p.alive and not Game.paused_ui:
		var it = w.nearest_interactable()
		if it: np = it.prompt
	if np != "": _prompt = np
	_prompt_a = move_toward(_prompt_a, 1.0 if np != "" else 0.0, dt * 6.0)
	if w is Dungeon:
		_mini_t -= dt
		if _mini_t <= 0.0:
			_mini_t = 0.3
			var img: Image = w.minimap_image()
			img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
			if mini_tex == null or Vector2i(mini_tex.get_size()) != img.get_size(): mini_tex = ImageTexture.create_from_image(img)
			else: mini_tex.update(img)
		if w.boss != null and is_instance_valid(w.boss) and w.boss.active and _boss_seen != w.boss:
			_boss_seen = w.boss
			_banner = str(w.boss.name_str).to_upper(); _banner_sub = str(w.boss.bdef.get("title", "")); _banner_col = Color(1, 0.4, 0.32); _banner_t = 2.6
		if w.boss != null and is_instance_valid(w.boss) and w.boss.active:
			# v1.0 haptics: a long buzz when the boss enters a new phase
			if w.boss.phase_idx > 0 and w.boss.phase_idx != _boss_phase and _boss_phase >= 0: Game.buzz(160, 1.0)
			_boss_phase = w.boss.phase_idx
		if w.boss != null and is_instance_valid(w.boss):
			var bf = clampf(w.boss.hp / maxf(1.0, w.boss.max_hp), 0, 1)
			_boss_lag = bf if bf > _boss_lag else move_toward(_boss_lag, bf, dt * 0.25)
	toasts.modulate.a = move_toward(toasts.modulate.a, 0.3 if (_banner_t > 0.0 or (_ch_t > 0.0 and _ch_delay <= 0.0)) else 1.0, dt * 4.0)
	banner_ctl.size = size
	banner_ctl.queue_redraw()
	queue_redraw()

# ------------------------------------------------------------------ drawing
func _draw() -> void:
	var p: Player = Game.player
	if p == null or not is_instance_valid(p): return
	var vs = size
	var W = vs.x; var H = vs.y
	var c = Game.ch()
	_draw_status(p, c)
	_draw_buffs(p)
	var w = Game.world
	if w is Dungeon:
		_draw_dread(W, w)
		_draw_boss(W, w)
		_draw_target(W, w)
		_draw_minimap(W, w, p)
		var cp = _comp()
		if cp != null: _draw_companion(cp)
		if w.extract_t >= 0.0: _draw_extract(W, H, w.extract_t / 3.5)
		_draw_curses(Vector2(W - m.r, m.t + 450), Game.run.get("curses", []))
	else:
		_draw_refuge_card(W)
		var rt = Endless.rank_text()
		var ry = m.t + 330   # below the refuge card and the goal card
		if rt != "":
			Widgets.text(self, Vector2(W - m.r - 420, ry), rt, 26, Endless.candle_color().lerp(UiTheme.BONE, 0.35), HORIZONTAL_ALIGNMENT_RIGHT, 420, serif, 4)
			ry += 30
		_draw_curses(Vector2(W - m.r, ry + 6), Endless.curses())
	_draw_goal(W, w)
	if not Game.touch:
		_draw_skillbar(W, H, p)
	if _prompt_a > 0.01: _draw_prompt(W, H)
	if _feat_t > 0.0 and _feat_id != "": _draw_feat(W, H)
	_draw_whisper_plate(W, H)
	if Game.settings.get("fps_counter", false): _draw_fps(W, H)

## v1.0 FPS counter (Settings > Performance): small, bottom centre, between the stick and the skill cluster.
var fps_drawn := 0   # tests
func _draw_fps(W: float, H: float) -> void:
	fps_drawn += 1
	_fps_s = lerpf(_fps_s, float(Engine.get_frames_per_second()), 0.1)
	var f = int(round(_fps_s))
	var cap = int(Game.PRESETS[clampi(int(Game.settings.get("preset", 1)), 0, 2)].fps)
	var col = Color(0.55, 0.9, 0.6) if f >= cap - 4 else (UiTheme.GOLD if f >= cap * 0.7 else Color(1, 0.45, 0.35))
	# touch: bottom-left under the stick's rest; desktop: bottom-right, clear of the skill bar and key hints
	var pos = Vector2(m.l + 82, H - m.b + 4) if Game.touch else Vector2(W - m.r - 82, H - m.b + 4)
	var rc = Rect2(pos.x - 78, pos.y - 30, 156, 40)
	draw_style_box(UiTheme.pill_box(Color(0, 0, 0, 0.55), Color(col, 0.5), 20, 0, 0), rc)
	Widgets.text(self, Vector2(rc.position.x, pos.y), "%d FPS" % f, 26, col, HORIZONTAL_ALIGNMENT_CENTER, rc.size.x, null, 3)

## v1.0 subtitle backgrounds: a solid plate under the story's whisper (drawn by the dialogue layer above the HUD).
func _draw_whisper_plate(W: float, H: float) -> void:
	if not Game.settings.get("subtitle_bg", false) or story == null or story.dialogue == null: return
	var d: Dialogue = story.dialogue
	if d.w_t < 0.0 or d.active(): return
	var a = clampf(minf(d.w_t / 0.8, (Dialogue.W_DUR - d.w_t) / 1.2), 0.0, 1.0)
	# the dialogue layer draws in canvas units; this HUD may be counter-scaled, so map the plate into HUD space
	var vp = get_viewport_rect().size
	var tw = serif.get_string_size(d.w_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var hw = maxf(tw * 0.5 + 70.0, 300.0)
	var y = vp.y * 0.30
	var r = Rect2(vp.x * 0.5 - hw, y - 84, hw * 2.0, 128)
	r = Rect2(r.position / scale.x, r.size / scale.x)
	draw_style_box(UiTheme.panel_box(Color(0.02, 0.02, 0.03, 0.88 * a), Color(0.62, 0.66, 0.82, 0.4 * a), 18, 2, 0, 12), r)

## v0.95: the curses in force as small seals, right-aligned under the run card, six to a row.
func _draw_curses(top_right: Vector2, ids: Array) -> void:
	if ids.is_empty(): return
	var r = 24.0
	for i in ids.size():
		var c = top_right + Vector2(-r - 4 - (i % 6) * (r * 2 + 10), r + (i / 6) * (r * 2 + 10))
		CollectionUi.draw_curse_chip(self, c, r, str(ids[i]), 0.92)

## v0.95: a feat earned: a medal plate drops in at the top centre, holds, and fades.
func _draw_feat(W: float, H: float) -> void:
	var fd = Endless.feat(_feat_id)
	if fd.is_empty(): return
	var el = FEAT_DUR - _feat_t
	var a = clampf(el / 0.25, 0.0, 1.0) * clampf(_feat_t / 0.6, 0.0, 1.0)
	var drop = (1.0 - clampf(el / 0.35, 0.0, 1.0)) * -40.0
	var rw = 820.0; var rh = 150.0
	var rc = Rect2(W * 0.5 - rw * 0.5, H * 0.29 + drop, rw, rh)   # below the goal card
	draw_style_box(UiTheme.panel_box(Color(0.06, 0.045, 0.035, 0.92 * a), Color(UiTheme.GOLD, 0.9 * a), 20, 3, 0, 16), rc)
	var mc = rc.position + Vector2(86, rh * 0.5)
	var pulse = 0.5 + 0.5 * sin(_t * 5.0)
	draw_circle(mc, 64 + 6 * pulse, Color(UiTheme.GOLD, 0.12 * a), true, -1.0, true)
	CollectionUi.draw_feat_medal(self, mc, 50, _feat_id, true, a)
	Widgets.text(self, rc.position + Vector2(170, 44), "F E A T   E A R N E D", 22, Color(UiTheme.GOLD_DIM.lightened(0.3), a), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)
	Widgets.text(self, rc.position + Vector2(170, 92), str(fd.name), 40, Color(1, 0.86, 0.55, a), HORIZONTAL_ALIGNMENT_LEFT, rw - 190, serif, 5)
	Widgets.text(self, rc.position + Vector2(170, 130), str(fd.desc), 24, Color(UiTheme.BONE_DIM, a), HORIZONTAL_ALIGNMENT_LEFT, rw - 190, null, 3)

func _draw_status(p: Player, c: Dictionary) -> void:
	var oc = Vector2(m.l + 100, m.t + 100)
	var r = 84.0
	var frac = clampf(p.hp / maxf(1.0, p.max_hp), 0.0, 1.0)
	# backing plate behind name + xp
	var plate = Rect2(oc.x + 40, oc.y - 74, 480, 150)
	draw_style_box(UiTheme.panel_box(Color(0.04, 0.035, 0.04, 0.62), Color(UiTheme.GOLD_DIM, 0.35), 20, 2, 0, 10), plate)
	# spirit arc (behind orb)
	var a0 = PI * 0.62; var a1 = PI * 2.38
	draw_arc(oc, r + 17, a0, a1, 64, Color(0.02, 0.03, 0.06, 0.9), 16, true)
	var sf = clampf(p.spirit / maxf(1.0, p.max_spirit), 0, 1)
	if sf > 0.005: draw_arc(oc, r + 17, a0, a0 + (a1 - a0) * sf, 64, UiTheme.SPIRIT, 10, true)
	draw_arc(oc, r + 26, a0, a1, 64, Color(UiTheme.GOLD_DIM, 0.6), 2.0, true)
	# orb glass
	draw_circle(oc, r + 6, Color(0, 0, 0, 0.6), true, -1.0, true)
	draw_circle(oc, r, Color(0.08, 0.01, 0.02, 0.95), true, -1.0, true)
	# lagging damage then live liquid
	_liquid(oc, r - 4, _life_lag, Color(1.0, 0.8, 0.65, 0.28), 0.0)
	var lc = Color(0.72, 0.05, 0.08) if frac > 0.3 else Color(0.85, 0.05, 0.05).lerp(Color(1, 0.3, 0.2), 0.5 + 0.5 * sin(_t * 8.0))
	_liquid(oc, r - 4, frac, lc, _t + 0.01)
	# gloss + rim
	draw_set_transform(oc + Vector2(-r * 0.28, -r * 0.42), -0.5, Vector2(1, 0.55))
	draw_circle(Vector2.ZERO, r * 0.34, Color(1, 1, 1, 0.12), true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_arc(oc, r, 0, TAU, 72, UiTheme.GOLD, 5.0, true)
	draw_arc(oc, r - 6, 0, TAU, 72, Color(0, 0, 0, 0.5), 2.0, true)
	Widgets.text_c(self, oc + Vector2(0, -6), str(int(round(minf(p.hp, p.max_hp)))), 40, UiTheme.BONE, UiTheme.bold(), 7)
	Widgets.text_c(self, oc + Vector2(0, 30), "/ %d" % int(round(p.max_hp)), 22, Color(UiTheme.BONE, 0.75), null, 5)
	# level badge
	var bc = oc + Vector2(0, r + 8)
	draw_circle(bc, 30, Color(0.06, 0.04, 0.03, 1), true, -1.0, true)
	draw_arc(bc, 30, 0, TAU, 32, UiTheme.GOLD, 3.0, true)
	Widgets.text_c(self, bc, str(c.level), 30, UiTheme.GOLD, UiTheme.bold(), 4)
	# name, class, xp, spirit
	var tx = oc.x + r + 46
	Widgets.text(self, Vector2(tx, oc.y - 30), c.name, 36, UiTheme.BONE, HORIZONTAL_ALIGNMENT_LEFT, 420, serif, 6)
	var cl = Data.classes[c["class"]]
	var sub = cl.name + ("   ☠ HARDCORE" if c.hardcore else "")
	Widgets.text(self, Vector2(tx, oc.y + 6), sub, 24, Color.html(cl.color).lerp(UiTheme.BONE, 0.3), HORIZONTAL_ALIGNMENT_LEFT, 420, null, 4)
	var xr = Rect2(tx, oc.y + 22, 380, 12)
	draw_rect(xr, Color(0, 0, 0, 0.7))
	var xf = clampf(float(c.xp) / maxf(1.0, Data.xp_for_level(c.level + 1)), 0, 1)
	draw_rect(Rect2(xr.position, Vector2(xr.size.x * xf, xr.size.y)), UiTheme.GOLD)
	for i in range(1, 10): draw_line(xr.position + Vector2(xr.size.x * i / 10.0, 0), xr.position + Vector2(xr.size.x * i / 10.0, xr.size.y), Color(0, 0, 0, 0.6), 2)
	draw_rect(xr, Color(UiTheme.GOLD_DIM, 0.8), false, 1.5)
	var sp = "Spirit %d / %d" % [int(p.spirit), int(p.max_spirit)]
	Widgets.text(self, Vector2(tx, oc.y + 64), sp, 24, Color(0.62, 0.78, 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 4)
	if int(c.points) > 0 and not Game.touch:
		var pc = Vector2(oc.x + 486, oc.y + 56)
		draw_colored_polygon(PackedVector2Array([pc + Vector2(0, -22), pc + Vector2(22, 0), pc + Vector2(0, 22), pc + Vector2(-22, 0)]), Color(0.7, 0.12, 0.08))
		Widgets.text_c(self, pc, str(c.points), 22, Color.WHITE, null, 3)
		Widgets.text(self, Vector2(pc.x - 130, pc.y + 8), "Tree [P]", 20, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 100, null, 3)
	if p.fury > 0.5:
		Widgets.text(self, Vector2(tx + 230, oc.y + 64), "Fury %d" % int(p.fury), 24, UiTheme.EMBER, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 4)

# ------------------------------------------------------------------ v0.9 companion plate
func _comp():
	var c = Kindred.current
	if c == null or not is_instance_valid(c) or not (Game.world is Dungeon): return null
	return c

## Under the player plate: portrait ring (life), name and bond rank, ability readiness pips; when downed, a revive
## ring and the seconds left before they are out of the road.
func _draw_companion(cp) -> void:
	var col: Color = Kindred.color(cp.sid)
	var y0 = m.t + 270.0
	var oc = Vector2(m.l + 70, y0 + 52)
	var r = 42.0
	var plate = Rect2(m.l + 20, y0, 520, 104)
	draw_style_box(UiTheme.panel_box(Color(0.04, 0.035, 0.04, 0.62), Color(col.lerp(UiTheme.GOLD_DIM, 0.5), 0.45), 20, 2, 0, 8), plate)
	var frac = clampf(cp.hp / maxf(1.0, cp.max_hp), 0.0, 1.0)
	var out: bool = cp.gone
	draw_circle(oc, r + 4, Color(0, 0, 0, 0.7), true, -1.0, true)
	draw_circle(oc, r - 6, Color(col.darkened(0.6), 0.95), true, -1.0, true)
	var nm: String = str(Data.survivors[cp.sid].name).replace("Dr. ", "").replace("Sister ", "").replace("Brother ", "")
	Widgets.text_c(self, oc, nm.substr(0, 1), 34, UiTheme.BONE if not out else UiTheme.ASH, serif, 5)
	draw_arc(oc, r, 0, TAU, 48, Color(0.12, 0.02, 0.03, 0.95), 7.0, true)
	if frac > 0.003: draw_arc(oc, r, -PI * 0.5, -PI * 0.5 + TAU * frac, 48, Color(0.78, 0.12, 0.12) if frac > 0.3 else Color(1, 0.3, 0.2), 7.0, true)
	var tx = oc.x + r + 22
	Widgets.text(self, Vector2(tx, y0 + 40), Kindred.short_name(cp.sid), 28, col.lerp(UiTheme.BONE, 0.55) if not out else UiTheme.ASH, HORIZONTAL_ALIGNMENT_LEFT, 250, serif, 5)
	var rk = Kindred.rank(cp.sid)
	for i in 5:
		var pc = Vector2(tx + 268 + i * 22, y0 + 32)
		var d = 7.0
		draw_colored_polygon(PackedVector2Array([pc + Vector2(0, -d), pc + Vector2(d, 0), pc + Vector2(0, d), pc + Vector2(-d, 0)]), UiTheme.GOLD if i < rk else Color(0, 0, 0, 0.7))
	if out:
		Widgets.text(self, Vector2(tx, y0 + 80), "Out of this road", 22, UiTheme.ASH, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)
		return
	if cp.downed:
		var rf: float = cp.revive_frac()
		draw_arc(oc, r + 9, -PI * 0.5, -PI * 0.5 + TAU * rf, 48, UiTheme.GOLD, 6.0, true)
		var pulse = 0.6 + 0.4 * sin(_t * 6.0)
		Widgets.text(self, Vector2(tx, y0 + 80), "DOWN  %ds · stand by them" % ceili(cp.bleed_left()), 24, Color(1, 0.4 * pulse + 0.2, 0.3), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 4)
		return
	var cds: Array = cp.cd_info()
	for i in cds.size():
		var pc = Vector2(tx + 18 + i * 54, y0 + 76)
		var f: float = cds[i][1]
		draw_circle(pc, 18, Color(0.05, 0.04, 0.05, 0.9), true, -1.0, true)
		if f >= 1.0:
			draw_circle(pc, 14, Color(col.lerp(UiTheme.GOLD, 0.5), 0.95), true, -1.0, true)
		else:
			Widgets.pie(self, pc, 14, f, Color(col.lerp(UiTheme.GOLD, 0.3), 0.55))
		draw_arc(pc, 18, 0, TAU, 24, Color(UiTheme.GOLD_DIM, 0.8), 2.0, true)
		Icons.draw(self, KindredUi.KIND_ICON.get(str(Kindred.ability(cp.sid, cds[i][2]).get("kind", "")), "rune"), pc, 8, UiTheme.INK if f >= 1.0 else UiTheme.BONE_DIM)
	if cp.dr_t > 0.0: Widgets.text(self, Vector2(tx + 240, y0 + 84), "HOLDING", 20, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)

func _liquid(c: Vector2, r: float, level: float, col: Color, t: float) -> void:
	if level <= 0.004: return
	if level >= 0.995:
		draw_circle(c, r, col, true, -1.0, true); return
	var y = c.y + r - 2.0 * r * level
	var n = 40
	var surf = PackedVector2Array()
	for i in n:
		var x0 = c.x - r + 2.0 * r * i / n
		var x1 = c.x - r + 2.0 * r * (i + 1) / n
		var tops = []
		var bots = []
		for x in [x0, x1]:
			var dx = x - c.x
			var hh = sqrt(maxf(0.0, r * r - dx * dx))
			var wy = y
			if t > 0.0: wy += sin(t * 3.0 + x * 0.07) * 2.6 + sin(t * 1.7 + x * 0.031) * 1.8
			tops.append(clampf(wy, c.y - hh, c.y + hh)); bots.append(c.y + hh)
		if tops[0] >= bots[0] - 0.5 and tops[1] >= bots[1] - 0.5: continue
		var q = PackedVector2Array([Vector2(x0, tops[0]), Vector2(x1, tops[1]), Vector2(x1, maxf(bots[1], tops[1] + 0.5)), Vector2(x0, maxf(bots[0], tops[0] + 0.5))])
		draw_colored_polygon(q, col)
		surf.append(Vector2(x0, tops[0]))
	if t > 0.0 and surf.size() > 1:
		draw_polyline(surf, Color(1, 0.6, 0.5, 0.45), 2.0, true)

func _draw_buffs(p: Player) -> void:
	var x = m.l + 6; var y = m.t + 222
	var items = []
	for b in p.buffs:
		var col: Color = b.color if b.get("color") is Color else UiTheme.TEAL
		items.append([str(b.id).replace("_", " ").capitalize() + ("  %ds" % ceili(b.t) if b.t < 500 else ""), col])
	for st in p.statuses:
		items.append([Actor.STATUS[st].name, Color.html(Actor.STATUS[st].get("color", "#c04040"))])
	for it in items:
		var tw = font.get_string_size(it[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 46
		if x + tw > m.l + 900: break
		var rc = Rect2(x, y, tw, 40)
		draw_style_box(UiTheme.pill_box(Color(0.04, 0.035, 0.04, 0.8), Color(it[1], 0.8), 20, 0, 0), rc)
		draw_circle(Vector2(x + 18, y + 20), 6, it[1], true, -1.0, true)
		Widgets.text(self, Vector2(x + 32, y + 28), it[0], 22, UiTheme.BONE, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 0)
		x += tw + 10

func _dread_stage(d: float) -> String:
	if d < 25: return "Uneasy"
	if d < 50: return "Watched"
	if d < 75: return "Hunted"
	return "CONSUMED"

func _draw_dread(W: float, w) -> void:
	var run = Game.run
	if run.is_empty(): return
	var d: float = clampf(run.dread, 0.0, 100.0)
	var cx = W * 0.42; var y = m.t + 18
	var bw = 440.0
	var rc = Rect2(cx - bw * 0.5 + 30, y + 10, bw, 22)
	draw_style_box(UiTheme.pill_box(Color(0.03, 0.02, 0.03, 0.85), Color(UiTheme.DREAD, 0.6), 11, 0, 0), rc.grow(4))
	var f = d / 100.0
	var hot = UiTheme.DREAD.lerp(UiTheme.BLOOD, clampf((d - 40) / 50.0, 0, 1))
	if f > 0.03:
		var fr = Rect2(rc.position, Vector2(rc.size.x * f, rc.size.y))
		draw_style_box(UiTheme.pill_box(hot, Color(0, 0, 0, 0), 11, 0, 0), fr)
		for i in 6:
			var vx = fr.position.x + fmod(i * 97.0 + _t * 22.0, maxf(fr.size.x - 14, 1.0))
			draw_line(Vector2(vx, rc.position.y + 3), Vector2(vx + 14, rc.end.y - 3), Color(0, 0, 0, 0.25), 2, true)
	for q in [0.25, 0.5, 0.75]:
		var tx = rc.position.x + rc.size.x * q
		draw_line(Vector2(tx, rc.position.y - 4), Vector2(tx, rc.end.y + 4), Color(UiTheme.BONE, 0.35), 2)
	# the eye opens as dread rises
	var ec = Vector2(rc.position.x - 44, rc.get_center().y)
	var pulse = 1.0 + (0.08 * sin(_t * 7.0) if d >= 75 else 0.0)
	draw_circle(ec, 40 * pulse, Color(0.04, 0.02, 0.03, 0.95), true, -1.0, true)
	draw_arc(ec, 40 * pulse, 0, TAU, 40, Color(hot, 0.9), 3.0, true)
	var open = 0.18 + 0.82 * f
	draw_set_transform(ec, 0, Vector2(1, open * 0.6))
	draw_circle(Vector2.ZERO, 28, Color(0.85, 0.8, 0.7), true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if open > 0.25:
		draw_circle(ec, 13 * minf(1.0, open * 1.3), hot.lightened(0.1), true, -1.0, true)
		draw_circle(ec, 5, Color(0, 0, 0), true, -1.0, true)
	Widgets.text(self, Vector2(rc.position.x, rc.position.y - 8), "DREAD", 22, Color(0.85, 0.65, 0.85), HORIZONTAL_ALIGNMENT_LEFT, -1, serif, 4)
	Widgets.text(self, Vector2(rc.position.x, rc.position.y - 8), "%s  %d%%" % [_dread_stage(d), int(d)], 22, hot.lightened(0.35), HORIZONTAL_ALIGNMENT_RIGHT, rc.size.x, null, 4)

func _draw_boss(W: float, w) -> void:
	var b = w.boss
	if b == null or not is_instance_valid(b) or not b.active or not b.alive: return
	var cx = W * 0.5; var y = m.t + 116
	var bw = 880.0
	var plate = Rect2(cx - bw * 0.5 - 30, y - 8, bw + 60, 124)
	draw_style_box(UiTheme.panel_box(Color(0.04, 0.02, 0.025, 0.78), Color(UiTheme.BLOOD, 0.6), 18, 2, 0, 14), plate)
	var nm: String = b.name_str
	var title: String = str(b.bdef.get("title", ""))
	Widgets.text(self, Vector2(cx - 600, y + 40), nm.to_upper(), 40, Color(1, 0.86, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 1200, serif, 7)
	if title != "": Widgets.text(self, Vector2(cx - 600, y + 70), title, 22, UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_CENTER, 1200, null, 4)
	var rc = Rect2(cx - bw * 0.5, y + 82, bw, 22)
	draw_rect(rc, Color(0.05, 0.01, 0.01, 0.95))
	var f = clampf(b.hp / maxf(1.0, b.max_hp), 0, 1)
	draw_rect(Rect2(rc.position, Vector2(rc.size.x * _boss_lag, rc.size.y)), Color(0.95, 0.85, 0.7, 0.6))
	draw_rect(Rect2(rc.position, Vector2(rc.size.x * f, rc.size.y)), Color(0.66, 0.06, 0.07))
	draw_rect(Rect2(rc.position, Vector2(rc.size.x * f, 6)), Color(1, 0.4, 0.35, 0.45))
	var phases: Array = b.phases
	for i in phases.size():
		var hpv = float(phases[i].get("hp", 1.0))
		if hpv >= 0.999: continue
		var px = rc.position.x + rc.size.x * hpv
		var passed = f <= hpv
		draw_line(Vector2(px, rc.position.y - 4), Vector2(px, rc.end.y + 4), Color(0, 0, 0, 0.9), 4)
		var dc = Vector2(px, rc.end.y + 10)
		draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -9), dc + Vector2(9, 0), dc + Vector2(0, 9), dc + Vector2(-9, 0)]), UiTheme.GOLD if passed else UiTheme.ASH)
	draw_rect(rc, Color(UiTheme.GOLD_DIM, 0.9), false, 2.0)
	var ph_i = clampi(b.phase_idx, 0, 4)
	Widgets.text(self, Vector2(rc.end.x - 200, y + 70), "PHASE %s" % ["I", "II", "III", "IV", "V"][ph_i], 22, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 200, null, 4)
	if b.dmg_taken_mult < 0.2:
		Widgets.text(self, Vector2(cx - 300, rc.end.y + 48), "INVULNERABLE", 26, Color(0.75, 0.8, 1.0, 0.7 + 0.3 * sin(_t * 6.0)), HORIZONTAL_ALIGNMENT_CENTER, 600, serif, 5)

func _draw_target(W: float, w) -> void:
	if feel == null or feel.last_target_t <= 0.0: return
	var e = feel.last_target
	if e == null or not is_instance_valid(e) or not e.alive: return
	if w.boss != null and is_instance_valid(w.boss) and w.boss.active and w.boss.alive: return
	var a = clampf(feel.last_target_t * 2.0, 0.0, 1.0)
	var cx = W * 0.42 + 30; var y = m.t + 82
	var bw = 520.0
	var elite = not e.elite_mods.is_empty()
	var col = UiTheme.EMBER if elite else UiTheme.BONE
	var plate = Rect2(cx - bw * 0.5 - 20, y, bw + 40, 112 if elite else 80)
	draw_style_box(UiTheme.panel_box(Color(0.04, 0.03, 0.03, 0.75 * a), Color(col, 0.45 * a), 14, 2, 0, 8), plate)
	Widgets.text(self, Vector2(cx - bw * 0.5, y + 34), str(e.name_str), 28, Color(col, a), HORIZONTAL_ALIGNMENT_LEFT, bw, serif, 5)
	var rc = Rect2(cx - bw * 0.5, y + 50, bw, 16)
	draw_rect(rc, Color(0.05, 0.01, 0.01, 0.9 * a))
	draw_rect(Rect2(rc.position, Vector2(rc.size.x * clampf(e.hp / maxf(1.0, e.max_hp), 0, 1), rc.size.y)), Color(0.7, 0.08, 0.08, a))
	draw_rect(rc, Color(UiTheme.GOLD_DIM, 0.7 * a), false, 1.5)
	Widgets.text(self, Vector2(cx - bw * 0.5, y + 34), "%d / %d" % [int(e.hp), int(e.max_hp)], 22, Color(UiTheme.BONE_DIM, a), HORIZONTAL_ALIGNMENT_RIGHT, bw, null, 4)
	if elite:
		var names = []
		for mid in e.elite_mods:
			names.append(str(Data.mods.elite[mid].get("name", mid)) if Data.mods.elite.has(mid) else str(mid))
		Widgets.text(self, Vector2(cx - bw * 0.5, y + 96), " · ".join(names), 22, Color(UiTheme.EMBER, a), HORIZONTAL_ALIGNMENT_LEFT, bw, null, 4)

func _draw_minimap(W: float, w, p: Player) -> void:
	var sz = 300.0
	var rc = Rect2(W - m.r - sz, m.t, sz, sz)
	draw_style_box(UiTheme.panel_box(Color(0.03, 0.03, 0.035, 0.85), Color(UiTheme.GOLD_DIM, 0.95), 22, 3, 0, 12), rc)
	var inner = rc.grow(-14)
	if mini_tex:
		var gen = w.gen
		var cell = gen.world_to_cell(p.global_position)
		var view = 26.0
		var src = Rect2(Vector2(cell) + Vector2(0.5, 0.5) - Vector2(view, view) * 0.5, Vector2(view, view))
		# clamp the window inside the map so edges don't stretch
		src.position = src.position.clamp(Vector2.ZERO, Vector2(gen.w, gen.h) - src.size)
		draw_rect(inner, Color(0.02, 0.02, 0.025, 0.9))
		draw_texture_rect_region(mini_tex, inner, Rect2(src.position * 4.0, src.size * 4.0), Color(0.9, 0.92, 1.0, 0.95))
		var k = inner.size / src.size
		var pp = inner.position + (Vector2(cell) + Vector2(0.5, 0.5) - src.position) * k
		if w.boss and is_instance_valid(w.boss) and w.boss.alive:
			var bc = gen.world_to_cell(w.boss.global_position)
			var bi = gen.idx(bc.x, bc.y)
			var bp = inner.position + (Vector2(bc) + Vector2(0.5, 0.5) - src.position) * k
			if bi >= 0 and bi < w.explored.size() and w.explored[bi] == 1 and inner.grow(-8).has_point(bp):
				Icons.draw(self, "skull", bp, 14, Color(1, 0.35, 0.3))
		for n in get_tree().get_nodes_in_group("interactables"):
			if not (n is Interactable) or (n.prompt == "" and n.kind != "wayside"): continue   # v1.0.3: wayside spots stay marked once seen
			var ic = gen.world_to_cell(n.global_position)
			var ii = gen.idx(ic.x, ic.y)
			if ii < 0 or ii >= w.explored.size() or (w.explored[ii] != 1 and not Kindred.shows_on_map(str(n.kind))): continue   # v0.9 Wren
			var ip = inner.position + (Vector2(ic) + Vector2(0.5, 0.5) - src.position) * k
			if not inner.grow(-6).has_point(ip): continue
			match n.kind:
				"exit", "altar_exit":
					draw_colored_polygon(PackedVector2Array([ip + Vector2(0, -11), ip + Vector2(11, 0), ip + Vector2(0, 11), ip + Vector2(-11, 0)]), UiTheme.GOLD)
					draw_arc(ip, 15, 0, TAU, 20, Color(UiTheme.GOLD, 0.5 + 0.3 * sin(_t * 4.0)), 2.0, true)
				"cage": draw_circle(ip, 8, UiTheme.TEAL, true, -1.0, true)
				"chest": draw_rect(Rect2(ip - Vector2(7, 5), Vector2(14, 10)), Color(0.95, 0.75, 0.35))
				"shrine": draw_circle(ip, 7, Color(0.75, 0.6, 1.0), true, -1.0, true)
				"wayside": _draw_wayside_marker(ip, n.used)   # v1.0.3 paths helper: minimap marker
				_: draw_circle(ip, 5, UiTheme.BONE_DIM, true, -1.0, true)
		var cpn = _comp()   # v0.9: the companion as a dot in their colour
		if cpn != null and cpn.visible:
			var cc = gen.world_to_cell(cpn.global_position)
			var cpp = inner.position + (Vector2(cc) + Vector2(0.5, 0.5) - src.position) * k
			if inner.grow(-6).has_point(cpp): draw_circle(cpp, 7, Kindred.color(cpn.sid).lerp(UiTheme.BONE, 0.3) if not cpn.downed else Color(1, 0.3, 0.25), true, -1.0, true)
		var fwd = Vector2(-sin(p.yaw), -cos(p.yaw))
		var rt = Vector2(-fwd.y, fwd.x)
		draw_circle(pp, 20, Color(UiTheme.GOLD, 0.16), true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([pp + fwd * 16, pp - fwd * 10 + rt * 10, pp - fwd * 5, pp - fwd * 10 - rt * 10]), Color(1, 0.85, 0.45))
	for cp in [rc.position + Vector2(10, 10), Vector2(rc.end.x - 10, rc.position.y + 10), Vector2(rc.position.x + 10, rc.end.y - 10), rc.end - Vector2(10, 10)]:
		draw_circle(cp, 5, UiTheme.GOLD, true, -1.0, true)
	var run = Game.run
	var card = Rect2(rc.position.x - 120, rc.end.y + 14, sz + 120, 104)
	draw_style_box(UiTheme.panel_box(Color(0.04, 0.035, 0.04, 0.72), Color(UiTheme.GOLD_DIM, 0.4), 16, 2, 0, 8), card)
	Widgets.text(self, card.position + Vector2(18, 40), w.road.name, 28, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 110, serif, 5)
	Widgets.text(self, card.position + Vector2(18, 40), "T%d" % w.tier, 26, UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_RIGHT, card.size.x - 36, null, 4)
	if not run.is_empty():
		Icons.draw(self, "skull", card.position + Vector2(34, 74), 15, UiTheme.BONE_DIM)
		Widgets.text(self, card.position + Vector2(56, 84), str(run.kills), 26, UiTheme.BONE, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 4)
		Icons.draw(self, "coin", card.position + Vector2(170, 74), 15, UiTheme.GOLD)
		Widgets.text(self, card.position + Vector2(192, 84), str(run.silver), 26, UiTheme.BONE, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 4)

## v1.0.3: a wayside encounter on the minimap: a small lantern (warm and pulsing until dealt with, dim after).
func _draw_wayside_marker(ip: Vector2, used: bool) -> void:
	var c := Color(1.0, 0.72, 0.4) if not used else Color(0.62, 0.55, 0.48, 0.75)
	var a := 1.0 if used else 0.75 + 0.25 * sin(_t * 3.0)
	draw_circle(ip, 13, Color(0.03, 0.02, 0.02, 0.85), true, -1.0, true)
	draw_rect(Rect2(ip + Vector2(-6, -7), Vector2(12, 14)), Color(c, a), true)
	draw_rect(Rect2(ip + Vector2(-7, -10), Vector2(14, 3)), Color(c.darkened(0.3), a), true)
	draw_rect(Rect2(ip + Vector2(-7, 7), Vector2(14, 3)), Color(c.darkened(0.3), a), true)
	draw_arc(ip + Vector2(0, -12), 4, PI, TAU, 8, Color(c, a), 2.0, true)
	if not used: draw_arc(ip, 16, 0, TAU, 20, Color(c, 0.35 * a), 2.0, true)

func _draw_refuge_card(W: float) -> void:
	var pr = Game.profile
	var card = Rect2(W - m.r - 420, m.t, 420, 150)
	draw_style_box(UiTheme.panel_box(Color(0.04, 0.035, 0.04, 0.72), Color(UiTheme.GOLD_DIM, 0.45), 18, 2, 0, 10), card)
	Widgets.text(self, card.position + Vector2(22, 44), ("The Refuge" if Game.world is Refuge else "Ashwick"), 30, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, serif, 5)
	Icons.draw(self, "coin", card.position + Vector2(card.size.x - 150, 32), 15, UiTheme.GOLD)
	Widgets.text(self, card.position + Vector2(card.size.x - 128, 43), str(pr.silver), 28, UiTheme.BONE, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 4)
	var mats = pr.mats
	var parts = []
	for k in ["timber", "iron", "salt", "cloth"]:
		if mats.has(k): parts.append([k.capitalize(), mats[k]])
	var x = card.position.x + 22
	for i in parts.size():
		var col = x + (i % 2) * 200
		var yy = card.position.y + 88 + (i / 2) * 36
		Widgets.text(self, Vector2(col, yy), parts[i][0], 22, UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, null, 0)
		Widgets.text(self, Vector2(col, yy), str(parts[i][1]), 22, UiTheme.BONE, HORIZONTAL_ALIGNMENT_RIGHT, 170, null, 0)

func _draw_skillbar(W: float, H: float, p: Player) -> void:
	var keys = ["LMB", "RMB", "Q", "E", "R"]
	var r = 64.0
	var gap = 156.0
	var cy = H - m.b - 108
	var x0 = W * 0.5 - gap * 2.0
	var plate = Rect2(x0 - 340, cy - r - 18, gap * 4 + 340 + r + 200, r * 2 + 36)
	draw_style_box(UiTheme.panel_box(Color(0.03, 0.025, 0.03, 0.55), Color(UiTheme.GOLD_DIM, 0.35), 50, 2, 0, 12), plate)
	for i in 5:
		Widgets.skill_button(self, Vector2(x0 + gap * i, cy), r * (1.08 if i == 0 else 1.0), i, false, keys[i], i == 0)
	Widgets.flask_button(self, Vector2(x0 - 272, cy), 52, true, p.flask_charges, false, "1")
	Widgets.flask_button(self, Vector2(x0 - 150, cy), 52, false, p.spirit_charges, false, "2")
	Widgets.icon_button(self, Vector2(x0 + gap * 4 + r + 80, cy), 52, "dodge", false, "SPACE", UiTheme.TEAL_DARK.lerp(UiTheme.TEAL, 0.5), 1.0 if p.dodge_cd <= 0.0 else 0.5)
	Widgets.text(self, Vector2(m.l, H - m.b + 14), "WASD move · Space dodge · F interact · I bag · K skills · P tree · J codex · Esc menu", 20, Color(UiTheme.BONE_DIM, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)

func _draw_prompt(W: float, H: float) -> void:
	var txt = _prompt if Game.touch else "[F]  " + _prompt
	var tw = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	var rc = Rect2(W * 0.5 - tw * 0.5 - 70, H * 0.64, tw + 110, 72)
	var a = _prompt_a
	rc.position.y += (1.0 - a) * 20
	draw_style_box(UiTheme.pill_box(Color(0.05, 0.04, 0.035, 0.86 * a), Color(UiTheme.GOLD, 0.85 * a), 36, 0, 0), rc)
	Icons.draw(self, "interact", rc.position + Vector2(44, 36), 20, Color(UiTheme.GOLD, a))
	Widgets.text(self, rc.position + Vector2(78, 48), txt, 32, Color(UiTheme.BONE, a), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 4)

func _draw_extract(W: float, H: float, f: float) -> void:
	var c = Vector2(W * 0.5, H * 0.42)
	draw_circle(c, 78, Color(0, 0, 0, 0.55), true, -1.0, true)
	draw_arc(c, 70, 0, TAU, 64, Color(UiTheme.GOLD_DIM, 0.6), 8, true)
	draw_arc(c, 70, -PI / 2, -PI / 2 + TAU * clampf(f, 0, 1), 64, Color(1, 0.85, 0.45), 8, true)
	Widgets.text_c(self, c, "%d%%" % int(f * 100), 32, UiTheme.BONE, null, 5)
	Widgets.text(self, Vector2(c.x - 300, c.y + 124), "Returning…", 30, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 600, serif, 5)

func _draw_banner_on(ci: CanvasItem, W: float, H: float) -> void:
	var a = clampf(minf(_banner_t * 2.5, (2.6 - _banner_t) * 5.0), 0, 1)
	var c = Vector2(W * 0.5, H * 0.38)
	var s = 1.0 + 0.12 * clampf((_banner_t - 2.2) * 2.5, 0, 1)
	var fsz = 68.0 * s
	var tw = serif.get_string_size(_banner, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fsz)).x
	if tw > 1300.0: fsz *= 1300.0 / tw
	var hw = maxf(560.0, minf(tw, 1300.0) * 0.5 + 90.0)
	ci.draw_rect(Rect2(c.x - hw, c.y - 62, hw * 2, 124), Color(0, 0, 0, 0.62 * a))
	ci.draw_line(Vector2(c.x - hw, c.y - 62), Vector2(c.x + hw, c.y - 62), Color(_banner_col, 0.7 * a), 2)
	ci.draw_line(Vector2(c.x - hw, c.y + 62), Vector2(c.x + hw, c.y + 62), Color(_banner_col, 0.7 * a), 2)
	Widgets.text(ci, Vector2(c.x - 800, c.y + 20), _banner, int(fsz), Color(_banner_col, a), HORIZONTAL_ALIGNMENT_CENTER, 1600, serif, 8)
	Widgets.text(ci, Vector2(c.x - 600, c.y + 52), _banner_sub, 24, Color(UiTheme.BONE, a * 0.85), HORIZONTAL_ALIGNMENT_CENTER, 1200, null, 4)

# ------------------------------------------------------------------ story goal card
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]

func _draw_goal(W: float, w) -> void:
	if story == null or Game.profile.is_empty(): return
	var cur: Dictionary = story.current()
	var qd: Dictionary = _quest_for_card(w, cur)   # v0.7: the tracked quest takes the card when no story step is live here
	if not qd.is_empty():
		_draw_quest_goal(W, w, qd); return
	if cur.is_empty(): return
	var cw = 600.0
	var rc: Rect2
	if w is Dungeon:
		if w.boss != null and is_instance_valid(w.boss) and w.boss.active and w.boss.alive: return
		rc = Rect2(W - m.r - 300 - 18 - cw, m.t + (112 if Game.touch else 0), cw, 132)
	else:
		rc = Rect2(W - m.r - cw, m.t + 166, cw, 132)
	goal_rect = rc
	var fl = _goal_flash
	var gold_k = clampf(fl * 1.6, 0.0, 1.0)
	var bg = Color(0.04, 0.035, 0.04, 0.74).lerp(Color(0.26, 0.18, 0.06, 0.9), gold_k * 0.8)
	var sb = UiTheme.panel_box(bg, Color(UiTheme.GOLD_DIM, 0.55).lerp(UiTheme.GOLD, gold_k), 18, 2, 0, 10)
	sb.border_width_left = 6; sb.border_color = Color(UiTheme.GOLD, 0.95)
	draw_style_box(sb, rc)
	if gold_k > 0.0:
		draw_style_box(UiTheme.pill_box(Color(0, 0, 0, 0), Color(1, 0.85, 0.45, 0.6 * gold_k), 22, 0, 0), rc.grow(6 + 10 * (1.0 - fl)))
	var x = rc.position.x + 30
	var head: String
	if cur.get("epilogue", false): head = "EPILOGUE  ·  " + str(cur.title).to_upper()
	else: head = "CHAPTER %d  ·  %d OF %d" % [int(cur.ch) + 1, int(cur.step) + 1, int(cur.steps)]
	if fl > 0.0 and _goal_done_head != "": head = _goal_done_head
	Widgets.text(self, Vector2(x, rc.position.y + 36), head, 22, Color(UiTheme.GOLD, 0.95), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 4)
	if not cur.get("epilogue", false) and fl <= 0.0:
		Widgets.text(self, Vector2(x, rc.position.y + 36), str(cur.title), 22, Color(UiTheme.BONE_DIM, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, rc.size.x - 56, null, 4)
	if fl > 0.0:
		# just-completed step: check mark + struck line in gold
		var ga = clampf(fl * 3.0, 0.0, 1.0)
		var gc = Vector2(x + 14, rc.position.y + 78)
		draw_circle(gc, 15, Color(UiTheme.GOLD, ga), true, -1.0, true)
		draw_polyline(PackedVector2Array([gc + Vector2(-7, 0), gc + Vector2(-2, 6), gc + Vector2(8, -6)]), Color(0.1, 0.06, 0.02, ga), 3.5, true)
		var t = _fit(_goal_done_text, rc.size.x - 90, 30)
		Widgets.text(self, Vector2(x + 40, rc.position.y + 88), t[0], t[1], Color(1, 0.9, 0.6, ga), HORIZONTAL_ALIGNMENT_LEFT, -1, serif, 5)
		var lw = serif.get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, t[1]).x
		draw_line(Vector2(x + 40, rc.position.y + 78), Vector2(x + 40 + lw * clampf((1.0 - fl) * 4.0, 0, 1), rc.position.y + 78), Color(1, 0.9, 0.6, 0.6 * ga), 2.0)
		Widgets.text(self, Vector2(x + 40, rc.position.y + 118), "COMPLETE", 20, Color(UiTheme.GOLD, ga), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 3)
		return
	var a = _goal_in
	var dy = (1.0 - a) * 14.0
	var dc = Vector2(x + 12, rc.position.y + 78 + dy)
	var pulse = 0.5 + 0.5 * sin(_t * 3.0)
	draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -10), dc + Vector2(10, 0), dc + Vector2(0, 10), dc + Vector2(-10, 0)]), Color(UiTheme.GOLD, a))
	draw_arc(dc, 15, 0, TAU, 20, Color(UiTheme.GOLD, (0.25 + 0.35 * pulse) * a), 2.0, true)
	var gt = _fit(str(cur.goal), rc.size.x - 80, 30)
	Widgets.text(self, Vector2(x + 36, rc.position.y + 88 + dy), gt[0], gt[1], Color(UiTheme.BONE, a), HORIZONTAL_ALIGNMENT_LEFT, -1, serif, 5)
	Widgets.text(self, Vector2(x + 36, rc.position.y + 118 + dy), str(cur.sub), 21, Color(UiTheme.BONE_DIM, 0.9 * a), HORIZONTAL_ALIGNMENT_LEFT, rc.size.x - 76, null, 3)
	# step pips
	var n: int = int(cur.get("steps", 0))
	for i in n:
		var pc = Vector2(rc.end.x - 26 - (n - 1 - i) * 20, rc.position.y + 118)
		var on = i < int(cur.step)
		var now = i == int(cur.step)
		draw_circle(pc, 6 if now else 5, UiTheme.GOLD if (on or now) else Color(UiTheme.ASH, 0.7), true, -1.0, true)
		if now: draw_arc(pc, 10, 0, TAU, 16, Color(UiTheme.GOLD, 0.5), 1.5, true)

# ------------------------------------------------------------------ v0.7 tracked quest on the goal card
## The tracked quest shows in Ashwick proper always, and on a road / at home only when the story has nothing
## to do there (its step waits at the refuge, or the story is complete). Story steps keep priority.
func _quest_for_card(w, cur: Dictionary) -> Dictionary:
	var d: Dictionary = Quests.tracked_def()
	if d.is_empty(): return {}
	if w is Dungeon or w is Refuge:
		if cur.is_empty() or cur.get("epilogue", false): return d
		if w is Dungeon and story.refuge_bound(): return d
		return {}
	return d   # the town district (or any other world)

func _draw_quest_goal(W: float, w, d: Dictionary) -> void:
	var cw = 600.0
	var rc: Rect2
	if w is Dungeon:
		if w.boss != null and is_instance_valid(w.boss) and w.boss.active and w.boss.alive: return
		rc = Rect2(W - m.r - 300 - 18 - cw, m.t + (112 if Game.touch else 0), cw, 132)
	else:
		rc = Rect2(W - m.r - cw, m.t + 166, cw, 132)
	goal_rect = rc
	var col = Color.html(str(Quests.folk().get(d.npc, {}).get("color", "#c9a45a"))).lerp(UiTheme.GOLD, 0.45).lightened(0.15)
	var ready = Quests.is_ready(d.id)
	var sb = UiTheme.panel_box(Color(0.04, 0.035, 0.04, 0.74), Color(UiTheme.GOLD_DIM, 0.45), 18, 2, 0, 10)
	sb.border_width_left = 6; sb.border_color = Color(col, 0.95)
	draw_style_box(sb, rc)
	var x = rc.position.x + 30
	Widgets.text(self, Vector2(x, rc.position.y + 36), "QUEST  ·  " + Quests.folk_name(d.npc).to_upper(), 22, Color(col, 0.95), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 4)
	Widgets.text(self, Vector2(x, rc.position.y + 36), "%d OF 3" % int(d.step), 22, Color(UiTheme.BONE_DIM, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, rc.size.x - 56, null, 4)
	var dc = Vector2(x + 12, rc.position.y + 78)
	var pulse = 0.5 + 0.5 * sin(_t * 3.0)
	var dcol = UiTheme.TEAL if ready else col
	draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -10), dc + Vector2(10, 0), dc + Vector2(0, 10), dc + Vector2(-10, 0)]), dcol)
	draw_arc(dc, 15, 0, TAU, 20, Color(dcol, 0.25 + 0.35 * pulse), 2.0, true)
	var gt = _fit(str(d.brief), rc.size.x - 80, 30)
	Widgets.text(self, Vector2(x + 36, rc.position.y + 88), gt[0], gt[1], UiTheme.BONE, HORIZONTAL_ALIGNMENT_LEFT, -1, serif, 5)
	var pt = Quests.progress_text(d)
	Widgets.text(self, Vector2(x + 36, rc.position.y + 118), pt, 21, UiTheme.TEAL if ready else Color(UiTheme.GOLD, 0.95), HORIZONTAL_ALIGNMENT_LEFT, rc.size.x - 76, null, 3)
	var pg = Quests.progress(d)
	if int(pg[1]) > 1:
		var bw = 150.0
		var br = Rect2(rc.end.x - 26 - bw, rc.position.y + 108, bw, 10)
		draw_style_box(UiTheme.pill_box(Color(0, 0, 0, 0.55), Color(col, 0.35), 5, 0, 0), br)
		var f = clampf(float(pg[0]) / float(pg[1]), 0.0, 1.0)
		if f > 0.0: draw_style_box(UiTheme.pill_box(Color(dcol, 0.9), Color(0, 0, 0, 0), 5, 0, 0), Rect2(br.position + Vector2(1, 1), Vector2((bw - 2) * f, 8)))

func _fit(t: String, maxw: float, size: int) -> Array:
	var sz = size
	while sz > 20 and serif.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > maxw: sz -= 1
	return [t, sz]

func _draw_chapter_on(ci: CanvasItem, W: float, H: float) -> void:
	var chs: Array = story.chapters()
	var epi = _ch_idx >= chs.size()
	var title: String = str(story.data.get("epilogue", {}).get("title", "")) if epi else str(chs[_ch_idx].title)
	var first: String = str(story.data.get("epilogue", {}).get("goal", "")) if epi else str(chs[_ch_idx].steps[0].goal)
	var kicker: String = "EPILOGUE" if epi else "CHAPTER  " + ROMAN[clampi(_ch_idx, 0, ROMAN.size() - 1)]
	var T = 4.2
	var el = T - _ch_t
	var a = clampf(minf(el * 2.2, _ch_t * 1.6), 0.0, 1.0)
	var c = Vector2(W * 0.5, H * 0.36)
	# soft band
	for i in 16:
		var k = float(i) / 15.0
		var hh = 150.0 * (1.0 - k * 0.6)
		ci.draw_rect(Rect2(0, c.y - hh, W, hh * 2), Color(0, 0, 0, 0.055 * a))
	var spread = 340.0 + 180.0 * clampf(el * 1.5, 0, 1)
	for s in [-1, 1]:
		ci.draw_line(Vector2(c.x + s * 150, c.y - 70), Vector2(c.x + s * spread, c.y - 70), Color(UiTheme.GOLD, 0.7 * a), 2.0, true)
		ci.draw_line(Vector2(c.x + s * 60, c.y + 76), Vector2(c.x + s * spread * 0.8, c.y + 76), Color(UiTheme.GOLD, 0.45 * a), 2.0, true)
	Widgets.text(ci, Vector2(c.x - 400, c.y - 58), kicker, 30, Color(UiTheme.GOLD, a), HORIZONTAL_ALIGNMENT_CENTER, 800, serif, 5)
	var fsz = 84
	var tw = serif.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	if tw > 1500: fsz = int(fsz * 1500.0 / tw)
	var sc = 1.0 + 0.06 * (1.0 - clampf(el * 1.2, 0, 1))
	Widgets.text(ci, Vector2(c.x - 900, c.y + 34), title, int(fsz * sc), Color(0.97, 0.86, 0.6, a), HORIZONTAL_ALIGNMENT_CENTER, 1800, serif, 9)
	var dc = Vector2(c.x, c.y + 76)
	ci.draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -9), dc + Vector2(9, 0), dc + Vector2(0, 9), dc + Vector2(-9, 0)]), Color(UiTheme.GOLD, a))
	Widgets.text(ci, Vector2(c.x - 700, c.y + 124), first, 28, Color(UiTheme.BONE, 0.9 * a), HORIZONTAL_ALIGNMENT_CENTER, 1400, null, 5)
