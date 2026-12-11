extends Control
## Kennel screen. Thin view over EnclosureSim; every action is a sim method call + refresh.

const RATIONS: Array[String] = ["ration.fasting", "ration.lean", "ration.standard", "ration.rich", "ration.marrow_broth"]

var _sim: EnclosureSim
var _selected_id: String = ""
var _root: VBoxContainer
var _log_label: Label


func _ready() -> void:
	_sim = EnclosureSim.new(ContentDB.registry)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m: Vector4 = UiKit.safe_margins(DisplayServer.window_get_size(), DisplayServer.get_display_safe_area())
	margin.add_theme_constant_override("margin_left", 30 + int(m.x))
	margin.add_theme_constant_override("margin_top", 40 + int(m.y))
	margin.add_theme_constant_override("margin_right", 30 + int(m.z))
	margin.add_theme_constant_override("margin_bottom", 40 + int(m.w))
	scroll.add_child(margin)
	_root = VBoxContainer.new()
	_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root.add_theme_constant_override("separation", 18)
	margin.add_child(_root)
	refresh()


func refresh() -> void:
	UiKit.clear(_root)
	var st: CampaignState = GameState.state
	var top := HBoxContainer.new()
	top.add_child(UiKit.button(tr("UI_BACK"), func() -> void: SceneRouter.go_back(), 200))
	var title: Label = UiKit.label("Week %d   Marks %d" % [st.week, st.marks], 34)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title)
	_root.add_child(top)
	_root.add_child(UiKit.label(tr("UI_ACTIONS_LEFT") % st.actions_left, 30, UiKit.ASH))
	for pen: PenData in st.pens:
		_root.add_child(_pen_panel(st, pen))
	if _selected_id != "":
		var c: CreatureData = st.find_creature(_selected_id)
		if c != null and c.alive:
			_root.add_child(_creature_card(st, c))
	_root.add_child(UiKit.button(tr("UI_ADVANCE_WEEK"), _on_advance))
	_log_label = UiKit.label("", 28, UiKit.ASH)
	_root.add_child(_log_label)


func _pen_panel(st: CampaignState, pen: PenData) -> Control:
	var p: PanelContainer = UiKit.panel()
	var v := VBoxContainer.new()
	p.add_child(v)
	var occ: float = _sim.occupancy(st, pen)
	v.add_child(UiKit.label("%s %s   %s %d   Occ %d%%" % [tr("UI_PEN"), pen.id.right(1).to_upper(), tr("UI_MARROW"), int(pen.marrow), int(occ * 100.0)], 32))
	if pen.signs:
		v.add_child(UiKit.label("! " + tr("UI_BREACH_SIGNS"), 28, Color("#d4544a")))
	if st.pending_breaches.has(pen.id):
		v.add_child(UiKit.label("BREACH", 34, Color("#d4544a")))
		var row := HBoxContainer.new()
		row.add_child(UiKit.button("Seal", func() -> void: _breach(pen.id, "seal"), 200))
		row.add_child(UiKit.button("Drive", func() -> void: _breach(pen.id, "drive"), 200))
		row.add_child(UiKit.button("Let them fight (may kill)", func() -> void: _breach(pen.id, "fight")))
		v.add_child(row)
	var rrow := HFlowContainer.new()
	for rid: String in pen.resident_ids:
		var c: CreatureData = st.find_creature(rid)
		var cid: String = rid
		var label_text: String = tr(str(ContentDB.registry.get_entry("creature", c.species_id)["name_key"]))
		if c.weeks_remaining(_sim.mutation_lifespan_pct(c)) <= EnclosureSim.FINAL_WEEKS:
			label_text += " [%s]" % tr("UI_FINAL_WEEKS")
		rrow.add_child(UiKit.button(label_text, func() -> void: _select(cid)))
	v.add_child(rrow)
	var prow := HBoxContainer.new()
	prow.add_child(UiKit.button(tr("UI_CLEAN"), func() -> void: _act(_sim.clean(st, pen.id)), 200))
	prow.add_child(UiKit.button(tr("UI_REINFORCE"), func() -> void: _act(_sim.reinforce(st, pen.id)), 240))
	v.add_child(prow)
	return p


func _creature_card(st: CampaignState, c: CreatureData) -> Control:
	var p: PanelContainer = UiKit.panel()
	var v := VBoxContainer.new()
	p.add_child(v)
	var sp: Dictionary = ContentDB.registry.get_entry("creature", c.species_id)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	head.add_child(UiKit.portrait(str(sp["art_id"]), 200))
	var title: Label = UiKit.label("%s  (age %d)" % [tr(str(sp["name_key"])), c.age_weeks], 36)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	v.add_child(head)
	var stats: String = ""
	for k: String in CreatureData.STAT_KEYS:
		stats += "%s %d   " % [k.to_upper(), _sim.effective_stat(c, k)]
	v.add_child(UiKit.label(stats, 28))
	v.add_child(UiKit.label("Hunger %d  Temper %d  Stress %d  Fatigue %d  Bond %d" % [c.hunger, c.temper, c.stress, c.fatigue, c.keeper_bond], 26, UiKit.ASH))
	for mid: String in c.mutation_ids:
		var m: Dictionary = ContentDB.registry.get_entry("mutation", mid)
		v.add_child(UiKit.label("* %s: %s / %s" % [tr(str(m["name_key"])), tr(str(m["benefit_key"])), tr(str(m["drawback_key"]))], 24))
	var ration: String = tr(str(ContentDB.registry.get_entry("ration", c.ration_id)["name_key"]))
	var row := HFlowContainer.new()
	row.add_child(UiKit.button("%s: %s" % [tr("UI_FEED"), ration], func() -> void: _cycle_ration(c)))
	if CareerSim.can_retire(c):
		row.add_child(UiKit.button(tr("UI_RETIRE"), func() -> void:
			var r: Dictionary = CareerSim.retire(ContentDB.registry, st, c)
			_selected_id = ""
			SaveService.save_now("retire")
			refresh()
			if _log_label != null:
				_log_label.text = "Retired. Payout %d marks." % int(r.get("payout", 0)) if bool(r["ok"]) else "Cannot retire: %s" % str(r["error"])))
	row.add_child(UiKit.button(tr("UI_HANDLE"), func() -> void: _act(_sim.handle(st, c.id)), 200))
	row.add_child(UiKit.button(tr("UI_TRAIN") + " MIG", func() -> void: _act(_sim.train(st, c.id, "mig")), 240))
	for pen: PenData in st.pens:
		var pid: String = pen.id
		if st.pen_of(c.id) != pen:
			row.add_child(UiKit.button("Move to %s" % pid.right(1).to_upper(), func() -> void: _act(_sim.move(st, c.id, pid))))
	v.add_child(row)
	return p


func _select(creature_id: String) -> void:
	_selected_id = creature_id
	refresh()


func _cycle_ration(c: CreatureData) -> void:
	var i: int = RATIONS.find(c.ration_id)
	_act(_sim.set_ration(GameState.state, c.id, RATIONS[(i + 1) % RATIONS.size()]))


func _act(result: Dictionary) -> void:
	refresh()
	if not bool(result["ok"]) and _log_label != null:
		_log_label.text = "Cannot: %s" % str(result["error"])


func _breach(pen_id: String, choice: String) -> void:
	var log: Array[Dictionary] = _sim.respond_to_breach(GameState.state, pen_id, choice)
	_after(log)


func _on_advance() -> void:
	_after(_sim.advance_week(GameState.state))


func _after(log: Array[Dictionary]) -> void:
	for e: Dictionary in log:
		if e["type"] == "creature_died":
			EventBus.creature_died.emit(str(e["creature_id"]), str(e["cause"]))
		elif e["type"] == "week_advanced":
			EventBus.week_advanced.emit(int(e["week"]))
	SaveService.save_now("week")
	refresh()
	var lines: PackedStringArray = []
	for e: Dictionary in log:
		if e["type"] in ["mutation_gained", "creature_died", "breach_signs", "breach", "final_weeks", "habitat_mutated"]:
			lines.append(_describe(e))
	_log_label.text = "\n".join(lines)


func _describe(e: Dictionary) -> String:
	match str(e["type"]):
		"mutation_gained":
			return "%s mutated: %s" % [str(e["creature_id"]), tr(str(ContentDB.registry.get_entry("mutation", str(e["mutation_id"]))["name_key"]))]
		"creature_died":
			return "%s died (%s)" % [str(e["creature_id"]), str(e["cause"])]
		"breach_signs":
			return "Scratching at the bars of pen %s." % str(e["pen_id"])
		"breach":
			return "Pen %s has breached!" % str(e["pen_id"])
		"final_weeks":
			return "%s: %s (%d)" % [str(e["creature_id"]), tr("UI_FINAL_WEEKS"), int(e["weeks"])]
		"habitat_mutated":
			return "Pen %s changed: %s" % [str(e["pen_id"]), tr(str(ContentDB.registry.get_entry("habitat_mutation", str(e["habitat_mutation_id"]))["name_key"]))]
	return str(e["type"])
