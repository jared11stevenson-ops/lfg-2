extends Control
## Expedition flow: zone select -> track -> approach cards -> tether -> intake. Thin; rules in ExpeditionRun.

var _run: ExpeditionRun
var _root: VBoxContainer
var _assist: bool = false


func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m: Vector4 = UiKit.safe_margins(DisplayServer.window_get_size(), DisplayServer.get_display_safe_area())
	margin.add_theme_constant_override("margin_left", 30 + int(m.x))
	margin.add_theme_constant_override("margin_top", 40 + int(m.y))
	margin.add_theme_constant_override("margin_right", 30 + int(m.z))
	margin.add_theme_constant_override("margin_bottom", 40 + int(m.w))
	add_child(margin)
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 18)
	margin.add_child(_root)
	_show_zones()


func _reset(title: String) -> void:
	UiKit.clear(_root)
	_root.add_child(UiKit.label(title, 40))


func _show_zones() -> void:
	_reset(tr("UI_EXPEDITION"))
	var st: CampaignState = GameState.state
	_root.add_child(UiKit.label("Marks %d   Hands ready %d" % [st.marks, _hands_ready(st)], 28, UiKit.ASH))
	var assist := CheckButton.new()
	assist.text = "Assist mode"
	assist.custom_minimum_size = Vector2(0, UiKit.MIN_TAP)
	assist.button_pressed = _assist
	assist.toggled.connect(func(on: bool) -> void: _assist = on)
	_root.add_child(assist)
	for zid: String in ContentDB.registry.ids("zone"):
		var zone: Dictionary = ContentDB.registry.get_entry("zone", zid)
		var unlocked: bool = ExpeditionRun.zone_unlocked(st, zone)
		var label_text: String = "%s  (danger %d, %d marks)" % [tr(str(zone["name_key"])), int(zone["danger"]), int(zone["cost"])]
		if not unlocked:
			label_text += "  [%s: wk %d, favor %d]" % [tr("UI_ZONE_LOCKED"), int(zone["unlock_week"]), int(zone["unlock_favor"])]
		var b: Button = UiKit.button(label_text, func() -> void: _begin(zid))
		b.disabled = not unlocked
		_root.add_child(b)
	_root.add_child(UiKit.button(tr("UI_BACK"), func() -> void: SceneRouter.go_back()))


func _hands_ready(st: CampaignState) -> int:
	return ExpeditionRun.new(ContentDB.registry, st).ready_hands().size()


func _begin(zone_id: String) -> void:
	_run = ExpeditionRun.new(ContentDB.registry, GameState.state)
	var res: Dictionary = _run.start(zone_id)
	if not bool(res["ok"]):
		_reset("Cannot start: %s" % str(res["error"]))
		_root.add_child(UiKit.button(tr("UI_BACK"), _show_zones))
		return
	_reset("Track")
	_root.add_child(UiKit.label("Follow the trail. (Prototype: choose your pace.)", 30, UiKit.ASH))
	_root.add_child(UiKit.button("Careful pace (steady)", func() -> void: _track(0.9)))
	_root.add_child(UiKit.button("Hurried pace (risky)", func() -> void: _track(0.5)))
	_root.add_child(UiKit.button(tr("CHOICE_WITHDRAW"), _withdraw))


func _track(accuracy: float) -> void:
	_run.finish_track(accuracy)
	_show_card()


func _show_card() -> void:
	if _run.stage == ExpeditionRun.Stage.CAPTURE:
		_show_capture_gate()
		return
	var card: Dictionary = _run.current_card()
	_reset("Approach   Dread %d   Lead %d" % [_run.dread, _run.lead])
	_root.add_child(UiKit.label(tr(str(card["text_key"])), 32))
	for ch: Variant in card["choices"]:
		var choice: Dictionary = ch
		var cid: String = str(choice["id"])
		var tags: String = "  (+%d lead, %+d dread)" % [int(choice["lead"]), int(choice["dread"])]
		_root.add_child(UiKit.button(tr(str(choice["label_key"])) + tags, func() -> void:
			_run.choose(cid)
			_show_card()))
	_root.add_child(UiKit.button(tr("CHOICE_WITHDRAW"), _withdraw))


func _show_capture_gate() -> void:
	_reset("Capture   Dread %d" % _run.dread)
	if _run.ambush_warned and not _run.pushed_on:
		_root.add_child(UiKit.label(tr("UI_AMBUSH_WARNING"), 32, Color("#d4544a")))
		_root.add_child(UiKit.button(tr("UI_PUSH_ON"), func() -> void:
			_run.push_on()
			_start_tether()))
		_root.add_child(UiKit.button(tr("CHOICE_WITHDRAW"), _withdraw))
	else:
		_start_tether()


func _start_tether() -> void:
	_reset("Hold to tighten. Release to give slack. Keep the needle in the pale arc.")
	var tv := TetherView.new()
	tv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.add_child(tv)
	tv.finished.connect(_on_tether_done)
	tv.start(GameState.state.rng.stream("expedition"), _run.danger(), _assist)


func _on_tether_done(score_value: int) -> void:
	var out: Dictionary = _run.resolve_capture(score_value)
	SaveService.save_now("expedition")
	_reset(_outcome_title(str(out["outcome"])))
	var c: CreatureData = out["creature"]
	if c != null:
		var sp: Dictionary = ContentDB.registry.get_entry("creature", c.species_id)
		_root.add_child(UiKit.label("%s (age %d wk)  Temper %d  Wounds %d" % [tr(str(sp["name_key"])), c.age_weeks, c.temper, c.wounds], 32))
		_root.add_child(UiKit.label("Unassigned: move it into a pen from the kennel.", 26, UiKit.ASH))
	var loot: Dictionary = out["loot"]
	_root.add_child(UiKit.label("Loot: %d bones, %d marks, %d vials" % [loot["bones"], loot["marks"], loot["vials"]], 28))
	for inj: Variant in out["injuries"]:
		var d: Dictionary = inj
		var key: String = "UI_HAND_LOST" if d["status"] == "lost" else "UI_HAND_HURT"
		_root.add_child(UiKit.label(tr(key) % str(d["name"]), 28, Color("#d4544a")))
	_root.add_child(UiKit.button(tr("UI_BACK"), func() -> void: SceneRouter.go_back()))


func _outcome_title(outcome: String) -> String:
	match outcome:
		"clean":
			return tr("UI_CAPTURE_CLEAN")
		"rough":
			return tr("UI_CAPTURE_ROUGH")
	return tr("UI_CAPTURE_ESCAPE")


func _withdraw() -> void:
	var res: Dictionary = _run.withdraw()
	_reset("Withdrawn")
	_root.add_child(UiKit.label("Refunded %d marks. Nobody was hurt." % int(res.get("refund", 0)), 30))
	_root.add_child(UiKit.button(tr("UI_BACK"), func() -> void: SceneRouter.go_back()))
