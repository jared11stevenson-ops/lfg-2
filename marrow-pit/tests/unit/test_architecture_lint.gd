extends TestCase
## Enforces CLAUDE.md architecture rules by scanning source files.

func _scripts(dir_path: String, out: Array[String]) -> void:
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return
	for sub: String in d.get_directories():
		_scripts(dir_path.path_join(sub), out)
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir_path.path_join(f))

func test_core_has_no_global_random() -> void:
	var files: Array[String] = []
	_scripts("res://core", files)
	var re := RegEx.new()
	re.compile("\\b(randi|randf|randi_range|randf_range|randomize|shuffle)\\s*\\(")
	for p: String in files:
		var src: String = FileAccess.get_file_as_string(p)
		assert_true(re.search(src) == null, "global RNG in %s" % p)

func test_core_does_not_touch_scene_tree_or_autoloads() -> void:
	var files: Array[String] = []
	_scripts("res://core", files)
	var re := RegEx.new()
	re.compile("(extends\\s+(Node|Control|Node2D|CanvasItem)\\b|\\b(GameState|EventBus|SaveService|SceneRouter|Settings|ContentDB)\\.)")
	for p: String in files:
		var src: String = FileAccess.get_file_as_string(p)
		assert_true(re.search(src) == null, "core layering violation in %s" % p)

func test_autoload_count_within_budget() -> void:
	var cfg := ConfigFile.new()
	cfg.load("res://project.godot")
	var keys: PackedStringArray = cfg.get_section_keys("autoload")
	assert_true(keys.size() <= 8, "autoloads: %d" % keys.size())

func test_event_bus_signals_are_past_tense() -> void:
	var src: String = FileAccess.get_file_as_string("res://autoload/event_bus.gd")
	var re := RegEx.new()
	re.compile("signal\\s+(\\w+)")
	var past := RegEx.new()
	past.compile("(ed|ged|ted|ded|d|saved|loaded|started)$")
	for m: RegExMatch in re.search_all(src):
		assert_true(past.search(m.get_string(1)) != null, "not past tense: %s" % m.get_string(1))

func test_strict_typing_enforced() -> void:
	assert_eq(int(ProjectSettings.get_setting("debug/gdscript/warnings/untyped_declaration")), 2)
	assert_eq(int(ProjectSettings.get_setting("debug/gdscript/warnings/unsafe_method_access")), 2)
