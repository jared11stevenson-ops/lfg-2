extends Node
# renders portraits, gear icons and the launcher icon from the real models
func stage(size: int, sun := 2.4) -> SubViewport:
	var v := SubViewport.new(); v.size = Vector2i(size, size); v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(v)
	var we := WorldEnvironment.new(); var e := Environment.new(); we.environment = e; var sky := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.sky_top_color = Color(.35, .42, .5); pm.sky_horizon_color = Color(.9, .75, .55); sky.sky_material = pm; e.sky = sky; e.background_mode = Environment.BG_CLEAR_COLOR; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; e.tonemap_mode = Environment.TONE_MAPPER_ACES; v.add_child(we)
	for d in [[Vector3(-35, 40, 0), Color(1, .9, .75), sun], [Vector3(-10, 215, 0), Color(.5, .75, 1), 1.8]]: var l := DirectionalLight3D.new(); l.rotation_degrees = d[0]; l.light_color = d[1]; l.light_energy = d[2]; v.add_child(l)
	return v
func shoot(v: SubViewport, path: String) -> void:
	for i in 5: await get_tree().process_frame
	v.get_texture().get_image().save_png(path); v.queue_free()
func _ready() -> void:
	var only := OS.get_cmdline_user_args()   # names to redo, or everything
	for sp in Data.SPECIES:
		if only.size() and sp not in only: continue
		var v := stage(256); var b := BugRig.new(); v.add_child(b); b.build({"species": sp, "gear": {}}); b.rotation.y = -.45; for i in 40: b.idle(false); b.animate(.03)
		var c := Camera3D.new(); v.add_child(c); c.fov = 24; var y: float = b.bone_pos("head").y + ({"goliarch": .16, "manthrax": .16, "lunath": .16, "scarabast": .20, "phasmora": .16, "lampyra": .0}.get(sp, .06) as float); c.look_at_from_position(Vector3(0, y + .1, {"goliarch": 3.5, "stagmaw": 3.5, "scarabast": 3.7, "phasmora": 3.5}.get(sp, 3.0)), Vector3(0, y, .15)); c.current = true; await shoot(v, "res://assets/icons/%s.png" % sp)
	for k in Data.GEAR:
		if k == "claws" or (only.size() and k not in only): continue
		var v := stage(192); var g: Dictionary = Data.GEAR[k]; var grp: String = "relics" if g.has("relic") else "weapons" if g.slot == "weapon" else ("mutations" if g.slot in ["crown", "dorsal", "tail"] else "armour"); var n: Node3D = load("res://assets/gear/%s.glb" % k).instantiate(); var h := Node3D.new(); v.add_child(h); h.add_child(n)
		var m: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]; var mt := BugRig.material("gear", grp).duplicate() as ShaderMaterial; mt.set_shader_parameter("glow_color", Color("ffb23c")); mt.set_shader_parameter("tint", Color(1.25, 1.15, 1.0)); m.material_override = mt; var bb := m.mesh.get_aabb(); n.position = -bb.get_center(); var r := bb.size.length() * .5
		h.rotation = Vector3(0, -1.15 if g.slot == "weapon" else (.5 if g.slot != "dorsal" and g.slot != "tail" else 2.2), 0); if g.slot == "weapon": h.rotation.z = -.7
		var c := Camera3D.new(); v.add_child(c); c.fov = 20; c.look_at_from_position(Vector3(0, r * .5, r / sin(deg_to_rad(10)) * 1.0), Vector3.ZERO); c.current = true; await shoot(v, "res://assets/icons/%s.png" % k)
	if only.size(): get_tree().quit(); return
	for j in [["icon", false], ["icon_fg", true]]:
		var v := stage(432, 3.0); var b := BugRig.new(); v.add_child(b); b.build({"species": "goliarch", "gear": {}}); b.rotation.y = -.55; for i in 40: b.idle(false); b.animate(.03)
		var c := Camera3D.new(); v.add_child(c); c.fov = 26; c.look_at_from_position(Vector3(0, 2.0, 4.3 if not j[1] else 6.0), Vector3(0, 1.95, .15)); c.current = true
		if not j[1]: var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(9, 9); q.mesh = qm; var sm := StandardMaterial3D.new(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.albedo_color = Color("c9822a"); q.material_override = sm; q.position = Vector3(0, 2, -3); v.add_child(q)
		await shoot(v, "res://assets/tex/%s.png" % j[0])
	get_tree().quit()
