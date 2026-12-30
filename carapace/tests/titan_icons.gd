extends Node
# portraits of the titans, from the real models: godot tests/titan_icons.tscn
func _ready() -> void:
	for i in 4:
		var v := SubViewport.new(); v.size = Vector2i(256, 256); v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(v); var we := WorldEnvironment.new(); var e := Environment.new(); we.environment = e; var sky := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.sky_top_color = Color(.35, .42, .5); pm.sky_horizon_color = Color(.9, .75, .55); sky.sky_material = pm; e.sky = sky; e.background_mode = Environment.BG_CLEAR_COLOR; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.tonemap_mode = Environment.TONE_MAPPER_ACES; v.add_child(we)
		for d in [[Vector3(-35, 40, 0), Color(1, .9, .75), 2.4], [Vector3(-10, 215, 0), Color(.5, .75, 1), 1.8]]: var l := DirectionalLight3D.new(); l.rotation_degrees = d[0]; l.light_color = d[1]; l.light_energy = d[2]; v.add_child(l)
		var T := Titans.at(i); var s := TitanSim.new(); s.setup_titan(T, Titans.stats(i), [{"stats": Data.stats({"species": "goliarch", "level": 5, "gear": {}}), "gauge": 0}], 1); s.f[0].locked = false; var b := TitanRig.new(); v.add_child(b); b.build_titan(i, s); b.plant(); b.rotation.y = -.5; b.plant(); for k in 40: b.idle(); b.animate(.03)
		var c := Camera3D.new(); v.add_child(c); c.fov = 26; var S: float = T.scale; var y: float = [.95, .72, .72, 1.25][i]; c.look_at_from_position(Vector3(0, y + .35, [8.0, 7.9, 8.6, 8.2][i]) * S, Vector3(0, y, .2) * S); c.current = true
		for k in 5: await get_tree().process_frame
		v.get_texture().get_image().save_png("res://assets/icons/titan_%s.png" % T.key); v.queue_free()
	get_tree().quit()
