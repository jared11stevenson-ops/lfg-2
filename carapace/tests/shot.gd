extends Node3D
# art review: godot --path . tests/shot.tscn -- out.png name name ...
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var names := a.slice(1)
	var env := Environment.new(); var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sky := Sky.new(); var pm := ProceduralSkyMaterial.new(); sky.sky_material = pm
	pm.sky_top_color = Color(.25,.32,.45); pm.sky_horizon_color = Color(.85,.7,.5); pm.ground_horizon_color = Color(.4,.3,.2); pm.ground_bottom_color = Color(.1,.08,.06)
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(.10,.10,.12); env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.glow_enabled = true; env.ambient_light_energy = .7
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-42,35,0); l.light_energy = 2.2; l.light_color = Color(1,.92,.8); l.shadow_enabled = true; add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-15,200,0); l2.light_energy = 1.4; l2.light_color = Color(.5,.7,1); add_child(l2)
	var i := 0
	for n in names:
		var k := n.split(":"); var dir := "bugs"; if k.size() > 2: dir = k[2]
		var s: Node3D = load("res://assets/%s/%s.glb" % [dir, k[0]]).instantiate(); add_child(s)
		s.position.x = (i - (names.size()-1)*.5) * 1.75; s.rotation_degrees.y = float(k[1]) if k.size() > 1 else -25.0
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/chitin.gdshader")
		for t in ["col","orm","nrm"]: m.set_shader_parameter("tex_"+t, load("res://assets/%s/%s_%s.png" % [dir, k[0], t]))
		for c in s.find_children("*","MeshInstance3D",true,false): c.material_override = m
		i += 1
	var cam := Camera3D.new(); add_child(cam); cam.fov = 28; var d := 2.6 + names.size()*1.35
	cam.look_at_from_position(Vector3(0,1.5,d), Vector3(0,1.12,0)); cam.current = true
	for f in 8: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(a[0]); get_tree().quit()
