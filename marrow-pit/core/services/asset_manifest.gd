class_name AssetManifest
extends RefCounted
## Resolves art_id / sfx_id style IDs to resource paths. Placeholders are flagged so real
## assets can replace them by editing the manifest only.

var _entries: Dictionary = {}   # id -> {path, placeholder, ...}
var errors: Array[String] = []


func load_files(paths: PackedStringArray) -> void:
	for p: String in paths:
		var parsed: Variant = JsonUtil.parse(FileAccess.get_file_as_string(p))
		if typeof(parsed) != TYPE_DICTIONARY:
			errors.append("bad_manifest:%s" % p)
			continue
		var doc: Dictionary = parsed
		for e: Variant in doc.get("entries", []):
			var entry: Dictionary = e
			var id: String = str(entry.get("id", ""))
			if id == "" or not entry.has("path"):
				errors.append("bad_entry:%s" % p)
			elif _entries.has(id):
				errors.append("duplicate_asset_id:%s" % id)
			else:
				_entries[id] = entry


func has_id(id: String) -> bool:
	return _entries.has(id)


func path_of(id: String) -> String:
	if not _entries.has(id):
		return ""
	var entry: Dictionary = _entries[id]
	return str(entry["path"])


func is_placeholder(id: String) -> bool:
	if not _entries.has(id):
		return false
	var entry: Dictionary = _entries[id]
	return bool(entry.get("placeholder", false))


func ids() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in _entries:
		out.append(str(k))
	out.sort()
	return out
