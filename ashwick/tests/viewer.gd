extends Node3D
# dev contact sheet: godot res://tests/viewer.tscn -- out.png name[:anim[:t]] ...
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var n := a.size() - 1; var cols: int = mini(n, 7)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color("2a2e38"); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color("7080a8"); e.environment.ambient_light_energy = 0.7; e.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC; add_child(e)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 35, 0); l.light_energy = 1.7; l.light_color = Color("ffe0b8"); add_child(l)
	var sp := 2.4; var big := false
	for i in n:
		var q := a[i + 1].split(":"); var node: Node3D
		if q[0].begins_with("b_") or q[0] in ["pine0", "willow0", "ash0", "shrine", "cabin", "gate", "ruin", "willow1", "pine1", "ash1"]: sp = 9.0; big = true
		if ResourceLoader.exists(Models.path(q[0])) and Models.scene(q[0]).instantiate().find_children("*", "AnimationPlayer", true, false).size() > 0:
			var ac := Actor.new(); add_child(ac); ac.setup(q[0]); node = ac
			if q.size() > 3: ac.weapon(q[3])
			if q.size() > 1: ac.play(q[1], 1, 0); ac.up.seek(float(q[2]), true); ac.low.seek(float(q[2]), true); ac.up.pause(); ac.low.pause()
		else: node = Models.inst(q[0]); add_child(node)
		node.position = Vector3((i % cols - (cols - 1) / 2.0) * sp, -(i / cols) * sp * 1.15, 0); node.rotation_degrees.y = 28
	var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; var rows := ceilf(float(n) / cols); c.size = maxf(rows * sp * 1.15, cols * sp * 720.0 / 1560.0); add_child(c); c.rotation_degrees.x = -14; c.position = Vector3(0, -(rows - 1) * sp * 0.57 + (4.0 if big else 1.2), 0) + c.basis.z * 40; c.far = 100
	for i in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0]); get_tree().quit()
