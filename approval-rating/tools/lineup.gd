extends SceneTree
## Renders a character line-up: godot -s tools/lineup.gd -- <out.png>
func _init() -> void: run.call_deferred()
func run() -> void:
	root.size = Vector2i(1200, 600); var w := Node3D.new(); root.add_child(w)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.05, .055, .07); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.5, .6, .8); e.environment.ambient_light_energy = .35; e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; e.environment.glow_enabled = true; e.environment.ssao_enabled = false; w.add_child(e)
	for d in [[Vector3(-35, -35, 0), Color(1, .9, .78), 1.8], [Vector3(-20, 160, 0), Color(.4, .6, 1), 2.2]]:
		var l := DirectionalLight3D.new(); l.rotation_degrees = d[0]; l.light_color = d[1]; l.light_energy = d[2]; l.shadow_enabled = true; w.add_child(l)
	var fl := MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(40, 40); w.add_child(fl)
	var names := ["ines", "guard", "heavy", "sidekick", "ballast", "glasswing", "marquee"]; var x := -4.6
	for i in 7:
		var h := Humanoid.new().setup(names[i]); w.add_child(h); h.position = Vector3(x, 0, 0); x += [1.35, 1.5, 1.45, 1.6, 1.75, 1.4, 1][i]; h.rotation.y = PI + .25
		h.aim_dir = -h.global_basis.z
		if i < 3: h.armed = true; h.aiming = 1.0
		if i == 3: h.velocity = -h.global_basis.z * 6.5
		if i == 6: h.pose_hands(Vector3(-.75, .25, -.2), Vector3(.75, .25, -.2))
	var c := Camera3D.new(); w.add_child(c); c.position = Vector3(0, 1.5, 7.6); c.fov = 38; c.look_at(Vector3(0, 1.15, 0))
	for i in 10: await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	c.fov = 30
	var k := 0
	for v in [Vector3(-4.6, 1.5, 1.35), Vector3(3.2, 1.7, 1.4)]:
		c.position = v; c.look_at(v - Vector3(0, .05, 1)); c.fov = 45
		for i in 3: await process_frame
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].replace(".png", "_%d.png" % k)); k += 1
	quit()
