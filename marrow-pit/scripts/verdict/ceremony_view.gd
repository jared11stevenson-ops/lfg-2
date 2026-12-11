extends ScreenBase
## Bone Ceremony: epitaph from the creature's record, then the fate of the bones. Never mandatory or penalizing.

var _epitaph_key: String = "EPITAPH_PLAIN"


func _ready() -> void:
	build_root()
	_show()


func _show() -> void:
	UiKit.clear(root_box)
	var st: CampaignState = GameState.state
	if st.pending_ceremonies.is_empty():
		root_box.add_child(UiKit.label("No one waits for the ceremony.", 34))
		root_box.add_child(UiKit.button(tr("UI_BACK"), func() -> void: SceneRouter.go_back()))
		return
	var pc: Dictionary = st.pending_ceremonies[0]
	var c: CreatureData = st.find_creature(str(pc["creature_id"]))
	AudioBus.play_sfx("sfx.ceremony_bell")
	root_box.add_child(UiKit.label(tr("UI_CEREMONY_TITLE"), 48))
	var sp: Dictionary = ContentDB.registry.get_entry("creature", str(pc["species_id"]))
	root_box.add_child(UiKit.portrait(str(sp.get("art_id", "")), 220))
	root_box.add_child(UiKit.label("%s  (%s, week %d record: %d wins)" % [tr(str(sp["name_key"])), str(pc["cause"]), st.week, c.wins if c != null else 0], 30, UiKit.ASH))
	root_box.add_child(UiKit.label("Choose an epitaph:", 30))
	for key: String in VerdictSim.epitaph_keys(c) if c != null else ["EPITAPH_PLAIN"]:
		var k: String = key
		var b: Button = UiKit.button(("> " if k == _epitaph_key else "") + tr(k), func() -> void:
			_epitaph_key = k
			_show())
		root_box.add_child(b)
	root_box.add_child(UiKit.label("The bones (%d):" % int(pc["bones"]), 30))
	root_box.add_child(UiKit.button(tr("UI_FATE_GRIND") + "  (+%d bones)" % int(pc["bones"]), func() -> void: _fate("grind")))
	root_box.add_child(UiKit.button(tr("UI_FATE_KEEP") + "  (a trophy for the rack)", func() -> void: _fate("keep")))
	root_box.add_child(UiKit.button(tr("UI_FATE_SOW") + "  (imprint a pen)", func() -> void: _fate("sow")))


func _fate(fate: String) -> void:
	VerdictSim.resolve_next_ceremony(ContentDB.registry, GameState.state, fate, tr(_epitaph_key))
	_epitaph_key = "EPITAPH_PLAIN"
	SaveService.save_now("ceremony")
	_show()
