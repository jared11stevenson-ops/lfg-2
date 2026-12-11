extends TestCase

func test_all_modes_have_distinct_player_and_enemy() -> void:
	for m: String in Palette.MODES:
		var a: Color = Palette.color(m, "player")
		var b: Color = Palette.color(m, "enemy")
		assert_true(Palette.contrast(a, b) >= 2.0, "%s contrast %.2f" % [m, Palette.contrast(a, b)])

func test_player_and_enemy_readable_on_background() -> void:
	for m: String in Palette.MODES:
		for role: String in ["player", "enemy"]:
			assert_true(Palette.contrast(Palette.color(m, role), UiKit.BG) >= 3.0, "%s %s" % [m, role])

func test_unknown_mode_falls_back_to_off() -> void:
	assert_eq(Palette.normalize("bogus"), "off")
	assert_eq(Palette.color("bogus", "player"), Palette.color("off", "player"))

func test_next_mode_cycles_through_all() -> void:
	var seen: Array[String] = []
	var m: String = "off"
	for i: int in Palette.MODES.size():
		seen.append(m)
		m = Palette.next_mode(m)
	assert_eq(m, "off")
	assert_eq(seen.size(), 4)

func test_settings_sanitize_saved_mode() -> void:
	var s := SettingsModel.new()
	s.from_dict({"colorblind_mode": "nonsense"})
	assert_eq(s.colorblind_mode, "off")
	s.from_dict({"colorblind_mode": "deutan"})
	assert_eq(s.colorblind_mode, "deutan")

func test_localization_keys_exist() -> void:
	var errs: Array[String] = []
	var en: Dictionary = {}
	for path: String in L10n.all_csv_paths():
		en.merge(L10n.parse_csv(FileAccess.get_file_as_string(path), errs)["en"])
	for m: String in Palette.MODES:
		assert_true(en.has("UI_CB_" + m.to_upper()), m)
	assert_true(en.has("UI_YOU") and en.has("UI_FOE") and en.has("UI_COLORBLIND"))
