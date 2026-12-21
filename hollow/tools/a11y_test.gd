extends Node
## v1.0 settings and accessibility test (headless):
##   godot --headless --path . -- --tool=res://tools/a11y_test.gd
## Every setting saves, loads and takes effect: performance presets (fps cap, render scale, quality), the FPS counter,
## text size (content scale), colour-safe telegraphs (palette + pattern), haptics (buzzes on a real hit and a crit),
## reduced motion (no shake, softer flash lights, steady vignette), hold-to-attack off (tap latches the attack),
## subtitle backgrounds, credits_seen; a pre-1.0 settings file migrates; the Settings panel has every control, big
## enough for a thumb, and fits the screen at every text size. Uses its own settings file (the player's is untouched).
## Prints A11Y TEST OK or A11Y TEST FAIL (n).
var main
var fails := 0
const TEST_CFG := "user://a11y_test_settings.cfg"

func ok(cond: bool, what: String) -> void:
	if cond: print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.autotest = true   # never write the player's save
	var old_path = Game.settings_path
	var old_settings = Game.settings.duplicate()
	Game.settings_path = TEST_CFG
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	await get_tree().process_frame
	_t_defaults()
	_t_roundtrip()
	_t_migration()
	_t_presets()
	await _t_text_scale()
	await _t_world()
	await _t_ui()
	# restore
	Game.settings_path = old_path
	Game.settings = old_settings
	Game.apply_settings()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	print("A11Y TEST %s" % ("OK" if fails == 0 else "FAIL (%d)" % fails))
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _t_defaults() -> void:
	print("defaults")
	Game.load_settings()   # no file: defaults
	for k in Game.SETTING_DEFAULTS:
		ok(Game.settings.has(k) and Game.settings[k] == Game.SETTING_DEFAULTS[k], "default %s = %s" % [k, str(Game.SETTING_DEFAULTS[k])])
	ok(int(Game.settings.preset) == 1, "first launch is Balanced")

func _t_roundtrip() -> void:
	print("save / load")
	var want = {"quality": 2, "preset": 2, "fps_counter": true, "text_scale": 1.3, "colour_safe": true, "haptics": false,
		"reduced_motion": true, "hold_to_attack": false, "subtitle_bg": true, "credits_seen": true}
	for k in Game.SETTING_DEFAULTS: ok(want.has(k), "round trip covers %s" % k)
	for k in want: Game.settings[k] = want[k]
	Game.save_settings()
	Game.settings = Game.SETTING_DEFAULTS.duplicate()
	Game.load_settings()
	for k in want:
		ok(Game.settings[k] == want[k], "%s saved and loaded (%s)" % [k, str(Game.settings[k])])
	# every single setter saves on its own
	Game.settings = Game.SETTING_DEFAULTS.duplicate(); Game.save_settings()
	for k in ["fps_counter", "colour_safe", "reduced_motion", "subtitle_bg", "credits_seen"]:
		Game.set_setting(k, true)
		var cf = ConfigFile.new(); cf.load(TEST_CFG)
		ok(bool(cf.get_value("graphics" if k == "fps_counter" else "access", k, false)), "set_setting(%s) writes the file" % k)
	Game.set_setting("text_scale", 1.17)
	ok(is_equal_approx(float(Game.settings.text_scale), 1.15), "text size snaps to 100/115/130 (1.17 -> 1.15)")
	Game.settings = Game.SETTING_DEFAULTS.duplicate(); Game.save_settings(); Game.apply_settings()

func _t_migration() -> void:
	print("pre-1.0 settings file")
	var cf = ConfigFile.new()
	cf.set_value("graphics", "quality", 0)
	cf.save(TEST_CFG)
	Game.load_settings()
	ok(int(Game.settings.quality) == 0 and int(Game.settings.preset) == 0, "old Low becomes the Battery preset")
	ok(Game.settings.haptics == true and Game.settings.hold_to_attack == true and is_equal_approx(float(Game.settings.text_scale), 1.0), "new options default on an old file")
	cf = ConfigFile.new(); cf.set_value("graphics", "quality", 2); cf.save(TEST_CFG)
	Game.load_settings()
	ok(int(Game.settings.preset) == 2, "old High becomes Quality")
	Game.settings = Game.SETTING_DEFAULTS.duplicate(); Game.save_settings(); Game.apply_settings()

func _t_presets() -> void:
	print("performance presets")
	var vp = get_viewport()
	var want = [[30, 0.7, 0], [60, 0.85, 1], [60, 1.0, 2]]
	for i in 3:
		Game.set_preset(i)
		ok(int(Game.settings.quality) == want[i][2], "%s sets quality %d" % [Game.PRESETS[i].name, want[i][2]])
		ok(is_equal_approx(vp.scaling_3d_scale, want[i][1]), "%s renders at %.2f (got %.2f)" % [Game.PRESETS[i].name, want[i][1], vp.scaling_3d_scale])
		ok(Engine.max_fps == want[i][0], "%s caps at %d fps (got %d)" % [Game.PRESETS[i].name, want[i][0], Engine.max_fps])
	Props.refresh_quality()
	ok(Props.quality == 2, "the world reads the preset's quality")
	# a tool that pins quality by hand keeps the old per-quality scale
	Game.settings.quality = 0; Game.apply_settings()
	ok(is_equal_approx(vp.scaling_3d_scale, 0.67), "quality pinned by a tool keeps its old render scale")
	Game.set_preset(1)
	Engine.max_fps = 0

func _t_text_scale() -> void:
	print("text size")
	var root = get_tree().root
	for ts in Game.TEXT_SCALES:
		Game.set_setting("text_scale", ts)
		await get_tree().process_frame
		ok(is_equal_approx(root.content_scale_factor, ts), "text size %d%% scales the canvas" % int(ts * 100))
		var vs = get_viewport().get_visible_rect().size
		ok(vs.x < 2340.0 / ts + 2.0 and vs.x > 2340.0 / ts - 60.0, "canvas is %.0f wide at %d%%" % [vs.x, int(ts * 100)])
		ok(is_equal_approx(UiTheme.text_scale(), ts), "UiTheme.text_scale() reports %.2f" % ts)
	Game.set_setting("text_scale", 1.0)

func _fresh() -> void:
	Game.new_profile()
	Game.new_character("nazarite", "QA", false)
	Game.run = {}
	Kindred.run = {}
	Kindred.current = null
	Game.profile.intro_seen = true
	Game.profile.siege.next_in = 99

func _t_world() -> void:
	print("in the world")
	_fresh()
	main.go_refuge()
	await _frames(4)
	if main.panel: main._close_panel()
	var p: Player = Game.player
	ok(p != null and is_instance_valid(p), "refuge and hero up")
	if p == null: return
	Game.touch = true
	# --- colour-safe telegraphs
	Game.set_setting("colour_safe", false)
	var t0 = Fx.telegraph_circle(p.global_position + Vector3(3, 0, 0), 2.0, 1.0)
	ok(t0 != null and not t0.get_meta("colour_safe") and t0.get_child(0).material_override is StandardMaterial3D, "colour-safe off: plain red telegraph")
	ok(Fx.danger_color() == Color(1, 0.2, 0.15), "colour-safe off: danger_color is the red")
	Game.set_setting("colour_safe", true)
	var t1 = Fx.telegraph_circle(p.global_position + Vector3(3, 0, 0), 2.0, 1.0)
	var m1 = t1.get_child(0).material_override
	ok(t1.get_meta("colour_safe") and m1 is ShaderMaterial, "colour-safe on: circle uses the striped pattern")
	ok(m1 is ShaderMaterial and m1.get_shader_parameter("col") == Fx.SAFE_ORANGE and float(m1.get_shader_parameter("stripes")) > 0.5, "red danger becomes striped orange")
	var t2 = Fx.telegraph_circle(p.global_position, 2.0, 1.0, Color(0.4, 1, 0.5))
	ok(t2.get_child(0).material_override.get_shader_parameter("col") == Fx.SAFE_BLUE, "green (poison) zone becomes blue")
	var t3 = Fx.telegraph_line(p.global_position, Vector3.FORWARD, 6.0, 1.6, 1.0)
	var m3 = t3.get_child(0).material_override
	ok(m3 is ShaderMaterial and int(m3.get_shader_parameter("shape")) == 1 and m3.get_shader_parameter("half_size") == Vector2(0.8, 3.0), "line telegraph: box pattern with its own extents")
	ok(Fx.danger_color(Color(0.8, 0.3, 1)) == Fx.SAFE_BLUE and Fx.danger_color(Color(1, 0.55, 0.35)) == Fx.SAFE_ORANGE, "danger_color maps warm -> orange, cool -> blue")
	ok(Fx.safe_pattern() is ShaderMaterial, "Fx.safe_pattern() gives a material")
	Game.set_setting("colour_safe", false)
	# --- haptics
	Game.set_setting("haptics", true)
	Game.buzz_log.clear()
	p.invuln = 0.0; p._buzz_until = 0
	p.take_hit({"dmg": {"phys": 25.0}, "src": null})
	ok(Game.buzz_log.size() >= 1, "haptics on: a hit taken buzzes (%s)" % str(Game.buzz_log))
	p._buzz_until = 0
	var before = Game.buzz_log.size()
	p.on_dealt(p, {"crit": true, "tags": []}, 10.0, {"tags": [], "leech": 0.0, "skill": ""})
	ok(Game.buzz_log.size() == before + 1, "haptics on: a crit ticks")
	Game.set_setting("haptics", false)
	Game.buzz_log.clear(); p._buzz_until = 0; p.invuln = 0.0
	p.take_hit({"dmg": {"phys": 25.0}, "src": null})
	Game.buzz(100)
	ok(Game.buzz_log.is_empty(), "haptics off: nothing buzzes")
	Game.set_setting("haptics", true)
	p.hp = p.max_hp
	# --- reduced motion
	Game.set_setting("reduced_motion", false)
	p.shake = 0.0; Fx.shake(0.4)
	ok(p.shake > 0.3, "motion on: hits shake the camera")
	var l0 = Fx.fx_light(Game.world, Color.WHITE, 4.0, 5.0)
	var e0 = l0.light_energy if l0 else -1.0
	if l0: l0.queue_free()
	Game.set_setting("reduced_motion", true)
	p.shake = 0.0; Fx.shake(0.4); p.add_shake(0.4)
	ok(p.shake == 0.0, "reduced motion: no camera shake")
	await _frames(2)
	var l1 = Fx.fx_light(Game.world, Color.WHITE, 4.0, 5.0)
	ok(l1 != null and e0 > 0.0 and l1.light_energy < e0 * 0.6, "reduced motion: softer flash lights (%.1f -> %.1f)" % [e0, l1.light_energy if l1 else -1.0])
	if l1: l1.queue_free()
	await _frames(6)   # the hit above may have started a hit-stop
	ok(float(main.hud._vmat.get_shader_parameter("motion")) == 0.0, "reduced motion: the danger edge stops pulsing (%s)" % str(main.hud._vmat.get_shader_parameter("motion")))
	Game.set_setting("reduced_motion", false)
	await _frames(2)
	ok(main.hud._vmat.get_shader_parameter("motion") == 1.0, "motion back on: the edge pulses again")
	# --- hold to attack
	Game.set_setting("hold_to_attack", false)
	p.input_enabled = true; p.attack_latch = false
	Input.action_press("skill1")
	await _frames(1)
	Input.action_release("skill1")
	await _frames(3)
	ok(p.attack_latch and p._pressed(0), "tap-to-attack: one tap keeps attacking after the finger lifts")
	Input.action_press("skill1")
	await _frames(1)
	Input.action_release("skill1")
	await _frames(2)
	ok(not p.attack_latch, "tap-to-attack: a second tap stops")
	Input.action_press("skill1"); await _frames(1); Input.action_release("skill1"); await _frames(1)
	main.open_settings()
	await _frames(1)
	ok(not p.attack_latch, "tap-to-attack: opening a menu stops the attack")
	main._close_panel()
	Game.set_setting("hold_to_attack", true)
	Input.action_press("skill1"); await _frames(1); Input.action_release("skill1"); await _frames(2)
	ok(not p.attack_latch and not p._pressed(0), "hold-to-attack: releasing the button stops")
	# --- subtitle backgrounds
	Game.set_setting("subtitle_bg", true)
	Game.msg("Ambrose: test line")
	await _frames(1)
	var last = main.hud.toasts.get_child(main.hud.toasts.get_child_count() - 1)
	ok(last.get_theme_stylebox("panel").bg_color.a > 0.95, "subtitle plates: banter toast gets a solid plate")
	if main.story and main.story.dialogue:
		main.story.dialogue.whisper("Every road returns.")
		await _frames(3)
		ok(main.story.dialogue.w_t >= 0.0, "a whisper shows over its plate")
	Game.set_setting("subtitle_bg", false)
	Game.msg("Ambrose: test line")
	await _frames(1)
	last = main.hud.toasts.get_child(main.hud.toasts.get_child_count() - 1)
	ok(last.get_theme_stylebox("panel").bg_color.a < 0.9, "subtitle plates off: the usual see-through toast")
	# --- fps counter
	Game.set_setting("fps_counter", true)
	var n0 = main.hud.fps_drawn
	await _frames(4)
	ok(main.hud.fps_drawn > n0, "FPS counter draws when on")
	Game.set_setting("fps_counter", false)
	await _frames(1)
	n0 = main.hud.fps_drawn
	await _frames(4)
	ok(main.hud.fps_drawn == n0, "FPS counter hidden when off")

func _find(n: Node, nm: String) -> Control:
	return n.find_child(nm, true, false) as Control

func _t_ui() -> void:
	print("settings panel")
	for ts in Game.TEXT_SCALES:
		Game.set_setting("text_scale", ts)
		await get_tree().process_frame
		main.open_settings()
		await _frames(3)
		var pn: Control = main.panel
		ok(pn != null, "settings opens at %d%%" % int(ts * 100))
		if pn == null: continue
		var vs = get_viewport().get_visible_rect().size
		var pc: Control = pn.get_child(0)
		var r = Rect2(pc.global_position, pc.size)
		ok(r.position.x >= 0 and r.position.y >= 0 and r.end.x <= vs.x + 1 and r.end.y <= vs.y + 1, "panel fits the screen at %d%% (%s in %s)" % [int(ts * 100), str(r), str(vs)])
		var small: Array = []
		for k in ["preset_0", "preset_1", "preset_2", "text_0", "text_1", "text_2", "opt_fps_counter", "opt_colour_safe", "opt_haptics", "opt_reduced_motion", "opt_hold_to_attack", "opt_subtitle_bg", "replay_credits"]:
			var c = _find(pn, k)
			if c == null: small.append(k + " missing")
			elif c.size.y < 86.0 or c.size.x < 130.0: small.append("%s %s" % [k, str(c.size)])
		ok(small.is_empty(), "every control is there and thumb-sized at %d%% %s" % [int(ts * 100), str(small)])
		main._close_panel()
	Game.set_setting("text_scale", 1.0)
	# pressing the controls changes the settings
	main.open_settings()
	await _frames(2)
	var pn2 = main.panel
	for k in ["fps_counter", "colour_safe", "haptics", "reduced_motion", "hold_to_attack", "subtitle_bg"]:
		var before = bool(Game.settings[k])
		var b: Button = _find(pn2, "opt_" + k)
		if b == null:
			ok(false, "toggle %s exists" % k); continue
		b.pressed.emit()
		ok(bool(Game.settings[k]) == not before and b.button_pressed == not before, "toggle %s flips it" % k)
		b.pressed.emit()
		ok(bool(Game.settings[k]) == before, "toggle %s flips it back" % k)
	var pb: Button = _find(pn2, "preset_0")
	pb.pressed.emit()
	ok(int(Game.settings.preset) == 0 and int(Game.settings.quality) == 0, "Battery button picks the preset")
	_find(pn2, "preset_1").pressed.emit()
	ok(int(Game.settings.preset) == 1, "Balanced button picks the preset")
	_find(pn2, "text_2").pressed.emit()
	await _frames(3)
	ok(is_equal_approx(float(Game.settings.text_scale), 1.3) and main.panel != null, "text 130% button applies and re-lays the panel")
	main._close_panel()
	Game.set_setting("text_scale", 1.0)
	Engine.max_fps = 0
