extends Control
## Bout day: pick fighter + opening order -> playback of the combat log -> crowd verdict.
## Thin: all rules in BoutFlow / CombatSim / VerdictSim.

const ORDERS: Array[String] = ["order.press", "order.hold", "order.circle", "order.bait", "order.spare", "order.cull"]
const STEP_SECONDS: float = 0.10

var _flow: BoutFlow
var _root: VBoxContainer
var _player: CreatureData
var _opponent: CreatureData
var _order: String = "order.press"
var _fought: Dictionary = {}
var _events: Array[Dictionary] = []
var _cursor: int = 0
var _bars: Dictionary = {}
var _log: Label
var _timer: Timer


func _ready() -> void:
	_flow = BoutFlow.new(ContentDB.registry, GameState.state)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m: Vector4 = UiKit.safe_margins(DisplayServer.window_get_size(), DisplayServer.get_display_safe_area())
	margin.add_theme_constant_override("margin_left", 30 + int(m.x))
	margin.add_theme_constant_override("margin_top", 40 + int(m.y))
	margin.add_theme_constant_override("margin_right", 30 + int(m.z))
	margin.add_theme_constant_override("margin_bottom", 40 + int(m.w))
	add_child(margin)
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 16)
	margin.add_child(_root)
	_timer = Timer.new()
	_timer.wait_time = STEP_SECONDS
	_timer.timeout.connect(_on_step)
	add_child(_timer)
	_show_pick()


func _name_of(c: CreatureData) -> String:
	if c.given_name != "":
		return c.given_name
	return tr(str(ContentDB.registry.get_entry("creature", c.species_id)["name_key"]))


func _show_pick() -> void:
	UiKit.clear(_root)
	_root.add_child(UiKit.label("Bout Day", 44))
	var st: CampaignState = GameState.state
	var tournament: bool = Tournament.is_open(st)
	_opponent = _flow.generate_opponent(Tournament.tier_offset(st) if tournament else 0)
	if tournament:
		_root.add_child(UiKit.label("FINAL TOURNAMENT - round %d of %d" % [Tournament.current_round(st), Tournament.ROUNDS], 34, UiKit.BLOOD))
	_root.add_child(UiKit.label("Opponent: %s  (VIG %d MIG %d SPD %d REF %d)" % [_name_of(_opponent), _opponent.stat("vig"), _opponent.stat("mig"), _opponent.stat("spd"), _opponent.stat("ref")], 30, UiKit.ASH))
	var fighters: Array[CreatureData] = _flow.eligible_fighters()
	if fighters.is_empty():
		_root.add_child(UiKit.label("None of your creatures can fight (whelps and the badly wounded sit out).", 30))
	for c: CreatureData in fighters:
		var cc: CreatureData = c
		_root.add_child(UiKit.button("Send %s  (VIG %d MIG %d SPD %d REF %d)" % [_name_of(c), c.stat("vig"), c.stat("mig"), c.stat("spd"), c.stat("ref")], func() -> void: _show_orders(cc)))
	_root.add_child(UiKit.button(tr("UI_BACK"), func() -> void: SceneRouter.go_back()))


func _show_orders(c: CreatureData) -> void:
	_player = c
	UiKit.clear(_root)
	_root.add_child(UiKit.label("Opening order for %s" % _name_of(c), 38))
	for oid: String in ORDERS:
		var o: String = oid
		var o_name: String = tr(str(ContentDB.registry.get_entry("order", o)["name_key"]))
		_root.add_child(UiKit.button(o_name, func() -> void: _begin_fight(o)))


func _begin_fight(order_id: String) -> void:
	_order = order_id
	_fought = _flow.fight(_player, _opponent, _order)
	var combat: Dictionary = _fought["combat"]
	_events = []
	for e: Dictionary in combat["events"]:
		_events.append(e)
	_cursor = 0
	UiKit.clear(_root)
	_bars.clear()
	_root.add_child(UiKit.label("%s  vs  %s" % [_name_of(_player), _name_of(_opponent)], 36))
	var faces := HBoxContainer.new()
	faces.alignment = BoxContainer.ALIGNMENT_CENTER
	faces.add_theme_constant_override("separation", 60)
	for fc: CreatureData in [_player, _opponent]:
		faces.add_child(UiKit.portrait(str(ContentDB.registry.get_entry("creature", fc.species_id)["art_id"]), 240))
	_root.add_child(faces)
	for c: CreatureData in [_player, _opponent]:
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 48)
		bar.max_value = CombatSim.max_hp_for(c.stat("vig"))
		bar.value = bar.max_value
		var is_you: bool = c == _player
		var tag: String = tr("UI_YOU") if is_you else tr("UI_FOE")
		var role: String = "player" if is_you else "enemy"
		bar.add_theme_stylebox_override("fill", _fill_style(Palette.color(Settings.model.colorblind_mode, role)))
		_root.add_child(UiKit.label("%s: %s" % [tag, _name_of(c)], 26, UiKit.ASH))
		_root.add_child(bar)
		_bars[c.id] = bar
	_log = UiKit.label("", 26)
	_root.add_child(_log)
	if Settings.model.reduce_motion:
		while _cursor < _events.size():
			_apply_event(_events[_cursor])
			_cursor += 1
		_show_verdict()
	else:
		_timer.start()


func _fill_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	return sb


func _on_step() -> void:
	if _cursor >= _events.size():
		_timer.stop()
		_show_verdict()
		return
	_apply_event(_events[_cursor])
	_cursor += 1


func _apply_event(e: Dictionary) -> void:
	match str(e["type"]):
		"attack":
			AudioBus.play_sfx("sfx.hit_heavy" if bool(e.get("crit", false)) else "sfx.hit_light")
			if bool(e.get("crit", false)):
				AudioBus.buzz(40)
			var tid: String = str(e["target"])
			if _bars.has(tid):
				var bar: ProgressBar = _bars[tid]
				bar.value = maxf(0.0, bar.value - float(e.get("damage", 0)))
			var crit: String = " CRIT" if bool(e.get("crit", false)) else ""
			_log.text = "%s hits %s for %d%s" % [str(e["actor"]), str(e["target"]), int(e.get("damage", 0)), crit]
		"miss":
			AudioBus.play_sfx("sfx.miss")
			_log.text = "%s misses" % str(e["actor"])
		"downed":
			AudioBus.play_sfx("sfx.creature_die")
			_log.text = "%s is down" % str(e["actor"])


func _show_verdict() -> void:
	UiKit.clear(_root)
	var won: bool = bool(_fought["winner_is_player"])
	var vote: Dictionary = _fought["vote"]
	AudioBus.play_sfx("sfx.crowd_cheer" if won else "sfx.crowd_jeer")
	_root.add_child(UiKit.label("Victory" if won else "Defeat", 52))
	_root.add_child(UiKit.label("The crowd leans: %s   (kill pressure %d)" % [str(vote["lean"]).to_upper(), int(vote["k"])], 32))
	if won:
		_root.add_child(UiKit.label("Your call, keeper. Mercy costs favor when the crowd wants blood.", 28, UiKit.ASH))
		_root.add_child(UiKit.button("SPARE", func() -> void: _resolve("spare")))
		_root.add_child(UiKit.button("SLAY", func() -> void: _resolve("slay")))
	else:
		_root.add_child(UiKit.label("%s lies broken. The rival's thumb hovers." % _name_of(_player), 28, UiKit.ASH))
		_root.add_child(UiKit.button("PLEAD for its life (costs favor)", func() -> void: _resolve("plead")))
		_root.add_child(UiKit.button("Say nothing", func() -> void: _resolve("none")))


func _resolve(choice: String) -> void:
	var r: Dictionary = _flow.apply_verdict(_fought, choice, "pragmatic")
	var t_note: String = ""
	if Tournament.is_open(GameState.state):
		t_note = Tournament.record_result(GameState.state, bool(_fought["winner_is_player"]))
	AudioBus.play_sfx("sfx.verdict_slay" if str(r["decision"]) == "slay" else "sfx.verdict_spare")
	AudioBus.buzz(80)
	SaveService.save_now("bout")
	UiKit.clear(_root)
	var lines: PackedStringArray = []
	lines.append("Purse: %d marks   Favor %+d" % [int(r["marks"]), int(r["favor_delta"])])
	if str(r["died"]) != "":
		lines.append("%s was slain. %d bones await the ceremony." % [_name_of(_player), int(r["bones"])])
		EventBus.creature_died.emit(_player.id, "verdict")
	elif int(r["bones"]) > 0:
		lines.append("The rival's bones: +%d" % int(r["bones"]))
	if not (r["plead"] as Dictionary).is_empty():
		var p: Dictionary = r["plead"]
		lines.append("You pleaded. Paid %d favor, %d marks, %d debt." % [int(p["favor_paid"]), int(p["marks_paid"]), int(p["debt_added"])])
	if t_note == "champion":
		lines.append("CHAMPION OF THE PIT.")
	elif t_note == "eliminated":
		lines.append("Eliminated from the tournament.")
	elif t_note == "next":
		lines.append("On to the next round.")
	_root.add_child(UiKit.label("\n".join(lines), 32))
	_root.add_child(UiKit.button(tr("UI_BACK"), func() -> void: SceneRouter.go_back()))
