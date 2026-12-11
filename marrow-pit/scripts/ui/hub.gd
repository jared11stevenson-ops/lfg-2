extends Control
## Hub: week, debt, marks, entry to the kennel. Thin: reads GameState, routes via SceneRouter.

const KENNEL_SCENE: String = "res://scenes/enclosure/enclosure_view.tscn"
const CEREMONY_SCENE: String = "res://scenes/verdict/ceremony_view.tscn"
const WORKSHOP_SCENE: String = "res://scenes/ui/workshop_view.tscn"
const HALL_SCENE: String = "res://scenes/verdict/hall_view.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/settings_view.tscn"
const BOUT_SCENE: String = "res://scenes/arena/bout_view.tscn"
const EXPEDITION_SCENE: String = "res://scenes/expedition/expedition_view.tscn"


func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m: Vector4 = UiKit.safe_margins(DisplayServer.window_get_size(), DisplayServer.get_display_safe_area())
	margin.add_theme_constant_override("margin_left", 40 + int(m.x))
	margin.add_theme_constant_override("margin_top", 60 + int(m.y))
	margin.add_theme_constant_override("margin_right", 40 + int(m.z))
	margin.add_theme_constant_override("margin_bottom", 60 + int(m.w))
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	margin.add_child(box)
	var st: CampaignState = GameState.state
	AudioBus.play_music("music.hub_dread")
	box.add_child(UiKit.label("MARROW PIT", 64))
	box.add_child(UiKit.label(tr("HUB_WEEK_FMT") % [st.week, _alive_count(st)], 36))
	box.add_child(UiKit.label("Debt %d   Marks %d   Favor %d   Bones %d" % [st.debt, st.marks, st.favor, st.bones], 32, UiKit.ASH))
	if not st.pending_ceremonies.is_empty():
		box.add_child(UiKit.button("! %s (%d waiting)" % [tr("UI_CEREMONY_TITLE"), st.pending_ceremonies.size()], func() -> void: SceneRouter.go_to(CEREMONY_SCENE, true)))
	for patron: Dictionary in PatronSim.active(ContentDB.registry, st):
		box.add_child(UiKit.label("%s: %s (+%d/wk)" % [tr(str(patron["name_key"])), tr(str(patron["likes_key"])), int(patron["stipend"])], 24, UiKit.ASH))
	var hint: String = WeekFlow.hint_key(st)
	if hint != "":
		box.add_child(UiKit.label(tr(hint), 28, UiKit.ASH))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	if st.season_over:
		box.add_child(UiKit.label("SEASON OVER: %s" % tr("ENDING_" + st.ending.to_upper()), 44, UiKit.BLOOD))
		box.add_child(UiKit.button(tr("UI_NEW_CAMPAIGN"), _new_campaign))
	else:
		box.add_child(UiKit.button("FINAL TOURNAMENT" if Tournament.is_open(st) else "Bout Day", func() -> void: SceneRouter.go_to(BOUT_SCENE, true)))
		box.add_child(UiKit.button("End Week (Tally)", _end_week))
	box.add_child(UiKit.button("Expedition", func() -> void: SceneRouter.go_to(EXPEDITION_SCENE, true)))
	box.add_child(UiKit.button(tr("UI_WORKSHOP"), func() -> void: SceneRouter.go_to(WORKSHOP_SCENE, true)))
	box.add_child(UiKit.button(tr("UI_HALL_OF_BONES"), func() -> void: SceneRouter.go_to(HALL_SCENE, true)))
	box.add_child(UiKit.button(tr("UI_SETTINGS"), func() -> void: SceneRouter.go_to(SETTINGS_SCENE, true)))
	box.add_child(UiKit.button("Enter the Kennel", func() -> void: SceneRouter.go_to(KENNEL_SCENE, true)))


func _alive_count(st: CampaignState) -> int:
	var n: int = 0
	for c: CreatureData in st.creatures:
		if c.alive:
			n += 1
	return n


func _end_week() -> void:
	var r: Dictionary = WeekFlow.end_week(ContentDB.registry, GameState.state)
	for e: Dictionary in r["events"]:
		if e["type"] == "creature_died":
			EventBus.creature_died.emit(str(e["creature_id"]), str(e["cause"]))
	AudioBus.play_sfx("sfx.week_advance")
	SaveService.save_now("week")
	SceneRouter.go_to(scene_file_path)


func _new_campaign() -> void:
	GameState.new_run(int(Time.get_unix_time_from_system()))
	SaveService.save_now("new_run")
	SceneRouter.go_to(scene_file_path)
