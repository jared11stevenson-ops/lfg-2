class_name WaysideUi
extends RefCounted
## v1.0.2 depth: the wayside encounter card (core/wayside.gd rules) and the little scene each one is staged with.
## Built in main's standard panel (pause, close, Esc behave as everywhere). Phone first: 2340x1080, every choice a
## full-width button >= 120 px tall with its trade-off spelled out underneath, body text >= 30 px.

const W := 1900.0

static func _wrap(l: Label, w: float = W) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	return l

## The encounter: scene text, then the choices. Picking one shows what came of it (and its effects) in place.
static func open(main, spot) -> void:
	var id := str(spot.data.get("id", ""))
	var e := Wayside.enc(id)
	if e.is_empty(): return
	var v: VBoxContainer = main._open_panel(str(e.get("title", "")), Vector2(1110, 300))
	var body = VBoxContainer.new(); body.add_theme_constant_override("separation", 18); v.add_child(body)
	var tx = _wrap(UiTheme.label(str(e.get("text", "")), 34, Color(0.9, 0.84, 0.72)))
	tx.add_theme_font_override("font", UiTheme.serif())
	body.add_child(tx)
	var gap = Control.new(); gap.custom_minimum_size = Vector2(0, 6); body.add_child(gap)
	var chs: Array = e.get("choices", [])
	for i in chs.size():
		var ch: Dictionary = chs[i]
		var need := Wayside.need_text(ch)
		var b := _choice_button(str(ch.get("label", "")), str(ch.get("hint", "")), need)
		var ci = i
		b.pressed.connect(func():
			Sfx.play("click")
			if Wayside.need_text(ch) != "": return
			var res := Wayside.choose(id, ci, spot.global_position)
			if res.is_empty(): return
			spot.resolved(bool(res.get("fight", false)))
			Sfx.play("paper", -4)
			_result(main, body, res))
		b.disabled = need != ""
		body.add_child(b)

static func _choice_button(label: String, hint: String, need: String) -> Button:
	var b = Button.new()
	b.custom_minimum_size = Vector2(W, 128)
	var n = UiTheme.pill_box(Color(0.12, 0.09, 0.07, 0.95), UiTheme.GOLD_DIM, 18, 30, 12)
	var h = n.duplicate(); h.bg_color = Color(0.26, 0.17, 0.08, 1.0); h.border_color = UiTheme.GOLD
	var dsb = n.duplicate(); dsb.bg_color = Color(0.06, 0.05, 0.05, 0.9); dsb.border_color = Color(UiTheme.ASH, 0.5)
	for s in ["normal", "focus"]: b.add_theme_stylebox_override(s, n)
	b.add_theme_stylebox_override("hover", h); b.add_theme_stylebox_override("pressed", h); b.add_theme_stylebox_override("disabled", dsb)
	b.draw.connect(func():
		var dis: bool = b.disabled
		Widgets.text(b, Vector2(34, 54), label, 38, UiTheme.BONE_DIM if dis else Color(1, 0.9, 0.66), HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.serif(), 0)
		var sub := (need + "  ·  " + hint) if need != "" else hint
		Widgets.text(b, Vector2(34, 102), sub, 27, Color(UiTheme.BLOOD.lightened(0.35), 0.9) if dis else UiTheme.BONE_DIM, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 60, null, 0))
	return b

static func _result(main, body: VBoxContainer, res: Dictionary) -> void:
	main._clear(body)
	var tx = _wrap(UiTheme.label(str(res.get("text", "")), 34, Color(0.92, 0.86, 0.74)))
	tx.add_theme_font_override("font", UiTheme.serif())
	body.add_child(tx)
	body.add_child(main._sep())
	for ln in res.get("lines", []):
		var l = _wrap(UiTheme.label("•  " + str(ln[0]), 30, ln[1]))
		body.add_child(l)
	var cont = QuestLog._button("Continue" if not res.get("fight", false) else "Ready yourself", main._close_panel, true, 520)
	cont.size_flags_horizontal = Control.SIZE_SHRINK_END
	body.add_child(cont)
	main._shrink_panel()

## A visitor at the refuge: who came, what they said, what they left or took.
static func visit(main, id: String, res: Dictionary) -> void:
	var vd := Wayside.visit_def(id)
	var v: VBoxContainer = main._open_panel("A visitor: " + str(vd.get("who", "someone")), Vector2(1110, 300))
	var col := Color.html(str(vd.get("color", "#c9a45a"))).lerp(UiTheme.BONE, 0.4)
	for t in vd.get("lines", []):
		var l = _wrap(UiTheme.label("\"%s\"" % t, 34, col))
		l.add_theme_font_override("font", UiTheme.serif())
		v.add_child(l)
	v.add_child(main._sep())
	for ln in res.get("lines", []):
		v.add_child(_wrap(UiTheme.label("•  " + str(ln[0]), 30, ln[1])))
	var cont = QuestLog._button("Continue", main._close_panel, true, 420)
	cont.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(cont)
	Sfx.play("bell", -10)

# ------------------------------------------------------------------ staging (props + one figure)
static func _npc(id: String, stoop: float = 0.0) -> Dictionary:
	var d := Town.npc_def(id)
	if stoop > 0.0: d["stoop"] = stoop
	return d

static func _fig(root: Node3D, def: Dictionary, pos: Vector3, yaw: float) -> Node3D:
	var rig: Rig = Models.build(def)
	root.add_child(rig)
	rig.position = pos; rig.rotation.y = yaw
	return rig

static func _p(root: Node3D, name: String, pos: Vector3, yaw: float = 0.0, s: float = 1.0, shadow: bool = true) -> MeshInstance3D:
	return Props.add(root, name, pos, yaw, s, shadow)

static func _glow(root: Node3D, pos: Vector3, col: Color, r: float = 0.08) -> void:
	Models.part(root, "sphere", Vector3(r, r * 1.6, r), pos, col, {"emit": 3.0, "noshadow": true})

## Build the scene for an encounter under `root` (the spot's origin is the middle). Returns the figure (or null).
static func build_scene(root: Node3D, scene: String) -> Node3D:
	var fig: Node3D = null
	match scene:
		"fire":
			_p(root, "campfire", Vector3.ZERO, 0.4, 0.8)
			_p(root, "flame", Vector3(0, 0.05, 0), 0.0, 0.7, false)
			fig = _fig(root, _npc("traveller", 0.45), Vector3(1.7, 0, 0.5), deg_to_rad(-105))
		"gallows":
			_p(root, "ws_gallows", Vector3(0, 0, -0.6))
			fig = _fig(root, _npc("traveller"), Vector3(0.55, 1.2, -0.6), 0.25)   # hanging under the noose, the trap open
			if fig.get("parts") and fig.parts.get("head") is Node3D: fig.parts.head.rotation.z = 0.5
			fig.rotation.z = 0.04
			_p(root, "bones", Vector3(-1.4, 0, 0.6), 1.0, 0.8, false)
		"blood_shrine":
			_p(root, "ws_bowl", Vector3.ZERO)
			_p(root, "candles", Vector3(1.0, 0, 0.6), 0.3, 0.7, false)
			_p(root, "candles", Vector3(-1.0, 0, 0.5), 2.0, 0.6, false)
		"wagon":
			_p(root, "ws_wagon", Vector3.ZERO, 0.5)
		"well":
			_p(root, "well", Vector3.ZERO, 0.3)
			_p(root, "bones", Vector3(1.6, 0, 1.0), 2.2, 0.6, false)
		"stall":
			_p(root, "ws_stall", Vector3(0, 0, -0.5))
			fig = _fig(root, _npc("schoolmistress"), Vector3(0, 0, -1.4), 0.0)
		"ledger":
			_p(root, "ws_desk", Vector3(0, 0, -0.3))
			fig = _fig(root, _npc("treecounter", 0.25), Vector3(0, 0, -1.15), 0.0)
		"crossroads":
			_p(root, "ws_signpost", Vector3(-1.2, 0, -0.8), 0.3)
			fig = _fig(root, _npc("widow"), Vector3(0.6, 0, -0.4), 0.3)
		"salt_circle":
			_p(root, "ws_salt_ring", Vector3.ZERO, 0.0, 1.0, false)
			var pd: Dictionary = Data.creatures.get("pilgrim", {}).get("model", {"rig": "humanoid"}).duplicate()
			pd["stoop"] = 0.55
			fig = _fig(root, pd, Vector3(0, 0, 0), PI)
		"grave":
			_p(root, "ws_grave", Vector3(0, 0, -0.4))
		"ford":
			Models.part(root, "cyl", Vector3(5.5, 0.02, 4.0), Vector3(0, 0.03, 0), Color(0.02, 0.025, 0.03), {"noshadow": true, "rough": 0.08})
			_p(root, "ws_bell", Vector3(0.4, 0, -0.3), 0.6)
			for i in 4: _p(root, "reeds", Vector3(cos(i * 1.7) * 2.6, 0, sin(i * 1.7) * 2.1), i * 1.3, 0.9, false)
		"scarecrow":
			_p(root, "ws_scarecrow", Vector3(0, 0, -0.5), 0.2)
			_p(root, "grass_dry", Vector3(1.2, 0, 0.3), 0.0, 1.2, false)
			_p(root, "grass_dry", Vector3(-1.0, 0, -1.1), 1.0, 1.1, false)
		"pilgrims":
			var pm: Dictionary = Data.creatures.get("pilgrim", {}).get("model", {"rig": "humanoid"})
			fig = _fig(root, pm, Vector3(-0.9, 0, -0.6), PI * 0.5)
			var f2 = _fig(root, pm, Vector3(0.4, 0, -0.75), PI * 0.5)
			fig.set_meta("pair", f2)
			_p(root, "ws_marker", Vector3(1.6, 0, -0.9), 0.4)   # v1.0.3 motion
		"chandler":
			fig = _fig(root, _npc("innkeeper"), Vector3(0, 0, -0.6), 0.0)
			for i in 5: _glow(fig, Vector3(-0.28 + i * 0.14, 1.1, 0.32), Color(1.0, [0.7, 0.5, 0.85, 0.6, 0.75][i], [0.35, 0.9, 0.4, 0.3, 1.0][i]), 0.035)
			_p(root, "candles", Vector3(1.0, 0, 0.3), 0.0, 0.6, false)
			_p(root, "ws_marker", Vector3(-1.4, 0, -0.5), -0.3)   # v1.0.3 motion
		"dogs":
			var wd: Dictionary = Data.creatures.get("dire_wolf", {}).get("model", {"rig": "quad"}).duplicate()
			wd["scale"] = 0.8
			fig = _fig(root, wd, Vector3(-0.8, 0, -0.6), 0.4)
			var d2 = _fig(root, wd, Vector3(0.9, 0, -0.5), -0.4)
			_p(root, "ws_marker", Vector3(0.0, 0, -1.5), 0.2)   # v1.0.3 motion
			fig.set_meta("pair", d2)
			for q in [fig, d2]: Models.part(q, "sphere", Vector3(0.12, 0.13, 0.12), Vector3(0, 0.62, 0.55), Color(0.55, 0.42, 0.2), {"metal": 0.6, "rough": 0.4})
		"sack":
			_p(root, "ws_sack", Vector3.ZERO, 0.8)
			_p(root, "debris", Vector3(1.3, 0, -0.6), 0.2, 0.6, false)
		"booth":
			_p(root, "ws_booth", Vector3(0, 0, -0.5))
		"cairn":
			_p(root, "ws_cairn", Vector3(0, 0, -0.4))
		"tracks":
			for i in 12:
				var z := -5.0 + i * 0.75
				var x := 0.18 * (1 if i % 2 == 0 else -1)
				Models.part(root, "box", Vector3(0.13, 0.02, 0.28), Vector3(x, 0.02, z), Color(0.05, 0.045, 0.04), {"noshadow": true, "rough": 0.2})
			_p(root, "dead_log", Vector3(1.6, 0, 1.2), 0.9, 0.8)
	return fig
