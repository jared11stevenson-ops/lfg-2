class_name Habitat
extends Node3D
## One region's habitat, alive: residents wander, eat, rest and work at whatever they were told to train.
signal picked(b: Dictionary)
const PROPS := ["ram_post", "bone_gauntlet", "lantern_spring", "wind_rings"]
const POST := Vector3(-2.7, 0, -1.7); const BOWL := Vector3(2.5, 0, 1.5)
const NESTS := [Vector3(1.1, 0, -4.4), Vector3(-5.6, 0, -3.9), Vector3(4.1, 0, -2.7), Vector3(-6.4, 0, -.6), Vector3(5.4, 0, .4), Vector3(-1.6, 0, -5.6)]
var index := 0; var arena: ArenaSet; var cam: Camera3D; var fx: Fx; var pets: Array = []; var sel := -1; var clock := 0.0; var mark: MeshInstance3D; var drill := false; var shift := 1.5; var rng := RandomNumberGenerator.new(); var low := 0.0

func start(i: int, bugs: Array, level: int, room: int) -> void:
	index = i; var r: Dictionary = Data.REGIONS[i].duplicate(); r.fog_d *= .7; r.sun_rot = Vector3(-42, 34, 0); r.amb = maxf(r.amb, .85); arena = ArenaSet.new(); add_child(arena); arena.light(r); arena.ground(80.0, float(i)); arena.sun.directional_shadow_max_distance = 22; rng.seed = 40 + i
	var st := ArenaSet.env_mat("stone", r.stone, r.ember); var fl := ArenaSet.env_mat("flora", r.flora, r.ember, .35); var sm := ArenaSet.env_mat("station", [Color("e8d8b8"), Color("f4e6cc"), Color("b8c8d8"), Color("e8c890")][i], r.ember)
	match i:   # a bowl of cover behind the bugs, open toward the camera
		0: arena.many("root_arch", ArenaSet.env_mat("flora", Color("8a6a4a"), r.ember, .85), [ArenaSet.at(PI, 9.5, 2.6), ArenaSet.at(PI + .95, 11, 2.2), ArenaSet.at(PI - .95, 11, 2.4)]); arena.many("giant_mushroom", ArenaSet.env_mat("flora", Color("d8925a"), r.ember), _back(6, 9.0, 1.3), false)
		1: arena.many("rib_bones", ArenaSet.env_mat("flora", Color("e9dcc0"), r.ember), [ArenaSet.at(PI, 10.5, 3.4, 0, false, PI / 2), ArenaSet.at(PI + 1.0, 11, 2.4), ArenaSet.at(PI - 1.0, 11, 2.4)]); arena.many("broken_column", st, _back(5, 8.6, .8))
		2: arena.many("giant_mushroom", ArenaSet.env_mat("flora", Color("7f9be0"), r.ember), _back(8, 8.6, 1.2) + _back(5, 13, 3.0), false); arena.many("boulder", st, _back(6, 8.0, .9))
		_: arena.many("amber_cluster", fl, _back(6, 8.8, 1.0) + _back(5, 13, 2.8), false); arena.many("broken_column", st, _back(5, 8.4, 1.0))
	arena.many("boulder", st, _back(5, 7.6, .5) + [Transform3D(Basis().scaled(Vector3(.5, .4, .5)), Vector3(5.6, 0, 2.6))])
	var g := []; for k in 70: var a := rng.randf() * TAU; var d := rng.randf_range(6.2, 13.0); if i != 1 or k % 4 == 0: if cos(a) < .35 or d > 9: g.append(ArenaSet.at(a, d, rng.randf_range(.28, .6), 0, false, rng.randf() * TAU))
	arena.grass(g, (r.flora as Color).lerp(Color("7fa050"), .35)); arena._motes(r)
	arena.many(PROPS[i], sm, [Transform3D(Basis(Vector3.UP, .55).scaled(Vector3.ONE * (.92 + .05 * level)), POST)]); arena.many("nectar_bowl", sm, [Transform3D(Basis().scaled(Vector3.ONE * 1.1), BOWL)])
	var ns := []; for k in room: ns.append(Transform3D(Basis(Vector3.UP, atan2(-NESTS[k].x, 3.0 - NESTS[k].z)).scaled(Vector3.ONE * 1.15), NESTS[k]))
	arena.many("nest", sm, ns)
	if level: var br := []; for k in level: var p := Vector3([-4.6, .2, 3.3][k], 0, [.9, -3.1, -.9][k]); br.append(Transform3D(Basis().scaled(Vector3.ONE * .8), p)); arena._fire(p + Vector3(0, 1.08, 0), r.ember); arena.many("brazier", st, br) if k == level - 1 else null
	fx = Fx.new(); add_child(fx); mark = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2.ONE * 2.2; mark.mesh = pm; var mm := ShaderMaterial.new(); mm.shader = load("res://shaders/ring.gdshader"); mm.set_shader_parameter("color", Color(Ui.AMBER, .9)); mm.set_shader_parameter("t", .35); mark.material_override = mm; mark.visible = false; mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mark)
	cam = Camera3D.new(); cam.fov = 40; cam.far = 90; add_child(cam); cam.current = true; for b in bugs: add_pet(b)
	_process(0.0)
func _back(n: int, rad: float, s: float) -> Array:
	var o := []; for k in n: o.append(ArenaSet.at(PI + lerpf(-1.5, 1.5, (k + rng.randf_range(.2, .8)) / n), rad + rng.randf_range(-.6, 1.2), s * rng.randf_range(.75, 1.25), 0, false, rng.randf() * TAU))
	return o
## The egg: grown in code, lit from inside, and livelier the closer it is.
var egg: MeshInstance3D; var egg_m: StandardMaterial3D; var egg_k := 0.0; const EGG := Vector3(1.1, 0, -4.4)
func set_egg(e: Dictionary) -> void:
	if e.is_empty(): if egg: egg.queue_free(); egg = null
	if e.is_empty(): return
	egg_k = 1.0 - float(e.left) / Data.EGG_DAYS; if egg: return
	var sp: Dictionary = Data.SPECIES[e.kid.species]; egg = MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = .52; sm.height = 1.36; sm.radial_segments = 32; sm.rings = 18; egg.mesh = sm; egg_m = StandardMaterial3D.new(); egg_m.albedo_color = Color("f1e3c4").lerp(sp.film_a, .35); egg_m.roughness = .28; egg_m.normal_enabled = true; egg_m.normal_texture = load("res://assets/tex/ground_nrm.png"); egg_m.normal_scale = .5; egg_m.uv1_scale = Vector3(2, 1, 1); egg_m.rim_enabled = true; egg_m.rim = .7; egg_m.emission_enabled = true; egg_m.emission = sp.glow; egg.material_override = egg_m; add_child(egg)
func hatch_fx(b: Dictionary) -> void:
	var g: Color = Data.SPECIES[b.species].glow; var at := EGG + Vector3(0, .8, 0); fx.burst("star", at, Color(1, .95, .8), Vector3.UP, 3.0); fx.burst("petal", at, Color(g, .9), Vector3.UP, 1.6); fx.burst("dust", at, Color("f1e3c4"), Vector3.UP, 1.4); fx.ring(EGG + Vector3(0, .1, 0), g, 7, .8); set_egg({})
	add_pet(b); var p: Dictionary = pets[-1]; p.rig.position = EGG + Vector3(0, 0, 1.0); p.rig.prev_pos = p.rig.position; select(b.id, true)
func _egg(_d: float) -> void:
	if egg == null: return
	var beat := pow(maxf(0.0, sin(clock * (2.0 + 3.0 * egg_k))), 6.0); egg_m.emission_energy_multiplier = .10 + egg_k * .5 + beat * (.25 + egg_k * .9); var w := .10 * egg_k * sin(clock * 11.0) * maxf(0.0, sin(clock * 1.3)); egg.transform = Transform3D(Basis(Vector3.BACK, w) * Basis(Vector3.RIGHT, .16) * Basis.from_scale(Vector3(1, 1, 1) * (1.0 + .02 * beat)), EGG + Vector3(0, .74, 0))
func add_pet(b: Dictionary) -> void:
	var r := BugRig.new(); add_child(r); r.build(b); r.scale *= .78; var n := pets.size(); var p := Vector3(rng.randf_range(-3.5, 3.5), 0, rng.randf_range(-1.5, 2.2)); r.position = p; r.prev_pos = p; r.clock = rng.randf() * 9
	var l := Label3D.new(); Ui.fonts(); l.text = b.name; l.font = Ui.bold; l.font_size = 44; l.pixel_size = .0062; l.outline_size = 14; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.modulate = Ui.BONE; add_child(l)
	pets.append({"b": b, "rig": r, "do": "stroll", "t": rng.randf_range(0, 2), "to": p, "home": NESTS[n % NESTS.size()], "beat": 0, "label": l, "lap": rng.randf() * TAU})
func remove_pet(id: int) -> void:
	for p in pets: if p.b.id == id: p.rig.queue_free(); p.label.queue_free(); pets.erase(p); return
func select(id: int, cheer := false) -> void:
	sel = id
	if cheer: for p in pets: if p.b.id == id: p.do = "cheer"; p.t = 0.0; Sfx.play("voice_" + str(p.b.species), -5)
func burst_at(id: int, up: int) -> void:   # what a session leaves behind
	for p in pets: if p.b.id == id: fx.burst("star", p.rig.bone_pos("chest"), Ui.AMBER if up else Ui.BONE, Vector3.UP, 2.6 if up else 1.3); fx.ring(p.rig.position + Vector3(0, .1, 0), Ui.AMBER, 5 if up else 3, .6); p.do = "cheer"; p.t = 0.0
func strike_all(hit: bool) -> void:   # the drill: everyone moves on your beat
	for p in pets: p.beat += 1; p.do = "swing"; p.t = 0.0; if hit: fx.burst("dust", p.rig.position + p.rig.basis.z.normalized() * .9, Color(arena.region.ground_b, .5), Vector3.UP, .6)

func _next(p: Dictionary) -> void:
	var task: String = p.b.get("task", ""); var x := rng.randf(); p.t = 0.0; var busy := pets.any(func(o): return o != p and o.do == "station")
	if task != "" and x < .62: p.do = "station" if Data.HABITATS[index].stat == task and not busy else {"swift": "laps", "stam": "laps"}.get(task, "shadow")
	else: p.do = ["eat", "rest", "stroll", "stroll"][rng.randi() % 4]
	match p.do:
		"station": p.to = POST + Vector3(.45, 0, 1.75) if index != 2 else POST + Vector3(0, 0, .1)
		"eat": p.to = BOWL + Vector3(cos(p.lap), 0, sin(p.lap)) * 1.35
		"rest": p.to = p.home + (Vector3(0, 0, 2.6) - p.home).normalized() * 1.7
		_: p.to = Vector3(rng.randf_range(-4.2, 4.2), 0, rng.randf_range(-1.8, 2.8)); if p.do == "stroll" and p.to.distance_to(POST) < 1.7: p.to.x += 2.6
func _walk(p: Dictionary, d: float, speed := 1.5) -> bool:   # true once there
	var r: BugRig = p.rig; var v: Vector3 = p.to - r.position; v.y = 0; if v.length() < .12: return true
	var dir := v.normalized(); for o in pets:   # step round each other
		if o != p: var w: Vector3 = r.position - o.rig.position; w.y = 0; if w.length() < 1.3 and w.length() > .01: dir += w.normalized() * (1.3 - w.length()) * 1.6
	if index != 2 or p.do != "station": var w: Vector3 = r.position - POST; w.y = 0; if w.length() < 1.6 and w.length() > .01: dir += (w.normalized() + w.normalized().cross(Vector3.UP) * .7) * (1.6 - w.length()) * 2.0
	dir = dir.normalized(); r.position += dir * minf(speed * d, v.length()); r.rotation.y = lerp_angle(r.rotation.y, atan2(dir.x, dir.z), 1 - exp(-d * 7)); return false
func _face(r: BugRig, at: Vector3, d: float) -> void: var v := at - r.position; r.rotation.y = lerp_angle(r.rotation.y, atan2(v.x, v.z), 1 - exp(-d * 8))
func _swing(p: Dictionary, k: float) -> void:   # k: 0..1 through one blow
	var r: BugRig = p.rig; var s: Array = BugRig.SWING[int(p.beat) % 3]
	if k < .45: r.P(BugRig.mixp(BugRig.GUARD[int(p.beat) % 3], s[0], k / .45)); r.stiff = 420.0; r.damp = 32.0
	elif k < .62: r.P(s[1]); r.stiff = 1700.0; r.damp = 60.0; r.root_goal = Vector3(0, -.02, .16)
	else: r.P(BugRig.mixp(s[2], BugRig.GUARD[int(p.beat) % 3], (k - .62) / .38)); r.stiff = 380.0; r.damp = 30.0
	r._alive(sin(r.clock * 1.9)); r.tuck = .12
func _live(p: Dictionary, d: float) -> void:
	var r: BugRig = p.rig; var was: float = p.t; r.root_goal = Vector3.ZERO; r.stiff = 250.0; r.damp = 24.0; r.tuck = .08
	if p.do == "cheer":
		p.t += d; r.roar(p.t); _face(r, cam.position, d)
		if p.t > 1.7: _next(p)
	elif drill and p.do != "swing":   # in a line, facing you, waiting for the beat
		p.to = Vector3((pets.find(p) - (pets.size() - 1) * .5) * 1.9, 0, 1.2)
		if _walk(p, d, 3.0): _face(r, cam.position, d); r.P(BugRig.GUARD[int(p.beat) % 3]); r._alive(sin(r.clock * 1.9)); r.tuck = .12
		else: r.idle(false)
	elif p.do == "swing":
		p.t += d; _swing(p, minf(.999, p.t / .55))
		if p.t > .55: p.do = "stroll"; p.t = 0.0; p.to = r.position
	elif p.do == "laps":
		# round the clearing, faster for swift
		p.t += d; var sp := 3.4 if p.b.get("task", "") == "swift" else 2.5; p.lap += d * sp / 3.6; p.to = Vector3(cos(p.lap) * 4.4, 0, .5 + sin(p.lap) * 2.5); _walk(p, d, sp); r.idle(false); r.P({"chest": Vector3(22, 0, 0), "head": Vector3(-20, 0, 0), "uarmR": Vector3(24 * sin(r.walk), 0, -14), "uarmL": Vector3(-24 * sin(r.walk), 0, 14), "farm": Vector3(-60, 0, 0), "abd": Vector3(12, 0, 0)}); if p.t > 11: _next(p)
	elif not _walk(p, d): r.idle(false)
	else:
		p.t += d
		match p.do:
			"station":
				_face(r, POST, d)
				match index:
					0, 3: var n := int(p.t / 1.15); var k := fmod(p.t, 1.15) / 1.15; p.beat = n; _swing(p, k); if k >= .5 and fmod(was, 1.15) / 1.15 < .5: fx.burst("dust" if index == 0 else "spark", POST + Vector3(.2, 1.4, .5), Color(arena.region.ground_b, .8) if index == 0 else Ui.AMBER, Vector3.UP, .8); if p.b.id == sel: Sfx.play("block", -16, .7)
					1: var k := fmod(p.t, 1.7); r.P(BugRig.GUARD[int(p.t / 1.7) % 3]); r.stiff = 420.0; r.damp = 34.0; if k < .35: r.P(BugRig.mixp(BugRig.GUARD[int(p.t / 1.7) % 3], {"chest": Vector3(-22, 0, 0), "head": Vector3(12, 0, 0)}, .5)); r.root_goal = Vector3(0, -.05, -.16); r.stiff = 800.0; if k < .05 and fmod(was, 1.7) > 1.0: fx.burst("spark", r.bone_pos("chest"), Color("ffe0a0"), Vector3.UP, .8); if p.b.id == sel: Sfx.play("block", -14)
					2: r.kneel(); r.root_goal.y = -.30; if fmod(p.t, 1.4) < fmod(was, 1.4): fx.ring(r.position + Vector3(0, .28, 0), Color(arena.region.ember, .7), 3.0, 1.1)
				if p.t > 9.0: _next(p)
			"shadow":
				var n := int(p.t / 1.3); p.beat = n
				if p.b.get("task", "") == "might": _swing(p, fmod(p.t, 1.3) / 1.3)
				else: r.P(BugRig.GUARD[n % 3]); r._alive(sin(r.clock * 1.9)); r.tuck = .14
				if p.t > 7.0: _next(p)
			"eat": _face(r, BOWL, d); r.P({"chest": Vector3(40 + 7 * sin(p.t * 5), 0, 0), "head": Vector3(14, 0, 0), "uarm": Vector3(-60, 0, 4), "farm": Vector3(-40, 0, 0), "abd": Vector3(-20, 0, 0)}); r.tuck = .22; r._alive(sin(r.clock * 2)); if p.t > 5.0: _next(p)
			"rest": r.kneel(); r.rotation.y = lerp_angle(r.rotation.y, 0.0, 1 - exp(-d * 4)); if p.t > 7.0: _next(p)
			_: r.idle(false); if p.t > 2.0 + p.lap * .4: _next(p)
func _process(d: float) -> void:
	clock += d; var at := Vector3(shift + sin(clock * .13) * .25, 5.1, 11.6); low = move_toward(low, 2.1 if drill else 0.0, d * 3.0); cam.look_at_from_position(at, Vector3(shift, .75 - low, -.6))
	mark.visible = false; _egg(d)
	for p in pets:
		_live(p, minf(d, .05)); var r: BugRig = p.rig; r.animate(maxf(d, .0001)); p.label.position = r.bone_pos("head") + Vector3(0, .62, 0); p.label.visible = not drill; p.label.modulate = Ui.AMBER if p.b.id == sel else Color(Ui.BONE, .75)
		if p.b.id == sel: mark.visible = true; mark.position = r.position + Vector3(0, .05, 0)
func pick(at: Vector2) -> void:
	var best := {}; var bd := 120.0
	for p in pets: var l := cam.unproject_position(p.rig.bone_pos("chest")).distance_to(at); if l < bd: bd = l; best = p
	if best.size(): picked.emit(best.b)
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not drill: pick(e.position)
