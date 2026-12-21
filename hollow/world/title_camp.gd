class_name TitleCamp
extends Node3D
## v1.0 title screen scene: a campfire in a clearing at night, four of the survivors sitting around it on
## logs, the dark trees all round and the milepost's lamp far off, the camera drifting slowly. The logo and
## menu sit over the left third (main.show_title); the fire burns on the right.

const FIRE := Vector3(0, 0, 0)
const SITTERS := [["quartermaster", 205.0, 0.0], ["blacksmith", 278.0, 1.0], ["occultist", 345.0, 2.0], ["scout", 62.0, 3.0]]

var cam: Camera3D
var fire_light: OmniLight3D
var atmos: Atmos
var t := 0.0
var sitters: Array = []    # {rig, pose}
var _cam_base: Transform3D

func _ready() -> void:
	atmos = Atmos.new()
	var vis: Dictionary = Atmos.REFUGE.duplicate()
	vis["fog_density"] = 0.03
	vis["mist_density"] = 0.1
	var env := atmos.build(self, vis)
	Models.ashen_grade(env, self)
	_ground()
	_fire()
	_woods()
	_people()
	cam = Camera3D.new(); cam.fov = 44.0
	add_child(cam)
	cam.current = true
	_cam_base = Transform3D(Basis(), Vector3(-5.0, 2.05, 5.9)).looking_at(FIRE + Vector3(-2.3, 0.85, 1.3), Vector3.UP)
	cam.transform = _cam_base

func _ground() -> void:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var wn := FastNoiseLite.new(); wn.frequency = 0.07
	for y in n:
		for x in n:
			var wx := x - n * 0.5 + 0.5; var wz := y - n * 0.5 + 0.5
			var r := Vector2(wx, wz).length()
			var clear := 1.0 - clampf((r - 6.5 - 2.0 * wn.get_noise_2d(wx, wz)) / 4.0, 0.0, 1.0)
			# a worn path out to the milepost
			var pd := absf(wx - 0.18 * wz + 0.6 * wn.get_noise_1d(wz * 2.0)) if wz < 0.0 else 99.0
			var path := clampf(1.0 - (pd - 0.8) / 0.8, 0.0, 1.0) * clampf(-wz / 3.0, 0.0, 1.0)
			path = maxf(path, clampf(1.0 - (r - 1.5) / 1.2, 0.0, 1.0) * 0.8)   # trodden ring round the fire
			img.set_pixel(x, y, Color(clear, path, 0, 1))
	var gm: ShaderMaterial = Props.shader_mat("res://shaders/world_ground.gdshader", {
		"litter_tex": Props.tex(Props.LITTER), "pattern": 0,
		"col_mud": Color.html("#231d17"), "col_moss": Color.html("#1e2a15"), "col_litter": Color.html("#40291a"),
		"col_stone": Color.html("#4a4842"), "col_path": Color.html("#3a2e22"), "litter_amt": 0.6, "moss_amt": 0.5,
		"puddle_amt": 0.3, "pebble_amt": 0.4, "mask_rect": Vector4(-n * 0.5, -n * 0.5, n, n),
		"mask_tex": ImageTexture.create_from_image(img)})
	var T := 24.0
	var pm := PlaneMesh.new(); pm.size = Vector2(T, T)
	for ty in 4:
		for tx in 4:
			var g := MeshInstance3D.new(); g.mesh = pm; g.material_override = gm
			g.position = Vector3(-n * 0.5 + tx * T + T / 2, 0, -n * 0.5 + ty * T + T / 2)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(g)

func _fire() -> void:
	Props.add(self, "campfire", FIRE)
	Props.add(self, "flame", FIRE + Vector3(0, 0.05, 0), 0.0, 1.0, false)
	fire_light = OmniLight3D.new(); fire_light.light_color = Color(1, 0.6, 0.28); fire_light.light_energy = 7.0
	fire_light.omni_range = 14.0; fire_light.omni_attenuation = 1.25; fire_light.position = FIRE + Vector3(0, 1.3, 0)
	fire_light.shadow_enabled = Props.quality > 0
	fire_light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	add_child(fire_light)
	var cp := CPUParticles3D.new(); cp.amount = 34; cp.lifetime = 2.6; cp.direction = Vector3.UP; cp.spread = 16
	cp.initial_velocity_min = 0.9; cp.initial_velocity_max = 2.2; cp.gravity = Vector3(0.25, 0.55, 0)
	cp.scale_amount_min = 0.5; cp.scale_amount_max = 1.2
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := SphereMesh.new(); sm.radius = 0.03; sm.height = 0.06; sm.radial_segments = 6; sm.rings = 3
	sm.material = Models.mat(Color(1, 0.6, 0.2), 0.5, 6.0); cp.mesh = sm; cp.position = FIRE + Vector3(0, 0.9, 0)
	add_child(cp)
	# logs to sit on, a pot, a pack
	for s in SITTERS:
		var a: float = deg_to_rad(s[1])
		var p := FIRE + Vector3(cos(a), 0, sin(a)) * 2.25
		Props.add(self, "dead_log", p, -a + PI / 2, 0.75)
	Props.add(self, "sacks", FIRE + Vector3(2.9, 0, 1.9), 0.6, 0.8)
	Props.add(self, "crate", FIRE + Vector3(-2.6, 0, -2.4), 0.3, 0.8)
	Props.add(self, "barrel", FIRE + Vector3(-3.2, 0, -1.6), 0.0, 0.85)

func _woods() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 4401
	var by := {}
	var cards: Array = []
	for i in 70:
		var a := rng.randf() * TAU
		var r := rng.randf_range(9.0, 22.0)
		var p := FIRE + Vector3(cos(a), 0, sin(a)) * r
		if p.z > 4.0 and p.x < 0.0 and r < 14.0: continue   # keep the camera's side open
		if absf(p.x - 0.18 * p.z) < 2.5 and p.z < 0.0: continue   # the path out
		var nm := ("pine_%d" % rng.randi_range(0, 2)) if rng.randf() < 0.65 else ("dead_tree_%d" % rng.randi_range(0, 2))
		if not by.has(nm): by[nm] = []
		by[nm].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 1.6)), p))
	for i in 90:
		var a2 := rng.randf() * TAU
		var p2 := FIRE + Vector3(cos(a2), 0, sin(a2)) * rng.randf_range(23.0, 45.0)
		cards.append([p2, rng.randi_range(0, 3), rng.randf_range(1.0, 1.7)])
	for nm in by: Props.multi(self, nm, by[nm], 24.0, 0.0, true)
	Props.cards(self, cards, 40.0, 0.0)
	var fx := {"fern": [], "grass_dry": [], "rock_0": [], "stump": []}
	for i in 60:
		var a3 := rng.randf() * TAU
		var p3 := FIRE + Vector3(cos(a3), 0, sin(a3)) * rng.randf_range(4.5, 10.0)
		var nm2: String = ["fern", "fern", "grass_dry", "rock_0", "stump"][rng.randi() % 5]
		fx[nm2].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.2)), p3))
	for nm3 in fx: Props.multi(self, nm3, fx[nm3], 24.0, 0.0, nm3 in ["rock_0", "stump"])
	# far off down the path: the milepost and its lamp
	var mp := FIRE + Vector3(-2.6, 0, -15.0)
	Props.add(self, "milepost", mp, 0.5, 1.0)
	Props.add(self, "lamp_post", mp + Vector3(1.4, 0, 0.3), 0.0, 1.0)
	var ml := OmniLight3D.new(); ml.light_color = Color(1, 0.66, 0.34); ml.light_energy = 2.0; ml.omni_range = 7.0
	ml.position = mp + Vector3(1.4, 2.5, 0.3); add_child(ml)
	atmos.godray(self, FIRE + Vector3(4.5, 0, -7.0), 16.0, 3.2, Color(0.5, 0.58, 0.78), 0.08)
	atmos.godray(self, FIRE + Vector3(-7.0, 0, -9.0), 16.0, 3.0, Color(0.5, 0.58, 0.78), 0.06)

func _people() -> void:
	for s in SITTERS:
		var sid: String = s[0]
		if not Data.survivors.has(sid): continue
		var sv: Dictionary = Data.survivors[sid]
		var d := {"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": str(sv.get("color", "#777777")), "hair": "#3a2a1a", "eyes": "#201010"}
		for mid in ["npc_%s_road" % sid, "npc_%s" % sid]:
			if Models.model_scene(mid) != null:
				d["id"] = mid; break
		var rig: Rig = Models.build(d)
		add_child(rig)
		var a: float = deg_to_rad(s[1])
		var p := FIRE + Vector3(cos(a), 0, sin(a)) * 2.35
		rig.position = p + Vector3(0, -0.52, 0)
		var to := FIRE - p
		rig.rotation.y = atan2(-to.x, -to.z)
		sitters.append({"rig": rig, "pose": int(s[2])})

## Sitting on a log: hips on the log, legs out toward the fire, each with their own way of holding still.
static func sit(rig: Rig, pose: int, tt: float) -> void:
	var P := rig.parts
	var legL: Node3D = P.get("legL"); var legR: Node3D = P.get("legR")
	var torso: Node3D = P.get("torso"); var head: Node3D = P.get("head")
	var armL: Node3D = P.get("armL"); var armR: Node3D = P.get("armR")
	var breath := sin(tt * 1.6 + pose) * 0.02
	if legL: legL.rotation = Vector3(1.12, 0.12, 0.08)
	if legR: legR.rotation = Vector3(1.02 + (0.12 if pose == 1 else 0.0), -0.1, -0.08)
	match pose:
		0:   # hands out to the warmth
			if torso: torso.rotation = Vector3(-0.2 + breath, 0, 0)
			if head: head.rotation = Vector3(-0.12, 0, 0)
			if armL: armL.rotation = Vector3(0.95, 0, 0.2)
			if armR: armR.rotation = Vector3(0.95, 0, -0.2)
		1:   # elbows on knees, staring in
			if torso: torso.rotation = Vector3(-0.42 + breath, 0, 0)
			if head: head.rotation = Vector3(0.18, 0, 0)
			if armL: armL.rotation = Vector3(0.75, 0, 0.32)
			if armR: armR.rotation = Vector3(0.75, 0, -0.32)
		2:   # head bowed (praying, or asleep)
			if torso: torso.rotation = Vector3(-0.3 + breath * 0.5, 0, 0)
			if head: head.rotation = Vector3(-0.42, 0, 0)
			if armL: armL.rotation = Vector3(0.55, 0, 0.4)
			if armR: armR.rotation = Vector3(0.55, 0, -0.4)
		_:   # leaning back, watching the trees
			if torso: torso.rotation = Vector3(0.1 + breath, 0.25, 0)
			if head: head.rotation = Vector3(0.05, 0.35 + 0.25 * sin(tt * 0.21), 0)
			if armL: armL.rotation = Vector3(-0.35, 0, 0.35)
			if armR: armR.rotation = Vector3(0.5, 0, -0.25)

func _process(dt: float) -> void:
	t += dt
	if fire_light:
		fire_light.light_energy = 7.0 * (1.0 + sin(t * 11.0) * 0.06 + sin(t * 23.0) * 0.05 + sin(t * 1.7) * 0.07)
	for s in sitters:
		var rig: Rig = s.rig
		rig.tick(dt, 0.0)
		sit(rig, s.pose, t)
		rig.sync_skeleton()
	var reduced := bool(Game.settings.get("reduced_motion", false))
	var m := 0.3 if reduced else 1.0
	# a slow drift round the fire and a breath of height
	var ang := sin(t * 0.045) * 0.09 * m
	var xf := _cam_base
	xf.origin = FIRE + (xf.origin - FIRE).rotated(Vector3.UP, ang) + Vector3(0, sin(t * 0.13) * 0.12 * m, 0)
	xf.basis = Basis(Vector3.UP, ang) * _cam_base.basis
	cam.transform = xf
