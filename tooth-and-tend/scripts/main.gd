extends Node3D
# App shell: scene flow between title, sanctuary and ring, input routing, results and automatic quality.
const KEYS := {KEY_A: "l", KEY_D: "r", KEY_W: "u", KEY_S: "d", KEY_SPACE: "g", KEY_J: "light", KEY_K: "heavy", KEY_L: "special", KEY_I: "grab", KEY_U: "ult", KEY_E: "dash"}
const ARROWS := {KEY_LEFT: "l", KEY_RIGHT: "r", KEY_UP: "u", KEY_DOWN: "d"}
const KEYS2 := {KEY_KP_0: "g", KEY_KP_1: "light", KEY_KP_2: "heavy", KEY_KP_3: "special", KEY_KP_4: "grab", KEY_KP_5: "ult", KEY_KP_6: "dash", KEY_SLASH: "g", KEY_B: "light", KEY_N: "heavy", KEY_M: "special", KEY_COMMA: "grab", KEY_PERIOD: "ult", KEY_V: "dash"}
const JOY := {JOY_BUTTON_X: "light", JOY_BUTTON_Y: "heavy", JOY_BUTTON_B: "special", JOY_BUTTON_A: "jump", JOY_BUTTON_LEFT_SHOULDER: "grab", JOY_BUTTON_RIGHT_SHOULDER: "g", JOY_BUTTON_DPAD_LEFT: "l", JOY_BUTTON_DPAD_RIGHT: "r", JOY_BUTTON_DPAD_UP: "u", JOY_BUTTON_DPAD_DOWN: "d"}
# fur shells, detailed mesh, scenery level, 3D resolution scale, MSAA
const LEVELS := [[7, "hi", 2, 1.0, 2], [5, "lo", 1, .85, 1], [3, "xs", 0, .7, 0]]
var mode := "boot"
var paused := false
var busy := false
var touch := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
var level := 1
var ui := UI.new()
var cam := Camera3D.new()
var world := WorldEnvironment.new()
var place: Place
var home: Sanctuary
var fight: Fight
var fight_opt := {}
var show_: Array[Beast] = []
var choice := {}
var late: Array = []
var teach := false
var grey := 0.0
var cam_t := 0.0
var press := Vector2.ZERO
var moved := 0.0
var down := false
var vs := {"a": "tiger", "b": "bear", "place": "jungle", "skill": .4, "duo": false}
var fps_t := 0.0
var fps_n := 0

func _ready() -> void:
	get_tree().quit_on_go_back = false; cam.fov = 36; cam.near = .15; cam.far = 400; add_child(cam); add_child(world); add_child(ui); ui.setup(self); apply_quality(); to_title()
func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_GO_BACK_REQUEST: back()
	elif w == NOTIFICATION_APPLICATION_PAUSED and mode == "fight" and not paused and fight: pause()
	elif w == NOTIFICATION_APPLICATION_RESUMED and mode == "care" and Store.s.size(): if Store.absent(clampf(Time.get_unix_time_from_system() - Store.s.t, 0, 28800)): ui.toast("They missed you. Check on everyone.")
func back() -> void:
	if busy: return
	if ui.sheet_:
		if not ui.sheet_locked: ui.close()
	elif mode == "title": Store.save(); get_tree().quit()
	elif mode == "choose":
		if choice.kind != "stray": leave_choice()
	elif home and home.mode.size(): home.end()
	else: pause()
func pause() -> void:
	if busy or ui.sheet_ or mode in ["title", "choose", "boot"] or (fight and fight.phase == "end"): return
	ui.options()
func help() -> String:
	return "Stick to move, up to jump, down to crouch. Tap Light three times for a combo. Heavy breaks guards, and with the stick held up or down it launches them. Heavy while moving in pounces. Down and Light sweeps.\nHold Guard to block; press it at the last moment to parry. Throw beats a guard. Dash dodges through attacks. Special costs a third of your fury, and the ultimate needs all of it." if touch else "A D move, W jump, E dash, Space guard, J light, K heavy, L special, I throw, U ultimate. S+K launches, S+J sweeps, toward+K pounces. Guard at the last moment to parry; throws beat a guard.\nPlayer two: arrow keys, then number pad 0 guard, 1 light, 2 heavy, 3 special, 4 throw, 5 ultimate, 6 dash. Or / B N M , . V. Gamepads work too."

# ---------- Quality ----------
func apply_quality(l := -1) -> void:
	if l >= 0: level = l
	elif Store.prefs.quality: level = Store.prefs.quality - 1
	var q: Array = LEVELS[level]; Beast.shells = q[0]; Beast.lod = q[1]; var v := get_viewport(); v.scaling_3d_scale = q[3]; v.msaa_3d = q[4]; if place: place.set_quality(q[2])
	for b in _beasts(): b.set_detail()
func _beasts() -> Array:
	var L := []; L.append_array(show_)
	if fight: for f in fight.f: L.append(f.beast)
	if home: for p in home.pets: L.append(p.b)
	return L
func _watch_fps(dt: float) -> void:
	if Store.prefs.quality or dt > .3: fps_t = 0; fps_n = 0; return
	fps_t += dt; fps_n += 1
	if fps_t > 4: var fps := fps_n / fps_t; fps_t = 0; fps_n = 0; if fps < 42 and level < 2: apply_quality(level + 1)

# ---------- Flow ----------
func go(build: Callable, t: String, s: String) -> void:
	if busy: return
	busy = true; ui.fade(1, t, s); await get_tree().create_timer(.35 if place else .05).timeout; paused = false; ui.close(); ui.mode(""); ui.ring(false); grey = 0
	if fight: fight.queue_free(); fight = null
	if home: home.close(); home.queue_free(); home = null
	_unshow(); build.call(); fps_t = -1.5; await get_tree().process_frame; await get_tree().process_frame; busy = false; ui.fade(0)
func use(k: String) -> void:
	if place and place.kind == k: return
	if place: place.queue_free()
	place = Place.new(k); add_child(place); world.environment = place.env; place.set_quality(LEVELS[level][2])
func _unshow() -> void:
	for b in show_: b.queue_free()
	show_.clear()
func exhibit(k: String, coat: int, x: float, z: float, yaw: float, base: String) -> Beast:
	var b := Beast.new(k, Data.COATS[k][coat]); b.position = Vector3(x, 0, z); b.rotation.y = yaw; b.base = base; b.anger = 1.0 if base == "fight" else 0.0; b.set_rim(Color(place.c.rim)); add_child(b); show_.append(b); for i in 20: b.update(.05)
	return b
func to_title() -> void:
	Store.save(); go(func() -> void: mode = "title"; use("redrock"); exhibit("lion", 0, .7, .2, 1.05, "fight"); exhibit("wolf", 0, 4.0, -.5, -1.15, "fight"); ui.title(); ui.view("title"); Snd.mode = "home"; Snd.heat = 0, "Tooth and Tend", "Waking the animals")
func resume_game() -> void: var missed := Store.resume(); await to_home(); if missed: ui.toast("They missed you. Check on everyone.")
func new_game() -> void:
	var d := Store.load_save(); var start := func() -> void: Store.s = Store.fresh(); to_choose("starter")
	if d.size() and d.beasts.size(): ui.sheet("Start over?", [ui.para("This replaces your current sanctuary and every animal in it.")], [ui.btn("Start over", start, "hot"), ui.btn("Keep playing", ui.close)], 700)
	else: start.call()
func to_home() -> void:
	if Store.s.beasts.is_empty(): await to_choose("stray"); return
	await go(func() -> void:
		mode = "care"; use("meadow"); home = Sanctuary.new(); add_child(home); home.open(place, cam, ui); home.died.connect(death); ui.sig = ""; ui.care(); ui.view("care"); Snd.mode = "home"; home.update(.016, true), "The Sanctuary", "Day %d" % Store.s.day)
	if not Store.s.seen.get("home") and home:
		Store.s.seen.home = true; var n: String = Store.cur().name
		ui.sheet(n + " is yours now", [ui.para("Five needs drain all day, every day. Keep them up and %s fights at full strength. Let food or water hit zero and health starts to fall. At zero health %s dies, and dead animals do not come back." % [n, n]), ui.para("Drag to look around, tap an animal to pet it, and use the bar below to look after it. Time moves while you are here, and jumps forward when you fight, forage or sleep. While the game is closed they get hungry, but they will wait for you.")], [ui.btn("Got it", ui.close, "hot")], 860)
func to_choose(kind: String) -> void:
	await go(func() -> void: mode = "choose"; use("meadow"); place.set_time(.36); choice = {"kind": kind}; ui.choosing(kind); ui.view("choose"); choose_species(Store.s.unlocked[0]), "The Sanctuary", "Someone is waiting at the gate" if kind == "stray" else "Meet the animals")
func choose_species(k: String) -> void:
	var s: Dictionary = Data.SPECIES[k]; choice.key = k; choice.coat = 0 if choice.kind == "starter" else randi() % Data.COATS[k].size(); _unshow(); exhibit(k, choice.coat, 0, 0, .5, "stand").play("roar", .8); Snd.voice(s.voice, .8, .5); var C := ui.choose; C.name.text = s.name; C.blurb.text = "%s Eats %s." % [s.blurb, ", ".join(s.likes)]
	for q in [["Toughness", s.stats.hp], ["Power", s.stats.atk], ["Speed", s.stats.spd]]: C[q[0]].value = clampf((q[1] - .6) / .7, 0, 1) * 100
	var used: Array = Store.s.beasts.map(func(b): return b.name); C.input.text = Store.NAMES.filter(func(n): return not n in used).pick_random(); var adopt: bool = choice.kind == "adopt"; C.go.text = "Adopt for %d" % s.price if adopt else "Take them home"; C.go.disabled = adopt and Store.s.coins < s.price
	for q in C.list:
		if C.list[q].disabled: continue
		for st in ["normal", "hover", "pressed"]: (C.list[q].get_theme_stylebox(st) as StyleBoxFlat).bg_color = UI.INK if q == k else Color("#1b483e")
		for fc in ["font_color", "font_hover_color", "font_pressed_color"]: C.list[q].add_theme_color_override(fc, UI.DEEPER if q == k else UI.INK)
func leave_choice() -> void:
	if choice.kind == "starter": Store.s = {}; to_title()
	else: to_home()
func confirm_choice() -> void:
	var s := Store.s; var k: String = choice.key; var sp: Dictionary = Data.SPECIES[k]
	if choice.kind == "adopt":
		if s.coins < sp.price: return
		s.coins -= sp.price
	if choice.kind == "stray": s.coins = maxi(s.coins, 30); for q in sp.likes: s["items"][q] = maxi(s["items"][q], 2)
	var nm: String = ui.choose.input.text.strip_edges(); var b := Store.make(k, nm if nm else Store.NAMES.pick_random(), choice.coat); if choice.kind != "starter" and s.circuit > 3: b.lv = maxi(1, int(s.circuit * .55))
	s.beasts.append(b); s.active = s.beasts.size() - 1; Store.save(); Snd.play("level"); to_home()

# ---------- Fights ----------
func start_fight(o: Dictionary) -> void:
	fight_opt = o; go(func() -> void:
		mode = "fight"; use(o.place); fight = Fight.new(); add_child(fight); fight.setup(o, place); fight.cam = cam; fight.lift = .42 if touch else 0.0; fight.hud = ui.hud; ui.hud.F = fight; ui.hud.clear(); fight.ended.connect(fight_end); ui.touch.pad = fight.f[0].pad; ui.touch.fighter = fight.f[0]; ui.view("hud"); Snd.mode = "fight"; fight.update(.017), "%s vs %s" % [o.a.name, o.b.name], Data.PLACES[o.place].name)
func circuit_fight(i: int) -> void:
	var b := Store.cur(); var o: Dictionary = Data.CIRCUIT[i]; var lv: int = o.lv; Store.save(); if not Store.s.seen.get("fight"): Store.s.seen.fight = true; teach = true
	start_fight({"circuit": i, "best": 3, "skill": o.skill, "cpu": [false, true], "place": o.place, "a": {"key": b.key, "coat": Data.COATS[b.key][b.coat], "name": b.name, "lv": b.lv, "st": b.st, "cond": Store.cond(b), "dirt": clampf(1.05 - b.need.clean / 85, 0, 1), "wound": clampf(.9 - b.hp / 80, 0, 1), "wind": b.bond >= 70}, "b": {"key": o.key, "coat": Data.COATS[o.key][o.coat], "name": o.name, "lv": lv, "boss": o.get("boss"), "size": 1.12 if o.get("boss") else 1.0, "st": {"pow": lv * .8, "grd": lv * .8, "spd": lv, "hrt": lv}}})
func versus(duo: bool) -> void:
	vs.duo = duo; var opts := func(k: String, L: Array) -> HFlowContainer:
		var h := UI.flow(); for q in L: h.add_child(ui.btn(q[1], func() -> void: vs[k] = q[0]; versus(duo), "on" if vs[k] == q[0] else ""))
		return h
	var sp := Data.SPECIES.keys().map(func(k): return [k, Data.SPECIES[k].name]); var P := ["redrock", "frost", "jungle", "caldera"].map(func(k): return [k, Data.PLACES[k].name])
	var parts := [UI.label("Player one" if duo else "You", 25, UI.INK, UI.bold), opts.call("a", sp), UI.label("Player two" if duo else "Rival", 25, UI.INK, UI.bold), opts.call("b", sp), UI.label("Arena", 25, UI.INK, UI.bold), opts.call("place", P)]
	if not duo: parts.append_array([UI.label("Rival skill", 25, UI.INK, UI.bold), opts.call("skill", [[.1, "Easy"], [.4, "Fair"], [.7, "Hard"], [1.0, "Brutal"]])])
	ui.sheet("Two players" if duo else "Quick fight", parts, [ui.btn("Fight", versus_go, "hot"), ui.btn("Back", ui.close)], 1010, false, ui.scroll_pos())
func versus_go() -> void:
	var same: bool = vs.a == vs.b; start_fight({"best": 3, "skill": vs.skill, "cpu": [false, not vs.duo], "place": vs.place, "a": {"key": vs.a, "coat": {}, "name": Data.SPECIES[vs.a].name, "lv": 5}, "b": {"key": vs.b, "coat": Data.COATS[vs.b][1 if same else 0], "name": Data.SPECIES[vs.b].name + (" II" if same else ""), "lv": 5}})
func forfeit() -> void:
	if fight_opt.has("circuit"): fight_end(1, true)
	else: to_title()
func _res(L: Array) -> HBoxContainer:
	var h := UI.row(10); for q in L: var p := PanelContainer.new(); p.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p.add_theme_stylebox_override("panel", UI.box(UI.DEEPER, 0, 18, 10)); var v := UI.col(0); p.add_child(v); v.add_child(UI.label(str(q[0]), 36, UI.INK, UI.display)); v.add_child(UI.label(q[1], 21, UI.DIM)); h.add_child(p)
	return h
func fight_end(side: int, gave_up := false) -> void:
	paused = true; ui.touch.reset()
	if not fight_opt.has("circuit"): return ui.sheet(fight.f[side].name + " wins", [_res([[fight.round_n, "rounds"], [fight.stats.combo, "best combo"], [fight.stats.parries, "parries"]])], [ui.btn("Rematch", versus_go, "hot"), ui.btn("Title screen", to_title)], 820, true)
	var s := Store.s; var b := Store.cur(); var i: int = fight_opt.circuit; var c: Dictionary = Data.CIRCUIT[i]; var n: Dictionary = b.need; var win := side == 0; var first: bool = win and i == s.circuit; var left := fight.f[0].hp / fight.f[0].vmax; var pay := Store.pay(i) if win else 0 if gave_up else 8 + i * 2; var xp := 34 + i * 12 if win else 12 + i * 3; var hurt := (1 - left) * 20 if win else 28.0; var L := []
	if first: s.circuit += 1
	s.coins += pay; var up := Store.add_xp(b, xp); b["wins" if win else "losses"] += 1; for q in [["food", 14], ["water", 24], ["rest", 24], ["clean", 26]]: Store.bump(n, q[0], -q[1])
	Store.bump(n, "joy", 12 if win else -10); Store.bump(b, "bond", 5 if win else 1); b.hp = maxf(4, b.hp - hurt) if win else b.hp - hurt
	if b.hp <= 0: return death(b, "wounds from the ring")
	late = Store.advance(.1); L.append(_res([[pay, "coins"], [xp, "experience"], [roundi(hurt), "health lost"], [fight.stats.combo, "best combo"]]))
	if first and i == 11: L.append(ui.para("You have won the whole circuit. Nobody at the Caldera has seen that before. %s would like dinner." % b.name, UI.GOLD))
	if first and c.get("unlock") and not c.unlock in s.unlocked: s.unlocked.append(c.unlock); L.append(ui.para("%ss can now be adopted from the stable." % Data.SPECIES[c.unlock].name, UI.GOLD))
	if up: L.append(ui.para("%s reached level %d. Training limits went up." % [b.name, b.lv], UI.GOLD))
	L.append(ui.para("%s is %s. %s" % [b.name, "parched" if n.water < 25 else "worn out" if n.rest < 25 else "thirsty, tired and muddy", "Those wounds need medicine." if b.hp < 40 else "Some water and a brush would help."])); Store.save(); Snd.play("level" if win else "sad"); ui.sheet(b.name + (" wins" if win else " was beaten"), L, [ui.btn("Back to the sanctuary", leave_results, "hot")], 900, true)
func leave_results() -> void:
	var q := late; late = []
	if q.size(): death(q[0][0], q[0][1])
	else: to_home()
func death(b: Dictionary, cause: String) -> void:
	var f := Store.bury(b, cause); if f.is_empty(): return to_home()
	paused = true; grey = 1; UI.clear(ui.toasts); Snd.play("sad"); Store.buzz(400); var alone: bool = Store.s.beasts.is_empty(); var L := [ui.para("Cause: %s. %s was with you for %s, reached level %d and won %s. There is a stone by the fire now." % [cause, b.name, UI.plural(f.days, "day"), b.lv, UI.plural(b.wins, "fight")])]
	if alone: L.append(ui.para("The sanctuary is empty. By evening, a stray has turned up at the gate."))
	ui.sheet(b.name + " has died", L, [ui.btn("Open the gate" if alone else "Go on", to_home, "hot")], 800, true)

# ---------- Input ----------
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and not e.echo: _key(e)
	elif e is InputEventJoypadButton: _joy(e)
	elif busy or ui.sheet_: down = false
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: down = true; moved = 0
		elif down: down = false; if moved < 16 and home and mode == "care": home.tap(e.position)
	elif e is InputEventMouseMotion and down:
		moved += e.relative.length()
		if home and mode == "care": home.drag(e.relative, e.position)
		elif mode == "choose" and show_.size(): show_[0].rotation.y += e.relative.x * .008
func _key(e: InputEventKey) -> void:
	var c := e.physical_keycode if e.physical_keycode else e.keycode
	if e.pressed and c == KEY_ESCAPE: return back()
	if mode == "fight" and fight and not ui.sheet_:
		var duo: bool = not fight.cpu[1]
		if KEYS.has(c): fight.f[0].pad.feed(KEYS[c], e.pressed)
		elif ARROWS.has(c): fight.f[1 if duo else 0].pad.feed(ARROWS[c], e.pressed)
		elif duo and KEYS2.has(c): fight.f[1].pad.feed(KEYS2[c], e.pressed)
	elif e.pressed and home and home.mode.get("m") == "train" and c in [KEY_SPACE, KEY_J, KEY_ENTER]: home.strike()
func _pad(device: int) -> Fighter.Pad:
	if fight == null or mode != "fight" or ui.sheet_: return null
	if fight.cpu[1]: return fight.f[0].pad
	var n := Input.get_connected_joypads(); return fight.f[1 if n.size() == 1 else mini(n.find(device), 1)].pad
func _joy(e: InputEventJoypadButton) -> void:
	if e.pressed and e.button_index == JOY_BUTTON_START: return back()
	var p := _pad(e.device); if p and JOY.has(e.button_index): p.feed(JOY[e.button_index], e.pressed)
var axes := {}
func _joy_axes() -> void:
	for d in Input.get_connected_joypads():
		var p := _pad(d); if p == null: continue
		var x := Input.get_joy_axis(d, JOY_AXIS_LEFT_X); var y := Input.get_joy_axis(d, JOY_AXIS_LEFT_Y)
		for q in [["l", x < -.45], ["r", x > .45], ["u", y < -.6], ["d", y > .6], ["dash", Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) > .5], ["ult", Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > .5]]:
			var k := "%d%s" % [d, q[0]]; if axes.get(k, false) != q[1]: axes[k] = q[1]; p.feed(q[0], q[1])

func _process(raw: float) -> void:
	var dt := minf(raw, .05); if place == null: return
	_watch_fps(raw); _joy_axes(); place.env.adjustment_saturation = lerpf(place.env.adjustment_saturation, .12 if grey else place.c.sat * .94, 1 - exp(-3 * dt)); var dark := 0.0; var flash := 0.0
	match mode:
		"title":
			cam_t += dt; var a := sin(cam_t * .11) * .2 - .08; for b in show_: b.update(dt); if b.clip.is_empty() and randf() < dt * .1: b.play("roar", .75); Snd.voice(b.sp_.voice, .9, .25)
			cam.look_at_from_position(Vector3(.9 + sin(a) * 6.9, 1.0, cos(a) * 6.9), Vector3(.9, 1.15, 0))
		"choose":
			for b in show_: b.update(dt)
			cam.look_at_from_position(Vector3(-1.1, 1.35, 6.2), Vector3(-1.1, .62, 0))
		"care": if home and not busy: home.update(dt, paused or ui.sheet_ != null); ui.care()
		"fight":
			if fight and not paused and not busy:
				fight.update(dt); dark = fight.dark; flash = fight.fx.flash
				if teach and fight.phase == "fight": teach = false; paused = true; ui.sheet("First bout", [ui.para(help())], [ui.btn("Fight", ui.close, "hot")], 900)
	ui.screen(dark, flash)
