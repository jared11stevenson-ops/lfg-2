extends TestCase

const FILES: PackedStringArray = ["res://data/asset_manifest_art.json", "res://data/asset_manifest_audio.json"]

func _manifest() -> AssetManifest:
	var m := AssetManifest.new()
	m.load_files(FILES)
	return m

func test_manifests_parse_without_errors() -> void:
	var m: AssetManifest = _manifest()
	assert_eq(m.errors.size(), 0, str(m.errors))
	assert_true(m.ids().size() >= 60, "entries %d" % m.ids().size())

func test_every_manifest_path_exists() -> void:
	var m: AssetManifest = _manifest()
	for id: String in m.ids():
		assert_true(FileAccess.file_exists(m.path_of(id)), "missing file for %s" % id)

func test_every_species_art_id_resolves() -> void:
	var m: AssetManifest = _manifest()
	var reg := ContentRegistry.new()
	reg.load_dir("res://data")
	for sid: String in reg.ids("creature"):
		var art_id: String = str(reg.get_entry("creature", sid)["art_id"])
		assert_true(m.has_id(art_id), "unresolved art_id %s" % art_id)

func test_placeholder_flag_present() -> void:
	var m: AssetManifest = _manifest()
	for id: String in m.ids():
		assert_true(m.is_placeholder(id), "%s should be flagged placeholder" % id)

func test_unknown_id_resolves_empty() -> void:
	assert_eq(_manifest().path_of("art.nope"), "")
