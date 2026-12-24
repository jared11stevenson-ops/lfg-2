class_name Beast extends Node3D
# A procedurally animated animal: 21-bone rig, pose vectors, two-bone leg IK, gait, blinking and shell fur.
enum { HIPS, SPINE, CHEST, NECK, HEAD, JAW, T1, FL = 9, FR = 12, BL = 15, BR = 18 }
enum { PZ, PY, PITCH, ROLL, YAW, SP, SY, NP, NY, HP, HY, HR, JW, TP, TY, FA, BA, FLX, FLY, FLZ, FRX, FRY, FRZ, BLX, BLY, BLZ, BRX, BRY, BRZ, PW, LIE, PN }
const PARENT := [-1, 0, 1, 2, 3, 4, 0, 6, 7, 2, 9, 10, 2, 12, 13, 0, 15, 16, 0, 18, 19]
const LEGS := [FL, FR, BL, BR]
static var defs := {}
static var BASE := {}
static var CLIP := {}
static var shells := 6
static var lod := "lo"

var key: String
var sp_: Dictionary # species data
var d: Dictionary   # rig data
var S := 1.0
var skel := Skeleton3D.new()
var body := MeshInstance3D.new()
var shade := MeshInstance3D.new() # casts the shadow from a light mesh, so fur layers never enter the shadow pass
var mats: Array[ShaderMaterial] = []
var hard: ShaderMaterial
var eye: ShaderMaterial
var fur: Array[ShaderMaterial] = []
var lids: Array[MeshInstance3D] = []
var cur := PackedFloat32Array()
var tgt := PackedFloat32Array()
var base := "stand"
var clip: Array = []
var cf := 0.0
var rate := 1.0
var loop := false
var gait := 0.0
var speed := 0.0
var t := 0.0
var blink := 1.0
var eyes_shut := 0.0
var anger := 0.0
var stiff := 14.0
var lean := 0.0
var shiver := 0.0
var wag := false
var dead := false
var lid := 0.0
var wq: Array[Quaternion] = []
var wp := PackedVector3Array()
var offs := PackedVector3Array()
var J := PackedVector3Array()
var seg := {}
var _u := {}
var dirt := 0.0: set = set_dirt
var wound := 0.0: set = set_wound
var flash := 0.0: set = set_flash
var fade := 0.0: set = set_fade

static func boot() -> void:
	if CLIP.size(): return
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/beasts/clips.json"))
	for k in j.base: BASE[k] = PackedFloat32Array(j.base[k])
	for k in j.clips:
		var c := []; for q in j.clips[k]: c.append([float(q[0]), PackedFloat32Array(q[1]) if q[1] != null else null, bool(q[2])])
		CLIP[k] = c
static func def(k: String) -> Dictionary:
	if defs.has(k): return defs[k]
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/beasts/%s.json" % k)); var a := PackedVector3Array()
	for v in j.joints: a.append(Vector3(v[0], v[1], v[2]))
	j.J = a; defs[k] = j; return j
static func clip_len(n: String) -> float: return CLIP[n][-1][0]

func _init(k: String, coat: Dictionary = {}, size := 1.0) -> void:
	boot(); key = k; sp_ = Data.SPECIES[k]; d = def(k); S = d.S; J = d.J; scale = Vector3.ONE * sp_.scale * size
	for i in 21:
		skel.add_bone("b%d" % i); var p: int = PARENT[i]
		if p >= 0: skel.set_bone_parent(i, p)
		offs.append(J[i] - (J[p] if p >= 0 else Vector3.ZERO)); skel.set_bone_rest(i, Transform3D(Basis(), offs[i])); wq.append(Quaternion.IDENTITY); wp.append(J[i])
	skel.reset_bone_poses(); add_child(skel); skel.add_child(body); skel.add_child(shade); shade.mesh = load("res://assets/beasts/%s_xs.res" % key); shade.skeleton = NodePath(".."); shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pal: Dictionary = sp_.pal.merged(coat, true); hard = ShaderMaterial.new(); hard.shader = load("res://shaders/hard.gdshader"); mats.append(mk("res://shaders/beast.gdshader", pal)); mats[0].set_shader_parameter("skin", 1.0 if sp_.kind == 4 else 0.0)
	set_detail()
	var head := BoneAttachment3D.new(); head.bone_name = "b4"; skel.add_child(head); eye = ShaderMaterial.new(); eye.shader = load("res://shaders/eye.gdshader"); eye.set_shader_parameter("iris", Color(pal.iris)); var r: float = d.eye_r
	var lm := StandardMaterial3D.new(); lm.albedo_color = Color(pal.D).lerp(Color(pal.A), .55); lm.roughness = .8; var gm := StandardMaterial3D.new(); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 2:
		var x := -1.0 if i else 1.0; var g := Node3D.new(); g.position = Vector3(d.eyes[i][0], d.eyes[i][1], d.eyes[i][2]) - J[HEAD]; g.quaternion = Quaternion(Vector3(0, 0, 1), Vector3(x * d.eye_dir[0] * (1.2 if sp_.kind == 4 else .95), .08, d.eye_dir[2]).normalized()); head.add_child(g)
		_ball(g, r, eye, false, 20, 14).rotation.x = PI / 2; _ball(g, r * .16, gm, false, 6, 4).position = Vector3(x * r * .28 + r * .1, r * .36, r * .9); lids.append(_ball(g, r * 1.09, lm, true, 16, 6))
	cur.resize(PN); tgt.resize(PN); t = randf() * 10; blink = randf() * 3
	for b in LEGS: var a := J[b + 1] - J[b]; var c := J[b + 2] - J[b + 1]; seg[b] = [a.length(), c.length(), a.normalized(), c.normalized()]
	solve()
func _ball(p: Node3D, r: float, m: Material, half: bool, a: int, b: int) -> MeshInstance3D:
	var s := SphereMesh.new(); s.radius = r; s.height = r if half else r * 2; s.is_hemisphere = half; s.radial_segments = a; s.rings = b; s.material = m; var i := MeshInstance3D.new(); i.mesh = s; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.add_child(i); return i
func mk(sh: String, pal: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load(sh)
	for c in "ABCD": m.set_shader_parameter("col_" + c.to_lower(), Color(pal[c]))
	_u.pal = pal; return m
# (Re)builds the fur chain and picks the mesh for the current quality level.
func set_detail(n := -1) -> void:
	if n < 0: n = shells
	body.mesh = load("res://assets/beasts/%s_%s.res" % [key, lod]); body.skeleton = NodePath(".."); mats.resize(1); fur.clear(); mats[0].next_pass = null
	if sp_.furry and n > 0:
		var prev := mats[0]
		for i in n: var m := mk("res://shaders/fur.gdshader", _u.pal); m.set_shader_parameter("shell", (i + 1.0) / n); prev.next_pass = m; prev = m; fur.append(m); mats.append(m)
	body.set_surface_override_material(0, mats[0]); body.set_surface_override_material(1, hard)
	for k in ["rim", "dirt", "wound", "flash", "fade"]: if _u.has(k): _all(k, _u[k])
func _all(k: String, v) -> void: _u[k] = v; for m in mats: m.set_shader_parameter(k, v)
func set_rim(c: Color) -> void: _all("rim", c)
func set_dirt(v: float) -> void: if absf(v - dirt) > .004: dirt = v; _all("dirt", v)
func set_wound(v: float) -> void: if absf(v - wound) > .004: wound = v; _all("wound", v)
func set_flash(v: float) -> void: if v != flash: flash = v; _all("flash", v)
func set_fade(v: float) -> void: if v != fade: fade = v; _all("fade", v); hard.set_shader_parameter("fade", v); eye.set_shader_parameter("fade", v); shade.visible = v < .5; for l in lids: l.visible = v < .5

func play(n: String, r := 1.0, lp := false) -> void: clip = CLIP[n]; cf = 0; rate = r; loop = lp
func hold(n: String, f: float, r := 1.0) -> void: clip = CLIP[n]; cf = f; rate = r; loop = false
func _sample() -> void:
	var n := clip.size(); var i := 0
	while i < n - 1 and clip[i + 1][0] <= cf: i += 1
	var a: Array = clip[i]; var b: Array = clip[mini(i + 1, n - 1)]; var span: float = b[0] - a[0]; var x := clampf((cf - a[0]) / span, 0, 1) if span else 0.0
	x = 1 - pow(1 - x, 3) if b[2] else x * x * (3 - 2 * x); var B: PackedFloat32Array = BASE[base]; var A: PackedFloat32Array = a[1] if a[1] != null else B; var C: PackedFloat32Array = b[1] if b[1] != null else B
	for k in PN: tgt[k] = A[k] + (C[k] - A[k]) * x

func update(dt: float, advance := true) -> void:
	t += dt
	if clip.size():
		if advance: cf += dt * 60 * rate
		if cf >= clip[-1][0] and loop: cf = 0
		elif cf >= clip[-1][0]: clip = []
	if clip.size(): _sample()
	else: tgt = BASE[base].duplicate()
	var s := absf(speed); var airb := base == "air" or base == "float"; var still := clampf(1 - s, 0, 1); var alive := 0.0 if dead else 1.0
	var br := sin(t * (1.3 if base == "sleep" else 2.4) + 1) * alive; tgt[PY] += br * .008; tgt[SP] += br * .012; tgt[NP] += sin(t * 1.7) * .03 * alive; tgt[HY] += sin(t * .7) * .05 * alive * still; tgt[TY] += sin(t * (9.0 if wag else 1.6)) * (.7 if wag else .28) * alive; tgt[YAW] += lean
	if base == "fight" and clip.is_empty() and s < .2: var w := sin(t * 4.2); tgt[PY] += absf(w) * .025; tgt[PZ] += w * .02
	if s > .05 and clip.is_empty() and not airb and tgt[LIE] < .5:
		var run := smoothstep(2.6, 5.5, s); var A := lerpf(.17, .34, run) * minf(1, .5 + s * .5); gait += dt * PI * (s / S) / (2 * A) * .92 * signf(speed)
		for q in [[FLY, 0.0], [FRY, lerpf(.5, .14, run)], [BLY, lerpf(.5, .55, run)], [BRY, lerpf(0, .68, run)]]:
			var f := fposmod(gait / TAU + q[1], 1.0)
			if f < .5: tgt[q[0] + 1] += A * (1 - f * 4)
			else: var u := (f - .5) * 2; tgt[q[0] + 1] += A * (-1 + 2 * smoothstep(0, 1, u)); tgt[q[0]] += sin(u * PI) * lerpf(.13, .24, run)
		var g := gait; tgt[PY] += sin(g * 2) * .014 * (1 - run) + sin(g + 1) * .05 * run; tgt[PITCH] += sin(g) * .11 * run; tgt[SP] += sin(g + .6) * .16 * run; tgt[NP] += sin(g * 2 + 1) * .04 - .12 * run; tgt[ROLL] += sin(g) * .03 * (1 - run); tgt[SY] += sin(g) * .06 * (1 - run); tgt[TP] += .35 * run
	if shiver: tgt[ROLL] += sin(t * 55) * .02 * shiver
	var k := 1 - exp(-(38.0 if clip.size() else stiff) * dt)
	for i in PN: cur[i] += (tgt[i] - cur[i]) * k
	solve(); blink -= dt
	if blink < -.14: blink = randf_range(1.5, 5)
	lid = lerpf(lid, maxf(eyes_shut, 1.0 if blink < 0 else 0.0), 1 - exp(-22 * dt))
	for i in 2: lids[i].basis = Basis(Vector3(0, 0, 1), (1 if i else -1) * (.10 + anger * .36) * (1 - lid)) * Basis(Vector3(1, 0, 0), lerpf(-.30 + anger * .34, 1.4, lid))
	if flash > 0: set_flash(0.0 if flash < .01 else flash * exp(-16 * maxf(dt, .008)))

func _fk(i: int, rx: float, ry: float, rz := 0.0) -> void:
	var p: int = PARENT[i]; wq[i] = (wq[p] * Quaternion.from_euler(Vector3(-rx, ry, rz))).normalized(); wp[i] = wp[p] + wq[p] * offs[i]
func _leg(b: int, par: int, n: int, rel: float, pole: float, front: bool) -> void:
	var qp := wq[par]; var o := wp[par] + qp * offs[b]; wp[b] = o; var g: Array = seg[b]; var l1: float = g[0]; var l2: float = g[1]; var foot := J[b + 2]
	if rel > 0: foot = foot.lerp(wp[par] + qp * (J[b + 2] - J[par]), rel)
	foot += Vector3(cur[n], cur[n + 1], cur[n + 2]) * S; var a := foot - o; var L := a.length(); var D := clampf(L, absf(l1 - l2) + .04, (l1 + l2) * .995); a /= maxf(L, .0001)
	var x := (D * D + l1 * l1 - l2 * l2) / (2 * D); var h := sqrt(maxf(0, l1 * l1 - x * x)); var v := qp * Vector3(0, 0, pole); v -= a * v.dot(a)
	if v.length_squared() < 1e-5: v = qp * Vector3(0, 1, 0)
	var knee := a * x + v.normalized() * h; wq[b] = (Quaternion((qp * (g[2] as Vector3)).normalized(), knee.normalized()) * qp).normalized(); wp[b + 1] = o + knee
	var shin := (a * D - knee).normalized(); wq[b + 1] = (Quaternion((wq[b] * (g[3] as Vector3)).normalized(), shin) * wq[b]).normalized(); wp[b + 2] = wp[b + 1] + shin * l2
	var q := Quaternion.IDENTITY.slerp(wq[b + 1], maxf(rel, clampf(cur[n + 1] * S * 3.2, 0, .8)))
	if front and cur[PW]: q = q * Quaternion.from_euler(Vector3(-cur[PW], 0, 0))
	wq[b + 2] = q.normalized()
func solve() -> void:
	var lie := cur[LIE]; var pitch := cur[PITCH]; var h := J[0]; h.y = lerpf(h.y + cur[PY] * S, d.lie, lie); h.z += cur[PZ] * S; wp[0] = h; wq[0] = Quaternion.from_euler(Vector3(-pitch, cur[YAW], cur[ROLL]))
	var st := -pitch * .78 * (1 - lie); var sp := cur[SP] * .5; var sy := cur[SY] * .5
	_fk(SPINE, sp, sy); _fk(CHEST, sp, sy); _fk(NECK, cur[NP] * .75 + st * .6, cur[NY] * .7 + cur[HY] * .3); _fk(HEAD, cur[HP] + cur[NP] * .1 + st * .4, cur[HY] * .7 + cur[NY] * .3, cur[HR]); _fk(JAW, (1 - clampf(cur[JW] * .86, 0, 1)) * d.open * 1.12, 0)
	_fk(T1, -cur[TP] * .7, cur[TY] * .5); _fk(T1 + 1, -cur[TP] * .5, cur[TY] * .6); _fk(T1 + 2, -cur[TP] * .3, cur[TY] * .7)
	_leg(FL, CHEST, FLX, cur[FA], -1, true); _leg(FR, CHEST, FRX, cur[FA], -1, true); _leg(BL, HIPS, BLX, cur[BA], 1, false); _leg(BR, HIPS, BRX, cur[BA], 1, false)
	skel.set_bone_pose_position(0, wp[0]); skel.set_bone_pose_rotation(0, wq[0])
	for i in range(1, 21): skel.set_bone_pose_rotation(i, wq[PARENT[i]].inverse() * wq[i])
func bone(i: int) -> Vector3: return transform * wp[i]
func mouth() -> Vector3: return transform * (wp[HEAD] + wq[HEAD] * Vector3(0, -.04, d.muz))
