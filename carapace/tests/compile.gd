extends SceneTree
# compiles every script; exit code 1 on any failure
func _init() -> void: _go.call_deferred()
func _go() -> void:
	var bad := 0
	for d in ["core", "sim", "view", "ui", "net"]:
		for f in DirAccess.get_files_at("res://src/" + d):
			if f.ends_with(".gd"): var s: GDScript = load("res://src/%s/%s" % [d, f]); if s == null or not s.can_instantiate(): bad += 1; print("BAD ", f)
	# GDScript binds else/elif to the LAST inline `if` on the line above; refuse that shape everywhere
	var head := RegEx.create_from_string("^(\\t*)(if|elif|else|for|while)\\b"); var tail := RegEx.create_from_string("^(\\t*)(else|elif)\\b"); var ifs := RegEx.create_from_string("(^\\t*|[;:] *)(if|elif) [^;]*?(?=:)")
	for d in ["src/core", "src/sim", "src/view", "src/ui", "src/net", "tests"]:
		for f in DirAccess.get_files_at("res://" + d):
			if not f.ends_with(".gd"): continue
			var l := FileAccess.get_file_as_string("res://%s/%s" % [d, f]).split("\n")
			for i in l.size() - 1:
				var h := head.search(l[i]); var t := tail.search(l[i + 1])
				if h and t and h.get_string(1) == t.get_string(1) and ifs.search_all(l[i]).size() > (0 if h.get_string(2) in ["for", "while", "else"] else 1): bad += 1; print("DANGLING ELSE %s:%d" % [f, i + 1])
	print("compile: ", "ok" if bad == 0 else "%d bad" % bad); quit(mini(bad, 1))
