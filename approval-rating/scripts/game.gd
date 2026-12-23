extends Node
## Global state: settings, save data, approval rating, upgrades, input map, time control.
signal approval_changed(v: float)
signal said(who: String, text: String, dur: float)
signal toast(text: String)
const SAVE := "user://save.json"
const UPGRADES := {
	"plates": ["CERAMIC PLATES", "+40 maximum health.", 2], "hands": ["STEADY HANDS", "Reload 40% faster. 30% less spread.", 1], "bore": ["FORGED PAPERWORK", "All weapons deal 20% more damage.", 2],
	"focus": ["BLACK COFFEE", "Focus lasts 60% longer.", 1], "feedback": ["LOUDER FEEDBACK", "Carry 5 Feedback charges, with a wider blast.", 2], "quiet": ["SENSIBLE SHOES", "Enemies notice you 40% slower.", 1]}
const MISSIONS := [
	{"id": 0, "title": "ACT OF GOD", "sub": "LARKIN STREET  /  11:47 PM", "blurb": "112 people died on Larkin Street. Your signature is on the form that calls it weather. Go back. Take over the billboards. Find out what BALLAST was really doing there."},
	{"id": 1, "title": "QUALITY CONTROL", "sub": "HALCYON TALENT DEVELOPMENT  /  SUBLEVEL 6", "blurb": "Halcyon doesn't discover heroes. It manufactures them and shreds the drafts. Get into the lab, pull the trial records, and get past its favourite success story: GLASSWING."},
	{"id": 2, "title": "PRIME TIME", "sub": "HALCYON TOWER, ROOF  /  LIVE IN 5", "blurb": "Forty million people are watching the anniversary special. MARQUEE is only as strong as their applause. Take the stage. Read them the numbers."}]
var data := {"unlocked": 0, "evidence": [], "upgrades": [], "approval": 97.0, "best": {}, "seen_intro": false, "points": 0}
var cfg := {"quality": 2, "sens": 1.0, "master": .8, "music": .7, "invert": false, "difficulty": 1, "fullscreen": false, "shake": true, "subs": true}
var approval := 97.0; var player: Node3D; var level: Node3D; var hud: Control; var cam: Camera3D
var trauma := 0.0; var _stop := 0.0; var focus_on := false; var bot := false; var volatile := false; var mission_evidence: Array = []; var stats := {}
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; _inputs(); load_all()
func _inputs() -> void:
	var K := {"fwd": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "sprint": [KEY_SHIFT], "dodge": [KEY_SPACE], "crouch": [KEY_C, KEY_CTRL], "use": [KEY_E], "melee": [KEY_F], "reload": [KEY_R], "grenade": [KEY_Q, KEY_G], "focus": [KEY_V, KEY_X], "w1": [KEY_1], "w2": [KEY_2], "w3": [KEY_3], "pause": [KEY_ESCAPE, KEY_P]}
	var M := {"fire": MOUSE_BUTTON_LEFT, "aim": MOUSE_BUTTON_RIGHT, "wnext": MOUSE_BUTTON_WHEEL_DOWN, "wprev": MOUSE_BUTTON_WHEEL_UP, "focus": MOUSE_BUTTON_MIDDLE}
	var J := {"dodge": JOY_BUTTON_B, "crouch": JOY_BUTTON_RIGHT_STICK, "use": JOY_BUTTON_A, "melee": JOY_BUTTON_Y, "reload": JOY_BUTTON_X, "grenade": JOY_BUTTON_LEFT_SHOULDER, "focus": JOY_BUTTON_RIGHT_SHOULDER, "sprint": JOY_BUTTON_LEFT_STICK, "wnext": JOY_BUTTON_DPAD_RIGHT, "wprev": JOY_BUTTON_DPAD_LEFT, "pause": JOY_BUTTON_START}
	var X := {"fire": [JOY_AXIS_TRIGGER_RIGHT, 1], "aim": [JOY_AXIS_TRIGGER_LEFT, 1], "fwd": [JOY_AXIS_LEFT_Y, -1], "back": [JOY_AXIS_LEFT_Y, 1], "left": [JOY_AXIS_LEFT_X, -1], "right": [JOY_AXIS_LEFT_X, 1], "lookl": [JOY_AXIS_RIGHT_X, -1], "lookr": [JOY_AXIS_RIGHT_X, 1], "looku": [JOY_AXIS_RIGHT_Y, -1], "lookd": [JOY_AXIS_RIGHT_Y, 1]}
	for d in [K, M, J, X]:
		for a in d: if not InputMap.has_action(a): InputMap.add_action(a, .2)
	for a in K: for k in K[a]: var e := InputEventKey.new(); e.physical_keycode = k; InputMap.action_add_event(a, e)
	for a in M: var e := InputEventMouseButton.new(); e.button_index = M[a]; InputMap.action_add_event(a, e)
	for a in J: var e := InputEventJoypadButton.new(); e.button_index = J[a]; InputMap.action_add_event(a, e)
	for a in X: var e := InputEventJoypadMotion.new(); e.axis = X[a][0]; e.axis_value = X[a][1]; InputMap.action_add_event(a, e)
func load_all() -> void:
	if not FileAccess.file_exists(SAVE): return
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if j is Dictionary:
		for k in data: if j.get("data", {}).has(k): data[k] = j.data[k]
		for k in cfg: if j.get("cfg", {}).has(k): cfg[k] = j.cfg[k]
func save_all() -> void:
	if volatile: return
	var f := FileAccess.open(SAVE, FileAccess.WRITE); if f: f.store_string(JSON.stringify({"data": data, "cfg": cfg}))
func new_game() -> void: data = {"unlocked": 0, "evidence": [], "upgrades": [], "approval": 97.0, "best": {}, "seen_intro": false, "points": 0}; save_all()
func has(u: String) -> bool: return u in data.upgrades
func set_approval(v: float) -> void: approval = clampf(v, 1, 99); approval_changed.emit(approval)
func say(who: String, text: String, dur := 0.0) -> void: said.emit(who, text, dur if dur > 0 else 1.6 + text.length() * .052)
func shake(a: float) -> void: if cfg.shake: trauma = minf(1.0, trauma + a)
func hitstop(s: float) -> void: if not bot: _stop = maxf(_stop, s)
func diff(a: float, b: float, c: float) -> float: return [a, b, c][int(cfg.difficulty)]
var _last := 0
func _process(_d: float) -> void:
	var now := Time.get_ticks_usec(); var rd := minf((now - _last) / 1e6, .1); _last = now
	trauma = maxf(0, trauma - rd * 1.5); _stop -= rd
	if get_tree().paused: return
	var tgt := .04 if _stop > 0 else (.32 if focus_on else 1.0)
	if not bot: Engine.time_scale = tgt if _stop > 0 else lerpf(Engine.time_scale, tgt, 1 - exp(-rd * 12))
func apply_settings() -> void:
	Audio.levels(); if DisplayServer.get_name() == "headless": return
	var v := get_viewport(); var q := int(cfg.quality)
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q < 2 else Viewport.SCALING_3D_MODE_BILINEAR; v.scaling_3d_scale = [.6, .77, 1.0, 1.0][q]; v.msaa_3d = Viewport.MSAA_2X if q == 3 else Viewport.MSAA_DISABLED
	if not volatile: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if cfg.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	if level and level.get("env"): tune(level.env)
func tune(e: Environment) -> void:
	var q := int(cfg.quality); e.ssr_enabled = q >= 1; e.ssao_enabled = q >= 1; e.volumetric_fog_enabled = q >= 1; e.ssil_enabled = q == 3; e.sdfgi_enabled = q == 3
	e.fog_enabled = q == 0
