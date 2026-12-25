extends Node3D
## godot --path . res://tests/props.tscn -- out.png cols gap cam_height name...
func _ready() -> void:
	var A := OS.get_cmdline_user_args(); var cols := int(A[1]); var gap := float(A[2]); var n := A.size() - 4; var rows := ceili(float(n) / cols)
	var f := Forest.new(); add_child(f); var b: Dictionary = Db.t.biomes.pines.duplicate(); f.b = b; f.rng.seed = 7; f.mask = Image.create(260, 260, false, Image.FORMAT_RGB8); f._ground(); b.fogd = 0.0; f._atmos()
	for i in n:
		var k := A[i + 4]; var o := Models.inst(k); add_child(o); var y := 0.0
		if k.begins_with("w_"): o.scale = Vector3.ONE * 1.6; o.rotation_degrees = Vector3(0, 90, 90); y = 0.4
		elif k[1] == "_" and k[0] != "b": o.scale = Vector3.ONE * 1.3; y = 1.0
		o.position = Vector3((i % cols - (cols - 1) * 0.5) * gap, y, (i / cols - (rows - 1) * 0.5) * gap)
	var c := Camera3D.new(); add_child(c); c.fov = 40; var h := float(A[3]); c.position = Vector3(0, h, h * 0.95); c.look_at(Vector3(0, 0.8, 0)); c.make_current()
	for i in 24: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(A[0]); get_tree().quit()
