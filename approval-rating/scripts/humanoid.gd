class_name Humanoid extends Node3D
## Fully procedural character animation: IK locomotion, weapon handling, action poses and a Verlet ragdoll.
const SHADER := preload("res://shaders/character.gdshader")
static var _mat: ShaderMaterial
enum {HIPS, SPINE, CHEST, HEAD, LA, LF, LH, RA, RF, RH, LT, LS, LO, RT, RS, RO}
var sk: Skeleton3D; var mi: MeshInstance3D
var o: PackedVector3Array = []      # rest joint positions
var par: PackedInt32Array = []
var gr: Array[Basis] = []           # model-space bone rotations
var S := 1.0                        # size relative to a 1.8 m human
var velocity := Vector3.ZERO; var aim_dir := Vector3.FORWARD
var armed := false; var aiming := 0.0; var crouch := 0.0; var roll := -1.0; var fly := false; var stagger := 0.0; var typing := 0.0
var aim_t := 0.0; var recoil := 0.0; var twist := 0.0
var hand_l := Vector3.ZERO; var hand_r := Vector3.ZERO; var hand_w := 0.0; var hand_t := 0.0; var lean := 0.0
var strike := -1.0
var weapon: Node3D; var phase := 0.0; var t := randf() * 9.0; var flinch := Vector2.ZERO; var flash := 0.0
var stepped := false; signal footstep
var dead := false; var P: PackedVector3Array = []; var Q: PackedVector3Array = []; var links: Array = []; var floor_y := 0.0; var rag_t := 0.0
var sv := 0.0; var chest_pos := Vector3.ZERO

static func material() -> ShaderMaterial:
	if _mat == null: _mat = ShaderMaterial.new(); _mat.shader = SHADER
	return _mat

func setup(which: String) -> Humanoid:
	var m: ArrayMesh = load("res://assets/chars/%s.res" % which)
	sk = Skeleton3D.new(); add_child(sk)
	for b in m.get_meta("bones"):
		var i := sk.add_bone(b.n); var p := Vector3(b.o[0], b.o[1], b.o[2]); o.append(p); par.append(int(b.p)); gr.append(Basis.IDENTITY)
		if b.p >= 0: sk.set_bone_parent(i, int(b.p)); p -= o[int(b.p)]
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, p)); sk.set_bone_pose_position(i, p)
	mi = MeshInstance3D.new(); mi.mesh = m; sk.add_child(mi); mi.skin = sk.create_skin_from_rest_transforms(); mi.skeleton = NodePath("..")
	mi.material_override = material(); mi.extra_cull_margin = 1.5; S = o[HIPS].y / 0.95
	return self

func param(n: String, v: Variant) -> void: mi.set_instance_shader_parameter(n, v)
func hit_flash() -> void: flash = 1.0; flinch += Vector2(randf_range(-.2, .2), randf_range(.1, .3))
func pose_hands(l: Vector3, r: Vector3) -> void: hand_l = l; hand_r = r; hand_t = 1.0
func rest_hands() -> void: hand_t = 0.0

static func frame(d: Vector3, n: Vector3) -> Basis:
	d = d.normalized(); n = (n - d * n.dot(d)).normalized()
	if n.length_squared() < .5: n = d.cross(Vector3(.3, .5, .81)).normalized()
	return Basis(d, n, d.cross(n))
func limb(a: int, b: int, tgt: Vector3, from: Vector3, pole: Vector3, rest_pole: Vector3, end: int) -> void:
	var l1 := o[a].distance_to(o[b]); var l2 := o[b].distance_to(o[end]); var v := tgt - from; var L := clampf(v.length(), .08, (l1 + l2) * .995); var d := v.normalized()
	var ca := clampf((l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), -1, 1); var pp := (pole - d * pole.dot(d)).normalized(); var n := d.cross(pp)
	var mid := from + d * l1 * ca + pp * l1 * sqrt(1 - ca * ca); var r1 := (o[b] - o[a]).normalized(); var rn := r1.cross(rest_pole)
	var R := frame(r1, rn).transposed()
	gr[a] = frame(mid - from, n) * R; gr[b] = frame(from + d * L - mid, n) * R
func apply() -> void:
	for i in 16: sk.set_bone_pose_rotation(i, (gr[i] if i == 0 else gr[par[i]].transposed() * gr[i]).orthonormalized().get_rotation_quaternion())

func _process(dt: float) -> void:
	if sk == null or dt <= 0.0: return
	t += dt
	if flash > 0.0: flash = maxf(0.0, flash - dt * 7.0); param("flash", flash)
	if dead: _ragdoll(dt); return
	aim_t = lerpf(aim_t, aiming, 1 - exp(-dt * 14)); recoil = lerpf(recoil, 0, 1 - exp(-dt * 16)); hand_w = lerpf(hand_w, hand_t, 1 - exp(-dt * 12)); flinch = flinch.lerp(Vector2.ZERO, 1 - exp(-dt * 9)); stagger = maxf(0, stagger - dt)
	var inv := global_basis.orthonormalized().inverse(); var lv := inv * velocity; lv.y = 0; sv = lerpf(sv, lv.length(), 1 - exp(-dt * 12)); var ad := (inv * aim_dir).normalized()
	var mv := smoothstep(.15, 1.2, sv); var run := smoothstep(3.6, 6.2, sv); var stride := clampf(sv * .135, .05, .52) * S
	phase = fposmod(phase + dt * PI * sv / (2 * stride) * mv, TAU)
	var sg := smoothstep(0, .4, stagger); var br := sin(t * 1.7) * .006 * S
	var pitch := asin(clampf(ad.y, -.95, .95)); var yaw := atan2(-ad.x, -ad.z)
	var hip := o[HIPS] + Vector3(0, br - crouch * .30 * S - .035 * S * mv - absf(sin(phase)) * .035 * S * mv * (1 + run) - sg * .12, crouch * .05)
	var dir := lv.normalized() if sv > .1 else Vector3.FORWARD
	var lean_v := dir * (.05 * mv + .20 * run); var fwd := -lean_v.z + lean + crouch * .42 + sg * .45 + flinch.y
	var B := Basis(Vector3.RIGHT, -fwd) * Basis(Vector3.BACK, -lean_v.x + flinch.x)
	var sway := sin(phase) * mv
	gr[HIPS] = Basis(Vector3.UP, sway * .13 * (1 - aim_t)) * Basis(Vector3.RIGHT, -fwd * .35)
	if fly: hip.y += sin(t * 2.0) * .06; gr[HIPS] = Basis(Vector3.RIGHT, -.12 - sv * .06)
	var tw := lerpf(-sway * .16 * (1 + run), -.42, aim_t) if armed else -sway * .18 * (1 + run); tw += twist
	gr[SPINE] = Basis(Vector3.UP, tw * .5) * B * Basis(Vector3.RIGHT, pitch * .35 * aim_t)
	gr[CHEST] = Basis(Vector3.UP, tw + clampf(yaw, -.6, .6) * aim_t) * B * Basis(Vector3.RIGHT, pitch * .6 * aim_t + br * 3)
	gr[HEAD] = Basis(Vector3.UP, clampf(yaw, -1.1, 1.1)) * Basis(Vector3.RIGHT, clampf(pitch, -.6, .6) - fwd * .25 - sg * .3)
	if aim_t > .3: gr[HEAD] = gr[HEAD] * Basis(Vector3.BACK, -.10 * aim_t)
	var sp := hip + gr[HIPS] * (o[SPINE] - o[HIPS]); var ch := sp + gr[SPINE] * (o[CHEST] - o[SPINE]); chest_pos = ch
	# --- legs
	for i in 2:
		var g := -1.0 if i == 0 else 1.0; var a := LT if i == 0 else RT; var p := fposmod(phase + (0.0 if i == 0 else PI), TAU)
		var off := stride * (1 - 2 * p / PI) if p < PI else -stride * cos(p - PI); var lift := maxf(0, sin(p - PI)) * (.07 + .20 * run) * S if p > PI else 0.0
		var f := o[a + 2] + dir * off * mv + Vector3(g * (.03 + .05 * crouch + .035 * aim_t) * S, lift * mv, 0)
		if mv < .5: f += Vector3(0, 0, (-.10 if i == 0 else .10) * maxf(aim_t, crouch) * S * (1 - mv))
		if fly: f = hip + Vector3(g * .10, -.80 - .05 * i + sin(t * 2 + i) * .02, .22 + sv * .04 + .14 * i) * S
		limb(a, a + 1, f, hip + gr[HIPS] * (o[a] - o[HIPS]), Vector3(g * .14, .1, -1), Vector3.FORWARD, a + 2)
		var fp := 0.0
		if fly: fp = -.9
		elif p > PI: fp = -sin(p - PI) * (.35 + .6 * run) * mv
		elif p > PI * .75: fp = -(p - PI * .75) * .7 * mv
		gr[a + 2] = Basis(Vector3.UP, -g * .12) * Basis(Vector3.RIGHT, fp)
	var st := sin(phase) > 0
	if st != stepped: stepped = st; if mv > .4 and not fly: footstep.emit()
	# --- arms
	var nk := ch; var sl := nk + gr[CHEST] * (o[LA] - o[CHEST]); var sr := nk + gr[CHEST] * (o[RA] - o[CHEST])
	var hl: Vector3; var hr: Vector3; var ab := Basis.IDENTITY; var gun := Vector3.ZERO
	if armed:
		var ay := atan2(-ad.x, -ad.z); var hi := Basis(Vector3.UP, ay) * Basis(Vector3.RIGHT, pitch); var lo := Basis(Vector3.UP, .75 + sway * .1) * Basis(Vector3.RIGHT, -.55)
		ab = Basis(lo.get_rotation_quaternion().slerp(hi.get_rotation_quaternion(), aim_t))
		var mid := (sl + sr) * .5
		gun = (mid + Vector3(.10, -.27 + .02 * absf(sway), -.25) * S).lerp(mid + hi * Vector3(.115, .02 - .0 * S, -.36) * S, aim_t) + ab * Vector3(0, recoil * .012, recoil * .06)
		hr = gun + ab * Vector3(.012, -.05, .07); hl = gun + ab * Vector3(-.015, -.045, -.20)
	else:
		var sw := (.10 + .24 * run) * mv; var e := .10 * mv + .24 * run
		hl = sl + Vector3(-.09, -.50 + e, -sin(phase) * -sw * 1.5 - .05 - run * .1) * S; hr = sr + Vector3(.09, -.50 + e, -sin(phase) * sw * 1.5 - .05 - run * .1) * S
		if fly: hl = sl + Vector3(-.30, -.36 + sin(t * 2) * .02, .08) * S; hr = sr + Vector3(.30, -.36 + sin(t * 2 + 1) * .02, .08) * S
	if typing > 0: hl = ch + Vector3(-.10, -.02 + .02 * sin(t * 19), -.44) * S; hr = ch + Vector3(.10, -.02 + .02 * sin(t * 23), -.44) * S
	if stagger > 0: hl = hl.lerp(sl + Vector3(-.12, -.42, -.12) * S, sg); hr = hr.lerp(sr + Vector3(.12, -.42, -.10) * S, sg)
	if strike >= 0:
		strike += dt * 3.2; var k := clampf(strike, 0, 1); var jab := sin(k * PI); hl = sl + Vector3(.05, -.02 - .1 * (1 - jab), -.12 - .50 * jab) * S; twist = -.7 * jab
		if strike >= 1: strike = -1; twist = 0
	if hand_w > .01: hl = hl.lerp(ch + hand_l * S, hand_w); hr = hr.lerp(ch + hand_r * S, hand_w)
	if roll >= 0: hl = ch + Vector3(-.08, -.25, -.30) * S; hr = ch + Vector3(.08, -.25, -.30) * S
	var pole := Vector3(0, -1, .45)
	limb(LA, LF, hl, sl, pole + Vector3(-.55, 0, 0), Vector3.BACK, LH); limb(RA, RF, hr, sr, pole + Vector3(.45, 0, 0), Vector3.BACK, RH)
	gr[LH] = gr[LF]; gr[RH] = gr[RF]
	if armed and hand_w < .5 and strike < 0:
		gr[RH] = Basis(-ab.z, ab.x, (-ab.z).cross(ab.x)) * Basis(Vector3.RIGHT, Vector3.UP, Vector3.BACK).transposed()
		var ld := (ab * Vector3(.35, .1, -1)).normalized(); var lu := (ab * Vector3(-.25, -1, 0)); lu = (lu - ld * lu.dot(ld)).normalized()
		gr[LH] = Basis(ld, lu, ld.cross(lu)) * Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD).transposed()
	sk.set_bone_pose_position(HIPS, hip)
	if roll >= 0:
		var a := roll * TAU; var R := Basis(Vector3.RIGHT, -a); var c := Vector3(0, .50 * S, 0); sk.transform = Transform3D(R, c - R * (hip * .75))
	else: sk.transform = Transform3D.IDENTITY
	apply()
	if weapon: weapon.transform = sk.transform * Transform3D(ab, gun); weapon.visible = armed and roll < 0 and typing <= 0

# ------------------------------------------------------------------ ragdoll
const RJ := [0, 2, 3, 4, 7, 5, 8, 6, 9, 10, 13, 11, 14, 12, 15]
func die(impulse: Vector3, ground: float) -> void:
	if dead: return
	dead = true; floor_y = ground; if weapon: weapon.visible = false
	var G := sk.global_transform
	for j in RJ:
		var p := G * sk.get_bone_global_pose(j).origin
		if j == 2: p = G * (sk.get_bone_global_pose(2) * Vector3(0, .18 * S, 0))
		if j == 3: p = G * (sk.get_bone_global_pose(3) * Vector3(0, .13 * S, 0))
		P.append(p); var k := impulse * (1.25 if j in [2, 3, 4, 7] else .7) + velocity * .7 + Vector3(randf(), randf(), randf()) * .7; Q.append(p - k / 60.0)
	for l in [[0, 1], [1, 2], [1, 3], [1, 4], [3, 4], [3, 0], [4, 0], [2, 3], [2, 4], [3, 5], [5, 7], [4, 6], [6, 8], [0, 9], [0, 10], [9, 10], [9, 1], [10, 1], [3, 9], [4, 10], [9, 11], [11, 13], [10, 12], [12, 14]]: links.append([l[0], l[1], P[l[0]].distance_to(P[l[1]])])
func arc(b: int, pa: int, rest: Vector3, d: Vector3) -> void:
	var c: Vector3 = gr[pa] * rest.normalized(); d = d.normalized(); var ax := c.cross(d); var l := ax.length()
	gr[b] = gr[pa] if l < .001 else Basis(ax / l, atan2(l, c.dot(d))) * gr[pa]
func _ragdoll(dt: float) -> void:
	rag_t += dt; if rag_t > 4.5: return
	var n := clampi(ceili(dt * 60), 1, 3)
	for s in n:
		for i in P.size():
			var v := (P[i] - Q[i]) * .985; Q[i] = P[i]; P[i] += v + Vector3(0, -9.8 / 3600.0 * 1.3, 0)
		for it in 7:
			for l in links:
				var d: Vector3 = P[l[1]] - P[l[0]]; var len := d.length(); if len < .0001: continue
				var c: Vector3 = d * (.5 * (len - l[2]) / len); P[l[0]] += c; P[l[1]] -= c
			for a in [[0, 11], [0, 12], [1, 7], [1, 8]]: # keep limbs from folding through the body
				var d: Vector3 = P[a[1]] - P[a[0]]; var m := .26 * S; if d.length() < m: P[a[1]] += d.normalized() * (m - d.length())
			for i in P.size():
				var r := (.13 if i < 5 else .06) * S
				if P[i].y < floor_y + r: P[i].y = floor_y + r; Q[i] = Q[i].lerp(P[i], .35)
	var inv := sk.global_transform.affine_inverse(); var L: Array[Vector3] = []; for p in P: L.append(inv * p)
	var up := (L[1] - L[0]).normalized(); var x := (L[10] - L[9]); x = (x - up * x.dot(up)).normalized(); gr[0] = Basis(x, up, x.cross(up))
	x = L[4] - L[3]; x = (x - up * x.dot(up)).normalized(); gr[2] = Basis(x, up, x.cross(up)); gr[1] = Basis(gr[0].get_rotation_quaternion().slerp(gr[2].get_rotation_quaternion(), .5))
	arc(3, 2, Vector3.UP, L[2] - L[1] + up * .1)
	arc(LA, 2, o[LF] - o[LA], L[5] - L[3]); arc(LF, LA, o[LH] - o[LF], L[7] - L[5]); gr[LH] = gr[LF]; arc(RA, 2, o[RF] - o[RA], L[6] - L[4]); arc(RF, RA, o[RH] - o[RF], L[8] - L[6]); gr[RH] = gr[RF]
	arc(LT, 0, o[LS] - o[LT], L[11] - L[9]); arc(LS, LT, o[LO] - o[LS], L[13] - L[11]); gr[LO] = gr[LS]; arc(RT, 0, o[RS] - o[RT], L[12] - L[10]); arc(RS, RT, o[RO] - o[RS], L[14] - L[12]); gr[RO] = gr[RS]
	sk.set_bone_pose_position(0, L[0]); apply()
