class_name Profile
extends RefCounted
## Cross-run profile (user://profile.dat): lifetime counters, achievements, marks, perks, bestiary. Written in small, infrequent flushes.
static var path := "user://profile.dat"
static var data: Dictionary = {}
static var loaded := false
static var dirty := false

static func load_all() -> void:
	loaded = true; dirty = false; data = {}
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var v: Variant = f.get_var(false)
			if v is Dictionary: data = v
			f.close()

static func save_all() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return
	f.store_var(data, false); f.close(); dirty = false

static func flush() -> void:
	if dirty: save_all()

static func reset_for_tests(test_path: String) -> void:
	path = test_path; data = {}; loaded = true; dirty = false

static func _sec(name: String) -> Dictionary:
	if not loaded: load_all()
	if not data.has(name): data[name] = {}
	return data[name]

static func life(key: String) -> float: return float(_sec("life").get(key, 0.0))
static func add_life(key: String, n: float) -> void: _sec("life")[key] = life(key) + n; dirty = true
static func max_life(key: String, v: float) -> void:
	if v > life(key): _sec("life")[key] = v; dirty = true

static func marks() -> int: return int(_sec("meta").get("marks", 0))
static func add_marks(n: int) -> void: _sec("meta")["marks"] = maxi(marks() + n, 0); dirty = true
static func spend(n: int) -> bool:
	if marks() < n: return false
	add_marks(-n); return true

static func flag(section: String, id: String) -> bool: return bool(_sec(section).get(id, false))
static func set_flag(section: String, id: String) -> void: _sec(section)[id] = true; dirty = true
static func count_flags(section: String) -> int: return _sec(section).size()
static func keys(section: String) -> Array: return _sec(section).keys()
static func get_val(section: String, id: String, def: Variant) -> Variant: return _sec(section).get(id, def)
static func set_val(section: String, id: String, v: Variant) -> void: _sec(section)[id] = v; dirty = true
