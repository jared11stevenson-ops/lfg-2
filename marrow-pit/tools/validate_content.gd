extends SceneTree
## Usage: godot --headless --path . -s tools/validate_content.gd
## Validates all content: required fields, duplicate IDs, references, localization keys, asset IDs.
## Exits nonzero on any problem.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var problems: Array[String] = []
	var reg := ContentRegistry.new()
	var n: int = reg.load_dir("res://data")
	problems.append_array(reg.errors)
	reg.check_references()
	problems.append_array(reg.errors.filter(func(e: String) -> bool: return not problems.has(e)))
	var assets := AssetManifest.new()
	assets.load_files(["res://data/asset_manifest_art.json", "res://data/asset_manifest_audio.json"])
	problems.append_array(assets.errors)
	for id: String in assets.ids():
		if not FileAccess.file_exists(assets.path_of(id)):
			problems.append("missing_asset_file:%s" % id)
	var strings: Dictionary = {}
	var l10n_errors: Array[String] = []
	for path: String in L10n.all_csv_paths():
		var tables: Dictionary = L10n.parse_csv(FileAccess.get_file_as_string(path), l10n_errors)
		strings.merge(tables.get("en", {}))
	problems.append_array(l10n_errors)
	for type_name: String in ["creature", "mutation", "habitat", "habitat_mutation", "ration", "zone", "upgrade", "serum", "order", "patron"]:
		for id: String in reg.ids(type_name):
			var entry: Dictionary = reg.get_entry(type_name, id)
			var key: String = str(entry.get("name_key", ""))
			if key == "" or not strings.has(key):
				problems.append("missing_translation:%s:%s" % [id, key])
			var art: String = str(entry.get("art_id", ""))
			if art != "" and not assets.has_id(art):
				problems.append("unresolved_art_id:%s:%s" % [id, art])
	for id: String in reg.ids("expedition_card"):
		var card: Dictionary = reg.get_entry("expedition_card", id)
		if not strings.has(str(card.get("text_key", ""))):
			problems.append("missing_translation:%s" % id)
	for id: String in reg.ids("zone"):
		var species: Dictionary = reg.get_entry("zone", id)["species"]
		for sid: Variant in species:
			if not reg.has_entry("creature", str(sid)):
				problems.append("dangling_zone_species:%s->%s" % [id, str(sid)])
	print("validated %d entries, %d assets, %d strings" % [n, assets.ids().size(), strings.size()])
	for p: String in problems:
		print("PROBLEM: %s" % p)
	print("content OK" if problems.is_empty() else "%d problem(s)" % problems.size())
	quit(0 if problems.is_empty() else 1)
