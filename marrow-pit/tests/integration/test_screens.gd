extends TestCase

func _mount(path: String) -> Control:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var scene: Control = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	return scene

func _unmount(scene: Control) -> void:
	scene.get_parent().remove_child(scene)
	scene.free()

func test_audio_bus_resolves_and_plays_manifest_ids() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var bus: Node = root.get_node("AudioBus")
	bus.call("play_sfx", "sfx.coin")
	assert_eq(str(bus.get("last_played")), "sfx.coin")
	bus.call("play_sfx", "sfx.does_not_exist")
	assert_eq(str(bus.get("last_played")), "sfx.coin", "unknown ids are ignored, never crash")

func test_portrait_loads_texture_for_every_species() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.get_node("ContentDB").call("reload")
	var reg: ContentRegistry = root.get_node("ContentDB").get("registry")
	for sid: String in reg.ids("creature"):
		var tr_rect: TextureRect = UiKit.portrait(str(reg.get_entry("creature", sid)["art_id"]))
		assert_true(tr_rect.texture != null, "no texture for %s" % sid)
		tr_rect.free()

func test_hub_shows_ceremony_prompt_when_pending() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.get_node("GameState").call("new_run", 51)
	var st: CampaignState = root.get_node("GameState").get("state")
	VerdictSim.queue_ceremony(st, st.creatures[0], 6, "age")
	var scene: Control = _mount("res://scenes/hub/hub.tscn")
	var found: bool = false
	for b: Node in scene.find_children("*", "Button", true, false):
		if (b as Button).text.contains("Ceremony"):
			found = true
	assert_true(found, "ceremony button present")
	_unmount(scene)

func test_ceremony_scene_resolves_and_banks() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.get_node("GameState").call("new_run", 52)
	var st: CampaignState = root.get_node("GameState").get("state")
	VerdictSim.queue_ceremony(st, st.creatures[0], 6, "age")
	var scene: Control = _mount("res://scenes/verdict/ceremony_view.tscn")
	scene.call("_fate", "grind")
	assert_eq(st.bones, 6)
	assert_true(st.pending_ceremonies.is_empty())
	_unmount(scene)
	(root.get_node("SaveService").get("store") as SaveStore).delete_all()

func test_hall_and_settings_scenes_build() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.get_node("GameState").call("new_run", 53)
	for path: String in ["res://scenes/verdict/hall_view.tscn", "res://scenes/ui/settings_view.tscn"]:
		var scene: Control = _mount(path)
		assert_true(scene.get_child_count() > 0, path)
		_unmount(scene)

func test_text_scale_setting_scales_ui_fonts() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var st: Node = root.get_node("Settings")
	var m: SettingsModel = st.get("model")
	m.set_text_scale(1.5)
	st.call("apply_change")
	assert_eq(UiKit.fs(30), 45)
	var lbl: Label = UiKit.label("x", 30)
	assert_eq(lbl.get_theme_font_size("font_size"), 45)
	lbl.free()
	m.set_text_scale(1.0)
	st.call("apply_change")
	assert_eq(UiKit.fs(30), 30)

func test_text_scale_has_floor_and_ceiling() -> void:
	var m := SettingsModel.new()
	m.set_text_scale(0.1)
	assert_eq(m.text_scale, 0.8)
	m.set_text_scale(9.0)
	assert_eq(m.text_scale, 2.0)

func test_buttons_meet_minimum_tap_target() -> void:
	var b: Button = UiKit.button("x", func() -> void: pass)
	assert_true(b.custom_minimum_size.y >= 96.0)
	b.free()

func test_workshop_scene_buys_and_uses_serum() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.get_node("GameState").call("new_run", 54)
	var st: CampaignState = root.get_node("GameState").get("state")
	st.marks = 1000
	st.bones = 50
	var scene: Control = _mount("res://scenes/ui/workshop_view.tscn")
	scene.call("_upgrade", "pen_a", "upgrade.watch_slit")
	assert_true(st.pens[0].upgrades.has("watch_slit"))
	scene.set("_creature_id", st.creatures[0].id)
	st.creatures[0].stress = 50.0
	scene.call("_serum", "serum.stillness")
	assert_eq(st.creatures[0].stress, 20.0)
	_unmount(scene)
	(root.get_node("SaveService").get("store") as SaveStore).delete_all()

func test_new_campaign_after_season_over() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.get_node("GameState").call("new_run", 55)
	var st: CampaignState = root.get_node("GameState").get("state")
	st.season_over = true
	st.ending = "freedom"
	var scene: Control = _mount("res://scenes/hub/hub.tscn")
	scene.call("_new_campaign")
	var fresh: CampaignState = root.get_node("GameState").get("state")
	assert_true(not fresh.season_over and fresh.week == 1, "fresh campaign")
	assert_eq(fresh.creatures.size(), 3)
	_unmount(scene)
	(root.get_node("SaveService").get("store") as SaveStore).delete_all()
