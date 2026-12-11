extends ScreenBase
## Workshop: pen upgrades, serums, bone sale. All rules in Workshop; this only lists and calls.

var _creature_id: String = ""
var _status: Label


func _ready() -> void:
	build_root()
	_show()


func _show(message: String = "") -> void:
	UiKit.clear(root_box)
	var st: CampaignState = GameState.state
	var reg: ContentRegistry = ContentDB.registry
	root_box.add_child(UiKit.label(tr("UI_WORKSHOP"), 48))
	root_box.add_child(UiKit.label("Marks %d    %s %d" % [st.marks, tr("UI_BONES"), st.bones], 32, UiKit.ASH))
	if message != "":
		root_box.add_child(UiKit.label(message, 28, Color("#d4544a")))
	root_box.add_child(UiKit.label("Pen upgrades", 34))
	for pen: PenData in st.pens:
		for uid: String in reg.ids("upgrade"):
			var u: Dictionary = reg.get_entry("upgrade", uid)
			var owned: bool = pen.upgrades.has(str(u["key"]))
			var pid: String = pen.id
			var u_id: String = uid
			var label_text: String = "%s: %s (%d marks, %d bones)%s" % [pid.right(1).to_upper(), tr(str(u["name_key"])), int(u["marks"]), int(u["bones"]), "  [owned]" if owned else ""]
			var b: Button = UiKit.button(label_text, func() -> void: _upgrade(pid, u_id))
			b.disabled = owned
			root_box.add_child(b)
	root_box.add_child(UiKit.label("Serums for:", 34))
	var row := HFlowContainer.new()
	for c: CreatureData in st.creatures:
		if not c.alive:
			continue
		var cid: String = c.id
		var nm: String = tr(str(reg.get_entry("creature", c.species_id)["name_key"]))
		row.add_child(UiKit.button(("> " if cid == _creature_id else "") + nm + " " + cid, func() -> void:
			_creature_id = cid
			_show()))
	root_box.add_child(row)
	if _creature_id != "":
		for sid: String in reg.ids("serum"):
			var s: Dictionary = reg.get_entry("serum", sid)
			var s_id: String = sid
			root_box.add_child(UiKit.button("%s (%d bones)" % [tr(str(s["name_key"])), int(s["bones"])], func() -> void: _serum(s_id)))
	root_box.add_child(UiKit.button("Sell 5 bones (%d marks)" % 25, func() -> void:
		Workshop.sell_bones(GameState.state, 5)
		SaveService.save_now("shop")
		_show()))
	root_box.add_child(UiKit.button(tr("UI_BACK"), func() -> void: SceneRouter.go_back()))


func _upgrade(pen_id: String, upgrade_id: String) -> void:
	var r: Dictionary = Workshop.buy_upgrade(ContentDB.registry, GameState.state, pen_id, upgrade_id)
	if bool(r["ok"]):
		AudioBus.play_sfx("sfx.coin")
		SaveService.save_now("shop")
	_show("" if bool(r["ok"]) else "Cannot: %s" % str(r["error"]))


func _serum(serum_id: String) -> void:
	var r: Dictionary = Workshop.use_serum(ContentDB.registry, GameState.state, _creature_id, serum_id)
	if bool(r["ok"]):
		AudioBus.play_sfx("sfx.calm")
		SaveService.save_now("shop")
	_show("" if bool(r["ok"]) else "Cannot: %s" % str(r["error"]))
