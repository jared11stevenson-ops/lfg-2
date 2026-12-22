extends Node
## Data tables. Loads res://data/*.json, then merges every enabled pack in res://content_updates/ and user://updates/ (by "order").
## Pack rules: new ids are added; existing ids are merged key by key; a key ending in "+" appends to an array.
var t := {}; var packs: Array = []
func _init() -> void:
	for f in DirAccess.get_files_at("res://data"): if f.ends_with(".json"): t[f.get_basename()] = _read("res://data/" + f)
	for root in ["res://content_updates", "user://updates"]:
		if not DirAccess.dir_exists_absolute(root): continue
		for d in DirAccess.get_directories_at(root):
			var p := "%s/%s" % [root, d]; var m = _read(p + "/pack.json")
			if m is Dictionary and m.get("enabled", true): m.path = p; packs.append(m)
	packs.sort_custom(func(a, b): return a.get("order", 100) < b.get("order", 100))
	for p in packs:
		for f in DirAccess.get_files_at(p.path):
			if f.ends_with(".json") and f != "pack.json":
				var k: String = f.get_basename(); var add = _read(p.path + "/" + f)
				if add is Dictionary: t[k] = _merge(t.get(k, {}), add)
				else: push_warning("Skipped bad content file %s/%s" % [p.path, f])
static func _read(p: String) -> Variant:
	if not FileAccess.file_exists(p): return null
	return JSON.parse_string(FileAccess.get_file_as_string(p))
static func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	for k: String in b:
		if k.ends_with("+"): var q := k.trim_suffix("+"); a[q] = a.get(q, []) + b[k]
		elif a.get(k) is Dictionary and b[k] is Dictionary: a[k] = _merge(a[k], b[k])
		else: a[k] = b[k]
	return a
func g(table: String, id: String) -> Dictionary: return t[table].get(id, {})
func version() -> String:
	var v := "0"
	for k: String in t.changelog: if k.naturalnocasecmp_to(v) > 0: v = k
	return v
