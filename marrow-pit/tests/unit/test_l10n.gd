extends TestCase

func test_csv_parses_quoted_commas() -> void:
	var errs: Array[String] = []
	var t: Dictionary = L10n.parse_csv("key,en\nA_B,\"one, two\"\n", errs)
	var en: Dictionary = t["en"]
	assert_eq(en["A_B"], "one, two")
	assert_eq(errs.size(), 0)

func test_csv_flags_bad_and_duplicate_keys() -> void:
	var errs: Array[String] = []
	L10n.parse_csv("key,en\nlower,x\nA_B,x\nA_B,y\n", errs)
	assert_true(errs.any(func(e: String) -> bool: return e.begins_with("bad_key")))
	assert_true(errs.any(func(e: String) -> bool: return e.begins_with("duplicate_key")))

func test_shipped_strings_have_clean_keys() -> void:
	var errs: Array[String] = []
	for path: String in L10n.all_csv_paths():
		L10n.parse_csv(FileAccess.get_file_as_string(path), errs)
	assert_eq(errs.size(), 0, str(errs))
