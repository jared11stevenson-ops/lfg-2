class_name TitanRig
extends BugRig
## A titan's body. The simulation says where it is and what it means to do; here the feet stay where they were put
## down and step to catch up, a broken leg drags, and the whole weight follows a beat behind.

const TOP := "fem"
var T := {}; var S := 3.5; var no := 0; var sim: TitanSim; var foot: Array[Vector3] = []; var stepping: Array = []; var landed: Array = []
var heart: MeshInstance3D; var heart_m: ShaderMaterial; var heart_l: OmniLight3D; var sink := 0.0; var sink_v := 0.0; var open_k := 0.0; var look := 0.0; var twitch := 0.0; var knees := PackedVector3Array(); var ankles := PackedVector3Array(); var talking := -1.0; var still := false

func build_titan(i: int, s: TitanSim) -> TitanRig:
	no = i; T = Titans.at(i); S = T.scale; sim = s; scale_base = S; species = T.key; scale = Vector3.ONE * S
	var scn: Node3D = load("res://assets/titans/%s.glb" % T.key).instantiate(); add_child(scn); skel = scn.find_children("*", "Skeleton3D", true, false)[0]; mesh = scn.find_children("*", "MeshInstance3D", true, false)[0]
	mat = ShaderMaterial.new(); mat.shader = load("res://shaders/titan.gdshader"); for t in ["col", "orm", "nrm"]: mat.set_shader_parameter("tex_" + t, load("res://assets/titans/%s_%s.png" % [T.key, t]))
	mat.set_shader_parameter("film", .12); mat.set_shader_parameter("film_a", T.col); mat.set_shader_parameter("film_b", (T.col as Color).darkened(.4)); mat.set_shader_parameter("glow_color", T.col); mat.set_shader_parameter("glow", 1.8); mat.set_shader_parameter("rim", .45); mesh.material_override = mat; mesh.extra_cull_margin = 6.0
	for b in skel.get_bone_count(): var n := skel.get_bone_name(b); bi[n] = b; rest_g[n] = skel.get_bone_global_rest(b); if not _is_leg(n): cur[n] = Vector3.ZERO; goal[n] = Vector3.ZERO; vel[n] = Vector3.ZERO
	knees.resize(6); ankles.resize(6)
	for k in 6: foot.append(Vector3.ZERO); stepping.append({"t": 1.0, "a": Vector3.ZERO, "b": Vector3.ZERO})
	heart = MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = .15; sm.height = .30; sm.radial_segments = 24; sm.rings = 14; heart.mesh = sm; heart_m = ShaderMaterial.new(); heart_m.shader = load("res://shaders/heart.gdshader"); heart_m.set_shader_parameter("col", Color("ff3a2a").lerp(T.col, .35)); heart.material_override = heart_m; heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; heart.visible = false; add_child(heart)
	heart_l = OmniLight3D.new(); heart_l.light_color = Color("ff5a3a").lerp(T.col, .4); heart_l.omni_range = 6.0; heart_l.light_energy = 0; add_child(heart_l); return self
func _is_leg(n: String) -> bool: return n.begins_with("fem") or n.begins_with("tib") or n.begins_with("tar")
static func bone(k: int) -> String: return "%d%s" % [k / 2 + 1, "L" if k % 2 == 0 else "R"]
func toe_rest(k: int) -> Vector3: var v: Vector2 = T.toes[k / 2]; return Vector3(v.x * (1 if k % 2 == 0 else -1), 0, v.y)
func plant() -> void: for k in 6: foot[k] = global_transform * toe_rest(k); stepping[k].t = 1.0

func bone_pos(n: String) -> Vector3:   # "chest" is what the fight is about: the leg you face, or the open heart
	if n != "chest": return super.bone_pos(n if bi.has(n) else "head")
	if sim.hidden: return global_position + Vector3(0, .6 - sink * S, 0)
	if sim.downed() or sim.part < 0 or still: return heart.global_position
	return ankles[sim.part].lerp(knees[sim.part], .42)
func weapon_tip() -> Vector3: return super.bone_pos("head")
func leg_glow() -> void:
	var a := PackedFloat32Array([1.0]); for k in 6: a.append(sim.legs[k] / sim.leg_max)
	mat.set_shader_parameter("leg", a); mat.set_shader_parameter("mark", sim.part + 1 if not sim.downed() and sim.f[0].locked else 0)

func animate(dt: float) -> void:
	clock += dt; dt = minf(dt, .033); wing_buzz = move_toward(wing_buzz, 0, dt * 2)
	for n in goal:
		var x: Vector3 = cur[n]; var u: Vector3 = vel[n]; for k in 2: u += ((goal[n] - x) * stiff - u * damp) * dt * .5; x += u * dt * .5
		cur[n] = x; vel[n] = u; _rot(n, x + (Vector3(sin(clock * 80) * 12 * wing_buzz, 0, 0) if n.begins_with("wing") else Vector3.ZERO))
	root_off = root_off.lerp(root_goal, 1.0 - exp(-dt * (9.0 if stiff < 300 else 18.0)))
	skel.set_bone_pose_position(bi["body"], rest_g["body"].origin + root_off + Vector3(0, -sink, 0)); _feet(dt)
	open_k = move_toward(open_k, 1.0 if sim.downed() and not still else 0.0, dt * 3.0); heart.visible = open_k > .01; var b := pow(maxf(0, sin(clock * (5.0 + 5.0 * open_k))), 6.0)
	heart.position = Vector3(sim.side * .56, rest_g["body"].origin.y + root_off.y + .02, .12); heart.scale = Vector3.ONE * open_k * (1.15 + .14 * b); heart_m.set_shader_parameter("beat", b); heart_l.position = heart.position + Vector3(sim.side * .2, 0, 0); heart_l.light_energy = open_k * (1.6 + 1.8 * b)
	if flash_t > 0: flash_t -= dt
	mat.set_shader_parameter("flash", Color(flash_c, clampf(flash_t * 9.0, 0, 1) * .5)); leg_glow()

func _feet(dt: float) -> void:
	var up := skel.global_transform.affine_inverse(); var bp := skel.get_bone_global_pose(bi["body"]); var br: Transform3D = rest_g["body"]; var hb := bp.basis * br.basis.inverse(); var fast := 3.4 if sim.act != "charge" or sim.step_v < 5 else 8.0; var down := sim.downed() or still
	for k in 6:
		var want := global_transform * (toe_rest(k) * (1.13 if down else 1.0)); var dead: bool = sim.legs[k] <= 0 and not still; var s: Dictionary = stepping[k]; var lift := 0.0
		if dead or down or sink > .02: foot[k] = foot[k].lerp(want, 1.0 - exp(-dt * (4.0 if dead else 9.0))); s.t = 1.0
		elif s.t < 1.0:
			s.t = minf(1.0, s.t + dt * fast); s.b = s.b.lerp(want, .2); foot[k] = (s.a as Vector3).lerp(s.b, smoothstep(0, 1, s.t)); lift = sin(PI * s.t) * .30
			if s.t >= 1.0: landed.append(foot[k])
		elif foot[k].distance_to(want) > .30 * S:
			var free := true; for j in 6: if stepping[j].t < 1.0 and (j / 2 + j % 2) % 2 != (k / 2 + k % 2) % 2: free = false   # alternate threes, like any insect
			if free or foot[k].distance_to(want) > .75 * S: s.a = foot[k]; s.b = want; s.t = 0.0
		var tgt := up * foot[k]; tgt.y = lift - sink
		if raise.has(k): var r: Array = raise[k]; tgt = tgt.lerp(up * (r[0] as Vector3), r[2]); tgt.y = maxf(tgt.y, r[1]) - sink; foot[k] = foot[k].lerp(global_transform * Vector3(tgt.x, 0, tgt.z), minf(1, float(r[2])) * .5)
		var n := bone(k); var rf: Transform3D = rest_g["fem" + n]; var rt: Transform3D = rest_g["tib" + n]; var ra: Transform3D = rest_g["tar" + n]; var hip := bp.origin + hb * (rf.origin - br.origin); var ank := tgt + (ra.origin - toe_rest(k)) * Vector3(1, .55 if dead else 1.0, 1)
		var a := rf.origin.distance_to(rt.origin); var b := rt.origin.distance_to(ra.origin); var d := ank - hip; var l := clampf(d.length(), absf(a - b) + .02, a + b - .004); d = d.normalized(); var out := (toe_rest(k) * Vector3(1, 0, 1)).normalized()
		var pole := Vector3.UP * (.25 if dead else 1.0) + out * .45; pole = (pole - d * d.dot(pole)).normalized(); var ca := clampf((a * a + l * l - b * b) / (2 * a * l), -1, 1); var knee := hip + d * a * ca + pole * a * sqrt(1.0 - ca * ca); ank = hip + d * l
		_global("fem" + n, Basis(Quaternion((rt.origin - rf.origin).normalized(), (knee - hip).normalized())) * rf.basis); _global("tib" + n, Basis(Quaternion((ra.origin - rt.origin).normalized(), (ank - knee).normalized())) * rt.basis)
		_global("tar" + n, Basis(out.cross(Vector3.UP).normalized(), clampf(tgt.y, 0, 1) * -.8 + (.5 if dead else 0.0)) * ra.basis); knees[k] = skel.global_transform * knee; ankles[k] = skel.global_transform * ank
var raise := {}   # foot -> [where, height, how much]: feet the current move has taken charge of

# ------------------------------------------------------------------ poses
func spread_wings(a: float) -> void: for s in ["L", "R"]: if goal.has("wing" + s): goal["wing" + s] = Vector3(a * 20, (1 if s == "L" else -1) * a * 40, (1 if s == "L" else -1) * a * 34)
func _breathe() -> void:
	var b := sin(clock * 1.3); P({"body": Vector3(b * .8, 0, 0), "abd": Vector3(b * 2.2, sin(clock * .7) * 3, 0), "head": Vector3(-b * 2 + 3, look * 34, 0), "torso": Vector3(b * 1.5, look * 26, 0), "arm": Vector3(b * 3, 0, 4), "sci": Vector3(-b * 4, 0, 0), "jaw": Vector3(0, 7 + 6 * sin(clock * 2.1), 0), "wing": Vector3(4 + 3 * b, 6, 4)})
	for s in ["L", "R"]:
		if not goal.has("whp1" + s): continue
		var k := 1.0 if s == "L" else -1.0; goal["whp1" + s] = Vector3(6 * sin(clock * .9 + k), 12 * sin(clock * .6 + k * 2), 0); goal["whp2" + s] = Vector3(8 * sin(clock * 1.1 + k), 16 * sin(clock * .7 + k), 0); goal["whp3" + s] = Vector3(10 * sin(clock * 1.4 + k), 20 * sin(clock * .9 - k), 0)
	root_goal = Vector3(0, b * .012, 0)

## wind-up and landing of the front blows. dir: 0 from above, 1 from its left, 2 from its right
func _front(d: int, k: float, hit: bool) -> void:
	var m := 1.0 if d == 1 else -1.0
	match T.key:
		"grumhold", "ossivor":
			if d == 0: _over({"head": Vector3(-34, 0, 0) if not hit else Vector3(26, 0, 0), "body": Vector3(-9, 0, 0) if not hit else Vector3(11, 0, 0), "jaw": Vector3(0, 34, 0) if not hit else Vector3(0, -8, 0)}, k)
			else: _over({"head": Vector3(-4, 46 * m, -10 * m) if not hit else Vector3(6, -44 * m, 8 * m), "body": Vector3(0, 13 * m, 0) if not hit else Vector3(3, -13 * m, 0), "jaw": Vector3(0, 36, 0) if not hit else Vector3(0, -10, 0)}, k)
		"noctivane":
			if d == 0: _over({"arm": Vector3(-46, 14, 0) if not hit else Vector3(24, -8, 0), "sci": Vector3(-60, 0, 0) if not hit else Vector3(20, 0, 0), "body": Vector3(-8, 0, 0) if not hit else Vector3(9, 0, 0), "head": Vector3(6, 0, 0)}, k)
			else: var s := "L" if d == 1 else "R"; _over({"arm" + s: Vector3(-14, 52 * m, 0) if not hit else Vector3(6, -46 * m, 0), "sci" + s: Vector3(-20, 60 * m, 0) if not hit else Vector3(8, -20 * m, 0), "body": Vector3(0, 12 * m, 0) if not hit else Vector3(0, -14 * m, 0)}, k)
		_:
			if d == 0: _over({"arm": Vector3(-64, 0, 10) if not hit else Vector3(44, -10, 0), "sci": Vector3(-40, 0, 0) if not hit else Vector3(34, 0, 0), "torso": Vector3(-18, 0, 0) if not hit else Vector3(38, 0, 0), "head": Vector3(8, 0, 0) if not hit else Vector3(-22, 0, 0)}, k)
			else: var s := "L" if d == 1 else "R"; _over({"arm" + s: Vector3(-22, 66 * m, 20 * m) if not hit else Vector3(26, -58 * m, 0), "sci" + s: Vector3(-10, 34 * m, 0) if not hit else Vector3(20, -40 * m, 0), "torso": Vector3(-4, 34 * m, 0) if not hit else Vector3(22, -36 * m, 0)}, k)
func _over(d: Dictionary, k: float) -> void:   # lay a pose over what is there
	for n in d:
		if goal.has(n): goal[n] = (goal[n] as Vector3).lerp(d[n], k)
		elif goal.has(n + "L"): var v: Vector3 = d[n]; goal[n + "L"] = (goal[n + "L"] as Vector3).lerp(v, k); goal[n + "R"] = (goal[n + "R"] as Vector3).lerp(Vector3(v.x, -v.y, -v.z), k)

func pose_from(q: FightSim.Fighter) -> void:
	var St := FightSim.St; stiff = 90.0; damp = 15.0; raise = {}; var pd := sim.f[0].pos - sim.tp; look = lerpf(look, clampf(angle_difference(sim.ty, FightSim._yaw(pd)), -1.0, 1.0) if pd.length() > 1 else 0.0, .08); _breathe(); sink = 0.0; var a := float(sim.at)
	match sim.act:
		"slam":
			var up_ := smoothstep(4, 40, a) * (1.0 - smoothstep(52, 60, a)); _over({"body": Vector3(-24, 0, 0), "torso": Vector3(-14, 0, 0), "head": Vector3(-10, 0, 0), "arm": Vector3(-50, 0, 20), "jaw": Vector3(0, 34, 0)}, up_); root_goal = Vector3(0, .16 * up_ - .20 * smoothstep(56, 62, a) * (1.0 - smoothstep(70, 96, a)), -.10 * up_)
			for k in 2: raise[k] = [global_transform * (toe_rest(k) + Vector3(0, 0, .25)), .85 * up_, minf(1, up_ * 1.6)]
			if a > 52 and a < 72: stiff = 700.0; damp = 40.0
		"charge":
			if sim.step_v > 5: _over({"head": Vector3(24, 0, 0), "body": Vector3(9, 4 * sin(clock * 22), 4 * sin(clock * 18)), "abd": Vector3(-6, 0, 0)}, 1.0); root_goal = Vector3(0, .05 * absf(sin(clock * 16)), .05); stiff = 260.0
			else: var k := smoothstep(0, 40, a); _over({"head": Vector3(30, 0, 0), "body": Vector3(12, 0, 0), "abd": Vector3(-10, 0, 0)}, k); root_goal = Vector3(0, -.10 * k, -.14 * k); raise[int(a / 14) % 2] = [global_transform * toe_rest(int(a / 14) % 2), .22 * absf(sin(a * .22)), 1.0 if a > 20 else 0.0]
		"burrow":
			if sim.hidden or a < 60: sink = 2.3 * smoothstep(10, 58, a); _over({"body": Vector3(10, 0, 6 * sin(clock * 30)), "jaw": Vector3(0, 30, 0)}, 1.0); stiff = 300.0
			else: var k := (a - 1000.0) / 60.0; root_goal = Vector3(0, .62 * exp(-k * 5.0) * float(k > 0), 0); _over({"head": Vector3(-34, 0, 0), "body": Vector3(-14, 0, 0), "jaw": Vector3(0, 40 - 50 * smoothstep(.1, .3, k), 0)}, exp(-maxf(0, k) * 2.0)); stiff = 600.0; damp = 38.0; if k < .05: root_off.y = .6
			if sim.hidden: sink = 2.3
		"whips":
			var z := {}; for x in sim.zones: if x.k == "band": z = x
			_over({"body": Vector3(6, 0, 0), "arm": Vector3(10, 40, 0), "head": Vector3(12, 0, 0)}, .8); root_goal = Vector3(0, -.12, 0)
			for s in ["L", "R"]:
				var m := 1.0 if s == "L" else -1.0; var u: float = 0.0 if z.is_empty() else clampf(float(z.age) / z.warn, 0, 1); var gone: float = 1.0 if z.is_empty() and a > 60 else 0.0
				goal["whp1" + s] = Vector3(-40 * u + 30 * gone, 70 * m * u - 60 * m * gone, 0); goal["whp2" + s] = Vector3(-30 * u + 20 * gone, 40 * m * u - 90 * m * gone, 0); goal["whp3" + s] = Vector3(-20 * u, 30 * m * u - 80 * m * gone, 0); if gone > 0: stiff = 260.0
		"brood": _over({"abd": Vector3(-14 + 8 * sin(clock * 12), 0, 0), "torso": Vector3(-16, 0, 0), "arm": Vector3(-30, 0, 44), "head": Vector3(-18, 0, 0), "jaw": Vector3(0, 40, 0)}, smoothstep(0, 24, a)); wing_buzz = .8; spread_wings(1.0); root_goal = Vector3(0, .06, 0); stiff = 200.0
	match q.st:
		St.ATTACK:
			var w := float(q.wind); var t := float(q.t)
			if sim.limb < 0:
				if t < w - 6: _front(q.dir, smoothstep(0, w * .55, t), false); stiff = 130.0; damp = 20.0
				elif t < w + 8: _front(q.dir, 1.0, true); stiff = 1500.0; damp = 58.0
				else: _front(q.dir, 1.0 - smoothstep(w + 10, q.dur, t), true); stiff = 160.0
			else:   # a leg goes up and comes down where you are standing
				var k := sim.limb; var p := Vector3(sim.f[0].pos.x, 0, sim.f[0].pos.y); var from := global_transform * toe_rest(k); var side: Vector3 = (p - from).cross(Vector3.UP).normalized() * S * .5 * float([0.0, -1.0, 1.0][q.dir])
				var u := smoothstep(0, w * .6, t); var h := smoothstep(w - 7, w, t); var back := smoothstep(w + 14, q.dur, t); raise[k] = [from.lerp(p, .30 * u).lerp(p, h * .85) + side * u * (1.0 - h * 1.5), (1.05 if q.dir == 0 else .62) * u * (1.0 - h), (1.0 - back) * minf(1, u * 2)]
				_over({"body": Vector3(0, 0, 7.0 * (1 if k % 2 == 0 else -1) * u * (1.0 - h * 1.6))}, 1.0)
		St.STUN: var k := exp(-float(q.t) * .03); _over({"head": Vector3(-14, 26 * sin(clock * 9) * k, 12 * k), "body": Vector3(-4, 0, 7 * sin(clock * 11) * k), "torso": Vector3(-12, 14 * sin(clock * 8) * k, 0), "jaw": Vector3(0, 24, 0)}, 1.0); root_goal = Vector3(0, -.10 * k, -.04); stiff = 220.0
		St.BROKEN: lie(minf(1, float(q.t) / 26.0), 1.0 - smoothstep(q.dur - 50, q.dur, q.t) if not sim.final else 1.0)
		St.FALLEN: lie(1.0, 1.0)
	if q.roar > 0: _over({"head": Vector3(-34, 14 * sin(clock * 7), 0), "body": Vector3(-12, 0, 0), "torso": Vector3(-20, 0, 0), "arm": Vector3(-40, 0, 50), "jaw": Vector3(4 * sin(clock * 50), 46, 0)}, 1.0); spread_wings(1.0); wing_buzz = 1.0; root_goal = Vector3(0, .10, 0); stiff = 240.0
func lie(k: float, hold: float) -> void:
	var b := sin(clock * 2.2); k *= hold; root_goal = Vector3(0, -float(Titans.DROP[no]) * k, 0); _over({"body": Vector3(3, 0, -5 * sim.side), "head": Vector3(22 + b * 3, -12 * sim.side, 0), "torso": Vector3(40 + b * 2, 0, 0), "abd": Vector3(-6 + b * 2, 0, 0), "arm": Vector3(30, 20, 0), "jaw": Vector3(0, 26 + 8 * b, 0), "whp1": Vector3(30, 0, 0), "whp2": Vector3(20, 0, 0)}, k); stiff = 160.0; damp = 18.0
func roar(t: float) -> void:
	_breathe(); raise = {}; var k := smoothstep(0, .35, t) * (1.0 - smoothstep(1.5, 2.0, t)); _over({"head": Vector3(-36, 16 * sin(clock * 6), 0), "body": Vector3(-14, 0, 0), "torso": Vector3(-20, 0, 0), "arm": Vector3(-44, 0, 50), "jaw": Vector3(3 * sin(clock * 46), 46, 0)}, k); spread_wings(k); wing_buzz = k; root_goal = Vector3(0, .12 * k, 0); stiff = 160.0; damp = 18.0; sink = 0.0
func idle(_armed := true) -> void: raise = {}; _breathe(); stiff = 60.0; damp = 13.0; sink = 0.0
