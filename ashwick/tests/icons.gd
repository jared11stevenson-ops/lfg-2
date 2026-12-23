extends Node
## Renders the menu pictures. xvfb-run godot --rendering-method mobile res://tests/icons.tscn
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/icons"); var jobs := []
	for f in DirAccess.get_files_at("res://assets/models"):
		if not f.ends_with(".glb"): continue
		var n := f.get_basename(); if n.begins_with("w_") or n.begins_with("i_") or n.begins_with("b_") or n.begins_with("d_") or n in ["wood", "stone", "iron", "cloth", "herbs", "bone", "salt", "seeds", "berries", "hollow"]: jobs.append(n)
	for c in Db.t.classes: jobs.append("h_" + Db.t.classes[c].model)
	for b in Db.t.bosses: jobs.append("h_" + Db.t.bosses[b].model)
	for b in Db.t.house.trophies: if Db.t.enemies.has(b): jobs.append("h_" + Db.t.enemies[b].model)
	if not "all" in OS.get_cmdline_user_args(): jobs = jobs.filter(func(n): return not FileAccess.file_exists("res://assets/icons/%s.png" % n)) # only what is missing
	for n: String in jobs: await shoot(n)
	print("ICONS ", jobs.size()); get_tree().quit()
func shoot(n: String) -> void:
	var big := n.begins_with("b_"); var vp := SubViewport.new(); vp.size = Vector2i(512, 512); vp.own_world_3d = true; vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var we := WorldEnvironment.new(); we.environment = Environment.new(); we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color("8f98b8"); we.environment.ambient_light_energy = 0.7; we.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC; we.environment.tonemap_exposure = 1.05; vp.add_child(we)
	for q in [[Vector3(-38, 32, 0), 1.5, "ffe2b8"], [Vector3(-10, -130, 0), 1.1, "7f9fe8"]]: var l := DirectionalLight3D.new(); l.rotation_degrees = q[0]; l.light_energy = q[1]; l.light_color = Color(q[2]); vp.add_child(l)
	var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; vp.add_child(c); var o: Node3D; RenderingServer.global_shader_parameter_set("player_pos", Vector3(0, -90, 0))
	if n.begins_with("h_"):
		var a := Actor.new(); vp.add_child(a); a.setup(n.substr(2)); a.rotation_degrees.y = 24; o = a; for i in 3: await get_tree().process_frame
		var hb := a.skel.find_bone("head"); var p: Vector3 = a.skel.global_transform * a.skel.get_bone_global_pose(maxi(0, hb)).origin; var ms := a.parts; var top := 0.0
		for m: MeshInstance3D in ms: top = maxf(top, m.get_aabb().end.y)
		if hb < 0: p = Vector3(0, top * 0.8, 0)
		c.size = 0.95 if n != "h_stag" else 1.5; c.position = p + Vector3(0, 0.1, 5); if n == "h_horseman": c.position.x += 0.0
	else:
		o = Models.inst(n); vp.add_child(o); if n.begins_with("w_"): o.basis = Basis(Vector3(0.35, -0.35, 0.87).normalized(), Vector3(-1, 1, 0.8).normalized(), Vector3(1, 1, 0).normalized())
		else: o.rotation_degrees = Vector3(0, 28 if not big else 34, 0)
		var lo := Vector3.INF; var hi := -Vector3.INF; c.rotation_degrees.x = 0 if n.begins_with("w_") else (-24 if big or not n.begins_with("i_") else -14); var inv := c.basis.inverse()
		for m: MeshInstance3D in Models.meshes(o):
			for v in m.mesh.get_faces(): var g := inv * (m.global_transform * v); lo = lo.min(g); hi = hi.max(g)
		c.size = maxf(hi.x - lo.x, hi.y - lo.y) * 1.08; c.position = c.basis * Vector3((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, hi.z + 5)
	c.far = 60; c.make_current(); for i in 3: await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image(); im.resize(160, 160, Image.INTERPOLATE_LANCZOS); im.save_png("res://assets/icons/%s.png" % n); vp.queue_free()
