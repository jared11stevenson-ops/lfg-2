extends SceneTree
# compiles every script; exit code 1 on any failure
func _init() -> void: _go.call_deferred()
func _go() -> void:
	var bad := 0
	for d in ["core", "sim", "view", "ui", "net"]:
		for f in DirAccess.get_files_at("res://src/" + d):
			if f.ends_with(".gd"): var s: GDScript = load("res://src/%s/%s" % [d, f]); if s == null or not s.can_instantiate(): bad += 1; print("BAD ", f)
	print("compile: ", "ok" if bad == 0 else "%d bad" % bad); quit(mini(bad, 1))
