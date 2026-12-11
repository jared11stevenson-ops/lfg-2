extends SceneTree
## Usage: godot --headless --path . -s tools/run_tests.gd [-- filter]
## Discovers tests/**/test_*.gd, runs every test_* method, exits nonzero on failure.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var filter: String = ""
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var files: Array[String] = []
	_collect("res://tests", files)
	files.sort()
	var total: int = 0
	var failed: int = 0
	var assertions: int = 0
	for path: String in files:
		if filter != "" and not path.contains(filter):
			continue
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			print("FAIL (load) %s" % path)
			failed += 1
			continue
		for m: Dictionary in script.get_script_method_list():
			var method_name: String = str(m["name"])
			if not method_name.begins_with("test_"):
				continue
			var inst: Variant = script.new()
			var tc: TestCase = inst
			total += 1
			tc.call(method_name)
			assertions += tc.assertions
			if tc.failures.is_empty():
				print("  ok   %s::%s" % [path.get_file(), method_name])
			else:
				failed += 1
				print("  FAIL %s::%s" % [path.get_file(), method_name])
				for msg: String in tc.failures:
					print("       - %s" % msg)
	print("\n%d tests, %d assertions, %d failed" % [total, assertions, failed])
	quit(1 if failed > 0 or total == 0 else 0)


func _collect(dir_path: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_collect(dir_path.path_join(sub), out)
	for f: String in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
