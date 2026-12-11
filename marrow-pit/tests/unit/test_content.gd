extends TestCase

func test_content_db_loads_all_seed_content() -> void:
	var reg := ContentRegistry.new()
	var n: int = reg.load_dir("res://data")
	assert_true(n >= 5, "loaded %d" % n)
	assert_eq(reg.errors.size(), 0, str(reg.errors))
	assert_true(reg.has_entry("creature", "creature.ash_hound"))
	assert_eq(reg.ids("mutation").size(), 35)
	assert_eq(reg.ids("creature").size(), 8)

func test_content_db_rejects_duplicate_id() -> void:
	var reg := ContentRegistry.new()
	reg.load_file("res://tests/fixtures/dup_mutation.json")
	assert_true(reg.errors.any(func(e: String) -> bool: return e.begins_with("duplicate_id")))

func test_content_validator_rejects_missing_field() -> void:
	var reg := ContentRegistry.new()
	reg.load_file("res://tests/fixtures/missing_field.json")
	assert_true(reg.errors.any(func(e: String) -> bool: return e.begins_with("missing_field")))

func test_content_db_reference_integrity() -> void:
	var reg := ContentRegistry.new()
	reg.load_file("res://tests/fixtures/dangling_habitat.json")
	assert_true(not reg.check_references())
	assert_true(reg.errors.any(func(e: String) -> bool: return e.begins_with("dangling_ref")))

func test_seed_content_references_clean() -> void:
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	assert_true(reg.check_references(), str(reg.errors))

func test_every_name_key_is_localized() -> void:
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	var errs: Array[String] = []
	var en: Dictionary = {}
	for path: String in L10n.all_csv_paths():
		var tables: Dictionary = L10n.parse_csv(FileAccess.get_file_as_string(path), errs)
		en.merge(tables["en"])
	for t: String in ["creature", "mutation", "habitat", "habitat_mutation", "ration"]:
		for id: String in reg.ids(t):
			var key: String = str(reg.get_entry(t, id)["name_key"])
			assert_true(en.has(key), "missing translation %s" % key)
