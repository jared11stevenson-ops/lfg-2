extends Control
## Hub: week, debt, marks, entry to the kennel. Thin: reads GameState, routes via SceneRouter.

const KENNEL_SCENE: String = "res://scenes/enclosure/enclosure_view.tscn"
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
	box.add_child(UiKit.label("MARROW PIT", 64))
	box.add_child(UiKit.label(tr("HUB_WEEK_FMT") % [st.week, _alive_count(st)], 36))
	box.add_child(UiKit.label("Debt %d   Marks %d   Favor %d" % [st.debt, st.marks, st.favor], 32, UiKit.ASH))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	box.add_child(UiKit.button("Expedition", func() -> void: SceneRouter.go_to(EXPEDITION_SCENE, true)))
	box.add_child(UiKit.button("Enter the Kennel", func() -> void: SceneRouter.go_to(KENNEL_SCENE, true)))


func _alive_count(st: CampaignState) -> int:
	var n: int = 0
	for c: CreatureData in st.creatures:
		if c.alive:
			n += 1
	return n
