extends ScreenBase
## Hall of Bones: every creature that has died, with its epitaph.

func _ready() -> void:
	build_root()
	root_box.add_child(UiKit.label(tr("UI_HALL_OF_BONES"), 48))
	var st: CampaignState = GameState.state
	if st.hall_of_bones.is_empty():
		root_box.add_child(UiKit.label("Empty. For now.", 32, UiKit.ASH))
	for entry: Dictionary in st.hall_of_bones:
		var sp: Dictionary = ContentDB.registry.get_entry("creature", str(entry["species_id"]))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row.add_child(UiKit.portrait(str(sp.get("art_id", "")), 110))
		var text: String = "%s, week %d (%s)\n\"%s\"" % [tr(str(sp.get("name_key", ""))), int(entry["week"]), str(entry["cause"]), str(entry["epitaph"])]
		var l: Label = UiKit.label(text, 28)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		root_box.add_child(row)
	if not st.trophies.is_empty():
		root_box.add_child(UiKit.label("Trophy rack: %d" % st.trophies.size(), 30, UiKit.ASH))
	root_box.add_child(UiKit.button(tr("UI_BACK"), func() -> void: SceneRouter.go_back()))
