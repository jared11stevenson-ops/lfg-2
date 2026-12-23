extends SceneTree
## Renders hero key art used on the in-game billboards.
func _init() -> void: run.call_deferred()
func run() -> void:
	root.size = Vector2i(900, 900); var out := OS.get_cmdline_user_args()[0]
	var w := Node3D.new(); root.add_child(w); var e := WorldEnvironment.new(); var v := Environment.new(); v.background_mode = Environment.BG_COLOR; v.background_color = Color(0, 0, 0); v.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; v.ambient_light_color = Color(.4, .5, .7); v.ambient_light_energy = .25; v.tonemap_mode = Environment.TONE_MAPPER_AGX; e.environment = v; w.add_child(e)
	var L := []; for i in 3: var l := DirectionalLight3D.new(); l.rotation_degrees = [Vector3(-38, 205, 0), Vector3(-15, 60, 0), Vector3(-20, -40, 0)][i]; l.light_energy = [2.2, 2.6, 2.0][i]; w.add_child(l); L.append(l)
	var bg := MeshInstance3D.new(); bg.mesh = QuadMesh.new(); bg.mesh.size = Vector2(30, 30); var m := StandardMaterial3D.new(); m.shading_mode = 0; m.albedo_color = Color(0, 1, 0); bg.material_override = m; bg.position.z = 6; bg.rotation.y = PI; w.add_child(bg)
	var c := Camera3D.new(); w.add_child(c); c.fov = 30
	for x in [["ballast", 2.05, 3.6, Vector3(-.45, -.3, -.25), Vector3(.45, -.3, -.25)], ["glasswing", 1.52, 2.6, Vector3(-.3, -.35, -.1), Vector3(.12, .12, -.35)], ["marquee", 1.55, 3.0, Vector3(-.62, .3, -.25), Vector3(.62, .3, -.25)], ["ines", 1.42, 2.2, Vector3(-.2, -.3, -.1), Vector3(.2, -.3, -.1)]]:
		var h := Humanoid.new().setup(x[0]); w.add_child(h); h.pose_hands(x[3], x[4]); h.hand_w = 1; h.aim_dir = Vector3(.18, .03, -1); h.rotation.y = .22; L[1].light_color = Color(.5, .8, 1); L[2].light_color = Color(1, .6, .35)
		c.position = Vector3(0, x[1], -x[2]); c.look_at(Vector3(0, x[1] - .03, 0)); for i in 5: await process_frame
		root.get_texture().get_image().save_png("%s/p_%s.png" % [out, x[0]]); h.free()
	quit()
