extends Node
## Flow: title -> mission select -> briefing -> mission -> settlement (upgrades) -> ... -> ending.
var root3: Node3D; var ui: CanvasLayer; var hud: Hud; var page: Control; var mission := -1; var in_menu := true; var cam: Camera3D; var bot: Node; var t := 0.0; var paused := false
var fa: Font = preload("res://assets/fonts/Anton.ttf"); var fb: Font = preload("res://assets/fonts/BarlowBold.ttf"); var fr: Font = preload("res://assets/fonts/Barlow.ttf")
const AMB := Color(1, .72, .3)
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; ui = CanvasLayer.new(); add_child(ui); var o := {}
	for a in OS.get_cmdline_user_args(): var k := a.trim_prefix("--").split("="); o[k[0]] = k[1] if k.size() > 1 else "1"
	if o.has("bot") or o.has("shot"): Game.volatile = true; Game.cfg.quality = int(o.get("q", 2))
	Game.apply_settings()
	if o.has("bot"): Game.bot = true; bot = load("res://tests/bot.gd").new(); bot.opts = o; add_child(bot); start(int(o.bot), int(o.get("stage", 0)))
	elif o.has("flow"): Game.volatile = true; bot = load("res://tests/flow.gd").new(); add_child(bot)
	elif o.has("shot"): bot = load("res://tests/shots.gd").new(); bot.opts = o; add_child(bot)
	else: title()
func clear() -> void:
	get_tree().paused = false; paused = false; Engine.time_scale = 1; Game.focus_on = false; Game.player = null
	if is_instance_valid(hud): hud.queue_free(); hud = null
	if is_instance_valid(page): page.queue_free(); page = null
	if is_instance_valid(root3): root3.process_mode = Node.PROCESS_MODE_DISABLED; root3.queue_free(); root3 = null; Game.level = null
	Audio.ambience("")
func make(i: int) -> Level: return [LevelStreet, LevelLab, LevelTower][i].new()
func start(i: int, stage := 0) -> void:
	clear(); mission = i; in_menu = false; await get_tree().process_frame
	if stage == 0: Game.mission_evidence = []
	var l: Level = make(i); l.start_stage = stage; root3 = l; l.finished.connect(_done); hud = Hud.new(); ui.add_child(hud); add_child(l); Audio.music("level"); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if stage == 0: hud.title(Game.MISSIONS[i].title, Game.MISSIONS[i].sub)
func _done(r: Dictionary) -> void:
	if bot and bot.has_method("done"): bot.done(r); return
	if r.has("dead"): start(mission, r.stage); return
	settlement(r)
# ---------------------------------------------------------------- UI kit
func panel(dim := .0) -> Control:
	if is_instance_valid(page): page.queue_free()
	page = Control.new(); page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui.add_child(page); page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); if dim > 0: var c := ColorRect.new(); c.color = Color(.01, .012, .018, dim); c.set_anchors_preset(Control.PRESET_FULL_RECT); page.add_child(c)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; return page
func text(s: String, p: Vector2, z: int, f: Font, c := Color.WHITE, w := 0.0) -> Label:
	var l := Label.new(); l.text = s; l.position = p; l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", z); l.add_theme_color_override("font_color", c); if w > 0: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = w; l.size = Vector2(w, 0)
	page.add_child(l)
	if w > 0: l.size = Vector2(w, 10); l.set_deferred("size", Vector2(w, 10))
	return l
func rect(p: Vector2, s: Vector2, c: Color) -> void: var r := ColorRect.new(); r.position = p; r.size = s; r.color = c; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; page.add_child(r)
func button(s: String, p: Vector2, cb: Callable, w := 340.0, on := true, z := 32) -> Button:
	var b := Button.new(); b.text = s; b.position = p; b.custom_minimum_size = Vector2(w, z * 1.6); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.disabled = not on; b.add_theme_font_override("font", fb); b.add_theme_font_size_override("font_size", z)
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		var x := StyleBoxFlat.new(); x.bg_color = {"normal": Color(0, 0, 0, .45), "hover": AMB, "pressed": Color(1, .85, .5), "focus": Color(1, .72, .3, .0), "disabled": Color(0, 0, 0, .3)}[k]; x.border_width_left = 5; x.border_color = AMB if k != "disabled" else Color(1, 1, 1, .15); if k == "focus": x.border_width_bottom = 3; x.draw_center = false
		x.content_margin_left = 20; x.content_margin_right = 16; b.add_theme_stylebox_override(k, x)
	b.add_theme_color_override("font_hover_color", Color(.03, .03, .03)); b.add_theme_color_override("font_pressed_color", Color.BLACK); b.mouse_entered.connect(func() -> void: Audio.ui("ui", -10)); b.pressed.connect(func() -> void: Audio.ui("ui_ok", -4); cb.call()); page.add_child(b); return b
# ---------------------------------------------------------------- screens
func title() -> void:
	clear(); in_menu = true; Audio.music("menu"); mission = -1; await get_tree().process_frame
	var l := LevelStreet.new(); l.backdrop = true; root3 = l; add_child(l); cam = Camera3D.new(); l.add_child(cam); cam.current = true; cam.fov = 42; Game.cam = cam
	var h := Humanoid.new().setup("ines"); l.add_child(h); h.position = Vector3(1.1, 0, 28.5); h.rotation.y = PI + .5; h.param("wet", 1.0); h.armed = true; var g := WeaponMesh.make(0); h.add_child(g); h.weapon = g; h.aim_dir = Basis(Vector3.UP, PI + .15) * Vector3.FORWARD; l.spot(Vector3(4, 4, 33), Vector3(1.1, 1.2, 28.5), Color(1, .75, .5), 9, 12, 26); l.spot(Vector3(-3, 3.5, 25), Vector3(1.1, 1.3, 28.5), Color(.4, .75, 1), 12, 10, 28); main_page()
func main_page() -> void:
	panel(); text("APPROVAL", Vector2(90, 90), 150, fa); text("RATING", Vector2(90, 232), 150, fa, AMB); text("Forty million fans can be wrong.", Vector2(96, 412), 30, fr, Color(1, 1, 1, .8)); var y := 500.0; var b: Button
	if int(Game.data.unlocked) > 0 or Game.data.seen_intro: b = button("CONTINUE", Vector2(96, y), func() -> void: briefing(mini(int(Game.data.unlocked), 2))); y += 64
	var n := button("NEW CASE", Vector2(96, y), func() -> void: Game.new_game(); briefing(0)); y += 64; if b == null: b = n
	button("MISSIONS", Vector2(96, y), missions); y += 64; button("SETTINGS", Vector2(96, y), settings.bind(false)); y += 64; button("QUIT", Vector2(96, y), get_tree().quit); b.grab_focus()
func missions() -> void:
	panel(.72); text("CASE FILES", Vector2(90, 60), 84, fa)
	for i in 3: var m: Dictionary = Game.MISSIONS[i]; var on: bool = i <= int(Game.data.unlocked); var x := 90.0 + i * 480; rect(Vector2(x, 200), Vector2(450, 400), Color(.05, .055, .065, .95)); text(m.title if on else "SEALED", Vector2(x + 26, 220), 50, fa, AMB if on else Color(1, 1, 1, .3)); text(m.sub if on else "", Vector2(x + 26, 296), 21, fb, Color(1, 1, 1, .6), 400); text(m.blurb if on else "Finish the previous case.", Vector2(x + 26, 350), 25, fr, Color(1, 1, 1, .9 if on else .4), 400); button("OPEN", Vector2(x + 26, 528), briefing.bind(i), 200, on)
	text("EVIDENCE  %d / 12" % Game.data.evidence.size(), Vector2(90, 640), 34, fb, AMB); button("BACK", Vector2(90, 760), main_page).grab_focus()
func briefing(i: int) -> void:
	if in_menu: panel(.8)
	else: panel(.9)
	Game.data.seen_intro = true; Game.save_all(); var m: Dictionary = Game.MISSIONS[i]; text("CASE 0%d" % (i + 1), Vector2(90, 80), 34, fb, AMB); text(m.title, Vector2(90, 116), 130, fa); text(m.sub, Vector2(96, 290), 28, fb, Color(1, 1, 1, .6)); text(m.blurb, Vector2(96, 350), 32, fr, Color.WHITE, 640)
	text("WASD move   SHIFT sprint   SPACE dodge   C crouch\nMOUSE aim / fire   R reload   1-3 or WHEEL weapons\nF take down   Q Feedback charge   V Focus   E interact\nGamepad supported", Vector2(860, 350), 27, fr, Color(1, 1, 1, .75)); button("BEGIN", Vector2(96, 640), start.bind(i), 300).grab_focus(); button("BACK", Vector2(96, 710), func() -> void: (main_page if in_menu else title).call(), 300)
func settlement(r: Dictionary) -> void:
	Audio.music("menu"); panel(.88); text("CASE CLOSED", Vector2(90, 60), 100, fa); var m := int(r.time)
	text("Time  %d:%02d\nTakedowns  %d  (%d silent)\nAccuracy  %d%%\nEvidence  %d / 4" % [m / 60, m % 60, r.kills, r.stealth, int(r.acc * 100), int(r.evidence)], Vector2(96, 210), 32, fr); text("APPROVAL  %.1f%%" % Game.approval, Vector2(96, 420), 50, fa, AMB); _upgrades(); button("CONTINUE", Vector2(96, 760), func() -> void: (ending if mission >= 2 else briefing.bind(mission + 1)).call()).grab_focus()
func _upgrades() -> void:
	text("SETTLEMENT POINTS  %d" % int(Game.data.points), Vector2(620, 80), 34, fb, AMB); var i := 0
	for k in Game.UPGRADES: var u: Array = Game.UPGRADES[k]; var y := 140 + i * 98.0; var own := Game.has(k); rect(Vector2(620, y), Vector2(880, 86), Color(.06, .065, .075, .95)); text(u[0], Vector2(640, y + 6), 30, fb, AMB if own else Color.WHITE); text(u[1], Vector2(640, y + 44), 24, fr, Color(1, 1, 1, .7)); button("OWNED" if own else "BUY  %d" % u[2], Vector2(1330, y + 18), func() -> void: Game.data.points -= u[2]; Game.data.upgrades.append(k); Game.save_all(); settlement(root3.st if root3 else {}), 150, not own and Game.data.points >= u[2], 26); i += 1
func ending() -> void:
	var good: bool = Game.data.evidence.size() >= 8; clear(); in_menu = true; Audio.music("menu"); panel(1); text("CONVICTION" if good else "SETTLEMENT", Vector2(90, 90), 150, fa, AMB)
	text("Ines read for four hours. Nobody changed the channel. The file was too thick to call weather: call sheets, dosage forms, a rescue calendar with the disasters pencilled in.\n\nHalcyon's board was met at the helipad. The tanks on Sublevel Six were opened by people with blankets.\n\nClaim 4471 was reopened, and paid." if good else "Halcyon settled by morning. No admission of wrongdoing. A new logo by the weekend.\n\nThere wasn't enough paper to make it stick. Somewhere under a yoga studio, a tank is being refilled, and someone is choosing a font.\n\nThe file is still open. (Find 8 or more pieces of evidence.)", Vector2(96, 300), 33, fr, Color.WHITE, 980)
	text("EVIDENCE  %d / 12     FINAL APPROVAL  %.1f%%" % [Game.data.evidence.size(), Game.data.approval], Vector2(96, 680), 30, fb, Color(1, 1, 1, .6)); button("TITLE", Vector2(96, 760), title).grab_focus()
func settings(from_pause: bool) -> void:
	panel(.86); text("SETTINGS", Vector2(90, 50), 84, fa); var y := 190.0; var c: Dictionary = Game.cfg
	# rows are plain cycling buttons so mouse, keyboard and pad all work the same way
	for q in [["GRAPHICS", "quality", ["LOW", "MEDIUM", "HIGH", "ULTRA (GI)"], [0, 1, 2, 3]], ["DIFFICULTY", "difficulty", ["STORY", "STANDARD", "RUTHLESS"], [0, 1, 2]], ["SENSITIVITY", "sens", ["0.5", "0.75", "1.0", "1.4", "2.0"], [.5, .75, 1.0, 1.4, 2.0]], ["VOLUME", "master", ["0", "25", "50", "80", "100"], [0.0, .25, .5, .8, 1.0]], ["MUSIC", "music", ["0", "35", "70", "100"], [0.0, .35, .7, 1.0]], ["INVERT Y", "invert", ["OFF", "ON"], [false, true]], ["FULLSCREEN", "fullscreen", ["OFF", "ON"], [false, true]], ["CAMERA SHAKE", "shake", ["OFF", "ON"], [false, true]], ["SUBTITLES", "subs", ["OFF", "ON"], [false, true]]]:
		var idx := 0
		for j in q[3].size(): if (q[3][j] is bool and q[3][j] == bool(c[q[1]])) or (not q[3][j] is bool and absf(float(q[3][j]) - float(c[q[1]])) < .01): idx = j
		text(q[0], Vector2(96, y + 6), 28, fb); var b := button(q[2][idx], Vector2(420, y), Callable(), 280, true, 27); b.pressed.connect(func() -> void: idx = (idx + 1) % q[3].size(); c[q[1]] = q[3][idx]; b.text = q[2][idx]; Game.apply_settings(); Game.save_all()); y += 58
	button("BACK", Vector2(96, y + 24), pause if from_pause else main_page).grab_focus()
func pause() -> void: paused = true; get_tree().paused = true; panel(.7); text("PAUSED", Vector2(90, 90), 120, fa); button("RESUME", Vector2(96, 300), resume).grab_focus(); button("RESTART CHECKPOINT", Vector2(96, 364), func() -> void: start(mission, maxi(0, root3.si))); button("SETTINGS", Vector2(96, 428), settings.bind(true)); button("QUIT TO TITLE", Vector2(96, 492), title)
func resume() -> void:
	paused = false; get_tree().paused = false
	if is_instance_valid(page): page.queue_free(); page = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _input(e: InputEvent) -> void:
	if in_menu or Game.bot or not is_instance_valid(root3): return
	if root3.cine and (e.is_action_pressed("dodge") or e.is_action_pressed("use")): root3.skip = true; return
	if e.is_action_pressed("pause") and not root3.over and root3.ready_:
		get_viewport().set_input_as_handled(); (resume if paused else pause).call()
func _notification(w: int) -> void: if w == NOTIFICATION_APPLICATION_FOCUS_OUT and not in_menu and not Game.volatile and is_instance_valid(root3) and root3.ready_ and not root3.over and not root3.cine and not paused: pause()
func _process(dt: float) -> void: t += dt; if in_menu and is_instance_valid(cam): cam.global_position = Vector3(-.75 + sin(t * .11) * .25, 1.35 + sin(t * .17) * .06, 32.6); cam.look_at(Vector3(-.35, 1.75, 20))
