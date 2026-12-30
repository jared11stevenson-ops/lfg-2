class_name Fight
extends Node3D
## Presents one bout. mode "ai" (career), "host"/"guest" (LAN), "demo" (bots, used by the title and tests).
signal finished(won: bool, sim: FightSim)
signal pause_pressed
signal lesson_done(all: bool)
var sim := FightSim.new(); var rigs: Array[BugRig] = []; var bugs: Array = []; var brains: Array = [null, null]; var me := 0; var mode := "ai"; var remote: Object
var arena: ArenaSet; var cam: Camera3D; var hud: FightHud; var layer: CanvasLayer; var fx: Fx; var swarm: MultiMeshInstance3D; var phase := "intro"; var pt := 0.0; var acc := 0.0
var cam_yaw := 0.0; var cam_pos := Vector3.ZERO; var cam_look := Vector3.ZERO; var shake := 0.0; var zoom := 0.0; var slow := 0.0; var gph := PackedFloat32Array(); var ghost := 0.0; var combo := 0; var combo_t := 0.0; var teach := 0; var check_t := 0.0; var remote_cmd := FightSim.Cmd.new(); var ko_mark := 25; var verdict := ""; var focus := 0.0; var team := [Color("ffb43a"), Color("d8321f")]

func start(region: Dictionary, a: Dictionary, b: Dictionary, na: String, nb: String, opt := {}) -> void:
	mode = opt.get("mode", "ai"); me = opt.get("me", 0); bugs = [a, b]; sim.setup(Data.stats(a), Data.stats(b), opt.get("seed", 1), opt.get("swarm", true)); teach = opt.get("teach", 0)
	if mode not in ["yard", "spar"]: sim.arena = region.key
	if opt.has("resume"): var r: Dictionary = opt.resume; for i in 2: sim.f[i].hp = maxf(1, sim.f[i].hpmax * r.hp[i]); sim.f[i].gauge = r.gauge[i]
	for i in 2: mates[i] = (opt.get("mates", [{}, {}]) as Array)[i]; sim.set_mate(i, Data.mate(mates[i]))
	if opt.has("resume") and opt.resume.has("horn"): for i in 2: if sim.f[i].mate.size(): sim.f[i].horn = opt.resume.horn[i]
	if opt.has("lead"): sim.f[0].gauge = maxf(sim.f[0].gauge, float(opt.lead))
	if opt.has("resume"): sim.tick = opt.resume.tick
	if mode in ["ai", "demo", "spar"]: brains[1] = AiBrain.new(1, opt.get("skill", .5), opt.get("seed", 1) + 5)
	if mode == "ai" and brains[1]: brains[1].h = Data.HABITS.get(opt.get("habit", ""), {}); sim.f[1].champ = opt.get("champ", ""); if sim.f[1].hp < sim.f[1].hpmax * .5 and sim.f[1].champ != "": sim.f[1].phase = 1
	if mode in ["ai", "yard", "spar"] and Game.cfg.get("ease", false): sim.slow_foe = 1.3
	if mode == "yard": brains[1] = YardBrain.new()
	if mode == "demo": brains[0] = AiBrain.new(0, opt.get("skill", .6), opt.get("seed", 1) + 9)
	arena = ArenaSet.new(); add_child(arena); arena.build_arena(region); fx = Fx.new(); add_child(fx)
	for i in 2: var r := BugRig.new(); add_child(r); r.build(bugs[i]); r.trail_color = Data.SPECIES[bugs[i].species].glow; rigs.append(r)
	for i in 2: if mates[i].size(): var r := BugRig.new(); add_child(r); r.build(mates[i]); r.visible = false; r.position = Vector3(0, -30, 0); mrigs[i] = r; r.set_all("edge", Color(1, .16, .07, .32) if i != me else Color(1, .75, .3, .30))
	rigs[1 - me].set_all("edge", Color(1, .16, .07, .32))   # the one you fight always carries a red rim
	if a.species == b.species: rigs[1 - me].mat.set_shader_parameter("hue_mix", .55); rigs[1 - me].mat.set_shader_parameter("hue_color", (Data.SPECIES[a.species].film_b as Color).lerp(Color("5a6a8a"), .45))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = ArenaSet.mesh_of("res://assets/bugs/miteling.glb"); mm.instance_count = FightSim.PER_SIDE * 2
	swarm = MultiMeshInstance3D.new(); swarm.multimesh = mm; swarm.custom_aabb = AABB(Vector3(-20, -1, -20), Vector3(40, 6, 40)); swarm.material_override = arena.swarm_material(team[0] if me == 0 else team[1], team[1] if me == 0 else team[0]); add_child(swarm); gph.resize(mm.instance_count); swarm.visible = sim.swarm_on
	cam = Camera3D.new(); cam.fov = 52; cam.far = 160; add_child(cam); cam.current = true; layer = CanvasLayer.new(); add_child(layer); hud = FightHud.new(); layer.add_child(hud); hud.sim = sim; hud.me = me; hud.cam = cam; hud.rigs = rigs; hud.names = [na, nb]; if mates[me].size(): hud.face = load("res://assets/icons/%s.png" % mates[me].species)
	hud.pause_pressed.connect(func(): pause_pressed.emit())
	hud.shown = [sim.f[0].hp / sim.f[0].hpmax, sim.f[1].hp / sim.f[1].hpmax]; hud.ghost = hud.shown.duplicate(); hud.show_controls = false; _sync(0.0); cam_yaw = sim.f[me].yaw; Sfx.fight_music(region.key); Sfx.ambience(true); Sfx.play("gong", -4)
	for r in rigs: r.prev_pos = r.global_position

func _physics_process(_d: float) -> void:
	if phase != "fight": return
	if mode == "guest": remote.send_cmd(hud.command(cam_yaw)); return
	if slow > 0 and Engine.get_physics_frames() % 4 != 0: return
	if focus > 0: return   # the whole pit holds its breath
	var c: Array = [null, null]
	for i in 2: c[i] = brains[i].think(sim) if brains[i] else (hud.command(cam_yaw) if i == me else _take_remote())
	sim.step(c); if mode == "host" and remote: remote.send_state(sim.snapshot(), sim.events)
	if mode == "yard": _yard(sim.events)
	_events(sim.events); sim.events = []; check_t += 1 / 60.0; if mode == "ai" and check_t > 4.0: check_t = 0; Game.checkpoint(sim)
	if sim.over: _end()
func _heat() -> float:   # how close this is to going either way
	var a := sim.f[0]; var b := sim.f[1]; var low := minf(a.hp / a.hpmax, b.hp / b.hpmax); var x := clampf((1.0 - low) * 1.15 - .15, 0, .8) + (.25 if a.locked or b.locked else 0.0) + .05 * mini(combo, 4)
	if a.st == FightSim.St.FRENZY or b.st == FightSim.St.FRENZY or a.phase or b.phase: x = 1.0
	return x
func _take_remote() -> FightSim.Cmd: var c := remote_cmd; remote_cmd = FightSim.Cmd.new(c.move); return c
func remote_input(m: Vector2, s: int, p: int) -> void:
	remote_cmd.move = m; remote_cmd.press |= p
	if s >= 0: remote_cmd.stance = s
func guest_state(a: Array, ev: Array) -> void:
	if a.size(): sim.apply(a)
	_events(ev)
	if phase == "intro" and sim.tick > 0: pt = maxf(pt, 2.81)
	if sim.over and phase == "fight": _end()
func _end() -> void:
	if mode == "ai": Game.seal(sim.winner == me)
	if mode != "demo": Sfx.sting("sting_win" if sim.winner == me else "sting_loss")
	phase = "end"; pt = 0; slow = 1.1; hud.show_controls = false; hud.press = 0

func _voice(i: int, vol := -2.0, pitch := 1.0) -> void: Sfx.play("voice_" + str(bugs[i].species), vol, pitch * (1.04 - .06 * (Data.SPECIES[bugs[i].species].scale as float)), .03)
func chest(i: int) -> Vector3: return rigs[i].bone_pos("chest") + Vector3(0, .25, 0)
func _events(evs: Array) -> void:
	for e in evs:
		var w: int = e.w; var q := sim.f[w]; var r := rigs[w]; var mine := w == me; var mid := chest(0).lerp(chest(1), .5); var glow: Color = Data.SPECIES[bugs[w].species].glow
		if mode == "ai" and e.has("w"):   # the ledger counts only bouts with something at stake
			if e.w == me and e.e in ["parry", "ko", "evade", "frenzy", "call"]: Game.bump(e.e)
			elif e.w == me and e.e == "rout": Game.bump("captain")
			elif (e.e == "broken" and e.w != me) or (e.e == "throw" and e.w == me): Game.bump("broken")
		match e.e:
			"swing": Sfx.play("swing_heavy" if e.h else "swing_light", -9 if not e.h else -6); r.trail_on = (q.wind + 12) / 60.0; r.trail_color = Color("ff8a1f") if e.u else glow
			"hit":
				if Game.cfg.get("numbers", true): hud.number(chest(w) + Vector3(0, .9, 0), e.a, mine, e.h)
				var dir := (chest(w) - chest(1 - w)).normalized(); Sfx.play("hit_heavy" if e.h else "hit_light", 0 if e.h else -3); r.hit_flash(Color(1, .5, .3) if mine else Color(1, .95, .8)); fx.burst("blood", chest(w), Color(_ichor(w), .95), dir + Vector3(0, .5, 0)); fx.burst("star", chest(w) - dir * .3, Color(1, .85, .6), Vector3.UP, 1.5 if e.h else 1.0); shake = maxf(shake, .5 if e.h else .22); if mine: Sfx.haptic(60 if e.h else 30)
				if e.h: fx.ring(chest(w), Color(1, .8, .5, .8), 3.2, .3, dir)
				if not mine and not e.has("hz"):   # the pit's own blows are not your combo
					combo += 1; combo_t = 1.6
					if combo >= 3: hud.call_out("%d hits" % combo, Ui.AMBER)
				elif mine: combo = 0
			"block": Sfx.play("block", -3 if e.h else -7); fx.burst("spark", mid, Color(1, .85, .5), Vector3.UP); shake = maxf(shake, .16); r.hit_flash(Color(.8, .9, 1), .07); if mine: Sfx.haptic(15)
			"parry":
				Sfx.play("parry", 0); fx.burst("spark", mid, Color(1, .95, .7), Vector3.UP, 1.4); fx.burst("star", mid, Color(1, .95, .8), Vector3.UP, 2.4); fx.ring(mid, Color(1, .9, .6), 4.5, .4, chest(0) - chest(1)); shake = .5; zoom = 1.0; hud.flash = .35; hud.call_out("Parry", Color("fff0b8") if mine else Ui.BLOOD, true); Sfx.haptic(50); if mine: hud.tip("Free counter: strike now", 1.4)
			"evade": Sfx.play("dodge", -4); if mine: hud.call_out("Evaded", Ui.ICE)
			"deflect": hud.call_out("Deflect", Ui.ICE if mine else Ui.BLOOD, true); fx.burst("petal", chest(w), Color(Data.SPECIES.manthrax.glow, .7))
			"dodge":
				Sfx.play("dodge", -10); fx.burst("dust", r.global_position + Vector3(0, .2, 0), Color(arena.region.ground_b, .35))
			"grab": Sfx.play("grab", -2); shake = .25
			"counter": Sfx.play("block"); fx.burst("spark", mid, Color.WHITE); hud.call_out("Countered", Ui.LEAF if mine else Ui.BLOOD)
			"broken", "throw": Sfx.play("break"); hud.call_out("Guard broken" if e.e == "broken" else "Thrown down", Ui.BLOOD if mine else Ui.AMBER, true); shake = .4; fx.burst("dust", r.global_position, Color(arena.region.ground_b, .5))
			"spent": if mine: hud.call_out("Exhausted", Ui.BLOOD)
			"frenzy": Sfx.play("frenzy", -1); _voice(w, 0, 1.1); zoom = 1.6; shake = .6; hud.flash = .5; fx.ring(r.global_position + Vector3(0, .1, 0), glow, 9, .8); fx.burst("petal", chest(w), Color(glow, .8)); hud.call_out(Data.SPECIES[bugs[w].species].art, glow, true); r.trail_on = 2.4; Sfx.play("cheer", -8); Sfx.haptic(120)
			"burst": Sfx.play("swing_heavy", -5, 1.2); fx.burst("petal", chest(w), Color(glow, .35), Vector3.UP, .7); fx.ring(r.global_position + Vector3(0, .15, 0), glow, e.r * (2.3 if e.l else 1.7), .35); _art_fx(w, e.l, glow); if e.l: Sfx.play("hit_heavy", 2, .8); shake = .8; fx.burst("dust", r.global_position, Color(arena.region.ground_b, .6), Vector3.UP, 2)
			"blink": fx.burst("petal", r.global_position + Vector3(0, 1, 0), Color(glow, .9), Vector3.UP, 1.3); r.global_position = Vector3(q.pos.x, 0, q.pos.y); r.prev_pos = r.global_position; fx.burst("petal", chest(w), Color(glow, .9)); Sfx.play("dodge", 0, 1.3)
			"call":
				var m: String = q.mate.species; Sfx.play("voice_" + m, 0); Sfx.play("roar_high", -8, 1.2); fx.burst("dust", Vector3(q.mpos.x, .1, q.mpos.y), Color(arena.region.ground_b, .6)); hud.call_out("%s, in!" % mates[w].name if mine else "Their partner leaps in", Ui.LEAF if mine else Ui.BLOOD, true); if mine: Sfx.haptic(50)
			"mate_land":
				var lp := Vector3(e.p.x, .1, e.p.y); var mg: Color = Data.SPECIES[q.mate.species].glow; Sfx.play("hit_heavy", -2, .85); fx.burst("dust", lp, Color(arena.region.ground_b, .7), Vector3.UP, 2.0); fx.ring(lp, mg, 6, .4); shake = maxf(shake, .5)
				match q.mate.role:
					"shield": fx.ring(r.global_position + Vector3(0, .8, 0), Color(.70, .55, 1), 9, .6); hud.call_out("Shielded", Ui.LEAF if mine else Ui.BLOOD)
					"mend": fx.burst("star", chest(w), Color("8dff9a"), Vector3.UP, 2.0); fx.burst("petal", chest(w), Color(.6, 1, .6, .8)); hud.call_out("Mended", Ui.LEAF if mine else Ui.BLOOD); Sfx.play("link_done", -6)
					"snare": fx.burst("petal", lp + Vector3(0, .5, 0), Color(1, 1, 1, .8), Vector3.UP, 1.4)
			"mate_miss": Sfx.play("dodge", -4); if not mine: hud.call_out("Dodged the partner", Ui.ICE)
			"omen": Sfx.play("roar_low", -9, .55); hud.call_out({"rotwood": "The roots stir", "ossuary": "The sand gives way", "gloamcap": "Spores rising", "amber": "Resin boils"}[arena.region.key], Color(arena.region.ember)); shake = maxf(shake, .2)
			"quake":
				var hp := Vector3(e.p.x, .1, e.p.y); shake = maxf(shake, .55); Sfx.play("break", -4, .7)
				match arena.region.key:
					"rotwood": fx.burst("dust", hp, Color(arena.region.ground_b, .8), Vector3.UP, 2.2); spikes.append([hp, 0.0])
					"ossuary": fx.burst("dust", hp, Color(arena.region.ground_b, .6), Vector3.UP, 2.0)
					"gloamcap": fx.burst("petal", hp + Vector3(0, .6, 0), Color("5affd0"), Vector3.UP, 1.6)
					"amber": fx.burst("spark", hp, Color("ffb03a"), Vector3.UP, 2.0); fx.burst("star", hp + Vector3(0, .8, 0), Color("ff9a2a"), Vector3.UP, 2.4); spikes.append([hp, 0.0])
			"phase":
				_voice(w, 2, .85); focus = 1.5; hud.call_out(Data.SECOND_WIND[q.champ].call, Ui.BLOOD.lightened(.15), true); Sfx.play("frenzy", 2, .8); Sfx.play("gong", -4, .8); Sfx.play("cheer", -4); Sfx.haptic(200); shake = 1.0; hud.flash = .5; fx.ring(r.global_position + Vector3(0, .1, 0), glow, 12, 1.0); fx.burst("petal", chest(w), Color(glow, .9), Vector3.UP, 1.6); fx.burst("dust", r.global_position, Color(arena.region.ground_b, .7), Vector3.UP, 2.4)
			"heart": hud.call_out("Second heart", Ui.BLOOD if not mine else Ui.LEAF, true); Sfx.play("link_done", 0, .7); fx.burst("star", chest(w), Color("ff4f7a"), Vector3.UP, 2.4); shake = .6
			"web": fx.burst("petal", r.global_position + Vector3(0, .4, 0), Color(1, 1, 1, .75), Vector3.UP, .9); hud.call_out("Webbed", Ui.BLOOD if mine else Ui.LEAF)
			"dazzle": fx.burst("star", rigs[w].bone_pos("head"), Color("d6ff3a"), Vector3.UP, 1.5); if not bool(rigs[w].get_meta("dz", false)): hud.call_out("Dazzled", Ui.BLOOD if mine else Ui.LEAF)
			"slip": fx.burst("petal", chest(w), Color(glow, .7), Vector3.UP, .8); hud.call_out("Slipstream", Ui.ICE if mine else Ui.BLOOD)
			"ready_hit": fx.burst("star", mid, glow, Vector3.UP, 2.2); shake = maxf(shake, .5); hud.call_out("Full weight" if q.s.species == "scarabast" else "Out of nowhere", Ui.AMBER if mine else Ui.BLOOD)
			"captain": hud.call_out("Their captain takes the field" if w != me else "Your captain takes the field", Ui.BLOOD if w != me else Ui.LEAF); Sfx.play("roar_high", -8, 1.5)
			"rout": hud.call_out("Captain down. Their line breaks" if w == me else "Your captain fell", Ui.AMBER if w == me else Ui.BLOOD, true); Sfx.play("cheer", -5); Sfx.play("gong", -9, 1.3); shake = .5; if w == me: Sfx.haptic(90)
			"mow": Sfx.play("hit_light", -8, 1.3); shake = maxf(shake, .10 + .02 * e.n)
			"ko": fx.burst("spark", Vector3(e.p.x, .5, e.p.y), team[1] if w == me else team[0]); Sfx.play("ko", -11); if w == me and q.kos >= ko_mark: hud.call_out("%d swarm KO" % ko_mark, Ui.AMBER, true); ko_mark += 25; Sfx.play("cheer", -10)
			"nip": if mine: Sfx.play("nip", -8)
			"time": hud.call_out("Time. The crowd decides.", Ui.BONE, true)
			"fallen": Sfx.play("fall", 2); _voice(w, -3, .7); Sfx.play("cheer", -2); shake = 1.0; hud.flash = .6; fx.burst("dust", r.global_position, Color(arena.region.ground_b, .7), Vector3.UP, 2); fx.burst("blood", chest(w), _ichor(w)); hud.call_out("Fallen" if mine else "Down", Ui.BLOOD if mine else Ui.AMBER, true); Sfx.haptic(250)
## Partners: a rig for each, posed from a borrowed fighter so it uses the same strikes as everyone else.
var mates: Array = [{}, {}]; var mrigs: Array = [null, null]; var mimic := FightSim.Fighter.new()
func _mates(d: float) -> void:
	for i in 2:
		var r: BugRig = mrigs[i]; if r == null: continue
		var q := sim.f[i]; var t := q.mt; var on := t >= 0 and focus <= 0; if r.visible != on: r.visible = on; r.prev_pos = Vector3(q.mpos.x, 0, q.mpos.y); r.global_position = r.prev_pos
		if not on: continue
		var out := smoothstep(66, FightSim.MATE_END, t); var hop := sin(PI * clampf(t / float(FightSim.MATE_HIT), 0, 1)) * 2.6 + out * out * 9.0; var back := Vector2(q.mpos.x, q.mpos.y).normalized() * out * 5.0; var p := Vector3(q.mpos.x + back.x, hop, q.mpos.y + back.y)
		r.global_position = r.global_position.lerp(p, 1 - exp(-d * 24)); var to := sim.f[1 - i].pos - q.mpos; if to.length() > .4: r.rotation.y = lerp_angle(r.rotation.y, FightSim._yaw(to), 1 - exp(-d * 14))
		if out > 0: r.idle(); r.spread_wings(1.0); r.wing_buzz = .5
		elif q.mate.role in ["strike", "snare"]: mimic.s = q.mate; mimic.st = FightSim.St.ATTACK; mimic.kind = 1; mimic.dir = 0; mimic.t = t; mimic.wind = FightSim.MATE_HIT; mimic.act = 5; mimic.dur = 74; mimic.locked = true; r.pose_from(mimic); r.spread_wings(.8 if t < FightSim.MATE_HIT else .2)
		else: r.roar(clampf((t - 26) / 40.0, 0, 1.6))
		if sim.hitstop <= 0: r.animate(maxf(d, .0001))
var spikes: Array = []; var spike_m: MultiMeshInstance3D; var pads: Array = []
func _hazard_view(d: float) -> void:   # ground pads for the warning and the lingering kinds, spikes for the ones that erupt
	if sim.arena == "" and spikes.is_empty(): return
	var h: Dictionary = FightSim.HAZARDS[sim.arena if sim.arena != "" else "rotwood"]; var em: Color = arena.region.ember
	while pads.size() < 4: var m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2.ONE * 2; m.mesh = pm; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/hazard.gdshader"); m.material_override = sm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); pads.append(m)
	for i in pads.size():
		var on: bool = i < sim.hz.size() and sim.hz[i][2] >= 0; pads[i].visible = on; if not on: continue
		var z: Array = sim.hz[i]; pads[i].position = Vector3(z[0], .045 + i * .004, z[1]); pads[i].scale = Vector3.ONE * h.r; var mt: ShaderMaterial = pads[i].material_override; mt.set_shader_parameter("warn", clampf(float(z[2]) / FightSim.WARN, 0, 1)); mt.set_shader_parameter("live", 1.0 if z[2] >= FightSim.WARN and h.live > 60 else 0.0); mt.set_shader_parameter("kind", {"ossuary": 1.0, "gloamcap": 2.0}.get(sim.arena, 0.0)); mt.set_shader_parameter("col", em if sim.arena != "gloamcap" else Color("5affd0"))
		if sim.arena == "gloamcap" and z[2] >= FightSim.WARN and z[2] % 12 == 0: fx.burst("dust", Vector3(z[0] + randf_range(-1.4, 1.4), .2, z[1] + randf_range(-1.4, 1.4)), Color(.35, 1, .8, .22), Vector3.UP, 1.5)
	if spike_m == null:
		spike_m = arena.many("amber_cluster" if sim.arena == "amber" else "root_arch", ArenaSet.env_mat("flora", em if sim.arena == "amber" else Color("6a4c34"), em, .7), [Transform3D(Basis.from_scale(Vector3.ONE * .001), Vector3(0, -9, 0)), Transform3D(Basis.from_scale(Vector3.ONE * .001), Vector3(0, -9, 0)), Transform3D(Basis.from_scale(Vector3.ONE * .001), Vector3(0, -9, 0))])
	for k in 3:
		var xf := Transform3D(Basis.from_scale(Vector3.ONE * .001), Vector3(0, -9, 0))
		if k < spikes.size():
			spikes[k][1] += d; var t: float = spikes[k][1]; var u := smoothstep(0, .10, t) * (1.0 - smoothstep(.75, 1.3, t)); xf = Transform3D(Basis(Vector3.UP, spikes[k][0].x * 3.1) * Basis.from_scale(Vector3(1, maxf(.01, u), 1) * (.95 if sim.arena == "amber" else .55)), spikes[k][0] + Vector3(0, -.3 + .2 * u, 0))
		spike_m.multimesh.set_instance_transform(k, xf)
	spikes = spikes.filter(func(s): return s[1] < 1.4)
func _art_fx(w: int, last: bool, glow: Color) -> void:   # each art leaves its own mark on the sand
	var r := rigs[w]; var p := r.global_position; var f := Vector3(sin(sim.f[w].yaw), 0, cos(sim.f[w].yaw)); var sand := Color(arena.region.ground_b, .6)
	match bugs[w].species:
		"goliarch": for i in 3: fx.burst("dust", p + f * (1.4 + i * 1.3), sand, Vector3.UP, 1.4 + .5 * int(last))
		"vespyr": for i in 3: fx.burst("spark", chest(w).lerp(chest(1 - w), .3 + .3 * i), Color("b8ff5a"), f)
		"skorvane": fx.burst("spark", p + f * 1.8 + Vector3(0, .4, 0), Color("7dff5a"), Vector3.UP, 1.6 if last else .9)
		"stagmaw": if last: fx.burst("dust", chest(1 - w), sand, Vector3.UP, 2.2); fx.ring(rigs[1 - w].global_position + Vector3(0, .1, 0), glow, 7, .5)
		"formaul": for i in 4: fx.burst("dust", p + Vector3(randf_range(-3, 3), .1, randf_range(-3, 3)), sand)
		"lunath": fx.ring(p + Vector3(0, 1.1, 0), glow, 5, .5, Vector3(sin(r.clock * 3), .4, cos(r.clock * 3)))
		"threnody": _thread(chest(w), chest(1 - w)); fx.burst("petal", chest(1 - w), Color(1, 1, 1, .8), Vector3.UP, 1.4 if last else .8)
		"cicadon": for i in 3: fx.ring(p + Vector3(0, .5 + .55 * i, 0), glow.lerp(Color("ffd24a"), i * .3), 6.0 + 2.5 * i + (4.0 if last else 0.0), .35 + .12 * i)
		"akridon": fx.burst("dust", p, sand, Vector3.UP, 2.4 if last else 1.7); for i in 6: fx.burst("dust", p + Vector3(cos(i * 1.05), .05, sin(i * 1.05)) * 1.7, sand)
		"scarabast": fx.burst("star", p + f * 1.9 + Vector3(0, 1.0, 0), glow, Vector3.UP, 2.6 if last else 1.7); fx.burst("spark", p + f * 1.9 + Vector3(0, .8, 0), Color("ffcf5a"), f, 1.5)
		"phasmora": var t := rigs[1 - w].global_position; spikes.append([t, 0.0, true]); fx.burst("dust", t, sand, Vector3.UP, 2.0 if last else 1.4); fx.ring(t + Vector3(0, .1, 0), glow, 6 if last else 4, .4)
		"scolopex": fx.ring(chest(1 - w), glow, 3.4 if not last else 6.0, .3); fx.burst("dust", rigs[1 - w].global_position, sand, Vector3.UP, 1.6 if last else .7)
		"lampyra": fx.ring(p + Vector3(0, .9, 0), glow, 11 if last else 8, .5); fx.burst("star", p + Vector3(0, 1.3, 0), Color(glow.lerp(Color.WHITE, .4)), Vector3.UP, 4.5 if sim.f[w].t < 30 else 2.6); if sim.f[w].t < 30: hud.flash = maxf(hud.flash, .45)
		"odonax": fx.burst("petal", chest(1 - w), Color(glow, .8), f, 1.0); fx.ring(chest(1 - w), glow, 4, .25, f)
		"bastillid": fx.ring(p + Vector3(0, .1, 0), glow, 9, .6); fx.burst("star", chest(w), glow, Vector3.UP, 2)
func _thread(a: Vector3, b: Vector3) -> void:   # silk line that snaps out and fades
	for k in 3:
		var m := MeshInstance3D.new(); var c := CylinderMesh.new(); var o := Vector3(randf_range(-.2, .2), randf_range(-.3, .3), randf_range(-.2, .2)); var d := b + o - a; c.top_radius = .012; c.bottom_radius = .02; c.height = d.length(); c.radial_segments = 5; c.rings = 0; m.mesh = c
		var sm := StandardMaterial3D.new(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.albedo_color = Color(1, .96, .98, .95); m.material_override = sm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
		if d.length() > .05: m.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), a + d * .5)
		var t := create_tween(); t.tween_property(sm, "albedo_color:a", 0.0, .28 + .1 * k); t.tween_callback(m.queue_free)
## The scarab's burden: a ball of sand and fire that swells with each pass. One mesh, made the first time it is needed.
var ball: MeshInstance3D; var ball_r := 0.0
func _ball(d: float) -> void:
	for i in 2:
		if bugs[i].species != "scarabast": continue
		var q := sim.f[i]; var on := q.st == FightSim.St.FRENZY
		if ball == null:
			if not on: return
			ball = MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; sm.radial_segments = 28; sm.rings = 14; ball.mesh = sm; var bm := StandardMaterial3D.new(); bm.albedo_color = Color("8a5a2c"); bm.albedo_texture = load("res://assets/tex/ground_mask.png"); bm.normal_enabled = true; bm.normal_texture = load("res://assets/tex/ground_nrm.png"); bm.normal_scale = 1.6; bm.uv1_scale = Vector3(3, 1.5, 1); bm.roughness = .95; bm.emission_enabled = true; bm.emission = Color("ff7a1a"); bm.emission_energy_multiplier = .22; bm.rim_enabled = true; bm.rim = .8; ball.material_override = bm; add_child(ball)
		var n := 0; for h in FightSim.ARTS.scarabast.hits: n += int(q.t > h)
		ball_r = move_toward(ball_r, (.55 + .28 * n) * minf(1.0, q.t / 16.0) if on and n < 3 else 0.0, d * 3.5); ball.visible = ball_r > .02
		if ball.visible:
			var r := rigs[i]; var f := Vector3(sin(r.rotation.y), 0, cos(r.rotation.y)); ball.position = r.global_position + f * (1.0 + ball_r) + Vector3(0, ball_r * .96, 0); ball.basis = Basis(Vector3.UP, r.rotation.y) * Basis(Vector3.RIGHT, pt * 9.0) * Basis.from_scale(Vector3.ONE * ball_r)
		return
func _ichor(i: int) -> Color: return (Data.SPECIES[bugs[i].species].film_a as Color).lerp(Color("7fae3a"), .45)

func _process(d: float) -> void:
	focus = maxf(0, focus - d); hud.cine = focus > 0; rigs[me].visible = focus <= 0; pt += d; slow = maxf(0, slow - d); combo_t -= d; if combo_t <= 0: combo = 0
	match phase:
		"intro":
			for i in 2:
				if pt > .5 and i == (0 if pt < 1.5 else 1): rigs[i].roar(pt - (.5 if i == 0 else 1.5))
				else: rigs[i].idle()
			if pt > .5 and pt - d <= .5: _voice(0)
			if pt > 1.5 and pt - d <= 1.5: _voice(1)
			if pt > 2.8: phase = "fight"; hud.show_controls = mode != "demo"; hud.call_out("Fight", Ui.AMBER, true); Sfx.play("gong", -8, 1.5)
		"fight": if teach: _teach()
		"end": if pt > 2.4 and verdict == "": phase = "hold"; finished.emit(sim.winner == me, sim)
	if phase == "fight": Sfx.intensity(_heat())
	_sync(d if slow <= 0 else d * .25); _hazard_view(d); _camera(d)

## The yard: each drill waits until you have actually done the thing.
const DRILLS := [
	{"act": "idle", "need": 1, "t": "Move with your left thumb. Walk up to Old Moss.", "d": "Closer"},
	{"act": "open", "need": 3, "t": "Swipe up, left or right on LIGHT. Land a hit from any side he leaves open.", "d": "Clean hits"},
	{"act": "open", "need": 2, "t": "Now swipe on HEAVY. Slower, hurts more, costs more stamina.", "d": "Heavy hits"},
	{"act": "light", "need": 3, "t": "A red arc shows where his blow will land. Swipe on open ground to that side to block it.", "d": "Blocks"},
	{"act": "heavy", "need": 2, "t": "When the arc turns white, tap HEAVY while guarding that side. That is a parry.", "d": "Parries"},
	{"act": "turtle", "need": 1, "t": "He reads every strike now. Tap BREAK up close to tear his guard open.", "d": "Guard breaks"},
	{"act": "grab", "need": 1, "t": "He will grab you. Tap BREAK the moment he does.", "d": "Counters"},
	{"act": "light", "need": 2, "t": "Tap DODGE as a blow lands. Push the stick to choose the way.", "d": "Evades"},
	{"act": "swarm", "need": 12, "t": "Tap LOCK to turn from the duel, then sweep through the swarm.", "d": "Swarm KO"},
	{"act": "swarm", "need": 1, "t": "Frenzy is full. Tap FRENZY.", "d": "Frenzy"},
	{"act": "open", "need": 1, "t": "A partner waits at the rail, and the horn is full. Tap PARTNER to call it in.", "d": "Calls"},
]
var drill := 0; var got := 0; var drill_t := 0.0
func _yard(evs: Array) -> void:
	if drill >= DRILLS.size(): return
	if sim.tick > 9000: sim.tick -= 6000   # no clock in the yard
	sim.swarm_on = drill in [8, 9]; swarm.visible = sim.swarm_on
	var w: Dictionary = DRILLS[drill]; brains[1].act = w.act; drill_t += 1 / 60.0; var add := 0
	if drill == 0 and sim.f[me].locked: add = 1
	for e in evs:
		match drill:
			1: if e.e == "hit" and e.w != me and not e.h: add += 1
			2: if e.e == "hit" and e.w != me and e.h: add += 1
			3: if e.e == "block" and e.w == me: add += 1
			4: if e.e == "parry" and e.w == me: add += 1
			5: if e.e in ["broken", "throw", "grab"] and e.w == (me if e.e == "grab" else 1 - me): add += 1
			6: if e.e == "counter" and e.w == me: add += 1
			7: if e.e == "evade" and e.w == me: add += 1
			8: if e.e == "ko" and e.w == me: add += 1
			9: if e.e == "frenzy" and e.w == me: add += 1
			10: if e.e == "mate_land" and e.w == me: add += 1
	got += add
	if got >= int(w.need): next_drill(); return
	if drill == 9: sim.f[me].gauge = 100.0
	if sim.f[me].mt < 0: sim.f[me].horn = 100.0 if drill == 10 else 0.0
	hud.task = {"t": w.t, "d": w.d, "n": got, "of": w.need, "i": drill + 1, "all": DRILLS.size()}
func next_drill() -> void:
	drill += 1; got = 0; drill_t = 0; Sfx.play("link_done", -8); Sfx.haptic(40); hud.task = {}; brains[1].cd = 90
	if drill < DRILLS.size(): hud.call_out("Good", Ui.LEAF, true)
	lesson_done.emit(drill >= DRILLS.size())

var lesson := -1
const LESSONS := ["Left thumb: move. Get close to lock on.", "Swipe up, left or right on LIGHT or HEAVY to strike from that side.", "Red arc: an attack is coming. Swipe to match its side and you block it.", "When the arc turns white, tap HEAVY to parry.", "BREAK opens a turtle. If they grab you, tap BREAK to counter.", "Tap LOCK to release the duel and mow the swarm. KOs feed Frenzy."]
func _teach() -> void: var n := int(pt / 6.5); if n != lesson and n < LESSONS.size(): lesson = n; hud.tip(LESSONS[n], 6.0)

func _sync(d: float) -> void:
	for i in 2:
		var q := sim.f[i]; var r := rigs[i]; var p := Vector3(q.pos.x, 0, q.pos.y); if q.lift > 0: p.y = (1.35 if sim.f[1 - i].s.species == "stagmaw" else .30) * smoothstep(0, 14, 96 - q.lift)
		r.global_position = p if d == 0 else r.global_position.lerp(p, 1 - exp(-d * 28)); r.rotation.y = lerp_angle(r.rotation.y, q.yaw, 1.0 if d == 0 else 1 - exp(-d * 22))
		if phase == "fight" or phase == "end" or (phase == "hold" and verdict == ""):
			if sim.over and i == sim.winner: r.idle()
			elif focus > 0 and sim.f[i].phase == 1: r.roar(1.5 - focus)
			else: r.pose_from(q)
		elif phase == "hold": _verdict_pose(i, r)
		r.set_meta("dz", q.dazzle > 0)
		if sim.hitstop <= 0 or phase != "fight": r.animate(maxf(d, .0001))
	for i in 2:   # a raised wall glows; so does the red rim that marks the foe
		var on := sim.f[i].ward > 0 or sim.f[i].phase == 1; if on != bool(rigs[i].get_meta("ward", false)): rigs[i].set_meta("ward", on); rigs[i].set_all("edge", (Color(.70, .55, 1, .9) if sim.f[i].ward > 0 else Color(1, .22, .05, 1.1)) if on else (Color(1, .16, .07, .32) if i != me else Color(0, 0, 0, 0)))
	_ball(d); _mates(d)
	if not sim.swarm_on: return
	var mm := swarm.multimesh
	for g in sim.gp.size():
		var p := sim.gp[g]; var s := sim.gs[g]; var v := sim.gv[g].length() if sim.gv.size() else 1.5; gph[g] += d * v * 7.0; var sc := .82 if g != sim.cap[g / FightSim.PER_SIDE] else 1.5; var y := 0.0; var tip := 0.0
		if s == 3: var k := sim.gt[g] / 46.0; y = sin(minf(k * 1.6, 1) * PI) * .9; tip = k * 5.0
		mm.set_instance_transform(g, Transform3D(Basis(Vector3.UP, sim.gyaw[g]) * Basis(Vector3.RIGHT, -tip) * Basis.from_scale(Vector3.ONE * (sc if s != 4 else .001)), Vector3(p.x, y, p.y) if s != 4 else Vector3(0, -50, 0)))
		mm.set_instance_custom_data(g, Color(gph[g] + g, clampf(v / 2.5, 0, 1), 1.0 + sim.gt[g] / 44.0 if s == 1 else (3.0 + sim.gt[g] / 46.0 if s == 3 else 0.0), 0.0 if g / FightSim.PER_SIDE == 0 else 1.0))

func _camera(d: float) -> void:
	var q := sim.f[me]; var o := sim.f[1 - me]; var a: Vector3 = rigs[me].global_position; var b: Vector3 = rigs[1 - me].global_position; var want: Vector3; var look: Vector3; var fov := 52.0; zoom = move_toward(zoom, 0, d * 2.2)
	if phase == "intro":
		var i := 0 if pt < 1.5 else 1; var c: Vector3 = rigs[i].global_position; var f := Vector3(sin(sim.f[i].yaw), 0, cos(sim.f[i].yaw)); var s := f.cross(Vector3.UP); var k := pt if i == 0 else pt - 1.5; want = c + f * (3.6 - k * .5) + s * (1.6 - k * .8) + Vector3(0, 1.0 + k * .25, 0); look = c + Vector3(0, 1.55, 0); fov = 44
		if pt < .02 or (pt >= 1.5 and pt - d < 1.5): cam_pos = want; cam_look = look
	elif phase in ["end", "hold"]:
		var l := rigs[1 - sim.winner].global_position if sim.winner >= 0 else a; var w: Vector3 = rigs[maxi(0, sim.winner)].global_position; var m := l.lerp(w, .5); var ang := pt * .22 + .9; var f := (l - w).normalized().rotated(Vector3.UP, ang); want = m + f * 4.4 + Vector3(0, 1.5, 0); look = m + Vector3(0, 1.05, 0); fov = 46
	elif focus > 0:   # look the champion in the eye
		var c := b; var f := Vector3(sin(o.yaw), 0, cos(o.yaw)); var k := 1.5 - focus; want = c + f * (4.0 - k * .5) + f.cross(Vector3.UP) * (1.4 - k * .5) + Vector3(0, .8 + k * .2, 0); look = c + Vector3(0, 1.6, 0); fov = 44
	elif q.locked:
		var f := (b - a); f.y = 0; var l := f.length(); f = f.normalized(); cam_yaw = lerp_angle(cam_yaw, atan2(f.x, f.z), 1 - exp(-d * 9)); var cf := Vector3(sin(cam_yaw), 0, cos(cam_yaw)); var side := cf.cross(Vector3.UP); want = a - cf * (2.9 + l * .22) + side * (3.55 + l * .06) + Vector3(0, 3.0 + l * .08, 0); look = a.lerp(b, .55) + side * .05 + Vector3(0, 1.05, 0); fov = 54 - zoom * 9
	else:
		var tgt := q.yaw if q.vel.length() > 1.5 else cam_yaw; var diff := angle_difference(cam_yaw, tgt); if absf(diff) < 2.4: cam_yaw += diff * (1 - exp(-d * 1.6))
		var cf := Vector3(sin(cam_yaw), 0, cos(cam_yaw)); want = a - cf * 6.2 + Vector3(0, 3.9, 0); look = a + cf * 2.6 + Vector3(0, .9, 0); fov = 58 - zoom * 8
	if Vector2(want.x, want.z).length() > 14.6: var h := Vector2(want.x, want.z).limit_length(14.6); want.x = h.x; want.z = h.y
	var k := 1 - exp(-d * (9.0 if phase == "fight" else 5.0)); cam_pos = cam_pos.lerp(want, k) if cam_pos != Vector3.ZERO else want; cam_look = cam_look.lerp(look, k * 1.2 if k * 1.2 < 1 else 1.0) if cam_look != Vector3.ZERO else look
	shake = maxf(0, shake - d * 2.6); var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * shake * .32 * (1.0 if Game.cfg.shake else 0.0); cam.fov = lerpf(cam.fov, fov, 1 - exp(-d * 10)); if cam_pos.distance_to(cam_look) > .1: cam.look_at_from_position(cam_pos + sh, cam_look + sh * .5)

	# fade my own shell while it stands between the camera and the foe
	var hide := 0.0
	if phase == "fight" and q.locked and not cam.is_position_behind(a) and not cam.is_position_behind(b):
		var pa := cam.unproject_position(a + Vector3(0, 1.1, 0)); var pb := cam.unproject_position(b + Vector3(0, 1.1, 0)); var w := 560.0 / maxf(1.0, cam_pos.distance_to(a)); hide = clampf(1.35 - pa.distance_to(pb) / w, 0, 1) * .62
	ghost = move_toward(ghost, hide, d * 3.0); rigs[me].set_all("ghost", ghost)

func play_verdict(v: String) -> void:
	verdict = v; phase = "hold"; pt = 0; hud.visible = false
	if v == "kill": Sfx.play("swing_heavy", -4, .6, 0)
	elif sim.winner >= 0: _voice(sim.winner, -4)
func _verdict_pose(i: int, r: BugRig) -> void:
	var won := i == sim.winner
	if won:
		if verdict == "kill": r.execute(pt)
		else: r.roar(pt)
	else:
		if verdict == "kill" and pt > .92: r._down(clampf((pt - .92) * 5, 0, 1)); r.dissolve(clampf((pt - 1.3) / 1.6, 0, 1), Data.SPECIES[bugs[i].species].glow)
		else:
			r.kneel()
			if verdict == "claim": r.dissolve(clampf((pt - .8) / 1.6, 0, 1), Color("ffb23c"))
		if verdict == "kill" and pt > .92 and not r.has_meta("k"): r.set_meta("k", 1); Sfx.play("hit_heavy", 3, .8); shake = 1.1; fx.burst("blood", chest(i), _ichor(i), Vector3.UP, 1.6); fx.burst("dust", r.global_position, Color(arena.region.ground_b, .7), Vector3.UP, 2); Sfx.play("cheer", -4); Sfx.haptic(200)
		if verdict == "claim" and pt > .8 and not r.has_meta("k"): r.set_meta("k", 1); Sfx.play("link_done", -2); fx.ring(r.global_position + Vector3(0, .1, 0), Color("ffb23c"), 6, 1.4); fx.burst("petal", chest(i), Color(1, .7, .25, .7))
func _exit_tree() -> void: Sfx.ambience(false)
