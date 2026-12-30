extends Node
## Walks into every named place and puts a hand on it. headless: res://tests/places.tscn -- check   pictures: -- outdir id id ...
var bad := 0; var n := 0
func ok(c: bool, s: String) -> void: n += 1; if not c: bad += 1; print("FAIL ", s)
func _ready() -> void:
	var A := OS.get_cmdline_user_args(); var pic := A.size() > 0 and A[0] != "check"; RenderingServer.render_loop_enabled = false; Game.reset() if Game.has_method("reset") else null; Game.pick_class("judge"); Game.hero().level = 6; TownSim.start(); Game.s.settings.gfx = 2 if pic else 0; OS.set_environment("SHAPE", "plain"); if pic: OS.set_environment("WEATHER", "clear")
	for id in (A.slice(1) if A.size() > 1 else PackedStringArray(Db.t.places.keys())):
		var e: Dictionary = Db.t.places[id]; OS.set_environment("PLACE", id); var r := Run.new(); add_child(r); r.set_process(false); r.start({"biome": e.forest, "seed": 11}); r.auto = true; r.grit = null; r.kills = 400; r._cleared(); r.crowd.clear_all(); r.foes.clear()
		var nd := {}; for q in r.forest.nodes: if q.k == "place" and q.id == id: nd = q
		ok(not nd.is_empty(), "%s is in the forest" % id); if nd.is_empty(): continue
		ok(r.forest.push(nd.p.x, nd.p.z, 0.45).distance_to(Vector2(nd.p.x, nd.p.z)) < 0.5, "%s can be reached" % id); ok(r.forest.zones.filter(func(z): return z.has("parts")).size() == 5, "%s: five places" % id)
		r.hero.pos = nd.p; r.cam_p = (nd.p + nd.z.c) * 0.5 if pic else nd.p
		for i in 50: r.step(1 / 60.0, 1 / 60.0)
		ok(r.places.name_ == e.name, "%s says its name" % id)
		if pic: await shot(r, A[0], id + "_a")
		r.hero.in_atk = true; r.act_new = true; for i in 130: r.step(1 / 60.0, 1 / 60.0); if nd.done: break
		if not nd.done: ok(false, "%s hand (%s)" % [id, r.act_node.get("k", "nothing")]); r.places.take(nd)
		ok(Game.s.codex.has("p_" + id), "%s page" % id); ok(not r.loot.res.is_empty(), "%s spoils" % id); r.hero.in_atk = false
		for i in 260: r.step(1 / 60.0, 1 / 60.0); if i % 20 == 0: await get_tree().process_frame
		if pic and OS.has_environment("AFTER"): await shot(r, A[0], id + "_b")
		r.hero.pos = r.forest.zones[0].c; for i in 200: r.step(1 / 60.0, 1 / 60.0)
		r.queue_free(); await get_tree().process_frame
	print("PLACES ", n, " checks, ", bad, " failed"); get_tree().quit()
func shot(r: Run, d: String, nm: String) -> void:
	r.fx.shake = 0; r.msg_t = 0; r.places.show_t = 2.0; r._camera(0.0); if OS.has_environment("UP"): r.cam.position = r.cam_p + Vector3(0, 1, 0.95) * float(OS.get_environment("UP")); r.hud.visible = false
	RenderingServer.render_loop_enabled = true; for i in (3 if nm.ends_with("a") else 24): await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s.png" % [d, nm]); print("PLACES ", nm, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, "k"); RenderingServer.render_loop_enabled = false
