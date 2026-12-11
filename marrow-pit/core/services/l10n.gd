class_name L10n
extends RefCounted
## CSV localization (key,<locale>...). Keys must be DOMAIN_SUBJECT_FIELD upper snake.

const KEY_PATTERN: String = "^[A-Z][A-Z0-9]*(_[A-Z0-9]+)+$"


## Parses CSV text into {locale: {key: text}}. Returns errors in out_errors.
static func parse_csv(text: String, out_errors: Array[String]) -> Dictionary:
	var result: Dictionary = {}
	var lines: PackedStringArray = text.split("\n", false)
	if lines.is_empty():
		out_errors.append("empty_csv")
		return result
	var header: PackedStringArray = _split_row(lines[0])
	for c: int in range(1, header.size()):
		result[header[c].strip_edges()] = {}
	var re := RegEx.new()
	re.compile(KEY_PATTERN)
	for i: int in range(1, lines.size()):
		var row: PackedStringArray = _split_row(lines[i])
		if row.size() < 2:
			continue
		var key: String = row[0].strip_edges()
		if re.search(key) == null:
			out_errors.append("bad_key:%s" % key)
		for c: int in range(1, mini(row.size(), header.size())):
			var bucket: Dictionary = result[header[c].strip_edges()]
			if bucket.has(key):
				out_errors.append("duplicate_key:%s" % key)
			bucket[key] = row[c]
	return result


static func _split_row(line: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur: String = ""
	var quoted: bool = false
	for ch: String in line.strip_edges(false, true):
		if ch == "\"":
			quoted = not quoted
		elif ch == "," and not quoted:
			out.append(cur)
			cur = ""
		else:
			cur += ch
	out.append(cur)
	return out


## Loads every strings*.csv in the localization dir (one per feature area avoids merge pain).
static func all_csv_paths(dir_path: String = "res://data/localization") -> Array[String]:
	var out: Array[String] = []
	var d: DirAccess = DirAccess.open(dir_path)
	if d != null:
		for f: String in d.get_files():
			if f.begins_with("strings") and f.ends_with(".csv"):
				out.append(dir_path.path_join(f))
	out.sort()
	return out


static func install(dir_path: String = "res://data/localization") -> Array[String]:
	var errs: Array[String] = []
	var merged: Dictionary = {}   # locale -> {key: text}
	for path: String in all_csv_paths(dir_path):
		var tables: Dictionary = parse_csv(FileAccess.get_file_as_string(path), errs)
		for locale: Variant in tables:
			if not merged.has(locale):
				merged[locale] = {}
			var dst: Dictionary = merged[locale]
			var src: Dictionary = tables[locale]
			for k: Variant in src:
				if dst.has(k):
					errs.append("duplicate_key:%s" % str(k))
				dst[k] = src[k]
	for locale: Variant in merged:
		var tr_obj := Translation.new()
		tr_obj.locale = str(locale)
		var bucket: Dictionary = merged[locale]
		for k: Variant in bucket:
			tr_obj.add_message(StringName(str(k)), str(bucket[k]))
		TranslationServer.add_translation(tr_obj)
	TranslationServer.set_locale("en")
	return errs
