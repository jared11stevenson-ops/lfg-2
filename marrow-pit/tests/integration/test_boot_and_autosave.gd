extends TestCase

func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func test_strict_typing_rejects_untyped_script() -> void:
	var s := GDScript.new()
	s.source_code = "extends RefCounted\nfunc f():\n\tvar x = 1\n\treturn x\n"
	assert_true(s.reload() != OK, "untyped script must fail to compile")

func test_strict_typing_accepts_typed_script() -> void:
	var s := GDScript.new()
	s.source_code = "extends RefCounted\nfunc f() -> int:\n\tvar x: int = 1\n\treturn x\n"
	assert_eq(s.reload(), OK)

func test_autoloads_are_present() -> void:
	var root: Window = _tree().root
	for n: String in ["EventBus", "Settings", "ContentDB", "GameState", "RngService", "SaveService", "AudioBus", "SceneRouter"]:
		assert_true(root.has_node(n), "missing autoload %s" % n)

func test_content_db_autoload_loaded_clean() -> void:
	var db: Node = _tree().root.get_node("ContentDB")
	db.call("reload")
	assert_true(bool(db.get("load_ok")))

func test_pause_notification_writes_valid_autosave() -> void:
	var root: Window = _tree().root
	var gs: Node = root.get_node("GameState")
	var ss: Node = root.get_node("SaveService")
	gs.call("new_run", 777)
	var st: CampaignState = gs.get("state")
	st.week = 5
	st.debt = 1234
	var store: SaveStore = ss.get("store")
	store.delete_all()
	ss.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_true(store.exists(), "autosave written on pause")
	gs.call("new_run", 1)
	assert_true(bool(ss.call("load_run")), "reload ok")
	var back: CampaignState = gs.get("state")
	assert_eq(back.week, 5)
	assert_eq(back.debt, 1234)
	assert_eq(back.rng.master_seed, 777)
	store.delete_all()

func test_rng_service_uses_game_state_streams() -> void:
	var root: Window = _tree().root
	root.get_node("GameState").call("new_run", 5)
	var a: RngStream = root.get_node("RngService").call("stream", "combat")
	var b := RngSet.new(5).stream("combat")
	assert_eq(a.next_u32(), b.next_u32())

func test_event_bus_run_started_emitted() -> void:
	var root: Window = _tree().root
	var got: Array[int] = []
	var bus: Node = root.get_node("EventBus")
	bus.connect("run_started", func(seed_value: int) -> void: got.append(seed_value))
	root.get_node("GameState").call("new_run", 42)
	assert_eq(got.size(), 1)
	assert_eq(got[0], 42)

func test_settings_persist_roundtrip() -> void:
	var st: Node = _tree().root.get_node("Settings")
	var m: SettingsModel = st.get("model")
	m.reduce_motion = true
	m.set_text_scale(1.5)
	st.call("save_to_disk")
	m.reduce_motion = false
	m.set_text_scale(1.0)
	st.call("load_from_disk")
	assert_true(m.reduce_motion)
	assert_eq(m.text_scale, 1.5)
	m.reduce_motion = false
	m.set_text_scale(1.0)
	st.call("save_to_disk")
