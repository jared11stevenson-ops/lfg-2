class_name Animal3D
extends Node3D
## A renderable, animated 3D animal: skinned mesh + painterly shader + ink outline, driven by a procedural
## skeleton (spine/neck/head/tail + 3-bone legs solved with analytic two-bone IK from a gait generator).
static var _shader: Shader
static var _glass_shader: Shader = null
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
		Genome.BP.AMPHIB: res = Frog3D.build(ph)
		Genome.BP.ARACH: res = Spider3D.build(ph)
		Genome.BP.INSECT: res = Insect3D.build(ph)
		Genome.BP.MEDUSA: res = Medusa3D.build(ph)
		Genome.BP.MOLLUSC: res = Mollusc3D.build(ph)
		Genome.BP.CRUST, Genome.BP.LANDCRAB: res = Crab3D.build(ph)
		Genome.BP.BAT: res = Bat3D.build(ph)
		Genome.BP.WORM: res = Worm3D.build(ph)
		Genome.BP.SEAHORSE: res = Seahorse3D.build(ph)
		Genome.BP.TURTLE: res = Turtle3D.build(ph)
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
	if res.has("scale"):
		skel.scale = Vector3.ONE * float(res["scale"]); model_height *= float(res["scale"])      # builders for tall bodies (seahorse) normalise to the common scale here
	add_child(skel)
	var skin := Skin.new()
	for i in names.size():
		skin.add_bind(i, skel.get_bone_global_rest(i).affine_inverse())
	var mat := ShaderMaterial.new(); mat.shader = _shader
	if res.get("glass", false):         # jellyfish: translucent bell
		if _glass_shader == null: _glass_shader = load("res://art3d/shaders/painterly_glass.gdshader")
		mat.shader = _glass_shader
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
	if res.has("light_pos") and float(ph["glow"]) > 0.2:      # bioluminescence: a real light so glow worms light up their surroundings
		light_node = OmniLight3D.new()
		light_node.light_color = res["light_color"]; light_node.omni_range = 1.6; light_node.light_energy = float(ph["glow"]) * 0.6
		light_node.position = res["light_pos"]
		add_child(light_node)
	return self

# ------------------------------------------------------------------ animation
static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	var a := from.normalized(); var b := to.normalized()
	var d := a.dot(b)
	if d > 0.99999: return Quaternion.IDENTITY
	if d < -0.99999: return Quaternion(Vector3.FORWARD if absf(a.x) < 0.9 else Vector3.UP, PI)
	var axis := a.cross(b).normalized()
	return Quaternion(axis, acos(clampf(d, -1.0, 1.0)))

## Global pose computed from the local poses just written. Skeleton3D.get_bone_global_pose is only refreshed
## on a rendered frame, so reading it inside animate() would lag a frame (and is stale in headless tests).
func pose_global(i: int) -> Transform3D:
	var chain: Array = []
	var b := i
	while b >= 0:
		chain.append(b); b = skel.get_bone_parent(b)
	var g := Transform3D.IDENTITY
	for k in range(chain.size() - 1, -1, -1):
		g = g * skel.get_bone_pose(chain[k])
	return g

func _set_local(i: int, q: Quaternion, pos_offset: Vector3 = Vector3.ZERO) -> void:
	skel.set_bone_pose_rotation(i, q)
	skel.set_bone_pose_position(i, skel.get_bone_rest(i).origin + pos_offset)

## Advance the pose. spd: 0 idle .. 1 full run; heading changes bend the spine (turn -1..1).
var attack_t := 0.0     # 0..1 lunge progress
func attack() -> void:
	attack_t = 1.0

func animate(dt: float, spd: float, turn_rate: float = 0.0, idle_t: float = -1.0) -> void:
	if skel == null: return
	if info.get("anim", "quad") == "insect":
		_animate_insect(dt, spd)
		return
	if info.get("anim", "quad") == "spider":
		_animate_spider(dt, spd)
		return
	if info.get("anim", "quad") == "frog":
		_animate_frog(dt, spd)
		return
	if info.get("anim", "quad") == "bird":
		_animate_bird(dt, spd)
		return
	if info.get("anim", "quad") == "fish":
		_animate_fish(dt, spd)
		return
	if info.get("anim", "quad") == "medusa":
		_animate_medusa(dt, spd)
		return
	if info.get("anim", "quad") == "mollusc":
		_animate_mollusc(dt, spd)
		return
	if info.get("anim", "quad") == "crab":
		_animate_crab(dt, spd)
		return
	if info.get("anim", "quad") == "bat":
		_animate_bat(dt, spd)
		return
	if info.get("anim", "quad") == "worm":
		_animate_worm(dt, spd)
		return
	if info.get("anim", "quad") == "seahorse":
		_animate_seahorse(dt, spd)
		return
	if info.get("anim", "quad") == "turtle":
		_animate_turtle(dt, spd)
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
	var bob := 0.012 + 0.03 * speed + 0.05 * gallop      # at a full gallop the body leaves the ground between strides (suspension phase)
	_set_local(q.B_ROOT, Quaternion.IDENTITY, Vector3(0.06 * atk, bob * absf(sin(gait_phase)) + 0.004 * sin(t * 1.6) * idle + 0.015 * atk, 0.0))
	var flex := sin(gait_phase * 2.0) * (0.03 + 0.1 * gallop)
	_set_local(q.B_SP0, Quaternion(Vector3.UP, -wave * amp * 0.55 + turn * 0.1) * Quaternion(Vector3.BACK, flex * 0.7 + 0.02 * sin(t * 1.4) * idle))
	_set_local(q.B_SP1, Quaternion(Vector3.UP, wave * amp * 0.35 + turn * 0.16) * Quaternion(Vector3.BACK, -flex * 0.4))
	_set_local(q.B_SP2, Quaternion(Vector3.UP, wave * amp * 0.3 + turn * 0.14) * Quaternion(Vector3.BACK, -flex * 0.35 - 0.22 * atk))
	# --- neck/head: counter-rotate against body sway (gaze stability); idle = slow scanning with pauses + breathing
	var scan := sin(t * 0.55) * 0.55 * idle * smoothstep(-0.3, 0.5, sin(t * 0.23))
	var sniff := (0.07 * sin(t * 6.0) * smoothstep(0.6, 0.9, sin(t * 0.37))) * idle
	var breath := 0.014 * sin(t * 2.3)
	_set_local(q.B_NECK, Quaternion(Vector3.UP, (-wave * amp * 0.55 + turn * 0.28 + scan * 0.5) * 0.7) * Quaternion(Vector3.BACK, breath - 0.05 * speed + sniff - 0.1 * atk))
	_set_local(q.B_HEAD, Quaternion(Vector3.UP, -wave * amp * 0.3 + scan * 0.6 + turn * 0.12) * Quaternion(Vector3.BACK, 0.05 * sin(t * 1.1) + sniff * 1.5 + 0.04 * speed - 0.08 * atk))
	# --- tail: follow-through (phase lag down the chain), swings wider with speed/turn
	var tail_scale := clampf(float(ph["tail_len"]) / float(ph["L"]) / 0.45, 0.15, 1.2)      # a stub barely moves; a long tail whips
	for k in 3:
		var swing := tail_scale * sin(gait_phase * 0.9 - 1.1 * (k + 1)) * (0.2 + 0.3 * speed) + sin(t * 1.3 - k) * 0.1 * (1.0 + idle) - turn * 0.2
		var lift_t := tail_scale * (0.06 + 0.12 * speed * (1 + k) * 0.5 + 0.04 * sin(t * 0.9 + k) * idle)
		_set_local(q.B_TAIL0 + k, Quaternion(Vector3.UP, swing) * Quaternion(Vector3.BACK, lift_t))
	# --- legs: diagonal trot; foot path = ellipse (stance slides back, swing lifts and carries forward)
	var stride: float = 0.07 * (0.5 + 0.8 * speed) * (ph["limb_len"] / ph["L"] * 3.0)
	var lift := 0.06 + 0.06 * speed
	# Gait repertoire (Hildebrand): duty factor falls and footfall offsets change with speed.
	# Offsets are fractions of the cycle for FR, FL, HR, HL.  walk = lateral sequence, trot = diagonal pairs, gallop = transverse.
	var w_trot := smoothstep(0.15, 0.45, speed)
	var w_gal := smoothstep(0.68, 0.95, speed)
	var duty := lerpf(lerpf(0.72, 0.52, w_trot), 0.38, w_gal)
	var off_walk := [0.25, 0.75, 0.0, 0.5]
	var off_trot := [0.0, 0.5, 0.5, 0.0]
	var off_gal := [0.55, 0.45, 0.1, 0.0]
	for k in 4:
		var lb: int = q.B_LEG0 + k * 3
		var anchor: int = (q.B_SCAP0 + k) if k < 2 else q.B_SP0
		var o: float = lerpf(lerpf(off_walk[k], off_trot[k], w_trot), off_gal[k], w_gal)
		var cyc := fposmod(gait_phase / TAU + o, 1.0)
		var fx: float
		var fy := 0.0
		if cyc < duty:      # stance: foot planted, slides back at constant speed relative to the body
			fx = lerpf(stride, -stride, cyc / duty) * speed
		else:
			var sw := (cyc - duty) / (1.0 - duty)
			var e := sw * sw * (3.0 - 2.0 * sw)
			fx = lerpf(-stride, stride, e) * speed
			fy = sin(sw * PI) * lift * speed
		if k < 2:           # scapula rides the ribcage: follows ~40% of the limb swing (the shoulder is a muscle sling, not a joint)
			var sd := maxf(float(ph["limb_len"]) / float(ph["L"]) * 2.0, 0.08)
			_set_local(anchor, Quaternion(Vector3.BACK, clampf(0.4 * fx / sd, -0.35, 0.35)))
		var rest_hip: Vector3 = rest[lb]; var rest_knee: Vector3 = rest[lb + 1]; var rest_foot: Vector3 = rest[lb + 2]
		# hip position now: anchor bone's current global pose applied to its rest offset
		var anchor_g := pose_global(anchor)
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
	var arm_q := {}
	for sd2 in [1, -1]:
		var arm_b: int = Avian3D.B_WL_UP if sd2 > 0 else Avian3D.B_WR_UP
		var aq := Quaternion(Vector3.RIGHT, sd2 * flap_ang) * Quaternion(Vector3.UP, sd2 * 1.45 * fly)
		arm_q[sd2] = aq
		skel.set_bone_pose_rotation(arm_b, aq)
	# every feather root rides the SAME rigid transform as its wing arm (so none can detach); only the fan angle differs
	for fd in info["feathers"]:
		var sd: int = fd["side"]; var k: float = fd["k"]; var row: int = fd["row"]
		var sh: Vector3 = fd["shoulder"]; var rr: Vector3 = fd["rest"]
		var aq2: Quaternion = arm_q[sd]
		var fan := Quaternion(Vector3.UP, -sd * fly * (0.05 + 0.95 * k * (1.0 if row == 0 else (0.7 if row == 1 else 0.45))))
		var pos: Vector3 = sh + aq2 * (rr - sh)
		var bi: int = fd["bone"]
		skel.set_bone_pose_rotation(bi, aq2 * fan)
		skel.set_bone_pose_position(bi, skel.get_bone_rest(bi).origin + (pos - rr))

## Frog: breathing throat pulse + eye bob at rest; hop = crouch -> explosive leg extension -> flight -> landing.
var hop_t := 0.0
func hop() -> void:
	hop_t = 1.0
func _animate_frog(dt: float, spd: float) -> void:
	t += dt
	hop_t = maxf(hop_t - dt * 1.4, 0.0)
	var p := 1.0 - hop_t if hop_t > 0.0 else 1.0
	# phase curve: 0-0.25 crouch, 0.25-0.4 launch, 0.4-0.8 air, 0.8-1.0 land
	var crouch := 0.0; var ext := 0.0; var air := 0.0
	if hop_t > 0.0:
		if p < 0.25: crouch = p / 0.25
		elif p < 0.4: crouch = 1.0 - (p - 0.25) / 0.15; ext = (p - 0.25) / 0.15
		elif p < 0.8: ext = 1.0; air = sin((p - 0.4) / 0.4 * PI)
		else: ext = 1.0 - (p - 0.8) / 0.2; crouch = 0.5 * (p - 0.8) / 0.2
	var reach := smoothstep(0.6, 0.8, p) * (1.0 if hop_t > 0.0 else 0.0)      # forelimbs swing out to take the landing first (frogs land forelimb-first)
	var q := Frog3D
	var breath := 0.5 + 0.5 * sin(t * 2.4)
	skel.set_bone_pose_scale(q.B_THROAT, Vector3.ONE * (1.0 + 0.35 * breath))
	skel.set_bone_pose_position(q.B_ROOT, skel.get_bone_rest(q.B_ROOT).origin + Vector3(0.05 * air, 0.22 * air - 0.03 * crouch, 0))
	skel.set_bone_pose_rotation(q.B_BODY, Quaternion(Vector3.BACK, 0.35 * ext * (1.0 - air * 0.3) - 0.08 * crouch + 0.01 * sin(t * 2.4)))
	skel.set_bone_pose_rotation(q.B_HEAD, Quaternion(Vector3.BACK, -0.25 * ext + 0.1 * crouch + 0.03 * sin(t * 0.9)) * Quaternion(Vector3.UP, 0.25 * sin(t * 0.5) * (1.0 - hop_t)))
	for sd in [-1, 1]:
		var hb: int = q.B_HL if sd < 0 else q.B_HR
		skel.set_bone_pose_rotation(hb, Quaternion(Vector3.FORWARD * float(sd), -0.45 * ext + 0.4 * crouch))
		skel.set_bone_pose_rotation(hb + 1, Quaternion(Vector3.FORWARD * float(sd), 0.7 * ext - 0.5 * crouch))
		skel.set_bone_pose_rotation(hb + 2, Quaternion(Vector3.FORWARD * float(sd), -0.35 * ext))
		var fb: int = q.B_FL if sd < 0 else q.B_FR
		skel.set_bone_pose_rotation(fb, Quaternion(Vector3.BACK, -0.5 * air * (1.0 - reach) + 0.5 * reach * air + 0.2 * crouch))
		skel.set_bone_pose_rotation(fb + 1, Quaternion(Vector3.BACK, 0.7 * air * (1.0 - reach) - 0.25 * reach * air))

## Spider: alternating-tetrapod gait (legs 0,3 + 5,6 vs 1,2 + 4,7), abdomen sway, idle leg-tip twitches and body bob.
func _animate_spider(dt: float, spd: float) -> void:
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 8.0, 0.0, 1.0))
	gait_phase += dt * (4.0 + 10.0 * speed) * (1.0 if speed > 0.02 else 0.0)
	var q := Spider3D
	var idle := 1.0 - smoothstep(0.0, 0.2, speed)
	skel.set_bone_pose_position(q.B_ROOT, skel.get_bone_rest(q.B_ROOT).origin + Vector3(0, 0.012 * speed * absf(sin(gait_phase)) + 0.004 * sin(t * 1.5) * idle, 0))
	skel.set_bone_pose_rotation(q.B_ABD, Quaternion(Vector3.UP, 0.12 * sin(gait_phase * 0.5) * speed + 0.05 * sin(t * 0.9) * idle) * Quaternion(Vector3.BACK, 0.06 * sin(t * 1.3)))
	skel.set_bone_pose_rotation(q.B_HEAD, Quaternion(Vector3.UP, 0.15 * sin(t * 0.7) * idle))
	var group := [0, 1, 1, 0, 1, 0, 0, 1]
	for k in 8:
		var side := -1 if k < 4 else 1
		var bb: int = q.B_LEG0 + 3 * k
		var ph_ := gait_phase + (PI if group[k] == 1 else 0.0)
		var cyc := fposmod(ph_, TAU) / TAU
		var swing := 0.0; var lift := 0.0
		const DUTY := 0.65      # spider walk duty factor 0.6-0.75 (study notes): legs spend most of the cycle planted
		if cyc < DUTY: swing = lerpf(0.3, -0.3, cyc / DUTY)
		else:
			var e := (cyc - DUTY) / (1.0 - DUTY)
			swing = lerpf(-0.3, 0.3, e * e * (3.0 - 2.0 * e)); lift = sin(e * PI)
		swing *= speed
		lift *= speed
		var twitch := 0.05 * sin(t * 3.0 + k * 1.7) * idle * (1.0 if k % 3 == 0 else 0.3)
		skel.set_bone_pose_rotation(bb, Quaternion(Vector3.UP, side * (swing + twitch)) * Quaternion(Vector3.BACK, 0.0))
		skel.set_bone_pose_rotation(bb + 1, Quaternion(Vector3.FORWARD * float(side), -0.5 * lift) )
		skel.set_bone_pose_rotation(bb + 2, Quaternion(Vector3.FORWARD * float(side), 0.35 * lift))

## Insect: alternating tripod gait, antennae sweep, abdomen counter-sway; idle = antenna probing + grooming twitch.
func _animate_insect(dt: float, spd: float) -> void:
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 8.0, 0.0, 1.0))
	gait_phase += dt * (5.0 + 12.0 * speed) * (1.0 if speed > 0.02 else 0.0)
	var q := Insect3D
	var idle := 1.0 - smoothstep(0.0, 0.2, speed)
	skel.set_bone_pose_position(q.B_ROOT, skel.get_bone_rest(q.B_ROOT).origin + Vector3(0, 0.01 * speed * absf(sin(gait_phase)), 0))
	skel.set_bone_pose_rotation(q.B_ABD, Quaternion(Vector3.UP, -0.14 * sin(gait_phase) * speed + 0.04 * sin(t * 1.1) * idle) * Quaternion(Vector3.BACK, 0.05 * sin(t * 1.7) + 0.06 * speed))
	skel.set_bone_pose_rotation(q.B_HEAD, Quaternion(Vector3.UP, 0.12 * sin(gait_phase) * speed + 0.25 * sin(t * 0.6) * idle * smoothstep(-0.2, 0.6, sin(t * 0.21))))
	for sd in [-1, 1]:
		var ab: int = q.B_ANT + (0 if sd < 0 else 2)
		var sweep := sin(t * (2.2 + 1.5 * speed) + (0.0 if sd < 0 else 1.7))
		skel.set_bone_pose_rotation(ab, Quaternion(Vector3.UP, sd * 0.28 * sweep) * Quaternion(Vector3.BACK, 0.1 * sin(t * 1.3)))
		skel.set_bone_pose_rotation(ab + 1, Quaternion(Vector3.UP, sd * 0.35 * sin(t * 3.1 + 1.0)) * Quaternion(Vector3.BACK, 0.2 * sin(t * 2.0)))
	for k in 6:
		var side := -1 if k < 3 else 1
		var idx := k % 3
		var tripod: int = (idx + (0 if side < 0 else 1)) % 2
		var ph_ := gait_phase + (PI if tripod == 1 else 0.0)
		var cyc := fposmod(ph_, TAU) / TAU
		var swing := 0.0; var lift := 0.0
		const DUTY := 0.6      # spider walk duty factor ~0.6 (tripod): legs spend most of the cycle planted
		if cyc < DUTY: swing = lerpf(0.35, -0.35, cyc / DUTY)
		else:
			var e := (cyc - DUTY) / (1.0 - DUTY)
			swing = lerpf(-0.35, 0.35, e * e * (3.0 - 2.0 * e)); lift = sin(e * PI)
		var bb: int = q.B_LEG0 + 3 * k
		var groom := 0.35 * sin(t * 9.0) * idle * (1.0 if k == 0 and sin(t * 0.17) > 0.8 else 0.0)
		skel.set_bone_pose_rotation(bb, Quaternion(Vector3.UP, side * (swing * speed + groom)))
		skel.set_bone_pose_rotation(bb + 1, Quaternion(Vector3.FORWARD * float(side), -0.55 * lift * speed - 0.4 * absf(groom)))
		skel.set_bone_pose_rotation(bb + 2, Quaternion(Vector3.FORWARD * float(side), 0.35 * lift * speed))


## Jellyfish: rhythmic bell pulse (fast contraction, slow recovery) jets it upward; arms and tentacles lag behind
## the bell in a travelling wave (heavier/longer parts lag more - follow-through), and drift sideways with speed.
func _animate_medusa(dt: float, spd: float) -> void:
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 5.0, 0.0, 1.0))
	gait_phase += dt * (2.2 + 2.6 * speed)
	var q := Medusa3D
	var ph_ := fposmod(gait_phase, TAU) / TAU
	var pulse := sin(ph_ * PI / 0.35) if ph_ < 0.35 else 0.0            # sharp contraction over 35% of the cycle
	var recover := (ph_ - 0.35) / 0.65 if ph_ >= 0.35 else 0.0
	var squeeze := pulse * 0.85 if ph_ < 0.35 else maxf(0.0, 1.0 - recover * 1.4) * 0.15
	skel.set_bone_pose_scale(q.B_BELL, Vector3(1.0 - 0.2 * squeeze, 1.0 + 0.15 * squeeze, 1.0 - 0.2 * squeeze))
	var lift := (0.03 * pulse) if ph_ < 0.35 else (-0.012 * recover)
	skel.set_bone_pose_position(q.B_ROOT, skel.get_bone_rest(q.B_ROOT).origin + Vector3(0.0, lift + 0.01 * sin(t * 0.9), 0.0))
	skel.set_bone_pose_rotation(q.B_BELL, Quaternion(Vector3.BACK, 0.04 * sin(t * 0.7)) * Quaternion(Vector3.RIGHT, 0.04 * sin(t * 0.5 + 1.0)))
	var trail := 0.25 * speed
	for k in q.N_ARM:
		var lag := gait_phase - 1.2
		skel.set_bone_pose_rotation(q.B_ARM0 + 2 * k, Quaternion(Vector3.BACK, trail + 0.18 * sin(lag + k)) * Quaternion(Vector3.RIGHT, 0.12 * sin(lag * 0.9 + k * 1.7)))
		skel.set_bone_pose_rotation(q.B_ARM0 + 2 * k + 1, Quaternion(Vector3.BACK, trail * 0.6 + 0.28 * sin(lag - 0.9 + k)) * Quaternion(Vector3.RIGHT, 0.18 * sin(lag * 0.9 - 0.9 + k * 1.7)))
	for k in q.N_TEN:
		for j in 3:
			var lg := gait_phase - 1.0 - 0.8 * j
			skel.set_bone_pose_rotation(q.B_TEN0 + 3 * k + j, Quaternion(Vector3.BACK, trail * 0.5 + (0.12 + 0.07 * j) * sin(lg + k * 0.9)) * Quaternion(Vector3.RIGHT, (0.1 + 0.06 * j) * sin(lg * 0.8 + k * 1.9 + 1.0)))

## Snail: pedal waves ripple head->tail (direct wave, 'foot bones' lift in turn), eyestalks swivel and retract when hurt, shell sways.
var retract := 0.0
func _animate_mollusc(dt: float, spd: float) -> void:
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 4.0, 0.0, 1.0))
	gait_phase += dt * (1.6 + 2.0 * speed) * (1.0 if speed > 0.02 else 0.15)
	var q := Mollusc3D
	attack_t = maxf(attack_t - dt * 1.2, 0.0)
	retract = lerpf(retract, 1.0 if attack_t > 0.0 else 0.0, clampf(dt * 5.0, 0.0, 1.0))
	var w := 0.04 + 0.12 * speed
	skel.set_bone_pose_rotation(q.B_F2, Quaternion(Vector3.BACK, w * sin(gait_phase)))
	skel.set_bone_pose_rotation(q.B_F1, Quaternion(Vector3.BACK, w * sin(gait_phase - 1.6)))
	skel.set_bone_pose_rotation(q.B_F0, Quaternion(Vector3.BACK, w * sin(gait_phase - 3.2)))
	skel.set_bone_pose_position(q.B_ROOT, skel.get_bone_rest(q.B_ROOT).origin + Vector3(0, 0.004 * sin(gait_phase * 2.0) * speed, 0))
	skel.set_bone_pose_rotation(q.B_HEAD, Quaternion(Vector3.UP, 0.12 * sin(t * 0.6)) * Quaternion(Vector3.BACK, -0.1 * retract))
	for s in [-1, 1]:
		var sb: int = q.B_STL if s < 0 else q.B_STR
		var scan := 0.5 * sin(t * 0.8 + s * 1.3) * (1.0 - retract)
		skel.set_bone_pose_rotation(sb, Quaternion(Vector3.UP, scan * 0.5) * Quaternion(Vector3.BACK, 0.25 * sin(t * 1.9 + s) * (1.0 - retract) - 1.2 * retract))
		skel.set_bone_pose_scale(sb, Vector3(1.0 - 0.5 * retract, 1.0 - 0.6 * retract, 1.0 - 0.5 * retract))
	skel.set_bone_pose_rotation(q.B_SHELL, Quaternion(Vector3.BACK, 0.03 * sin(gait_phase - 0.6) * (0.4 + speed)) * Quaternion(Vector3.RIGHT, 0.0))

## Crab: alternating-tetrapod scuttle (duty ~0.65), claws held up and snapping; idle = slow claw sway and eye-level bob.
func _animate_crab(dt: float, spd: float) -> void:
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 8.0, 0.0, 1.0))
	gait_phase += dt * (3.5 + 8.0 * speed) * (1.0 if speed > 0.02 else 0.0)
	var q := Crab3D
	attack_t = maxf(attack_t - dt * 2.4, 0.0)
	var atk := sin((1.0 - attack_t) * PI) if attack_t > 0.0 else 0.0
	var idle := 1.0 - smoothstep(0.0, 0.2, speed)
	skel.set_bone_pose_position(q.B_ROOT, skel.get_bone_rest(q.B_ROOT).origin + Vector3(0, 0.008 * speed * absf(sin(gait_phase * 2.0)) + 0.004 * sin(t * 1.4) * idle, 0))
	skel.set_bone_pose_rotation(q.B_BODY, Quaternion(Vector3.UP, 0.05 * sin(gait_phase) * speed) * Quaternion(Vector3.RIGHT, 0.03 * sin(gait_phase * 2.0) * speed))
	const DUTY := 0.65
	var group := [0, 1, 0, 1, 1, 0, 1, 0]
	for k in 8:
		var side := -1 if k < 4 else 1
		var cyc := fposmod(gait_phase / TAU + (0.5 if group[k] == 1 else 0.0), 1.0)
		var swing := 0.0; var lift := 0.0
		if cyc < DUTY: swing = lerpf(0.28, -0.28, cyc / DUTY)
		else:
			var e := (cyc - DUTY) / (1.0 - DUTY)
			swing = lerpf(-0.28, 0.28, e * e * (3.0 - 2.0 * e)); lift = sin(e * PI)
		var bb: int = q.B_LEG0 + 3 * k
		var twitch := 0.04 * sin(t * 2.3 + k * 1.9) * idle
		skel.set_bone_pose_rotation(bb, Quaternion(Vector3.UP, swing * speed + twitch))
		skel.set_bone_pose_rotation(bb + 1, Quaternion(Vector3.FORWARD * float(side), -0.5 * lift * speed))
		skel.set_bone_pose_rotation(bb + 2, Quaternion(Vector3.FORWARD * float(side), 0.3 * lift * speed))
	for s in 2:
		var side := -1 if s == 0 else 1
		var cb: int = q.B_CL0 + 3 * s
		var sway := 0.12 * sin(t * 0.9 + s * 2.0) * idle + 0.1 * sin(gait_phase + s * PI) * speed
		skel.set_bone_pose_rotation(cb, Quaternion(Vector3.UP, side * (-0.15 - 0.4 * atk) + sway) * Quaternion(Vector3.BACK, 0.18 * atk))
		skel.set_bone_pose_rotation(cb + 1, Quaternion(Vector3.UP, side * -0.1 * atk))
		var snap := (0.5 + 0.5 * sin(t * 7.0 + s * 3.0)) * (atk * 0.6 + 0.12 * idle * smoothstep(0.6, 0.9, sin(t * 0.37 + s)))
		skel.set_bone_pose_rotation(cb + 2, Quaternion(Vector3.UP, side * -snap * 0.5))


## Bat: fast deep wingbeats (down-stroke with the hand folding on the up-stroke), body rocks against the beat, ears swivel; idle = slow breathing.
func _animate_bat(dt: float, spd: float) -> void:
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 5.0, 0.0, 1.0))
	gait_phase += dt * (7.0 + 9.0 * speed)
	var q := Bat3D
	var beat := sin(gait_phase)
	var amp := 0.3 + 0.28 * speed
	skel.set_bone_pose_position(q.B_ROOT, skel.get_bone_rest(q.B_ROOT).origin + Vector3(0, 0.025 * beat * (0.5 + speed) + 0.004 * sin(t * 1.3), 0))
	skel.set_bone_pose_rotation(q.B_BODY, Quaternion(Vector3.BACK, -0.1 * beat * speed - 0.15 * speed))
	skel.set_bone_pose_rotation(q.B_HEAD, Quaternion(Vector3.UP, 0.3 * sin(t * 0.9) * (1.0 - speed)) * Quaternion(Vector3.BACK, 0.08 * beat * speed))
	for sd in [-1, 1]:
		var wb: int = q.B_WL if sd < 0 else q.B_WR
		skel.set_bone_pose_rotation(wb, Quaternion(Vector3.RIGHT, sd * beat * amp))
		skel.set_bone_pose_rotation(wb + 1, Quaternion(Vector3.RIGHT, sd * beat * amp * 0.55) * Quaternion(Vector3.UP, sd * 0.1))
		var up := maxf(-beat, 0.0)       # hand folds in during the up-stroke
		skel.set_bone_pose_rotation(wb + 2, Quaternion(Vector3.RIGHT, sd * (beat * amp * 0.4 + 0.5 * up)) * Quaternion(Vector3.UP, sd * 0.35 * up))

## Glow worm: peristaltic crawl (a wave of bending travelling tail-to-head), light pulses slowly, brighter when disturbed.
var light_node: OmniLight3D = null
func _animate_worm(dt: float, spd: float) -> void:
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 5.0, 0.0, 1.0))
	gait_phase += dt * (2.0 + 4.0 * speed)
	var q := Worm3D
	for i in q.N_SEG:
		var w := 0.08 + 0.22 * speed
		skel.set_bone_pose_rotation(q.B_SEG0 + i, Quaternion(Vector3.UP, w * sin(gait_phase - i * 0.8)) * Quaternion(Vector3.BACK, 0.05 * sin(gait_phase * 2.0 - i * 1.1) * speed))
	if light_node and is_instance_valid(light_node):
		light_node.light_energy = float(ph["glow"]) * (0.45 + 0.35 * sin(t * 1.7)) * (1.0 + 0.5 * speed)


## Seahorse: upright and nearly still; the dorsal fin ripples at high frequency, the trunk sways gently, the tail curls and uncurls
## (gripping a holdfast at rest, trailing straighter when it moves), the head pitches to track.
func _animate_seahorse(dt: float, spd: float) -> void:
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 5.0, 0.0, 1.0))
	var q := Seahorse3D
	gait_phase += dt * (12.0 + 18.0 * speed)
	skel.set_bone_pose_position(q.B_ROOT, skel.get_bone_rest(q.B_ROOT).origin + Vector3(0, 0.012 * sin(t * 1.2) + 0.01 * speed, 0))
	skel.set_bone_pose_rotation(q.B_TRUNK, Quaternion(Vector3.BACK, 0.05 * sin(t * 0.9) - 0.12 * speed) * Quaternion(Vector3.UP, 0.05 * sin(t * 0.6)))
	skel.set_bone_pose_rotation(q.B_HEAD, Quaternion(Vector3.BACK, 0.1 * sin(t * 1.3 + 1.0) + 0.2 * speed) * Quaternion(Vector3.UP, 0.25 * sin(t * 0.5) * (1.0 - speed)))
	var uncurl := 0.35 * speed
	for k in 3:
		skel.set_bone_pose_rotation(q.B_T0 + k, Quaternion(Vector3.BACK, (0.35 - uncurl) * (1.0 + 0.2 * sin(t * 0.7 + k)) * (1.0 if k == 0 else 1.15)))
	skel.set_bone_pose_rotation(q.B_FIN, Quaternion(Vector3.UP, 0.18 * sin(gait_phase)))

## Snapping turtle: slow crawl (planted most of the cycle), head sways; idle = mouth gaping with the tongue lure wriggling; attack = snap.
func _animate_turtle(dt: float, spd: float) -> void:
	t += dt
	speed = lerpf(speed, spd, clampf(dt * 5.0, 0.0, 1.0))
	gait_phase += dt * (1.4 + 3.0 * speed) * (1.0 if speed > 0.02 else 0.0)
	attack_t = maxf(attack_t - dt * 2.5, 0.0)
	var q := Turtle3D
	var atk := sin((1.0 - attack_t) * PI) if attack_t > 0.0 else 0.0
	var idle := 1.0 - smoothstep(0.0, 0.2, speed)
	skel.set_bone_pose_rotation(q.B_BODY, Quaternion(Vector3.UP, 0.04 * sin(gait_phase) * speed) * Quaternion(Vector3.RIGHT, 0.02 * sin(gait_phase * 2.0) * speed))
	skel.set_bone_pose_position(q.B_ROOT, skel.get_bone_rest(q.B_ROOT).origin + Vector3(0, 0.004 * absf(sin(gait_phase)) * speed, 0))
	skel.set_bone_pose_rotation(q.B_HEAD, Quaternion(Vector3.UP, 0.25 * sin(t * 0.4) * idle + 0.06 * sin(gait_phase) * speed) * Quaternion(Vector3.BACK, 0.05 * sin(t * 0.9) - 0.3 * atk))
	var gape := (0.5 + 0.5 * sin(t * 0.7)) * 0.45 * idle + 0.7 * atk
	skel.set_bone_pose_rotation(q.B_JAW, Quaternion(Vector3.BACK, -gape + 0.9 * atk * (1.0 - atk)))
	skel.set_bone_pose_rotation(q.B_TONGUE, Quaternion(Vector3.UP, 0.7 * sin(t * 9.0)) * Quaternion(Vector3.BACK, 0.25 * sin(t * 7.0 + 1.0)))
	skel.set_bone_pose_scale(q.B_TONGUE, Vector3(1.0 + 0.4 * gape, 1.0, 1.0))
	const DUTY := 0.8
	for k in 4:
		var side := 1 if (k % 2 == 0) else -1
		var cyc := fposmod(gait_phase / TAU + (0.0 if k in [0, 3] else 0.5), 1.0)
		var swing := 0.0; var lift := 0.0
		if cyc < DUTY: swing = lerpf(0.4, -0.4, cyc / DUTY)
		else:
			var e := (cyc - DUTY) / (1.0 - DUTY)
			swing = lerpf(-0.4, 0.4, e * e * (3.0 - 2.0 * e)); lift = sin(e * PI)
		skel.set_bone_pose_rotation(q.B_LEG0 + 2 * k, Quaternion(Vector3.UP, swing * speed) * Quaternion(Vector3.FORWARD * float(side), 0.0))
		skel.set_bone_pose_rotation(q.B_LEG0 + 2 * k + 1, Quaternion(Vector3.FORWARD * float(side), -0.5 * lift * speed))
	skel.set_bone_pose_rotation(q.B_TAIL0, Quaternion(Vector3.UP, 0.2 * sin(gait_phase - 1.0) * (0.3 + speed) + 0.05 * sin(t * 0.8)))
	skel.set_bone_pose_rotation(q.B_TAIL1, Quaternion(Vector3.UP, 0.25 * sin(gait_phase - 2.0) * (0.3 + speed)))
