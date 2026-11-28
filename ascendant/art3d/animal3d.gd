class_name Animal3D
extends Node3D
## A renderable, animated 3D animal: skinned mesh + painterly shader + ink outline, driven by a procedural
## skeleton (spine/neck/head/tail + 3-bone legs solved with analytic two-bone IK from a gait generator).
static var _shader: Shader
static var _ink_shader: Shader
var ph: Dictionary = {}
var model_height := 0.5
var skel: Skeleton3D
var mesh_inst: MeshInstance3D
var info: Dictionary = {}
var rest: Array = []
var parent: Array = []
var t := 0.0
var gait_phase := 0.0
var speed := 0.0             # 0..1 normalized locomotion speed
var turn := 0.0

var lod := 0
static var LOD_Q := [1.0, 0.5, 0.25]

func setup(genome: PackedFloat32Array, bp: int, seed_: int = 1, lod_: int = 0) -> Animal3D:
	lod = lod_
	ph = Phenotype.build(genome, bp)
	ph["seed"] = seed_
	return rebuild()

func rebuild() -> Animal3D:
	if skel: skel.queue_free()
	Loft.quality = LOD_Q[clampi(lod, 0, 2)]
	var res: Dictionary
	match ph["bp"]:
		Genome.BP.AVIAN: res = Avian3D.build(ph)
		Genome.BP.FISH: res = Fish3D.build(ph)
		_: res = Quad3D.build(ph)
	Loft.quality = 1.0
	info = res
	model_height = res["height"]
	rest = res["rest"]; parent = res["parent"]
	if _shader == null:
		_shader = load("res://art3d/shaders/painterly.gdshader")
		_ink_shader = load("res://art3d/shaders/ink_outline.gdshader")
	skel = Skeleton3D.new()
	var names: Array = res["names"]
	for i in names.size():
		skel.add_bone(names[i])
	for i in names.size():
		skel.set_bone_parent(i, parent[i])
		var rp: Vector3 = rest[i] if rest[i] is Vector3 else Vector3.ZERO
		var pp: Vector3 = Vector3.ZERO if parent[i] < 0 else (rest[parent[i]] if rest[parent[i]] is Vector3 else Vector3.ZERO)
		skel.set_bone_rest(i, Transform3D(Basis(), rp - pp))
	skel.reset_bone_poses()
	add_child(skel)
	var skin := Skin.new()
	for i in names.size():
		skin.add_bind(i, skel.get_bone_global_rest(i).affine_inverse())
	var mat := ShaderMaterial.new(); mat.shader = _shader
	var ink := ShaderMaterial.new(); ink.shader = _ink_shader
	ink.set_shader_parameter("ink", res["ink"]); ink.set_shader_parameter("width", 0.007)
	mat.next_pass = ink
	mesh_inst = MeshInstance3D.new()
	mesh_inst.mesh = res["mesh"]
	mesh_inst.set_surface_override_material(0, mat)
	if mesh_inst.mesh.get_surface_count() > 1:
		var fine_mat := ShaderMaterial.new(); fine_mat.shader = _shader
		mesh_inst.set_surface_override_material(1, fine_mat)
	skel.add_child(mesh_inst)
	mesh_inst.skin = skin
	mesh_inst.skeleton = NodePath("..")
	return self

# ------------------------------------------------------------------ animation
static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	var a := from.normalized(); var b := to.normalized()
	var d := a.dot(b)
	if d > 0.99999: return Quaternion.IDENTITY
	if d < -0.99999: return Quaternion(Vector3.FORWARD if absf(a.x) < 0.9 else Vector3.UP, PI)
	var axis := a.cross(b).normalized()
	return Quaternion(axis, acos(clampf(d, -1.0, 1.0)))

func _set_local(i: int, q: Quaternion, pos_offset: Vector3 = Vector3.ZERO) -> void:
	skel.set_bone_pose_rotation(i, q)
	skel.set_bone_pose_position(i, skel.get_bone_rest(i).origin + pos_offset)

## Advance the pose. spd: 0 idle .. 1 full run; heading changes bend the spine (turn -1..1).
var attack_t := 0.0     # 0..1 lunge progress
func attack() -> void:
	attack_t = 1.0

func animate(dt: float, spd: float, turn_rate: float = 0.0, idle_t: float = -1.0) -> void:
	if skel == null: return
	if info.get("anim", "quad") == "bird":
		_animate_bird(dt, spd)
		return
	if info.get("anim", "quad") == "fish":
		_animate_fish(dt, spd)
		return
	if info.get("anim", "quad") != "quad": return
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 8.0, 0.0, 1.0))
	turn = lerpf(turn, turn_rate, clampf(dt * 6.0, 0.0, 1.0))
	gait_phase += dt * (3.0 + 7.0 * speed) * (1.0 if speed > 0.02 else 0.0)
	var q := Quad3D
	attack_t = maxf(attack_t - dt * 2.2, 0.0)
	var atk := sin((1.0 - attack_t) * PI) if attack_t > 0.0 else 0.0     # lunge: lean, thrust head, lift forelegs
	var amp := 0.1 + 0.14 * speed
	var wave := sin(gait_phase)
	var idle := 1.0 - smoothstep(0.0, 0.25, speed)
	var gallop := smoothstep(0.7, 1.0, speed)
	# --- spine: lateral undulation + sagittal flex (gallop bounds), bob, shoulder/hip counter-roll
	var bob := 0.012 + 0.03 * speed
	_set_local(q.B_ROOT, Quaternion.IDENTITY, Vector3(0.06 * atk, bob * absf(sin(gait_phase)) + 0.004 * sin(t * 1.6) * idle + 0.015 * atk, 0.0))
	var flex := sin(gait_phase * 2.0) * (0.03 + 0.1 * gallop)
	_set_local(q.B_SP0, Quaternion(Vector3.UP, -wave * amp * 0.55 + turn * 0.1) * Quaternion(Vector3.BACK, flex * 0.7 + 0.02 * sin(t * 1.4) * idle))
	_set_local(q.B_SP1, Quaternion(Vector3.UP, wave * amp * 0.35 + turn * 0.16) * Quaternion(Vector3.BACK, -flex * 0.4))
	_set_local(q.B_SP2, Quaternion(Vector3.UP, wave * amp * 0.5 + turn * 0.14) * Quaternion(Vector3.BACK, -flex * 0.6 - 0.22 * atk))
	# --- neck/head: counter-rotate against body sway (gaze stability); idle = slow scanning with pauses + breathing
	var scan := sin(t * 0.55) * 0.55 * idle * smoothstep(-0.3, 0.5, sin(t * 0.23))
	var sniff := (0.07 * sin(t * 6.0) * smoothstep(0.6, 0.9, sin(t * 0.37))) * idle
	var breath := 0.014 * sin(t * 2.3)
	_set_local(q.B_NECK, Quaternion(Vector3.UP, -wave * amp * 0.55 + turn * 0.28 + scan * 0.5) * Quaternion(Vector3.BACK, breath - 0.05 * speed + sniff - 0.32 * atk))
	_set_local(q.B_HEAD, Quaternion(Vector3.UP, -wave * amp * 0.3 + scan * 0.6 + turn * 0.12) * Quaternion(Vector3.BACK, 0.05 * sin(t * 1.1) + sniff * 1.5 + 0.04 * speed - 0.22 * atk))
	# --- tail: follow-through (phase lag down the chain), swings wider with speed/turn
	for k in 3:
		var swing := sin(gait_phase * 0.9 - 1.1 * (k + 1)) * (0.2 + 0.3 * speed) + sin(t * 1.3 - k) * 0.1 * (1.0 + idle) - turn * 0.2
		var lift_t := 0.06 + 0.12 * speed * (1 + k) * 0.5 + 0.04 * sin(t * 0.9 + k) * idle
		_set_local(q.B_TAIL0 + k, Quaternion(Vector3.UP, swing) * Quaternion(Vector3.BACK, lift_t))
	# --- legs: diagonal trot; foot path = ellipse (stance slides back, swing lifts and carries forward)
	var stride: float = 0.1 * (0.5 + 0.8 * speed) * (ph["limb_len"] / ph["L"] * 3.0)
	var lift := 0.06 + 0.06 * speed
	var order := [0.0, PI, PI, 0.0]       # FR, FL, HR, HL: diagonal pairs move together
	for k in 4:
		var lb: int = q.B_LEG0 + k * 3
		var anchor: int = q.B_SP2 if k < 2 else q.B_SP0
		var phase: float = gait_phase + order[k]
		var swing := sin(phase) > 0.0
		# stance: foot slides back at constant speed; swing: eased lift-and-carry (no scissoring, soft touchdown)
		var cyc := fposmod(phase, TAU) / TAU
		var fx: float
		var fy := 0.0
		if cyc < 0.55:
			fx = lerpf(stride, -stride, cyc / 0.55) * speed
		else:
			var sw := (cyc - 0.55) / 0.45
			var e := sw * sw * (3.0 - 2.0 * sw)
			fx = lerpf(-stride, stride, e) * speed
			fy = sin(sw * PI) * lift * speed
		var rest_hip: Vector3 = rest[lb]; var rest_knee: Vector3 = rest[lb + 1]; var rest_foot: Vector3 = rest[lb + 2]
		# hip position now: anchor bone's current global pose applied to its rest offset
		var anchor_g := skel.get_bone_global_pose(anchor)
		var hip_now: Vector3 = anchor_g * (rest_hip - rest[anchor])
		var foot_target := Vector3(rest_foot.x + fx + (0.07 * atk if k < 2 else -0.02 * atk), rest_foot.y + fy + (0.05 * atk if k < 2 else 0.0), rest_foot.z)
		var l1 := rest_hip.distance_to(rest_knee); var l2 := rest_knee.distance_to(rest_foot)
		var to_foot := foot_target - hip_now
		var dist := clampf(to_foot.length(), absf(l1 - l2) + 0.002, l1 + l2 - 0.002)
		var dir := to_foot.normalized()
		var along := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
		var hgt := sqrt(maxf(l1 * l1 - along * along, 0.0))
		# knee bends the same way as at rest (pole vector from the rest pose)
		var rest_dir := (rest_foot - rest_hip).normalized()
		var pole := (rest_knee - rest_hip) - rest_dir * (rest_knee - rest_hip).dot(rest_dir)
		pole = (pole - dir * pole.dot(dir))
		pole = pole.normalized() if pole.length() > 1e-5 else Vector3.FORWARD
		var knee_now := hip_now + dir * along + pole * hgt
		var d1 := knee_now - hip_now; var d2 := foot_target - knee_now
		var R1 := _arc(rest_knee - rest_hip, d1)
		var R2 := _arc(rest_foot - rest_knee, d2)
		var anchor_rot: Quaternion = anchor_g.basis.get_rotation_quaternion()
		_set_local(lb, anchor_rot.inverse() * R1, (anchor_g.affine_inverse() * hip_now) - (rest_hip - rest[anchor]) * 0.0 - skel.get_bone_rest(lb).origin)
		_set_local(lb + 1, R1.inverse() * R2)
		# paw stays flat to the ground unless lifted (then pitches with the swing)
		var pitch := Quaternion(Vector3.BACK, -0.35 * clampf(fy / maxf(lift, 0.001), 0.0, 1.0) * speed)
		_set_local(lb + 2, R2.inverse() * pitch)

func _animate_fish(dt: float, spd: float) -> void:
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 6.0, 0.0, 1.0))
	gait_phase += dt * (2.5 + 7.0 * speed)
	var amp := 0.1 + 0.22 * speed
	for i in 4:     # s1..s4: undulation travels tailward with phase lag, amplitude grows toward the tail
		var q := Quaternion(Vector3.UP, sin(gait_phase - 0.9 * i) * amp * (0.35 + 0.28 * i))
		skel.set_bone_pose_rotation(Fish3D.B_S1 + i, q)
	skel.set_bone_pose_rotation(Fish3D.B_S0, Quaternion(Vector3.UP, -sin(gait_phase) * amp * 0.15))
	var flap := sin(t * (3.0 + 5.0 * speed)) * 0.4
	skel.set_bone_pose_rotation(Fish3D.B_PL, Quaternion(Vector3.FORWARD, flap))
	skel.set_bone_pose_rotation(Fish3D.B_PR, Quaternion(Vector3.FORWARD, -flap))
	skel.set_bone_pose_position(Fish3D.B_ROOT, skel.get_bone_rest(Fish3D.B_ROOT).origin + Vector3(0, 0.01 * sin(t * 1.4), 0))

## Birds: perched (head scan, tail flick, wing shuffle) -> flight (wings open and flap, body bobs, head steady).
func _animate_bird(dt: float, spd: float) -> void:
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 5.0, 0.0, 1.0))
	var fly := smoothstep(0.45, 0.7, speed)
	gait_phase += dt * (6.0 + 8.0 * fly) * (1.0 if fly > 0.01 else 0.0)
	var perched := 1.0 - fly
	skel.set_bone_pose_position(Avian3D.B_ROOT, skel.get_bone_rest(Avian3D.B_ROOT).origin + Vector3(0, 0.02 * fly * sin(gait_phase * 1.0) + 0.004 * sin(t * 1.7) * perched, 0))
	skel.set_bone_pose_rotation(Avian3D.B_BODY, Quaternion(Vector3.BACK, -0.35 * fly + 0.02 * sin(t * 1.3)) * Quaternion(Vector3.UP, 0.03 * sin(t * 0.7) * perched))
	var scan := sin(t * 0.8) * 0.7 * perched * smoothstep(-0.3, 0.5, sin(t * 0.31))
	skel.set_bone_pose_rotation(Avian3D.B_NECK, Quaternion(Vector3.UP, scan * 0.5) * Quaternion(Vector3.BACK, 0.12 * sin(t * 1.1) * perched + 0.3 * fly))
	skel.set_bone_pose_rotation(Avian3D.B_HEAD, Quaternion(Vector3.UP, scan * 0.6) * Quaternion(Vector3.BACK, -0.08 * fly + 0.05 * sin(t * 2.2) * perched))
	skel.set_bone_pose_rotation(Avian3D.B_TAIL, Quaternion(Vector3.BACK, 0.1 * sin(t * 1.6) * perched - 0.18 * fly + 0.1 * sin(gait_phase) * fly))
	var flap_ang := sin(gait_phase) * 0.7 * fly
	for sd2 in [1, -1]:
		var arm_b: int = Avian3D.B_WL_UP if sd2 > 0 else Avian3D.B_WR_UP
		skel.set_bone_pose_rotation(arm_b, Quaternion(Vector3.RIGHT, sd2 * flap_ang) * Quaternion(Vector3.UP, sd2 * 1.45 * fly))
	for fd in info["feathers"]:
		var sd: int = fd["side"]; var k: float = fd["k"]; var row: int = fd["row"]
		var sh: Vector3 = fd["shoulder"]; var rr: Vector3 = fd["rest"]
		# open-wing root: primaries fan out along the span, coverts fill the inboard part, layered by row
		var span: float = (0.27 if row == 0 else (0.2 if row == 1 else 0.13)) * k + (0.03 if row > 0 else 0.07)
		var open_root := Vector3(sh.x - 0.02 - 0.015 * k, sh.y + 0.012 * row, sh.z + sd * span)
		var sweep := 0.12 + 0.42 * k * (1.0 if row == 0 else 0.55)
		var Rx := Quaternion(Vector3.RIGHT, sd * flap_ang + sd * 0.0)
		var pos_open: Vector3 = sh + Rx * (open_root - sh)
		var q_open := Rx * Quaternion(Vector3.UP, sd * sweep)
		var pos: Vector3 = rr.lerp(pos_open, fly)
		var q := Quaternion.IDENTITY.slerp(q_open, fly)
		var bi: int = fd["bone"]
		skel.set_bone_pose_rotation(bi, q)
		skel.set_bone_pose_position(bi, skel.get_bone_rest(bi).origin + (pos - rr))
