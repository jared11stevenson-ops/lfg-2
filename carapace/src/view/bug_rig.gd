class_name BugRig
extends Node3D
## One gladiator: skinned body, worn gear, procedural animation driven by FightSim state.
## Poses are written as per-bone euler degrees about MODEL axes (x right-to-left, y up, z forward), so they read
## the same for every species. Legs are solved with planted feet; everything is spring-smoothed for weight.

const GEAR_BONES := {"helm": ["head"], "plate": ["chest"], "greaves": ["shinL", "shinR"], "crown": ["head"], "dorsal": ["chest"], "tail": ["hips"]}
static var _mats := {}
var species := ""; var skel: Skeleton3D; var mesh: MeshInstance3D; var mat: ShaderMaterial; var bi := {}; var rest_g := {}; var gear_mats: Array[ShaderMaterial] = []
var cur := {}; var goal := {}; var vel := {}; var stiff := 260.0; var damp := 25.0
var clock := 0.0; var walk := 0.0; var root_off := Vector3.ZERO; var root_goal := Vector3.ZERO; var lean := Vector3.ZERO
var weapon_nodes: Array[Node3D] = []; var trail: MeshInstance3D; var trail_mesh := ImmediateMesh.new(); var trail_pts: Array = []; var trail_on := 0.0; var trail_color := Color(1, .8, .5)
var flash_t := 0.0; var flash_c := Color.WHITE; var prev_pos := Vector3.ZERO; var speed := Vector2.ZERO; var wing_buzz := 0.0; var scale_base := 1.0; var weapon_len := 1.2; var tuck := 0.0

static func material(dir: String, key: String) -> ShaderMaterial:
	var id := dir + "/" + key
	if not _mats.has(id):
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/chitin.gdshader")
		for t in ["col", "orm", "nrm"]: m.set_shader_parameter("tex_" + t, load("res://assets/%s/%s_%s.png" % [dir, key, t]))
		_mats[id] = m
	return _mats[id]

func build(bug: Dictionary) -> BugRig:
	species = bug.species; var sp: Dictionary = Data.SPECIES[species]; scale_base = sp.scale
	var scn: Node3D = load("res://assets/bugs/%s.glb" % species).instantiate(); add_child(scn)
	skel = scn.find_children("*", "Skeleton3D", true, false)[0]; mesh = scn.find_children("*", "MeshInstance3D", true, false)[0]
	mat = material("bugs", species).duplicate(); mesh.material_override = mat; mesh.extra_cull_margin = 2.0
	mat.set_shader_parameter("film_a", sp.film_a); mat.set_shader_parameter("film_b", sp.film_b); mat.set_shader_parameter("glow_color", sp.glow)
	if bug.get("tint"): mat.set_shader_parameter("tint", Color(bug.tint))
	var mo: Dictionary = Data.MORPHS.get(bug.get("morph", ""), {}); if mo.size(): mat.set_shader_parameter("hue_color", mo.col); mat.set_shader_parameter("hue_mix", mo.mix)
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i); bi[n] = i; rest_g[n] = skel.get_bone_global_rest(i); cur[n] = Vector3.ZERO; goal[n] = Vector3.ZERO; vel[n] = Vector3.ZERO
	var ms: Array = bug.get("molts", []); scale_base *= 1.0 + .035 * ms.size()   # every molt shows: bigger, brighter, tinted by what it became
	if ms.size(): var mc: Color = Data.MOLTS[ms[-1]].tint; mat.set_shader_parameter("film", .35 + .22 * ms.size()); mat.set_shader_parameter("tint", Color(bug.get("tint", "ffffff")).lerp(mc, .13 * ms.size()) * (1.0 + .05 * ms.size())); mat.set_shader_parameter("film_b", (sp.film_b as Color).lerp(mc, .55)); mat.set_shader_parameter("glow_color", (sp.glow as Color).lerp(mc, .30)); mat.set_shader_parameter("glow", 1.5 + .6 * ms.size())
	if mo.size(): mat.set_shader_parameter("glow_color", mo.glow); mat.set_shader_parameter("film_a", (mo.col as Color).lerp(mo.glow, .5)); mat.set_shader_parameter("film_b", mo.glow); mat.set_shader_parameter("rim", .9)
	scale = Vector3.ONE * scale_base; wear(bug.get("gear", {}))
	trail = MeshInstance3D.new(); trail.mesh = trail_mesh; trail.top_level = true; trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; tm.vertex_color_use_as_albedo = true; tm.cull_mode = BaseMaterial3D.CULL_DISABLED; trail.material_override = tm; add_child(trail)
	idle(); for n in goal: cur[n] = goal[n]
	return self

func _attach(bone: String, key: String, group: String, rarity: int, xf: Transform3D, flip := false) -> Node3D:
	var at := BoneAttachment3D.new(); at.bone_name = bone; skel.add_child(at); at.set_meta("gear", true)
	var n: Node3D = load("res://assets/gear/%s.glb" % key).instantiate(); at.add_child(n)
	# bones rest rotated; undo that so props are authored in model space
	var inv: Basis = rest_g[bone].basis.inverse(); n.transform = Transform3D(inv, Vector3.ZERO) * xf
	if flip: n.transform = Transform3D(inv * Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO) * xf
	var m: ShaderMaterial = material("gear", group).duplicate(); var gl: Color = Data.SPECIES[species].glow if group == "mutations" else [Color("d8a860"), Color("5fd8ff"), Color("ffb63a"), Color("ff4a2a")][rarity]
	m.set_shader_parameter("glow_color", gl); m.set_shader_parameter("tint", [Color(.72, .70, .68), Color(.86, .96, 1.08), Color(1.18, 1.0, .68), Color(1.15, .62, .56)][rarity] if group != "mutations" else Color.WHITE)
	m.set_shader_parameter("film", .06 if rarity < 2 else .25); m.set_shader_parameter("rim", .25); m.set_shader_parameter("glow", 1.4 + rarity * .5)
	for c in n.find_children("*", "MeshInstance3D", true, false): c.material_override = m
	gear_mats.append(m); return n

func wear(gear: Dictionary) -> void:
	for c in skel.get_children(): if c.has_meta("gear"): skel.remove_child(c); c.queue_free()
	gear_mats.clear(); weapon_nodes.clear(); var gs: float = Data.SPECIES[species].gs; var head_drop := {"manthrax": Vector3(0, .02, .03), "lunath": Vector3(0, .02, .0), "goliarch": Vector3(0, -.03, .02), "bastillid": Vector3(0, -.03, 0), "akridon": Vector3(0, .05, -.02), "phasmora": Vector3(0, .05, .0), "lampyra": Vector3(0, .03, -.02)}.get(species, Vector3.ZERO) as Vector3
	for slot in Data.SLOTS:
		var it: Variant = gear.get(slot); if not it: continue
		var key: String = it.key; var r: int = it.rarity; var S := Basis.from_scale(Vector3.ONE * gs)
		match slot:
			"weapon":
				var two: bool = Data.GEAR[key].get("two", false)
				# grip sits in the claw; blade leaves the fist forward and up
				var xf := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(62)) * Basis.from_scale(Vector3.ONE * lerpf(gs, 1.0, .5)), Vector3(-.012, -.105, .035))
				var wg := "relics" if Data.GEAR[key].has("relic") else "weapons"; weapon_nodes.append(_attach("handR", key, wg, r, xf)); weapon_len = Data.GEAR[key].reach * .5
				if two: xf.origin.x *= -1.0; weapon_nodes.append(_attach("handL", key, "weapons", r, xf))
			"plate":
				_attach("chest", key, "armour", r, Transform3D(S * Basis.from_scale(Vector3(1.0, 1.0, .98)), Vector3(0, .02, 0)))
				var pk: String = key.replace("plate", "pauldron")
				_attach("uarmL", pk, "armour", r, Transform3D(S, Vector3(0, .02, 0))); _attach("uarmR", pk, "armour", r, Transform3D(S, Vector3(0, .02, 0)), true)
			"helm": _attach("head", key, "armour", r, Transform3D(S * .92, Vector3(0, .02, .02) + head_drop))
			"greaves": _attach("shinL", key, "armour", r, Transform3D(S, Vector3.ZERO)); _attach("shinR", key, "armour", r, Transform3D(S, Vector3.ZERO), true)
			_: _attach(GEAR_BONES[slot][0], key, "mutations", r, Transform3D(S, head_drop if slot == "crown" else Vector3.ZERO))

# ------------------------------------------------------------------ poses
func P(d: Dictionary, reset := true) -> void:
	if reset: for n in goal: goal[n] = Vector3.ZERO
	for n in d:
		if goal.has(n): goal[n] = d[n]
		elif goal.has(n + "L"): var v: Vector3 = d[n]; goal[n + "L"] = v; goal[n + "R"] = Vector3(v.x, -v.y, -v.z)
const GUARD := [
	{"uarmR": Vector3(-105, 0, 18), "farmR": Vector3(-62, 0, -22), "handR": Vector3(10, 0, 40), "uarmL": Vector3(-62, 0, -12), "farmL": Vector3(-82, 0, 34), "chest": Vector3(4, 0, 0)},
	{"uarmR": Vector3(-64, 44, 6), "farmR": Vector3(-70, 42, 0), "handR": Vector3(-8, 0, -46), "uarmL": Vector3(-48, 0, 18), "farmL": Vector3(-88, 0, 12), "chest": Vector3(6, 24, 0)},
	{"uarmR": Vector3(-38, -30, -30), "farmR": Vector3(-72, -14, 0), "handR": Vector3(-6, 0, 38), "uarmL": Vector3(-72, 0, -10), "farmL": Vector3(-74, 0, 40), "chest": Vector3(6, -22, 0)}]
# wind-up, impact, follow-through for high / from my left / from my right
const SWING := [
	[{"uarmR": Vector3(-172, 0, 14), "farmR": Vector3(-74, 0, 0), "handR": Vector3(38, 0, 0), "uarmL": Vector3(-150, 0, -10), "farmL": Vector3(-50, 0, 20), "chest": Vector3(-22, -8, 0), "head": Vector3(14, 0, 0), "abd": Vector3(16, 0, 0)},
	 {"uarmR": Vector3(-58, 14, 4), "farmR": Vector3(-14, 0, 0), "handR": Vector3(-18, 0, 0), "uarmL": Vector3(-40, 0, 10), "farmL": Vector3(-30, 0, 20), "chest": Vector3(34, 10, 0), "head": Vector3(-20, 0, 0), "abd": Vector3(-18, 0, 0)},
	 {"uarmR": Vector3(-22, 24, 0), "farmR": Vector3(-20, 0, 0), "handR": Vector3(-34, 0, 0), "uarmL": Vector3(10, 0, 26), "farmL": Vector3(-36, 0, 0), "chest": Vector3(42, 16, 0), "head": Vector3(-28, 0, 0), "abd": Vector3(-24, 0, 0)}],
	[{"uarmR": Vector3(-82, 78, 0), "farmR": Vector3(-72, 50, 0), "handR": Vector3(0, 30, -58), "uarmL": Vector3(-30, 0, 34), "farmL": Vector3(-60, 0, 0), "chest": Vector3(4, 54, 0), "head": Vector3(0, -38, 0), "abd": Vector3(0, -24, 0)},
	 {"uarmR": Vector3(-86, -10, 0), "farmR": Vector3(-10, 0, 0), "handR": Vector3(-28, -40, 74), "uarmL": Vector3(12, 0, 40), "farmL": Vector3(-44, 0, 0), "chest": Vector3(12, -22, 0), "head": Vector3(0, 16, 0), "abd": Vector3(0, 16, 0)},
	 {"uarmR": Vector3(-70, -74, 0), "farmR": Vector3(-14, 0, 0), "handR": Vector3(-20, -50, 70), "uarmL": Vector3(26, 0, 30), "farmL": Vector3(-50, 0, 0), "chest": Vector3(14, -48, 0), "head": Vector3(0, 36, 0), "abd": Vector3(0, 28, 0)}],
	[{"uarmR": Vector3(-74, -92, 0), "farmR": Vector3(-58, 0, 0), "handR": Vector3(0, -20, 70), "uarmL": Vector3(-56, 0, 0), "farmL": Vector3(-62, 0, 30), "chest": Vector3(2, -54, 0), "head": Vector3(0, 40, 0), "abd": Vector3(0, 26, 0)},
	 {"uarmR": Vector3(-84, 10, 0), "farmR": Vector3(-10, 0, 0), "handR": Vector3(-28, 30, -70), "uarmL": Vector3(6, 0, 34), "farmL": Vector3(-50, 0, 0), "chest": Vector3(12, 24, 0), "head": Vector3(0, -18, 0), "abd": Vector3(0, -18, 0)},
	 {"uarmR": Vector3(-68, 66, 0), "farmR": Vector3(-26, 20, 0), "handR": Vector3(-20, 40, -70), "uarmL": Vector3(24, 0, 28), "farmL": Vector3(-50, 0, 0), "chest": Vector3(14, 50, 0), "head": Vector3(0, -36, 0), "abd": Vector3(0, -28, 0)}]]

static func mixp(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var r := {}
	for k in a: r[k] = (a[k] as Vector3).lerp(b.get(k, Vector3.ZERO), t)
	for k in b: if not a.has(k): r[k] = (b[k] as Vector3) * t
	return r

func idle(armed := true) -> void:
	var b := sin(clock * 1.9); var g: Dictionary = GUARD[2] if armed and weapon_nodes.size() else {"uarm": Vector3(-18, 0, 10), "farm": Vector3(-42, 0, 0)}
	P(g); goal["chest"] += Vector3(3 + b * 1.6, 0, 0); goal["head"] = Vector3(-2 - b * 1.5, sin(clock * .6) * 9, 0); goal["abd"] = Vector3(b * 3, sin(clock * .8) * 4, 0); _alive(b); root_goal = Vector3(0, b * .008 - .02, 0); tuck = .06

func _alive(b: float) -> void:   # secondary motion every bug shares
	for s in ["L", "R"]:
		var k := 1.0 if s == "L" else -1.0
		if goal.has("mand" + s): goal["mand" + s] = Vector3(0, k * (6 + 8 * sin(clock * 2.3 + (k * .4))), 0)
		if goal.has("marm" + s): goal["marm" + s] = Vector3(-30 + b * 4, 0, k * -8); goal["mfor" + s] = Vector3(-34 + 6 * sin(clock * 3.1 + k), 0, 0)
		if goal.has("wing" + s): goal["wing" + s] = Vector3(4 + b * 1.5, k * 4, k * 3)
	if goal.has("tail1"): goal["tail1"] = Vector3(b * 3, sin(clock * 1.1) * 7, 0); goal["tail2"] = Vector3(b * 4, sin(clock * 1.1 - .5) * 8, 0); goal["tail3"] = Vector3(-b * 6, sin(clock * 1.1 - 1.) * 6, 0)

func spread_wings(a: float) -> void: for s in ["L", "R"]: if goal.has("wing" + s): goal["wing" + s] = Vector3(a * 34, (1 if s == "L" else -1) * a * 46, (1 if s == "L" else -1) * a * 52)

## Drive the body from simulation state
func pose_from(q: FightSim.Fighter) -> void:
	var S := FightSim.St; var t := float(q.t); stiff = 250.0; damp = 24.0; root_goal = Vector3.ZERO; tuck = .08; var b := sin(clock * 2.6)
	match q.st:
		S.FREE:
			if q.locked: P(GUARD[q.stance]); goal["head"] = -goal["chest"] * .8; tuck = .13; stiff = 420.0; damp = 34.0
			elif speed.length() > 2.5: P({"chest": Vector3(24, 0, 0), "head": Vector3(-24, 0, 0), "uarmR": Vector3(24, 0, -14), "farmR": Vector3(-40, 0, 0), "uarmL": Vector3(18 * sin(walk) - 10, 0, 10), "farmL": Vector3(-64, 0, 0), "abd": Vector3(14, 0, 0)}); tuck = .1
			else: idle(); return
			goal["chest"] += Vector3(b * 1.5, 0, 0); _alive(b)
		S.ATTACK:
			var a: Array = SWING[q.dir]; var w := float(q.wind); var p: Dictionary; stiff = 520.0; damp = 34.0
			if t < w - 5:
				p = mixp(GUARD[q.dir], a[0], clampf(t / (w * .5), 0, 1)); tuck = .16
				if t > w * .5: root_goal = Vector3(0, 0, -.10)
			elif t <= w + 2: p = a[1]; stiff = 1900.0; damp = 62.0; tuck = .20; root_goal = Vector3(0, -.03, .22)
			else: p = mixp(a[2], GUARD[q.stance], smoothstep(w + 12, q.dur, t)); stiff = 420.0; root_goal = Vector3(0, 0, .14)
			P(p); _alive(b)
			if q.kind == 1 or q.kind == 3: spread_wings(.35 * smoothstep(0, w, t))
			if goal.has("tail3") and q.unblock: goal["tail1"] = Vector3(20, 0, 0) if t > w - 5 else Vector3(-20, 0, 0); goal["tail2"] = goal["tail1"]; goal["tail3"] = goal["tail1"] * 1.6
			if q.kind >= 2: root_goal += Vector3(0, .05 * sin(PI * clampf(t / q.dur, 0, 1)), 0)
		S.RECOIL: P(mixp(GUARD[q.stance], {"chest": Vector3(-14, 0, 0), "head": Vector3(10, 0, 0)}, .3)); goal["chest"] += Vector3(-10, 0, 0); root_goal = Vector3(0, -.04, -.08); stiff = 700.0; tuck = .2; _alive(b)
		S.STUN:
			var k := (1.0 if q.stance != 1 else -1.0) * exp(-t * .06); P({"chest": Vector3(-26, 30 * k, 10 * k), "head": Vector3(-24, 34 * k, 0), "uarm": Vector3(18, 0, 38), "farm": Vector3(-40, 0, 0), "abd": Vector3(22, 0, 0)}); root_goal = Vector3(0, -.10, -.16); stiff = 620.0; damp = 26.0; tuck = .24; _alive(b)
		S.DODGE:
			var a := sin(PI * clampf(t / q.dur, 0, 1)); var l := (Vector2(q.dash.x, q.dash.y).rotated(q.yaw) if q.dash else Vector2.ZERO)
			P({"chest": Vector3(28, 0, 0), "head": Vector3(-26, 0, 0), "uarm": Vector3(-20, 0, 24), "farm": Vector3(-80, 0, 0), "abd": Vector3(20, 0, 0)}); goal["hips"] = Vector3(l.y * 22 * a, 0, -l.x * 26 * a); root_goal = Vector3(0, .16 * a - .12, 0); tuck = .26; stiff = 600.0; spread_wings(a); wing_buzz = a
		S.BREAK:
			var r := t < 14
			P({"uarm": Vector3(-20, 0, 40) if r else Vector3(-88, 0, -16), "farm": Vector3(-70, 0, 0) if r else Vector3(-12, 0, 0), "chest": Vector3(-12, 0, 0) if r else Vector3(30, 0, 0), "head": Vector3(-4, 0, 0) if r else Vector3(-30, 0, 0)}); stiff = 900.0; damp = 44.0; root_goal = Vector3(0, -.05, -.05 if r else .3); tuck = .2; _alive(b); for s in ["L", "R"]: if goal.has("mand" + s): goal["mand" + s] = Vector3(0, (28 if r else -16) * (1 if s == "L" else -1), 0)
		S.HELD, S.BROKEN: P({"chest": Vector3(-20, 16 * b, 0), "head": Vector3(-26, 0, 12 * b), "uarm": Vector3(-14, 0, 62), "farm": Vector3(-30, 0, 0), "abd": Vector3(18, 0, 0)}); root_goal = Vector3(0, -.12, -.1); tuck = .28; stiff = 520.0; _alive(b)
		S.PARRY: var p: Dictionary = GUARD[q.stance].duplicate(); p["chest"] = p["chest"] * 1.6 + Vector3(12, 0, 0); P(p); goal["uarmR"] += Vector3(-26, 0, 0); goal["farmR"] *= .35; stiff = 1700.0; damp = 58.0; root_goal = Vector3(0, -.02, .16); tuck = .18; _alive(b); spread_wings(.3)
		S.DOWN: _down(clampf(t / 14.0, 0, 1) * (1.0 - smoothstep(q.dur - 22, q.dur, t)))
		S.FRENZY:
			var art: Dictionary = FightSim.ARTS[q.s.species]; var n := 0; var prev := 0.0; var fly: float = {"vespyr": .75, "lunath": .5, "manthrax": .22, "formaul": .04, "threnody": .34, "cicadon": .30, "lampyra": .32, "odonax": .62, "phasmora": .0}.get(q.s.species, .10)
			for x in art.hits: if t > x + 5: n += 1; prev = x + 5
			var nxt: float = art.hits[mini(n, art.hits.size() - 1)]; var k := clampf((t - prev) / maxf(1.0, nxt - 4.0 - prev), 0, 1); var big: bool = n >= art.hits.size() - 1; var i := 0 if big else 1 + n % 2
			if n >= art.hits.size(): P(mixp(SWING[0][2], GUARD[q.stance], clampf((t - prev) / 24.0, 0, 1))); stiff = 420.0
			elif k < 1.0: P(SWING[i][0]); stiff = 700.0; damp = 40.0
			else: P(SWING[i][1]); stiff = 2100.0; damp = 64.0
			match q.s.species:
				"akridon":   # tucked in the air, legs thrown out for the landing
					for x in art.hits: if t > x - 20 and t < x: var u: float = (t - x + 20.0) / 20.0; fly = 2.7 * sin(PI * u); P({"chest": Vector3(-10 + 40 * u, 0, 0), "head": Vector3(-20, 0, 0), "uarm": Vector3(-130 + 60 * u, 0, 24), "farm": Vector3(-50, 0, 0), "abd": Vector3(24 - 40 * u, 0, 0)}); stiff = 620.0; damp = 36.0; k = 0.0; big = false
				"scarabast": P({"uarm": Vector3(-86, 0, -8), "farm": Vector3(-24, 0, 0), "chest": Vector3(22 + 5 * sin(t * .3), 0, 0), "head": Vector3(-20, 0, 0)}); stiff = 500.0; damp = 34.0; big = false
				"phasmora": P({"uarm": Vector3(-160 if k < 1.0 else -40, 0, 30), "farm": Vector3(-20, 0, 0), "marm": Vector3(-80, 0, 30), "chest": Vector3(-14 if k < 1.0 else 20, 0, 0), "head": Vector3(-10, 0, 0)}); stiff = 420.0 if k < 1.0 else 1600.0; damp = 40.0; big = false
				"scolopex": if t > art.hits[0] and t < art.hits[-1] - 14: P({"uarm": Vector3(-88, 0, -30 + 8 * sin(t * .5)), "farm": Vector3(-46, 0, 40), "marm": Vector3(-70, 0, -20), "chest": Vector3(16, 0, 0), "head": Vector3(10 + 8 * sin(t * .5), 0, 0), "abd": Vector3(-26, 0, 0), "tail1": Vector3(-30, 0, 0), "tail2": Vector3(-40, 0, 0), "tail3": Vector3(-50, 0, 0)}); stiff = 700.0; damp = 40.0; big = false
				"odonax": P({"uarm": Vector3(-60, 0, -30), "farm": Vector3(-70, 0, 0), "chest": Vector3(46, 0, 0), "head": Vector3(-44, 0, 0), "abd": Vector3(34, 0, 0), "hips": Vector3(16, 0, 0)}); stiff = 700.0; damp = 40.0; big = false
			spread_wings(1.0 if fly > .2 else .5); wing_buzz = .12 if q.s.species in ["threnody", "akridon", "phasmora"] else (1.0 if fly > .2 else .3); root_goal = Vector3(0, fly + (.28 * sin(k * PI * .5) if big and k < 1.0 else 0.0), 0); goal["hips"] += Vector3(0, sin(t * .21) * (40.0 if q.s.species == "lunath" else 14.0), 0); tuck = .1
		S.FALLEN: kneel()

func _down(k: float) -> void:
	P({"hips": Vector3(-78 * k, 0, 0), "chest": Vector3(14, 0, 0), "head": Vector3(20, 0, 0), "uarm": Vector3(-20, 0, 58), "farm": Vector3(-44, 0, 0), "abd": Vector3(60 * k, 0, 0)}); root_goal = Vector3(0, -.62 * k, -.2 * k); tuck = .1; stiff = 420.0
func kneel() -> void:
	var b := sin(clock * 3.2); P({"chest": Vector3(38 + b * 4, 0, 0), "head": Vector3(26, 0, 0), "uarm": Vector3(-34, 0, 10), "farm": Vector3(-30, 0, 0), "abd": Vector3(-26, 0, 0), "hips": Vector3(8, 0, 0)}); root_goal = Vector3(0, -.36, 0); tuck = .0; stiff = 120.0; damp = 18.0; _alive(b)
func roar(t: float) -> void:
	var k := smoothstep(0, .3, t) * (1.0 - smoothstep(1.3, 1.7, t)); P(mixp(GUARD[2], {"chest": Vector3(-28, 0, 0), "head": Vector3(-30, 0, 0), "uarm": Vector3(-30, 0, 74), "uarmL": Vector3(-30, 0, 74), "uarmR": Vector3(-150, 0, -20), "farm": Vector3(-24, 0, 0), "farmL": Vector3(-40, 0, 0), "farmR": Vector3(-20, 0, 0), "abd": Vector3(22, 0, 0)}, k)); spread_wings(k); wing_buzz = k; root_goal = Vector3(0, .04 * k, 0); for s in ["L", "R"]: if goal.has("mand" + s): goal["mand" + s] = Vector3(sin(clock * 40) * 3, 34 * k * (1 if s == "L" else -1), 0)
func execute(t: float) -> void:   # standing over a fallen rival
	P(SWING[0][0] if t < .9 else SWING[0][2]); stiff = 160.0 if t < .9 else 2200.0; damp = 20.0 if t < .9 else 66.0; root_goal = Vector3(0, .05, -.1) if t < .9 else Vector3(0, -.08, .3); spread_wings(1.0 if t < .9 else .2)

func set_all(k: String, v: Variant) -> void:
	for m: ShaderMaterial in [mat] + gear_mats: m.set_shader_parameter(k, v)
func hit_flash(c: Color, d := .14) -> void: flash_c = c; flash_t = d
func dissolve(v: float, c := Color(1, .45, .1)) -> void:
	for m: ShaderMaterial in [mat] + gear_mats: m.set_shader_parameter("dissolve", v); m.set_shader_parameter("dissolve_color", c)
func weapon_tip() -> Vector3:
	if weapon_nodes.size(): return weapon_nodes[0].global_transform * Vector3(0, weapon_len, 0)
	return skel.global_transform * (skel.get_bone_global_pose(bi["handR"]) * Vector3(0, -.1, 0))
func bone_pos(n: String) -> Vector3: return skel.global_transform * skel.get_bone_global_pose(bi[n]).origin

func animate(dt: float) -> void:
	clock += dt; dt = minf(dt, .033)
	var v := (global_position - prev_pos) / maxf(dt, .001); prev_pos = global_position; if v.length() > 30: v = Vector3.ZERO
	var lv := global_basis.orthonormalized().inverse() * v; speed = speed.lerp(Vector2(lv.x, lv.z), 1.0 - exp(-dt * 14)); walk += dt * clampf(speed.length() * 3.1, 0.0, 15.0)
	for n in goal:   # critically-ish damped springs
		var x: Vector3 = cur[n]; var u: Vector3 = vel[n]; var sub := 2
		for k in sub: u += ((goal[n] - x) * stiff - u * damp) * dt / sub; x += u * dt / sub
		cur[n] = x; vel[n] = u
	root_off = root_off.lerp(root_goal, 1.0 - exp(-dt * 16)); wing_buzz = move_toward(wing_buzz, 0, dt * 3)
	var gait := clampf(speed.length() / 2.0, 0, 1); var bob := absf(sin(walk)) * .045 * gait
	for n in bi: if not (n.begins_with("thigh") or n.begins_with("shin") or n.begins_with("foot")): _rot(n, cur[n] + (Vector3(sin(clock * 95) * 14 * wing_buzz, 0, 0) if n.begins_with("wing") else Vector3.ZERO))
	var hb: int = bi["hips"]; var hp: Vector3 = rest_g["hips"].origin + root_off + Vector3(0, bob - tuck, 0)
	skel.set_bone_pose_position(hb, hp)
	_legs(gait)
	if flash_t > 0: flash_t -= dt
	var fa := clampf(flash_t * 9.0, 0, 1) * .7; mat.set_shader_parameter("flash", Color(flash_c, fa)); for m in gear_mats: m.set_shader_parameter("flash", Color(flash_c, fa * .6))
	_trail(dt)

func _rot(n: String, e: Vector3) -> void:
	var i: int = bi[n]; var g: Basis = rest_g[n].basis; var d := Basis.from_euler(e * (PI / 180.0), EULER_ORDER_YXZ)
	skel.set_bone_pose_rotation(i, (skel.get_bone_rest(i).basis * (g.inverse() * d * g)).orthonormalized().get_rotation_quaternion())

func _legs(gait: float) -> void:
	var inv := skel.get_bone_global_pose(bi["hips"]); var hb: Basis = inv.basis * rest_g["hips"].basis.inverse(); var dir := speed / maxf(speed.length(), .01)
	for s in ["L", "R"]:
		var k := 1.0 if s == "L" else -1.0; var ph := walk + (0.0 if s == "L" else PI)
		var rt: Transform3D = rest_g["thigh" + s]; var rs: Transform3D = rest_g["shin" + s]; var rf: Transform3D = rest_g["foot" + s]
		var hip: Vector3 = inv.origin + hb * (rt.origin - rest_g["hips"].origin)
		# swing foot travels along the actual ground velocity, stance foot slides back under the body
		var st := sin(ph); var lift := maxf(0.0, cos(ph)) * .20 * gait; var stride := .34 * gait
		var tgt: Vector3 = rf.origin + Vector3(dir.x * st * stride + k * .05, lift, dir.y * st * stride + (.13 * -k if gait < .3 else 0.0))
		var a := rt.origin.distance_to(rs.origin); var b := rs.origin.distance_to(rf.origin); var d := tgt - hip; var l := clampf(d.length(), absf(a - b) + .02, a + b - .01); d = d.normalized()
		var pole := (Vector3(k * .35, 0, 1) - d * d.dot(Vector3(k * .35, 0, 1))).normalized(); var ca := clampf((a * a + l * l - b * b) / (2 * a * l), -1, 1)
		var knee := hip + d * a * ca + pole * a * sqrt(1.0 - ca * ca); var ankle := hip + d * l
		var q1 := Quaternion((rs.origin - rt.origin).normalized(), (knee - hip).normalized()); var q2 := Quaternion((rf.origin - rs.origin).normalized(), (ankle - knee).normalized())
		_global("thigh" + s, Basis(q1) * rt.basis); _global("shin" + s, Basis(q2) * rs.basis); _global("foot" + s, Basis(Vector3.RIGHT, lift * 2.6) * rf.basis)

func _global(n: String, b: Basis) -> void:
	var i: int = bi[n]; var p := skel.get_bone_global_pose(skel.get_bone_parent(i)).basis; skel.set_bone_pose_rotation(i, (p.inverse() * b).orthonormalized().get_rotation_quaternion())

func _trail(dt: float) -> void:
	trail_on = maxf(0, trail_on - dt); trail_mesh.clear_surfaces()
	if trail_on > 0: var a := weapon_tip(); var h := bone_pos("handR"); trail_pts.push_front([a, a.lerp(h, .55), clock])
	while trail_pts.size() > 0 and (clock - trail_pts[-1][2] > .16 or trail_pts.size() > 22): trail_pts.pop_back()
	if trail_pts.size() < 3: return
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in trail_pts.size():
		var k: float = 1.0 - (clock - trail_pts[i][2]) / .16; var c := trail_color; c.a = k * k * .8; trail_mesh.surface_set_color(c); trail_mesh.surface_add_vertex(trail_pts[i][0]); c.a *= .05; trail_mesh.surface_set_color(c); trail_mesh.surface_add_vertex(trail_pts[i][1])
	trail_mesh.surface_end()
