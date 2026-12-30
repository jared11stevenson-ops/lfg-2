class_name TitanFight
extends Fight
## Presents a titan bout: three of yours in turn, a body as big as the pit's gate, and the floor as its weapon.
var no := 0; var T := {}; var ts: TitanSim; var srigs: Array[BugRig] = []; var trio: Array = []; var big: TitanRig; var zpads: Array = []; var gone: Array = []; var base_sun := 1.0; var base_amb := 1.0; var dark_k := 0.0; var lowest := 0.0; var saved := Callable(); var sealed := Callable(); const INTRO := 4.4

func start_titan(region: Dictionary, i: int, bugs_: Array, circuit := 0, opt := {}) -> void:
	mode = "titan"; no = i; T = Titans.at(i); trio = bugs_; ts = TitanSim.new(); sim = ts
	var l: Array = bugs_.map(func(b): return {"stats": Data.stats(b), "gauge": opt.get("lead", 0.0)}); ts.setup_titan(T, Titans.stats(i, circuit), l, opt.get("seed", 1)); if opt.has("resume"): ts.restore(opt.resume)
	if Game.cfg.get("ease", false): ts.slow_foe = 1.3
	bugs = [bugs_[ts.on], {"species": "titan", "name": T.name}]; if opt.has("bot"): brains[0] = TitanBrain.new(0, opt.bot, int(opt.get("seed", 1)) + 9)
	arena = ArenaSet.new(); add_child(arena); arena.build_arena(region, i); base_sun = arena.sun.light_energy; base_amb = arena.env.ambient_light_energy; fx = Fx.new(); add_child(fx)
	for b in bugs_: var r := BugRig.new(); add_child(r); r.build(b); r.trail_color = Data.SPECIES[b.species].glow; r.visible = false; r.position = Vector3(0, -30, 0); srigs.append(r)
	big = TitanRig.new(); add_child(big); big.build_titan(i, ts); rigs = [srigs[ts.on], big]; rigs[0].visible = true
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = ArenaSet.mesh_of("res://assets/bugs/miteling.glb"); mm.instance_count = FightSim.PER_SIDE * 2
	swarm = MultiMeshInstance3D.new(); swarm.multimesh = mm; swarm.custom_aabb = AABB(Vector3(-20, -1, -20), Vector3(40, 6, 40)); swarm.material_override = arena.swarm_material(team_col(0), team_col(1)); add_child(swarm); gph.resize(mm.instance_count); swarm.visible = ts.swarm_on
	cam = Camera3D.new(); cam.fov = 58; cam.far = 160; add_child(cam); cam.current = true; layer = CanvasLayer.new(); add_child(layer); var h := TitanHud.new(); hud = h; layer.add_child(hud); h.ts = ts; hud.sim = sim; hud.me = 0; hud.cam = cam; hud.rigs = rigs; h.team = bugs_; h.icons = bugs_.map(func(b): return load("res://assets/icons/%s.png" % b.species)); hud.names = [bugs[0].name, T.name]; _face()
	hud.pause_pressed.connect(func(): pause_pressed.emit()); hud.shown = [ts.f[0].hp / ts.f[0].hpmax, ts.f[1].hp / ts.f[1].hpmax]; hud.ghost = hud.shown.duplicate(); hud.show_controls = false; _sync(0.0); big.plant(); cam_yaw = ts.f[0].yaw; Sfx.fight_music(region.key); Sfx.play("gong", -4, .7)
	for r in rigs: r.prev_pos = r.global_position
func team_col(i: int) -> Color: return [Color("ffb43a"), Color("d8321f")][i]
func _face() -> void: var n := ts._next(); hud.face = null if n < 0 else load("res://assets/icons/%s.png" % trio[n].species)
func _sp(i: int) -> Dictionary: return Data.SPECIES[bugs[0].species] if i == 0 else {"glow": T.col, "film_a": T.col, "scale": 1.0, "art": "", "name": T.name}
func _voice(i: int, vol := -2.0, pitch := 1.0) -> void:
	if i == 0: super._voice(0, vol, pitch)
	else: Sfx.play("voice_" + str(T.key), vol + 3.0, pitch, .02)

func _physics_process(_d: float) -> void:
	if phase != "fight": return
	if slow > 0 and Engine.get_physics_frames() % 4 != 0: return
	if focus > 0: return
	ts.step([brains[0].think(ts) if brains[0] else hud.command(cam_yaw), FightSim.Cmd.new()]); _events(ts.events); ts.events = []; check_t += 1 / 60.0
	if check_t > 4.0 and not ts.over: check_t = 0; if saved.is_valid(): saved.call(ts.state())
	if ts.over: _end()
func _end() -> void:
	if sealed.is_valid(): sealed.call(ts.winner == 0, ts.state())
	Sfx.sting("sting_win" if ts.winner == 0 else "sting_loss"); phase = "end"; pt = 0; slow = 1.4; hud.show_controls = false; hud.press = 0; if ts.winner == 0: big.still = true

func _events(evs: Array) -> void:
	var rest := []
	for e in evs:
		var sand := Color(arena.region.ground_b, .75); var gp: Vector3 = Vector3(e.p.x, .1, e.p.y) if e.has("p") and e.p is Vector2 else Vector3.ZERO
		match e.e:
			"tag":
				var old := rigs[0]; gone.append([old, 0.0]); bugs[0] = trio[e.n]; var r := srigs[e.n]; rigs[0] = r; r.visible = true; r.global_position = Vector3(ts.f[0].pos.x, 6.0, ts.f[0].pos.y); r.prev_pos = r.global_position; hud.names[0] = bugs[0].name; hud.shown[0] = ts.f[0].hp / ts.f[0].hpmax; hud.ghost[0] = hud.shown[0]; _face(); ghost = 0
				var g := Vector3(ts.f[0].pos.x, .1, ts.f[0].pos.y); _voice(0, 0, 1.05); Sfx.play("dodge", -4); fx.burst("dust", g, sand, Vector3.UP, 1.8); fx.ring(g, _sp(0).glow, 6, .4); Sfx.haptic(50)
				hud.call_out("%s steps in" % bugs[0].name if e.fell else "%s, in!" % bugs[0].name, Ui.LEAF, true)
				if not e.fell: match e.role:
					"shield": hud.call_out("Warded", Color("c0a8ff"))
					"mend": hud.call_out("Mended", Ui.LEAF); fx.burst("star", chest(0), Color("8dff9a"), Vector3.UP, 2.0)
					"snare": hud.call_out("It slows", Ui.LEAF); fx.burst("petal", chest(1), Color(1, 1, 1, .8), Vector3.UP, 2.0)
					"strike": Sfx.play("hit_heavy", 0, .8); fx.burst("star", chest(1), Color(1, .9, .6), Vector3.UP, 2.6); fx.burst("spark", chest(1), T.col, Vector3.UP, 1.6); shake = maxf(shake, .5)
			"out": Sfx.play("fall", 1); _voice(0, -2, .7); shake = .8; hud.call_out("%s is down" % bugs[0].name, Ui.BLOOD, true); Sfx.haptic(200)
			"leg":
				Sfx.play("break", 3, .6); Sfx.play("fall", -2, .8); _voice(1, 0, 1.15); shake = 1.0; hud.flash = .45; zoom = 1.0; fx.burst("star", chest(1), T.col, Vector3.UP, 3.6); fx.burst("spark", chest(1), Color(1, .9, .6), Vector3.UP, 2.4); fx.burst("blood", chest(1), Color(T.col, .9), Vector3.UP, 2.4); fx.burst("dust", gp, sand, Vector3.UP, 2.2); hud.call_out("%s broken" % Titans.LEG[e.n], Ui.AMBER, true); Sfx.haptic(120); Sfx.play("cheer", -10)
			"crack": fx.burst("spark", big.knees[e.n], T.col, Vector3.UP, 1.8); hud.call_out("The leg cracks", Ui.AMBER)
			"pry": Sfx.play("grab", 0); Sfx.play("break", -6, 1.3); fx.burst("spark", chest(1), Color(1, .8, .5), Vector3.UP, 1.6); shake = maxf(shake, .3); hud.call_out("Prised loose", Ui.AMBER)
			"topple": Sfx.play("fall", 4, .55); Sfx.play("hit_heavy", 2, .5); shake = 1.4; for k in 6: fx.burst("dust", big.global_position + Vector3(sin(k * 1.05), 0, cos(k * 1.05)) * 3.4, sand, Vector3.UP, 3.0)
			"rise": _voice(1, 1, .95); shake = .5; hud.call_out("It gets up", Ui.BLOOD)
			"sig":
				_voice(1, 2, .9); Sfx.haptic(70); hud.call_out({"charge": "It lowers its head", "burrow": "It sinks into the sand", "whips": "The lanterns die", "brood": "She calls her brood"}[e.k], Ui.BLOOD.lightened(.15), true)
			"dig": Sfx.play("roar_low", 0, .6); shake = .5; for k in 5: fx.burst("dust", gp + Vector3(sin(k * 1.26), 0, cos(k * 1.26)) * 2.6, sand, Vector3.UP, 2.4)
			"erupt": Sfx.play("break", 3, .5); Sfx.play("fall", 3, .6); shake = 1.3; big.plant(); for k in 6: fx.burst("dust", gp + Vector3(sin(k * 1.05), 0, cos(k * 1.05)) * 2.4, sand, Vector3.UP, 3.2)
			"crash": Sfx.play("break", 4, .5); Sfx.play("hit_heavy", 3, .5); shake = 1.5; hud.call_out("It rammed the wall", Ui.AMBER, true); fx.burst("dust", gp, sand, Vector3.UP, 3.4); fx.burst("spark", gp + Vector3(0, 2, 0), Color(1, .9, .6), Vector3.UP, 2.4)
			"brood": Sfx.play("roar_high", 0, .8); fx.ring(big.global_position + Vector3(0, .1, 0), T.col, 12, .7)
			"omen": Sfx.play("roar_low", -10, .7)
			"quake":
				shake = maxf(shake, .9 if e.k != "pool" else .2); Sfx.play("hit_heavy", 2 if e.k != "pool" else -10, .55)
				if e.k == "band": Sfx.play("swing_heavy", 3, .6); for k in 10: var o := Vector3(sin(k * .628), 0, cos(k * .628)); fx.burst("spark", gp + o * 7.5 + Vector3(0, 1.1, 0), T.col, o.cross(Vector3.UP), 2.0)
				else: fx.ring(gp, Color(T.col, .9), e.r * 2.4, .5); for k in 6: fx.burst("dust", gp + Vector3(sin(k * 1.05), 0, cos(k * 1.05)) * e.r * .75, sand, Vector3.UP, 2.4)
			"phase":
				_voice(1, 4, .85); focus = 1.7; hud.call_out("%s wakes fully" % T.name, Ui.BLOOD.lightened(.15), true); Sfx.play("frenzy", 2, .7); Sfx.play("gong", -4, .6); Sfx.haptic(250); shake = 1.2; hud.flash = .5; fx.ring(big.global_position + Vector3(0, .1, 0), T.col, 18, 1.2)
			"swing":
				if e.w == 1: Sfx.play("swing_heavy", -5 if e.h else -8, .7)
				else: rest.append(e)
			"fallen":
				if e.w == 1: Sfx.play("fall", 5, .5); _voice(1, 2, .7); shake = 1.6; hud.flash = .7; hud.call_out("%s falls" % T.name, Ui.AMBER, true); Sfx.haptic(400); Sfx.play("cheer", -2); for k in 6: fx.burst("dust", big.global_position + Vector3(sin(k * 1.05), 0, cos(k * 1.05)) * 3.2, sand, Vector3.UP, 3.4)
				else: rest.append(e)
			_: rest.append(e)
	super._events(rest)

func _process(d: float) -> void:
	hud.card_t -= d; focus = maxf(0, focus - d); hud.cine = focus > 0; pt += d; slow = maxf(0, slow - d); combo_t -= d; if combo_t <= 0: combo = 0
	match phase:
		"intro":
			if pt > .5: big.roar(pt - .5)
			else: big.idle()
			rigs[0].idle(); if pt > .7 and pt - d <= .7: _voice(1, 3, .9); shake = 1.0; hud.card = [T.name, T.title, Color("ff8a6a")]; hud.card_t = 2.4
			if pt > 3.0 and pt - d <= 3.0: _voice(0)
			if pt > INTRO: phase = "fight"; hud.show_controls = brains[0] == null; hud.call_out("Break its legs", Ui.AMBER, true); Sfx.play("gong", -8, 1.2)
		"end":
			if ts.winner == 0 and pt > 1.8: big.dissolve(clampf((pt - 1.8) / 2.2, 0, 1), T.col); if int(pt * 6) != int((pt - d) * 6): fx.burst("petal", big.global_position + Vector3(randf_range(-3, 3), randf_range(.5, 2.5), randf_range(-3, 3)), Color(T.col, .8), Vector3.UP, 1.6)
			if pt > (4.6 if ts.winner == 0 else 3.4): phase = "hold"; finished.emit(ts.winner == 0, sim)
	if phase == "fight": Sfx.intensity(clampf(.25 + .5 * (1.0 - ts.f[1].hp / ts.f[1].hpmax) + .3 * float(ts.f[1].phase) + .4 * float(ts.downed()), 0, 1))
	_sync(d if slow <= 0 else d * .25); _pads(); _lights(d); _camera(d)
	for l in big.landed: fx.burst("dust", l, Color(arena.region.ground_b, .4), Vector3.UP, 1.3); Sfx.play("hit_heavy", -14, .45); shake = maxf(shake, clampf(.34 - .02 * cam_pos.distance_to(l), 0, .3))
	big.landed.clear()

func _sync(d: float) -> void:
	big.global_position = Vector3(ts.tp.x, 0, ts.tp.y) if d == 0 or ts.hidden else big.global_position.lerp(Vector3(ts.tp.x, 0, ts.tp.y), 1 - exp(-d * 14)); big.rotation.y = lerp_angle(big.rotation.y, ts.ty, 1.0 if d == 0 else 1 - exp(-d * 9)); big.scale = Vector3.ONE * big.S
	var q := ts.f[0]; var r := rigs[0]; var p := Vector3(q.pos.x, 0, q.pos.y); r.global_position = p if d == 0 else r.global_position.lerp(p, 1 - exp(-d * (28 if q.roar <= 0 else 12))); r.rotation.y = lerp_angle(r.rotation.y, q.yaw, 1.0 if d == 0 else 1 - exp(-d * 22))
	if phase != "intro":
		if ts.over and ts.winner == 0: r.roar(clampf(pt - 1.0, 0, 1.2)); big.pose_from(ts.f[1])
		elif ts.over: r.pose_from(q); big.roar(pt)
		else: r.pose_from(q); if focus > 0: big.roar(1.7 - focus) 
		if not ts.over and focus <= 0: big.pose_from(ts.f[1])
	r.set_meta("dz", q.dazzle > 0); if ts.hitstop <= 0 or phase != "fight": r.animate(maxf(d, .0001))
	big.animate(maxf(d, .0001) if ts.hitstop <= 0 or phase != "fight" else .0001)
	for g in gone:   # the one who leaves jumps for the rim
		g[1] += d; var b: BugRig = g[0]; if b == rigs[0]: g[1] = 9.0; continue
		var o := Vector3(b.global_position.x, 0, b.global_position.z).normalized(); if ts.squad[srigs.find(b)].st == FightSim.St.FALLEN: b.kneel(); b.dissolve(clampf(g[1] / 1.2, 0, 1), Color("ff5a2a"))
		else: b.global_position += (o * 9.0 + Vector3(0, 9.0 - 6.0 * g[1], 0)) * d; b.idle(); b.spread_wings(1.0)
		b.animate(maxf(d, .0001)); if g[1] > 1.2: b.visible = false
	gone = gone.filter(func(g): return g[1] < 1.2)
	var on := q.ward > 0; if on != bool(r.get_meta("ward", false)): r.set_meta("ward", on); r.set_all("edge", Color(.70, .55, 1, .9) if on else Color(0, 0, 0, 0))
	if not ts.swarm_on: return
	var mm := swarm.multimesh
	for g in ts.gp.size():
		var gp := ts.gp[g]; var s := ts.gs[g]; var v := ts.gv[g].length(); gph[g] += d * v * 7.0; var y := 0.0; var tip := 0.0; if s == 3: var k := ts.gt[g] / 46.0; y = sin(minf(k * 1.6, 1) * PI) * .9; tip = k * 5.0
		mm.set_instance_transform(g, Transform3D(Basis(Vector3.UP, ts.gyaw[g]) * Basis(Vector3.RIGHT, -tip) * Basis.from_scale(Vector3.ONE * (.95 if s != 4 else .001)), Vector3(gp.x, y, gp.y) if s != 4 else Vector3(0, -50, 0))); mm.set_instance_custom_data(g, Color(gph[g] + g, clampf(v / 2.5, 0, 1), 1.0 + ts.gt[g] / 44.0 if s == 1 else (3.0 + ts.gt[g] / 46.0 if s == 3 else 0.0), 1.0))

func _pads() -> void:
	while zpads.size() < 7: var m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2.ONE * 2; m.mesh = pm; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/hazard.gdshader"); m.material_override = sm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false; add_child(m); zpads.append(m)
	for i in zpads.size():
		var m: MeshInstance3D = zpads[i]; m.visible = i < ts.zones.size() and phase == "fight"; if not m.visible: continue
		var z: Dictionary = ts.zones[i]; var mt: ShaderMaterial = m.material_override; var y := .05 + i * .005; var pool: bool = z.k == "pool"
		mt.set_shader_parameter("warn", clampf(float(z.age) / z.warn, 0, 1)); mt.set_shader_parameter("live", 1.0 if pool and z.age >= z.warn else 0.0); mt.set_shader_parameter("kind", 2.0); mt.set_shader_parameter("lane", 1.0 if z.k == "lane" else 0.0); mt.set_shader_parameter("inner", z.r0 / z.r if z.k == "band" else 0.0); mt.set_shader_parameter("col", Color("ff9a1a") if pool else Color("ff4a12"))
		if z.k == "lane": var ab: Vector2 = z.b - z.p; var mid: Vector2 = z.p + ab * .5; m.transform = Transform3D(Basis(Vector3.UP, FightSim._yaw(ab)) * Basis.from_scale(Vector3(z.r, 1, ab.length() * .5 + z.r)), Vector3(mid.x, y, mid.y))
		else: m.transform = Transform3D(Basis.from_scale(Vector3(z.r, 1, z.r)), Vector3(z.p.x, y, z.p.y))
func _lights(d: float) -> void:   # when the lanterns die, only what glows is left
	dark_k = move_toward(dark_k, 1.0 if ts.dark > 0 and phase == "fight" else 0.0, d * 2.0); if T.sig != "whips": return
	arena.sun.light_energy = base_sun * (1.0 - .80 * dark_k); arena.env.ambient_light_energy = base_amb * (1.0 - .62 * dark_k); arena.env.background_energy_multiplier = 1.0 - .7 * dark_k; big.mat.set_shader_parameter("dark", dark_k)

func _camera(d: float) -> void:
	var q := ts.f[0]; var a := rigs[0].global_position; var b := big.global_position; var foe := chest(1); var want: Vector3; var look: Vector3; var fov := 60.0; zoom = move_toward(zoom, 0, d * 1.6); var front := Vector3(sin(ts.ty), 0, cos(ts.ty)); var S := big.S
	if phase == "intro":
		if pt < 2.8: var k := pt / 2.8; want = b + front * (4.0 - .5 * k) * S + front.cross(Vector3.UP) * (1.3 - 1.9 * k) * S + Vector3(0, (.55 + .55 * k) * S, 0); look = b + Vector3(0, 1.0 * S, 0); fov = 60
		else: var f := (b - a).normalized(); want = a - f * 5.4 + f.cross(Vector3.UP) * 1.9 + Vector3(0, 2.5, 0); look = a.lerp(b, .6) + Vector3(0, 2.6, 0); fov = 62
		if pt - d <= 0: cam_pos = want; cam_look = look
	elif phase in ["end", "hold"]:
		var ang := pt * .16 - .3; var f := (-Vector3(b.x, 0, b.z).normalized() if Vector2(b.x, b.z).length() > 1.5 else front).rotated(Vector3.UP, ang)
		if ts.winner == 0: want = b + f * 3.3 * S + Vector3(0, 4.4, 0); look = b + Vector3(0, 1.2, 0)
		else: want = a + (a - b).normalized() * 3.6 + Vector3(1.2, 1.0, 0); look = b.lerp(a, .5) + Vector3(0, 2.6, 0)
		fov = 56
	elif focus > 0: var k := 1.7 - focus; want = b + front * (3.6 - .4 * k) * S + front.cross(Vector3.UP) * .8 * S + Vector3(0, .8 * S, 0); look = b + Vector3(0, .95 * S, 0); fov = 58
	elif q.locked:
		var aim := foe.lerp(b + Vector3(0, foe.y, 0), .42); var f := aim - a; f.y = 0; f = f.normalized() if f.length() > .3 else Vector3(sin(cam_yaw), 0, cos(cam_yaw)); cam_yaw = lerp_angle(cam_yaw, atan2(f.x, f.z), 1 - exp(-d * 5)); var cf := Vector3(sin(cam_yaw), 0, cos(cam_yaw)); var side := cf.cross(Vector3.UP); want = a - cf * 4.9 + side * 2.0 + Vector3(0, 3.5, 0); look = a + cf * 3.0 + side * .3 + Vector3(0, 2.15, 0); fov = 64 - zoom * 8
	else:
		var tgt := q.yaw if q.vel.length() > 1.5 else cam_yaw; var diff := angle_difference(cam_yaw, tgt); if absf(diff) < 2.4: cam_yaw += diff * (1 - exp(-d * 1.6))
		var cf := Vector3(sin(cam_yaw), 0, cos(cam_yaw)); want = a - cf * 6.6 + Vector3(0, 4.2, 0); look = a + cf * 2.6 + Vector3(0, 1.4, 0); fov = 62 - zoom * 8
	var flat := Vector2(want.x, want.z); if phase in ["end", "hold", "intro"]: flat = flat.limit_length(12.5); want.x = flat.x; want.z = flat.y
	if flat.length() > 15.0 and phase == "fight": want.y += (flat.length() - 15.0) * .9; flat = flat.limit_length(15.0); want.x = flat.x; want.z = flat.y
	var k := 1 - exp(-d * (8.0 if phase == "fight" else 4.0)); cam_pos = cam_pos.lerp(want, k) if cam_pos != Vector3.ZERO else want; cam_look = cam_look.lerp(look, k) if cam_look != Vector3.ZERO else look
	big.mat.set_shader_parameter("near", maxf(.6, cam_pos.distance_to(a) - .7) if phase == "fight" and focus <= 0 else .4)
	shake = maxf(0, shake - d * 2.2); var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * minf(shake * shake, 1.6) * .30 * (1.0 if Game.cfg.shake else 0.0); cam.fov = lerpf(cam.fov, fov, 1 - exp(-d * 8)); if cam_pos.distance_to(cam_look) > .1: cam.look_at_from_position(cam_pos + sh, cam_look + sh * .5)
func play_verdict(v: String) -> void: verdict = v; phase = "hold"; hud.visible = false
