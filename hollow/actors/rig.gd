class_name Rig
extends Node3D
## Procedural skeleton-less rig animated by rotating pivot nodes. Shared by player, enemies, NPCs.

var kind = "humanoid"
var parts := {}
var meshes: Array = []
var t := 0.0
var phase := 0.0
var anim := ""
var anim_t := 0.0
var anim_dur := 0.4
var anim_wind := 0.4
var anim_kind := "swing"
var dead := false
var dead_t := 0.0
var roll_t := -1.0
var flash_t := 0.0
var scale_base := 1.0
var stoop := 0.0
var arms_out := false
var floaty := false
var flash_mat: StandardMaterial3D
var weapon_hand := "armR"
var lean := 0.0
var rise_t := -1.0
var swarm: Array = []
var phase_seed := randf() * TAU
var _dt := 0.0
## Round 4: authored rigs draw as one skinned mesh (Models._merge_rig); bones mirror the pivots.
var skel: Skeleton3D
var skel_nodes: Array = []

func _ready() -> void:
	process_priority = 100     # after the owner (enemy/player/npc) has ticked the pivots this frame
	set_process(skel != null)

func _process(_delta: float) -> void:
	if is_visible_in_tree(): sync_skeleton()

## Copy pivot transforms into the skeleton (bone pose == pivot local transform).
func sync_skeleton() -> void:
	if skel == null: return
	for i in skel_nodes.size():
		var n: Node3D = skel_nodes[i]
		if is_instance_valid(n): skel.set_bone_pose(i, n.transform)

func _init() -> void:
	flash_mat = StandardMaterial3D.new()
	flash_mat.albedo_color = Color(1, 1, 1)
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# translucent overlay: the hit flash tints the body instead of turning it into a white cut-out
	# (on big bosses that are hit several times a second the opaque flash read as a flickering white blob)
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

var flash_alpha := 0.38
func flash(c: Color = Color(1, 0.5, 0.4)) -> void:
	flash_mat.albedo_color = Color(c, flash_alpha)
	flash_t = 0.09
	for m in meshes:
		if is_instance_valid(m): m.material_overlay = flash_mat

func play(kind_: String, dur: float, windup_frac: float = 0.5) -> void:
	anim = kind_
	anim_kind = kind_
	anim_dur = maxf(dur, 0.05)
	anim_wind = windup_frac
	anim_t = 0.0

func roll(dur: float) -> void:
	roll_t = 0.0
	anim_dur = dur

func die() -> void:
	dead = true
	dead_t = 0.0

func tick(dt: float, speed: float, grounded_speed_ref: float = 5.0) -> void:
	_dt = dt
	t += dt
	if flash_t > 0.0:
		flash_t -= dt
		if flash_t <= 0.0:
			for m in meshes:
				if is_instance_valid(m): m.material_overlay = null
	if dead:
		dead_t += dt
		_tick_death(dt)
		return
	if rise_t >= 0.0:
		rise_t += dt
		var k2 = clampf(rise_t / 1.0, 0.0, 1.0)
		rotation.x = lerpf(-PI / 2.0, 0.0, k2)
		rotation.z = lerpf(rotation.z, 0.0, k2)
		if k2 >= 1.0: rise_t = -1.0; rotation.z = 0.0
		return
	if roll_t >= 0.0:
		roll_t += dt
		var rp = clampf(roll_t / anim_dur, 0.0, 1.0)
		rotation.x = rp * TAU * -1.0
		position.y = sin(rp * PI) * 0.1
		if rp >= 1.0:
			roll_t = -1.0; rotation.x = 0.0; position.y = 0.0
		return
	var moving = clampf(speed / grounded_speed_ref, 0.0, 1.6)
	phase += dt * (5.0 + moving * 6.0) * (1.0 if moving > 0.05 else 0.0)
	match kind:
		"humanoid": _tick_humanoid(dt, moving)
		"quad": _tick_quad(dt, moving)
		"floater": _tick_floater(dt, moving)
		"blob": _tick_blob(dt, moving)
		"swarm": _tick_swarm(dt)
		"mimic": _tick_mimic(dt, moving)

func _anim_p() -> float:
	if anim == "": return -1.0
	anim_t += _dt
	if anim_t >= anim_dur:
		anim = ""
		return -1.0
	return anim_t / anim_dur

func _tick_humanoid(dt: float, mv: float) -> void:
	var sw = sin(phase) * 0.7 * clampf(mv, 0.0, 1.0)
	var legL: Node3D = parts.get("legL"); var legR: Node3D = parts.get("legR")
	var armL: Node3D = parts.get("armL"); var armR: Node3D = parts.get("armR")
	var torso: Node3D = parts.get("torso"); var head: Node3D = parts.get("head")
	var hips: Node3D = parts.get("hips")
	var idle = sin(t * 1.7) * 0.02
	var breath = sin(t * 2.1 + phase_seed)
	var mvc = clampf(mv, 0.0, 1.0)
	if legL: legL.rotation = Vector3(sw, 0, 0.03 * mvc)
	if legR: legR.rotation = Vector3(-sw, 0, -0.03 * mvc)
	var base_arm = -0.15 if not arms_out else 1.35   # +x swings a limb forward (rig faces -Z)
	var armLbase = base_arm
	var sway = sin(t * 1.3 + phase_seed) * 0.05 * (1.0 if arms_out else 0.0) * (1.0 - mvc)
	if armL: armL.rotation = Vector3(-sw * 0.8 + armLbase + idle + sway, 0, 0.08 + breath * 0.025)
	if armR: armR.rotation = Vector3(sw * 0.8 + base_arm + idle - sway + (0.22 if not arms_out and parts.has("weapon") else 0.0), 0, -0.1 - breath * 0.025)
	if torso:
		torso.rotation = Vector3(-stoop - abs(sin(phase)) * 0.05 * mv + breath * 0.014, -sin(phase) * 0.11 * mvc, 0)
		torso.position.y = parts["torso_y"] if parts.has("torso_y") else torso.position.y
	if parts.has("cape"):
		parts.cape.rotation = Vector3(-0.04 - 0.38 * mvc - abs(sin(phase)) * 0.06 * mvc + sin(t * 1.9 + phase_seed) * 0.025 + stoop * 0.6, 0, sin(phase) * 0.05 * mvc)
	if hips:
		hips.position.y = parts.get("hips_y", 0.95) + abs(cos(phase)) * 0.05 * mvc - 0.025 * mvc
		hips.rotation = Vector3(0, sin(phase) * 0.06 * mvc, sin(phase) * 0.035 * mvc)
	if head:
		head.rotation = Vector3(-breath * 0.02 + sin(phase * 2.0) * 0.035 * mvc + stoop * 0.55, sin(t * 0.8 + phase_seed) * 0.14 * (1.0 - mvc * 0.7), sin(t * 0.55 + phase_seed) * 0.03)
	var p = _anim_p()
	if p >= 0.0:
		_humanoid_attack(p, armR, armL, torso, head)
	_tick_skirt()

## Split skirt flaps (authored models): the front flap follows the leading thigh, the back flap the trailing one,
## compensating the torso's own stoop/twist so a striding leg never pokes through the cloth.
func _tick_skirt() -> void:
	var f: Node3D = parts.get("skirtF"); var b: Node3D = parts.get("skirtB")
	if f == null and b == null: return
	var lx := 0.0; var rx := 0.0
	if parts.has("legL"): lx = parts.legL.rotation.x
	if parts.has("legR"): rx = parts.legR.rotation.x
	var tr: Vector3 = parts.torso.rotation if parts.has("torso") else Vector3.ZERO
	var fwd := maxf(maxf(lx, rx), 0.0); var bwd := minf(minf(lx, rx), 0.0)
	if f: f.rotation = Vector3(fwd * 1.1 + 0.015 - tr.x, -tr.y * 0.8, 0)
	if b: b.rotation = Vector3(bwd * 1.1 - 0.015 - tr.x, -tr.y * 0.8, 0)

func _humanoid_attack(p: float, armR: Node3D, armL: Node3D, torso: Node3D, head: Node3D) -> void:
	var w = anim_wind
	match anim_kind:
		"swing":
			if p < w:
				var k = _ease_out(p / w)                       # anticipation: wind back and coil
				armR.rotation = Vector3(lerpf(-0.3, -2.6, k), 0, lerpf(-0.1, -0.7, k))
				torso.rotation.y = lerpf(0.0, 0.75, k)
				torso.rotation.x = -stoop + 0.12 * k
				if armL: armL.rotation = Vector3(lerpf(-0.15, -0.6, k), 0, 0.3 * k)
			else:
				var k2 = (p - w) / (1.0 - w)
				var ks = _ease_back(minf(k2 / 0.45, 1.0))           # fast strike with overshoot, then settle
				armR.rotation = Vector3(lerpf(-2.6, 0.45, ks), 0, lerpf(-0.7, 0.45, ks))
				torso.rotation.y = lerpf(0.75, -0.85, ks) * (1.0 - 0.4 * smoothstep(0.5, 1.0, k2))
				torso.rotation.x = -stoop - 0.22 * sin(minf(k2 * 1.6, 1.0) * PI)
				if armL: armL.rotation = Vector3(lerpf(-0.6, 0.2, ks), 0, 0.3 * (1.0 - ks))
		"slam":
			if p < w:
				var k3 = _ease_out(p / w)
				armR.rotation = Vector3(lerpf(-0.3, -3.0, k3), 0, 0); armL.rotation = Vector3(lerpf(-0.3, -3.0, k3), 0, 0)
				torso.rotation.x = lerpf(-stoop, 0.3, k3)
			else:
				var k4 = _ease_back(minf((p - w) / (1.0 - w) / 0.4, 1.0))
				armR.rotation = Vector3(lerpf(-3.0, 0.2, k4), 0, 0); armL.rotation = Vector3(lerpf(-3.0, 0.2, k4), 0, 0)
				torso.rotation.x = lerpf(0.3, -0.6, k4)
		"shoot", "stab":
			var k5 = sin(p * PI)
			armR.rotation = Vector3(1.5 + 0.1 * k5, 0, 0)
			armL.rotation = Vector3(1.4, 0, 0.3)
			torso.rotation.y = -0.2 * k5
			if anim_kind == "stab":
				armR.position.z = -0.25 * k5 if false else armR.position.z
		"cast":
			var k6 = sin(minf(p * 1.4, 1.0) * PI * 0.5)
			armR.rotation = Vector3(1.2 + k6 * 0.6, 0, -0.5 * k6)
			armL.rotation = Vector3(1.2 + k6 * 0.6, 0, 0.5 * k6)
			head.rotation.x = 0.25 * k6
		"bite", "leap":
			var k7 = sin(p * PI)
			torso.rotation.x = -stoop - 0.6 * k7
			armR.rotation = Vector3(1.6, 0, -0.4)
			armL.rotation = Vector3(1.6, 0, 0.4)
			head.rotation.x = 0.3 * k7 + stoop * 0.5
		"hurt":
			torso.rotation.x = -stoop + 0.35 * sin(p * PI)
			head.rotation.x = 0.3 * sin(p * PI)

static func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)

static func _ease_back(x: float) -> float:
	var c1 := 1.9
	var c3 := c1 + 1.0
	x = clampf(x, 0.0, 1.0)
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)

## Death: knees buckle and the body folds before it drops (accelerating, with a small bounce) instead of a stiff tip-over.
func _tick_death(dt: float) -> void:
	var tt := dead_t
	match kind:
		"humanoid":
			var buckle := smoothstep(0.0, 0.28, tt)
			var fall := clampf((tt - 0.18) / 0.5, 0.0, 1.0)
			fall = fall * fall
			var bounce := sin(clampf((tt - 0.68) / 0.25, 0.0, 1.0) * PI) * 0.12
			rotation.x = -PI / 2.0 * fall + bounce * fall
			position.y = -0.12 * buckle * (1.0 - fall)
			if parts.has("legL"): parts.legL.rotation = Vector3(0.7 * buckle * (1.0 - fall * 0.6), 0, 0.15 * fall)
			if parts.has("legR"): parts.legR.rotation = Vector3(0.45 * buckle * (1.0 - fall * 0.6), 0, -0.2 * fall)
			if parts.has("torso"): parts.torso.rotation = Vector3(-stoop - 0.55 * buckle * (1.0 - fall * 0.7), 0.2 * buckle, 0)
			if parts.has("head"): parts.head.rotation = Vector3(-0.5 * buckle + 0.9 * fall, 0.3 * fall, 0.2 * fall)
			if parts.has("armL"): parts.armL.rotation = Vector3(lerpf(-0.2, -2.6, fall), 0, 0.3 + 0.5 * fall)
			if parts.has("armR"): parts.armR.rotation = Vector3(lerpf(-0.2, -2.2, fall), 0, -0.3 - 0.7 * fall)
			_tick_skirt()
		"quad":
			var f2 := smoothstep(0.0, 0.55, tt)
			rotation.z = PI / 2.0 * f2 * (1.0 if phase_seed > 3.0 else -1.0) * 0.95
			position.y = 0.0
			for n in ["legFL", "legFR", "legBL", "legBR"]:
				if parts.has(n): parts[n].rotation = Vector3(sin(tt * 30.0) * 0.4 * (1.0 - f2) + 0.3 * f2, 0, 0)
			if parts.has("head"): parts.head.rotation.x = 0.5 * f2
			if parts.has("tail"): parts.tail.rotation.y = 0.0
		"floater":
			var f3 := clampf(tt / 0.8, 0.0, 1.0)
			position.y = -0.6 * f3 * f3
			rotation.x = 0.6 * f3
		"blob":
			var f4 := smoothstep(0.0, 0.6, tt)
			if parts.has("body"): parts.body.scale = Vector3(1.0 + 0.3 * f4, 1.0 - 0.6 * f4, 1.0 + 0.3 * f4)
		"swarm":
			var f5 := clampf(tt / 0.6, 0.0, 1.0)
			for i in swarm.size():
				swarm[i].position.y = lerpf(swarm[i].position.y, 0.05, f5)
		_:
			pass

func _tick_quad(dt: float, mv: float) -> void:
	var sw = sin(phase * 1.3) * 0.8 * clampf(mv, 0, 1)
	if parts.has("legFL"):
		parts.legFL.rotation.x = sw; parts.legBR.rotation.x = sw
		parts.legFR.rotation.x = -sw; parts.legBL.rotation.x = -sw
	var body: Node3D = parts.get("body")
	if body:
		body.position.y = parts.get("body_y", 0.55) + abs(sin(phase * 1.3)) * 0.06 * clampf(mv, 0, 1) + sin(t * 2.0) * 0.01
	if parts.has("tail"): parts.tail.rotation.y = sin(t * 3.0 + phase) * 0.4
	if parts.has("head"): parts.head.rotation = Vector3(sin(t * 1.3) * 0.05 + sin(phase * 2.6) * 0.06 * clampf(mv, 0, 1), sin(t * 0.7 + phase_seed) * 0.15 * (1.0 - clampf(mv, 0, 1)), 0)
	if body: body.rotation.z = sin(phase * 1.3) * 0.04 * clampf(mv, 0, 1)
	var p = _anim_p()
	if p >= 0.0 and body:
		var k = sin(p * PI)
		body.rotation.x = -0.4 * k if anim_kind != "hurt" else 0.2 * k
		if parts.has("head"): parts.head.rotation.x = 0.5 * k
		if anim_kind == "bite" or anim_kind == "leap" or anim_kind == "swing" or anim_kind == "slam":
			body.position.z = -0.3 * k
	elif body:
		body.rotation.x = 0.0; body.position.z = 0.0

func _tick_floater(dt: float, mv: float) -> void:
	var b: Node3D = parts.get("body")
	if b:
		b.position.y = parts.get("body_y", 1.2) + sin(t * 2.0) * 0.12
		b.rotation.x = -clampf(mv, 0, 1) * 0.3
	if parts.has("armL"):
		parts.armL.rotation.z = 0.5 + sin(t * 2.5) * 0.2; parts.armR.rotation.z = -0.5 - sin(t * 2.5) * 0.2
	if parts.has("wingL"):
		var f = sin(t * 14.0) * 0.6
		parts.wingL.rotation.z = 0.4 + f; parts.wingR.rotation.z = -0.4 - f
	var p = _anim_p()
	if p >= 0.0 and b:
		b.rotation.x = -0.4 * sin(p * PI)
		if parts.has("armL"):
			parts.armL.rotation.x = 1.4 * sin(p * PI); parts.armR.rotation.x = 1.4 * sin(p * PI)

func _tick_blob(dt: float, mv: float) -> void:
	var b: Node3D = parts.get("body")
	if b:
		var s = 1.0 + sin(t * 1.5) * 0.04
		b.scale = Vector3(s, 1.0 / s, s)
	if parts.has("maw"):
		var open: float = parts.get("maw_open", 0.0)
		parts.maw.scale = Vector3(1, lerpf(0.4, 1.0, open), 1)
	for i in range(8):
		var n = "tent%d" % i
		if parts.has(n):
			parts[n].rotation.x = sin(t * 2.0 + i) * 0.25
			parts[n].rotation.z = cos(t * 1.7 + i * 1.3) * 0.25
	var p = _anim_p()
	if p >= 0.0 and b:
		b.scale *= 1.0 + 0.2 * sin(p * PI)

func _tick_swarm(dt: float) -> void:
	for i in swarm.size():
		var bat: Node3D = swarm[i]
		var a = t * (2.0 + i * 0.3) + i * 1.7
		bat.position = Vector3(cos(a) * 0.5, 0.7 + sin(a * 1.3 + i) * 0.35, sin(a) * 0.5)
		bat.rotation.y = -a
		var f = sin(t * 20.0 + i) * 0.8
		bat.get_child(0).rotation.z = f; bat.get_child(1).rotation.z = -f

func _tick_mimic(dt: float, mv: float) -> void:
	var lid: Node3D = parts.get("lid")
	if lid:
		var open: float = parts.get("open", 0.0)
		lid.rotation.x = -open * 1.0 + sin(t * 8.0) * 0.05 * open
	var b: Node3D = parts.get("body")
	if b:
		b.position.y = abs(sin(phase * 0.8)) * 0.15 * clampf(mv, 0, 1)
	var p = _anim_p()
	if p >= 0.0 and lid:
		lid.rotation.x = -1.1 * sin(p * PI)
