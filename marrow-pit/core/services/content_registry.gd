class_name ContentRegistry
extends RefCounted
## Loads JSON content files and serves entries by type and ID. Pure: no autoload access.
## File shape: {"type": "creature", "entries": [{"id": "creature.ash_hound", ...}, ...]}

const REQUIRED_BY_TYPE: Dictionary = {
	"creature": ["id", "name_key", "base_stats", "lifespan_weeks", "art_id"],
	"mutation": ["id", "name_key", "category", "effects"],
	"habitat": ["id", "name_key", "size_su", "wet"],
	"habitat_mutation": ["id", "name_key", "category", "mutation_bias"],
	"ration": ["id", "name_key", "cost_mult", "hunger_delta"],
	"item": ["id", "name_key", "kind"],
}

var _by_type: Dictionary = {}   # type -> Dictionary[id -> Dictionary]
var errors: Array[String] = []


func clear() -> void:
	_by_type.clear()
	errors.clear()


## Recursively loads every *.json under dir. Returns number of entries loaded.
func load_dir(dir_path: String) -> int:
	var count: int = 0
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		errors.append("cannot_open_dir:%s" % dir_path)
		return 0
	for sub: String in dir.get_directories():
		count += load_dir(dir_path.path_join(sub))
	for file_name: String in dir.get_files():
		if file_name.ends_with(".json"):
			count += load_file(dir_path.path_join(file_name))
	return count


func load_file(file_path: String) -> int:
	var parsed: Variant = JsonUtil.parse(FileAccess.get_file_as_string(file_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("bad_json:%s" % file_path)
		return 0
	var doc: Dictionary = parsed
	if not doc.has("type") or not doc.has("entries"):
		return 0  # not a content file (schemas, manifests)
	var type_name: String = str(doc["type"])
	var count: int = 0
	var entries: Array = doc["entries"]
	for e: Variant in entries:
		if typeof(e) != TYPE_DICTIONARY:
			errors.append("bad_entry:%s" % file_path)
			continue
		var entry: Dictionary = e
		if _add(type_name, entry, file_path):
			count += 1
	return count


func _add(type_name: String, entry: Dictionary, source: String) -> bool:
	var required: Array = REQUIRED_BY_TYPE.get(type_name, ["id"])
	for key: Variant in required:
		if not entry.has(key):
			errors.append("missing_field:%s:%s:%s" % [type_name, str(entry.get("id", "?")), key])
			return false
	var id: String = str(entry["id"])
	if not _by_type.has(type_name):
		_by_type[type_name] = {}
	var bucket: Dictionary = _by_type[type_name]
	if bucket.has(id):
		errors.append("duplicate_id:%s:%s (%s)" % [type_name, id, source])
		return false
	bucket[id] = entry
	return true


func has_entry(type_name: String, id: String) -> bool:
	return _by_type.has(type_name) and (_by_type[type_name] as Dictionary).has(id)


func get_entry(type_name: String, id: String) -> Dictionary:
	if not has_entry(type_name, id):
		return {}
	var bucket: Dictionary = _by_type[type_name]
	return bucket[id]


func ids(type_name: String) -> Array[String]:
	var out: Array[String] = []
	if _by_type.has(type_name):
		var bucket: Dictionary = _by_type[type_name]
		for k: Variant in bucket:
			out.append(str(k))
	out.sort()
	return out


## Reference integrity: mutation_bias ids must exist, etc. Appends to errors; returns true if clean.
func check_references() -> bool:
	var clean: bool = true
	for hid: String in ids("habitat_mutation"):
		var h: Dictionary = get_entry("habitat_mutation", hid)
		var bias: Dictionary = h.get("mutation_bias", {})
		for mid: Variant in bias:
			if not has_entry("mutation", str(mid)):
				errors.append("dangling_ref:habitat_mutation:%s->mutation:%s" % [hid, str(mid)])
				clean = false
	return clean
