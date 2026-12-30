extends Node
## The hill (world/massif.gd). headless: res://tests/hill.tscn -- check      pictures: -- outdir spot...   spots: bowl north south east west arch top
var bad := 0; var n := 0
func ok(c: bool, s: String) -> void: n += 1; if not c: bad += 1; print("FAIL ", s)
func go(sd: int, horde: bool) -> Run:
	var r := Run.new(); add_child(r); r.set_process(false); r.start({"biome": "pines", "seed": sd}); r.auto = true
	if not horde: r.kills = 400; r._cleared(); r.crowd.clear_all(); r.foes.clear()
	return r
func _ready() -> void:
	var A := OS.get_cmdline_user_args(); var pic := A[0] != "check"; RenderingServer.render_loop_enabled = false; Game.pick_class("judge"); Game.hero().level = 6; TownSim.start(); Game.s.settings.gfx = 2 if pic else 0; OS.set_environment("SHAPE", "plain"); OS.set_environment("PLACE", "cut")
	if pic: OS.set_environment("WEATHER", "clear"); await shots(A)
	else: for sd in ([3, 11, 27, 58, 90, 123] if A.size() < 2 else Array(A.slice(1)).map(func(x): return int(x))): await check(sd)
	print("HILL ", n, " checks, ", bad, " failed"); get_tree().quit()
func check(sd: int) -> void:
	var t0 := Time.get_ticks_msec(); var r := go(sd, true); var h := r.forest.hill; var ms := Time.get_ticks_msec() - t0; ok(h != null, "a hill"); ok(h.count > 90 and h.count < 1200, "%d stones" % h.count); ok(h.arch != Vector3.INF, "an arch, seed %d" % sd)
	var off := 0; var seen := 0
	for m in h.get_children(): if m.has_meta("soil"): # what is drawn has to be what the feet are told
		for v in (m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array): var w: Vector3 = m.position + v; seen += 1; if absf(maxf(0.0, w.y) - h.ground(w.x, w.z)) > 0.05: off += 1
	ok(seen > 2000 and off < seen * 0.02, "soil drawn where it is, %d of %d wrong" % [off, seen])
	var rock := 0; var hid := 0; var opn := 0; var tall := 0.0; var in_ := 0
	for k in Massif.N * Massif.N:
		if h.sd[k] < 0: rock += 1; tall = maxf(tall, h.top[k]); if h.top[k] < 0.25: in_ += 1
		if h.sd[k] < 0.5 or k / Massif.N > Massif.N - 14: continue
		opn += 1; for s in range(1, 13): if h.top[k + s * Massif.N] > s * 1.0 + 1.1: hid += 1; break # would the camera, looking down at 45 degrees, lose a man standing here?
	ok(rock > 500, "%d m2 of rock" % rock); ok(tall > 6, "%.1f m tall" % tall); ok(hid < opn * 0.04, "hidden ground %d of %d" % [hid, opn]); ok(in_ < rock * 0.06, "bald patches %d of %d" % [in_, rock])
	var hero := r.hero; var deep := 0 # walk hard at the rock from everywhere
	for w in 60:
		var a := w * TAU / 60; hero.pos = h.c + Vector3(0, 0, 3); var stuck := false
		for i in 120: var q := r.forest.push(hero.pos.x + cos(a) * 0.4, hero.pos.z + sin(a) * 0.4, 0.45); hero.pos = Vector3(q.x, 0, q.y); if h.dist(q.x, q.y) < 0.1: stuck = true
		if stuck: deep += 1
	ok(deep == 0, "walked into rock %d times" % deep)
	for w in 40: var a := w * 2.4; var q := r.forest.push(h.c.x + cos(a) * (12 + w * 0.4), h.c.z + sin(a) * (12 + w * 0.4), 0.45); ok(h.dist(q.x, q.y) > -0.2, "thrown clear")
	for x in r.forest.nodes: ok(h.dist(x.p.x, x.p.z) > 0.2, "%s is not in the rock (%.1f)" % [x.k, h.dist(x.p.x, x.p.z)])
	hero.pos = h.c + Vector3(0, 0, 3); hero.st.max_hp = 1e9; hero.hp = 1e9; r.crowd.clear_all(); for i in 120: var a := i * TAU / 120; r.crowd.spawn("shambler", h.c.x + cos(a) * 24, h.c.z + sin(a) * 24)
	var c := r.crowd; var up := 0; for i in c.n: if c.gy[i] > 1.5: up += 1
	r.grit = null; r.auto = true; for i in 60 * 12: hero.pos = h.c + Vector3(0, 0, 3); c.step(1 / 60.0); if i % 120 == 0: await get_tree().process_frame
	var near := 0; var lost := 0; for i in c.n: if c.st[i] == 1: if Vector2(c.px[i] - hero.pos.x, c.pz[i] - hero.pos.z).length() < 9: near += 1; if c.gy[i] > 0.5 and h.dist(c.px[i], c.pz[i]) > 1.0: lost += 1
	c.clear_all(); var arch := ""; for id in Db.t.enemies: if Db.t.enemies[id].get("behavior", "") == "ranged" and arch == "" and not Db.t.enemies[id].get("elite", false): arch = id
	if arch != "": # archers may not stay up there
		for k in Massif.N * Massif.N: if h.sd[k] < -1.0 and h._at(k).distance_to(h.c) < 17 and k % 9 == 0: c.spawn(arch, h._at(k).x, h._at(k).z)
		for i in 60 * 12: hero.pos = h.c + Vector3(0, 0, 3); c.step(1 / 60.0)
		var perched := 0; for i in c.n: if c.st[i] == 1 and c.gy[i] > 0.6: perched += 1
		ok(c.alive > 5 and perched == 0, "%d of %d %s still on the rocks" % [perched, c.alive, arch]); c.clear_all()
	r.drops.clear(); for k in range(0, Massif.N * Massif.N, 37): if h.sd[k] < 0: r.drops.append({"p": h._at(k), "k": "bone", "n": 1, "t": 0.0})
	var nd := r.drops.size(); hero.pos = r.forest.zones[4].c; r.step(1 / 60.0, 1 / 60.0); var inrock := 0; for o in r.drops: if h.dist(o.p.x, o.p.z) < 0.3: inrock += 1
	ok(nd > 20 and inrock == 0, "%d of %d pickups in the rock" % [inrock, nd])
	ok(up > 20, "%d start on the rocks" % up); ok(near > c.alive * 0.8, "%d of %d came down" % [near, c.alive]); ok(lost == 0, "%d walk on air" % lost)
	ok(h.mouths.size() > 0, "water comes out somewhere"); ok(h.ribs.size() > 5, "%d ridges" % h.ribs.size())
	for x in r.forest.nodes: var q := r.forest.push(x.p.x, x.p.z, 0.4); ok(q.distance_to(Vector2(x.p.x, x.p.z)) < 1.8, "%s can be reached (%.1f)" % [x.k, q.distance_to(Vector2(x.p.x, x.p.z))])
	var over := Vector3(-sin(h.strike), 0, cos(h.strike)); var through := 0; var sent := 0
	for p: Vector3 in h.ribs.slice(0, 4): # the horde on one side of a ridge, the hero on the other
		c.clear_all(); for i in 40: c.spawn("shambler", p.x + over.x * 13 + (i % 8 - 4) * 1.2, p.z + over.z * 13 + (i / 8 - 2) * 1.2)
		for i in 60 * 14: hero.pos = p - over * 9; c.step(1 / 60.0)
		for i in c.n: if c.st[i] == 1: sent += 1; through += int(Vector2(c.px[i] - hero.pos.x, c.pz[i] - hero.pos.z).length() < 9)
	c.clear_all(); ok(through > sent * 0.85, "%d of %d got past a ridge" % [through, sent])
	print("seed %d: %d stones, %d m2, %.1f m tall, hidden %d/%d, %d/%d came down, built in %d ms" % [sd, h.count, rock, tall, hid, opn, near, c.alive, ms]); r.queue_free(); await get_tree().process_frame
func shots(A: PackedStringArray) -> void:
	var r := go(11, OS.has_environment("HORDE")); var h := r.forest.hill
	for s in A.slice(1):
		var p := h.c + Vector3(0, 0, 0.5); var want: float = {"north": -PI / 2, "south": PI / 2, "east": 0.0, "west": PI}.get(s, 99.0)
		if s.begins_with("edge"):
			var e: float = {"edge1": 2.5, "edge2": -0.7, "edge3": 0.6}[s]; var q := 44.0
			while q > 20 and h.dist(h.c.x + cos(e) * q, h.c.z + sin(e) * q) > 2.0: q -= 0.5
			p = h.c + Vector3(cos(e), 0, sin(e)) * q
		if s.begins_with("rib"): p = h.ribs[int(s.substr(3))] + Vector3(0.5, 0, 2.5)
		elif s == "arch": p = h.arch + (h.arch - h.c).normalized() * -7.0
		elif want < 9: var best := 9.0; for i in 72: var a := i * TAU / 72; var q := h.c + Vector3(cos(a), 0, sin(a)) * 17.0; if h.dist(q.x, q.z) > 2.5 and absf(angle_difference(a, want)) < best: best = absf(angle_difference(a, want)); p = q
		r.hero.pos = p; r.cam_p = p; r.hero.iframe = 99
		if OS.has_environment("HORDE"): r.crowd.clear_all(); for i in 170: var a := i * 2.4; var q := 7.0 + 17.0 * sqrt(i / 170.0); r.crowd.spawn(["shambler", "ghoul", "wolf"][i % 3], p.x + cos(a) * q, p.z + sin(a) * q)
		for i in (int(OS.get_environment("HORDE")) if OS.has_environment("HORDE") else 100): r.step(1 / 60.0, 1 / 60.0); r.hero.hp = r.hero.st.max_hp; if i % 20 == 0: await get_tree().process_frame
		if OS.has_environment("HORDE"): var v := 0; var hi := 0; for i in r.crowd.n: if r.crowd.st[i] == 1 and absf(r.crowd.px[i] - p.x) < 10 and absf(r.crowd.pz[i] - p.z) < 8: v += 1; hi += int(r.crowd.gy[i] > 1.0)
		if OS.has_environment("HORDE"): print("HILL alive ", r.crowd.alive, " phase ", r.phase, " spot ", p, " hero ", r.hero.pos, " at0 ", r.crowd.px[0], ",", r.crowd.pz[0], ",", r.crowd.gy[0], " types ", r.crowd.types.map(func(t): return t.name))
		r.fx.shake = 0; r.msg_t = 0; r._camera(0.0); if s == "top": r.cam.position = r.cam_p + Vector3(0, 31, 30); r.forest.env.fog_enabled = false; r.hud.visible = false
		RenderingServer.render_loop_enabled = true; for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/hill_%s.png" % [A[0], s]); print("HILL ", s, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, "k"); RenderingServer.render_loop_enabled = false
