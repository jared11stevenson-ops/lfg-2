class_name Hud extends Control
const TEAL := Color(.25, .95, .85); const AMB := Color(1, .72, .3); const RED := Color(1, .22, .15); const INK := Color(.02, .025, .03, .72)
var fa: Font = preload("res://assets/fonts/Anton.ttf"); var fb: Font = preload("res://assets/fonts/BarlowBold.ttf"); var fr: Font = preload("res://assets/fonts/Barlow.ttf")
var obj := ""; var obj_t := 9.0; var subs: Array = []; var sub: Dictionary = {}; var letterbox := false; var lb := 0.0; var hm := 0.0; var hk := 0; var ttl := ["", ""]; var ttl_t := 99.0; var toasts: Array = []; var glitch := 0.0; var ev := ["", ""]; var ev_t := 99.0; var shown := 97.0; var post: ColorRect; var t := 0.0; var low := 0.0; var hp_l := 100.0
func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; Game.hud = self; shown = Game.approval
	post = ColorRect.new(); post.set_anchors_and_offsets_preset(PRESET_FULL_RECT); post.mouse_filter = MOUSE_FILTER_IGNORE; post.show_behind_parent = true; var m := ShaderMaterial.new(); m.shader = load("res://shaders/post.gdshader"); post.material = m; add_child(post)
	Game.said.connect(_said); Game.toast.connect(_toast)
func _exit_tree() -> void: if Game.hud == self: Game.hud = null
func _said(w: String, x: String, d: float) -> void: subs.append({"w": w, "x": x, "d": d, "t": 0.0}); if subs.size() > 4: subs.pop_front()
func _toast(x: String) -> void: toasts.append([x, 0.0]); if toasts.size() > 4: toasts.pop_front()
func objective(x: String) -> void: obj = x; obj_t = 0
func title(a: String, b: String) -> void: ttl = [a, b]; ttl_t = 0
func hitmark(k: int) -> void: hm = 1; hk = k
func evidence(a: String, b: String) -> void: ev = [a, b]; ev_t = 0
func _process(dt: float) -> void:
	dt /= maxf(Engine.time_scale, .05); t += dt; obj_t += dt; ttl_t += dt; ev_t += dt; hm = maxf(0, hm - dt * 5); glitch = maxf(0, glitch - dt * 1.4); lb = lerpf(lb, 1.0 if letterbox else 0.0, 1 - exp(-dt * 6)); shown = lerpf(shown, Game.approval, 1 - exp(-dt * 2))
	for x in toasts: x[1] += dt
	toasts = toasts.filter(func(x: Array) -> bool: return x[1] < 2.4)
	if sub.is_empty() and not subs.is_empty(): sub = subs.pop_front()
	if not sub.is_empty(): sub.t += dt; if sub.t > sub.d or (letterbox and not subs.is_empty()): sub = {}
	var p: Player = Game.player if is_instance_valid(Game.player) else null; var m: ShaderMaterial = post.material
	if p: low = lerpf(low, clampf(1 - p.hp / (p.max_hp * .35), 0, 1), dt * 4); hp_l = lerpf(hp_l, p.hp, dt * 3); m.set_shader_parameter("hurt", p.hurt_a * .7); m.set_shader_parameter("low", low if not letterbox else 0.0); m.set_shader_parameter("focus", lerpf(float(m.get_shader_parameter("focus") if m.get_shader_parameter("focus") != null else 0.0), 1.0 if Game.focus_on else 0.0, 1 - exp(-dt * 8)))
	m.set_shader_parameter("glitch", glitch); queue_redraw()
func tx(f: Font, p: Vector2, s: String, z: int, c: Color, al := 0, w := -1.0) -> void: ## al: 0 left, 1 centre, 2 right
	var W := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, z).x; p.x -= W * .5 * al; draw_string(f, p + Vector2(1.5, 1.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, Color(0, 0, 0, c.a * .7)); draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
func _draw() -> void:
	var S := size; var C := S * .5; var L: Level = Game.level if is_instance_valid(Game.level) else null; var p: Player = Game.player if is_instance_valid(Game.player) else null
	if lb > .01: draw_rect(Rect2(0, 0, S.x, S.y * .11 * lb), Color.BLACK); draw_rect(Rect2(0, S.y * (1 - .11 * lb), S.x, S.y * .11 * lb + 1), Color.BLACK)
	if not sub.is_empty() and Game.cfg.subs:
		var a := minf(1, minf(sub.t * 5, (sub.d - sub.t) * 4)); var y := S.y - (S.y * .055 if letterbox else 150.0); var z := 27; var W := fr.get_string_size(sub.x, 0, -1, z).x; var n := fb.get_string_size(sub.w + "   ", 0, -1, 24).x; var x := C.x - (W + n) * .5
		if not letterbox: draw_rect(Rect2(x - 18, y - 30, W + n + 36, 44), Color(0, 0, 0, .5 * a))
		tx(fb, Vector2(x, y), sub.w, 24, Color(AMB if sub.w in ["INES"] else (TEAL if sub.w == "WIREMOTH" else RED), a)); tx(fr, Vector2(x + n, y), sub.x, z, Color(1, 1, 1, a))
	if ttl_t < 4:
		var a := minf(1, minf(ttl_t * 4, (4 - ttl_t) * 1.5)); var k := 1 - exp(-ttl_t * 5); draw_rect(Rect2(0, S.y * .30, S.x * k, 170), Color(0, 0, 0, .62 * a)); draw_rect(Rect2(0, S.y * .30, S.x * k, 4), Color(AMB, a)); tx(fa, Vector2(C.x + (1 - k) * 200, S.y * .30 + 108), ttl[0], 104, Color(1, 1, 1, a), 1); tx(fb, Vector2(C.x - (1 - k) * 200, S.y * .30 + 150), ttl[1], 28, Color(AMB, a), 1)
	if letterbox: if t > 1: tx(fb, Vector2(S.x - 40, 48), "SPACE  SKIP", 20, Color(1, 1, 1, .5), 2)
	if letterbox or L == null or p == null or L.backdrop: return
	# approval ticker
	var ac := TEAL.lerp(RED, clampf((70 - shown) / 45.0, 0, 1)); draw_rect(Rect2(C.x - 170, 22, 340, 50), INK); tx(fb, Vector2(C.x - 156, 54), "HALCYON APPROVAL", 22, Color(1, 1, 1, .75)); tx(fa, Vector2(C.x + 156, 60), "%.1f%%" % shown, 34, ac, 2); draw_rect(Rect2(C.x - 170, 70, 340, 4), Color(1, 1, 1, .15)); draw_rect(Rect2(C.x - 170, 70, 340 * shown / 100, 4), ac); if shown > Game.approval + .2: draw_colored_polygon(PackedVector2Array([Vector2(C.x + 180, 40), Vector2(C.x + 200, 40), Vector2(C.x + 190, 56)]), RED)
	# objective
	var hl := maxf(0, 1 - obj_t); draw_rect(Rect2(36, 34, 5, 46), AMB); tx(fb, Vector2(54, 50), "OBJECTIVE", 17, Color(AMB, .9)); tx(fb, Vector2(54, 78), obj, 27, Color(1, 1, 1).lerp(AMB, hl))
	var tg := L.target()
	if tg != Vector3.INF and not Game.cam.is_position_behind(tg):
		var q := Game.cam.unproject_position(tg); q = q.clamp(Vector2(60, 110), S - Vector2(60, 130)); var r := 9.0 + 2 * sin(t * 4); draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r, 0), q + Vector2(0, r), q + Vector2(-r, 0)]), Color(AMB, .9)); tx(fb, q + Vector2(0, 30), "%d m" % p.global_position.distance_to(tg), 18, Color(1, 1, 1, .85), 1)
	# health, focus, feedback
	var hb := Rect2(40, S.y - 62, 300, 16); var v := p.hp / p.max_hp; draw_rect(hb.grow(3), INK); draw_rect(Rect2(hb.position, Vector2(300 * clampf(hp_l / p.max_hp, 0, 1), 16)), Color(1, 1, 1, .4)); draw_rect(Rect2(hb.position, Vector2(300 * maxf(v, 0), 16)), Color(.95, .95, .92) if v > .35 else RED); tx(fa, Vector2(40, S.y - 74), str(ceili(maxf(p.hp, 0))), 34, Color.WHITE)
	var fb_ := Rect2(40, S.y - 38, 300, 7); draw_rect(fb_.grow(2), INK); draw_rect(Rect2(fb_.position, Vector2(300 * p.focus, 7)), Color(.45, .75, 1) if p.focus > .25 else Color(.4, .45, .5)); tx(fb, Vector2(340, S.y - 74), "FOCUS  V", 16, Color(.6, .82, 1, .8), 2)
	for i in p.max_gren: draw_circle(Vector2(366 + i * 20, S.y - 54), 7, Color(1, .3, .6) if i < p.grenades else Color(1, 1, 1, .15))
	tx(fb, Vector2(358, S.y - 28), "FEEDBACK  Q", 16, Color(1, .5, .7, .8))
	# weapon
	var w: Dictionary = Player.W[p.cur]; tx(fa, Vector2(S.x - 130, S.y - 44), str(p.mag[p.cur]), 64, RED if p.mag[p.cur] <= w.mag * .25 else Color.WHITE, 2); tx(fb, Vector2(S.x - 118, S.y - 46), "/ %d" % p.res[p.cur], 28, Color(1, 1, 1, .6)); tx(fb, Vector2(S.x - 40, S.y - 116), w.name, 28, AMB, 2)
	for i in p.owned: draw_rect(Rect2(S.x - 40 - (p.owned - i) * 30, S.y - 28, 24, 5), AMB if i == p.cur else Color(1, 1, 1, .25))
	if p.dead: return
	# crosshair
	var gp := 7.0 + p.bloom * 500 + (1 - p.aimw) * 9; var cc := Color(1, 1, 1, .85)
	if p.rel >= 0: draw_arc(C, 20, -PI / 2, -PI / 2 + TAU * p.rel / (w.rel * (.6 if Game.has("hands") else 1.0)), 32, AMB, 3, true)
	elif p.cur == 1: draw_arc(C, 22 + (1 - p.aimw) * 14, 0, TAU, 40, cc, 1.5, true); draw_circle(C, 1.5, cc)
	else: draw_circle(C, 1.5, cc); for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: draw_line(C + d * gp, C + d * (gp + 8), cc, 2)
	if hm > 0: for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_line(C + d * (8 + 4 * hm), C + d * (15 + 5 * hm), Color(RED if hk == 2 else Color.WHITE, hm), 2.5)
	if p.hurt_a > 0: var hd := p.hurt_dir - p.global_position; var an := atan2(hd.x, hd.z) - p.yaw; draw_arc(C, 130, PI / 2 - an - .35, PI / 2 - an + .35, 20, Color(RED, p.hurt_a), 7, true)
	# enemy awareness and takedown prompts
	for e in L.enemies:
		if not is_instance_valid(e) or e.dead: continue
		var hp3: Vector3 = e.global_position + Vector3.UP * (e.d.h + .35)
		if Game.cam.is_position_behind(hp3) or e is Boss: continue
		var q := Game.cam.unproject_position(hp3); var ds: float = e.global_position.distance_to(p.global_position)
		if not e.alert and e.aware > .02: draw_arc(q, 11, 0, TAU, 24, Color(0, 0, 0, .5), 5, true); draw_arc(q, 11, -PI / 2, -PI / 2 + TAU * e.aware, 24, AMB.lerp(RED, e.aware), 4, true)
		if ds < 2.7 and e.can_takedown(): tx(fb, q, "F  TAKE DOWN", 22, AMB, 1)
		elif e.alert and e.hp < e.mhp and ds < 30: draw_rect(Rect2(q.x - 24, q.y, 48, 5), INK); draw_rect(Rect2(q.x - 24, q.y, 48 * e.hp / e.mhp, 5), RED)
	if not p.prompt.is_empty():
		var q := Vector2(C.x, C.y + 130); draw_circle(q, 26, INK); tx(fb, q + Vector2(0, 9), "E", 26, Color.WHITE, 1); draw_arc(q, 26, -PI / 2, -PI / 2 + TAU * clampf(p.prompt.t / p.prompt.hold, 0, 1), 40, TEAL, 5, true); tx(fb, q + Vector2(0, 54), "HOLD   " + p.prompt.text, 21, Color.WHITE, 1)
	if is_instance_valid(L.boss) and L.boss.active and not L.boss.dead:
		var b := L.boss; var x := C.x - 330; tx(fa, Vector2(x, 122), Boss.T[b.type].name, 30, Color.WHITE); tx(fb, Vector2(x + 660, 120), "EXPOSED" if not b.up else "SHIELDED BY APPROVAL", 19, RED if not b.up else Boss.T[b.type].col, 2); draw_rect(Rect2(x - 3, 129, 666, 18), INK); draw_rect(Rect2(x, 132, 660 * b.hp / b.mhp, 12), RED); for i in [1, 2]: draw_rect(Rect2(x + 220 * i - 1, 132, 2, 12), Color.BLACK)
		if b.up: draw_rect(Rect2(x, 150, 660 * maxf(b.shield, 0), 5), Boss.T[b.type].col)
	for i in toasts.size(): tx(fb, Vector2(S.x - 40, S.y * .55 + i * 28), toasts[i][0], 22, Color(1, 1, 1, minf(1, 2.4 - toasts[i][1])), 2)
	if ev_t < 7: var a := minf(1, minf(ev_t * 4, 7 - ev_t)); var r := Rect2(36, 120, 500, 150); draw_rect(r, Color(.82, .79, .7, .95 * a)); draw_rect(Rect2(36, 120, 500, 38), Color(.09, .08, .08, a)); draw_string(fb, Vector2(52, 147), "EVIDENCE  /  " + ev[0], 0, 470, 22, Color(1, .9, .7, a)); draw_multiline_string(fr, Vector2(52, 188), ev[1], 0, 468, 23, -1, Color(.08, .07, .07, a))
