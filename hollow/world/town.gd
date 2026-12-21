class_name Town
extends Node3D
## v0.7 Ashwick proper: the town district the refuge's east gate leads to (docs/plans/v0.7.md, townart).
## No combat by day. A square with a dry fountain and a clock stuck at ten past three, St. Aldric's chapel with its
## twelve candles, The Last Lantern inn, the mill on the black stream, the graveyard whose names change between visits,
## the schoolhouse, and shuttered houses with lit windows nobody answers. Eight townsfolk stand at their places.
##
## Contract: build(), player, npc_point(id), landmark_point(id), spawn_npc(id), exit_point(), Interactables of kind
## "townsfolk" {"id"} / "landmark" {"id"} / "town_gate" {} (handled by main via on_town_interact(it) when present).
## Houses add their own "door" interactables (a knock nobody answers), handled here.

const LANDMARKS := ["fountain", "clock", "chapel", "inn", "mill", "graveyard", "school", "gate"]
const TOWN_VIS := {"zenith": "#090b15", "horizon": "#3c2f36", "cloud": "#2a2531", "moon": "#e2d6c2", "moon_energy": 5.5, "clouds": 0.62,
	"fog": "#262a36", "fog_density": 0.016, "fog_height": 1.4, "fog_height_density": 0.32, "fog_sun": "#6a5a60",
	"ambient": "#4c5068", "ambient_energy": 0.66, "moonlight": "#b4b0c8", "moonlight_energy": 0.5,
	"exposure": 1.16, "brightness": 1.0, "contrast": 1.1, "saturation": 0.8, "glow": 0.7,
	"particles": "dust", "mist": "#707484", "mist_density": 0.2, "moss": "#283120", "moss_amt": 0.32, "wet": 0.5, "wind": 0.35}

## where each landmark's interactable stands (in front of it, where the player can reach)
const LANDMARK_AT := {"fountain": Vector3(0, 0, 3.5), "clock": Vector3(0, 0, -13.6), "chapel": Vector3(17.6, 0, -4.0),
	"inn": Vector3(-18.0, 0, 0.8), "mill": Vector3(-21.0, 0, -29.0), "graveyard": Vector3(24.0, 0, -13.4),
	"school": Vector3(12.6, 0, 23.0), "gate": Vector3(-3.6, 0, 40.2)}
## where each townsfolk stands, and what they face
const NPC_AT := {"innkeeper": [Vector3(-17.4, 0, 4.4), Vector3(-10, 0, 3)], "bellringer": [Vector3(16.8, 0, -7.6), Vector3(10, 0, -6)],
	"widow": [Vector3(-3.5, 0, 1.6), Vector3(0, 0, 0)], "treecounter": [Vector3(3.4, 0, -12.2), Vector3(14, 0, -40)],
	"miller": [Vector3(-19.6, 0, -25.4), Vector3(-10, 0, -20)], "apprentice": [Vector3(20.6, 0, -13.2), Vector3(14, 0, -6)],
	"schoolmistress": [Vector3(11.8, 0, 19.4), Vector3(4, 0, 18)], "traveller": [Vector3(3.6, 0, 38.0), Vector3(0, 0, 50)]}
const SPAWN := Vector3(0, 0.1, 38.5)
const EXIT := Vector3(0, 0, 42.4)
const MASK_RECT := Rect2(-64, -48, 128, 116)   # ground mask covers x -64..64, z -48..68 (1 px per metre)
const STREAM_Z := Vector2(-34.0, -38.6)       # the black stream runs east-west along the north edge

var player: Player
var atmos: Atmos
var env: Environment
var npcs := {}          # id -> Rig
var npc_pose := {}      # id -> idle kind
var flicker: Array = []
var _mask: Image
var _wheel: Node3D
var _t := 0.0
var _bell_t := 25.0
var _creak_t := 2.0
var _clock_t := 9.0
var _water_mat: ShaderMaterial
var _solid: StaticBody3D

func build() -> void:
	Game.world = self
	Props.refresh_quality()
	atmos = Atmos.new()
	env = atmos.build(self, Atmos.REFUGE.duplicate().merged(TOWN_VIS, true))
	Models.ashen_grade(env, self)   # v1.0.2: the town gets the same grade as the refuge and roads
	_solid = StaticBody3D.new(); _solid.collision_layer = 1; add_child(_solid)
	_ground()
	_bounds()
	_stream()
	_buildings()
	_graveyard()
	_dressing()
	_lamps()
	_trees()
	for gp in [Vector3(-4, 0, -4), Vector3(6, 0, 6), Vector3(-2, 0, 22)]:
		atmos.godray(self, gp, 18.0, 4.0, Color(0.62, 0.62, 0.78), 0.08)
	# townsfolk and the places they keep
	for id in _townsfolk_ids(): spawn_npc(id)
	for lid in LANDMARKS:
		var it = Interactable.new().setup("landmark", landmark_point(lid), {"id": lid})
		it.prompt = _landmark_prompt(lid)
		it.radius = 2.6
	var g = Interactable.new().setup("town_gate", EXIT, {})
	g.prompt = "Take the Town Road back to the Refuge"
	g.radius = 3.0
	player = Player.new()
	add_child(player)
	player.global_position = SPAWN
	player.yaw = 0.0
	player.hp = player.max_hp
	player.refill_flasks()
	Sfx.start_drone(0.85)
	_bump_visits()

# ------------------------------------------------------------------ contract
func npc_point(id: String) -> Vector3:
	if NPC_AT.has(id): return NPC_AT[id][0]
	# an unknown townsfolk (data added later): stand by their landmark if the data names one
	var t: Dictionary = _townsfolk().get(id, {})
	var lm := str(t.get("landmark", ""))
	if LANDMARK_AT.has(lm): return LANDMARK_AT[lm] + Vector3(2.4, 0, 1.2)
	return Vector3(4, 0, 6)

func landmark_point(id: String) -> Vector3:
	return LANDMARK_AT.get(id, Vector3.ZERO)

func exit_point() -> Vector3:
	return EXIT

## Model def for a townsfolk (dialogue portraits can pass it to Models.build).
static func npc_def(id: String) -> Dictionary:
	var t: Dictionary = {}
	if Data and "townsfolk" in Data and Data.get("townsfolk") is Dictionary: t = Data.get("townsfolk").get(id, {})
	if t.is_empty():
		var f = FileAccess.open("res://data/townsfolk.json", FileAccess.READ)
		if f:
			var js = JSON.parse_string(f.get_as_text())
			if js is Dictionary: t = js.get(id, {})
	var pal: Dictionary = t.get("palette", {})
	return {"id": "npc_town_" + id, "rig": "humanoid", "scale": float(t.get("height", 1.0)),
		"skin": pal.get("skin", "#c8a888"), "cloth": pal.get("cloth", t.get("color", "#555555")), "hair": pal.get("hair", "#3a2a1a"),
		"thin": str(t.get("build", "")) in ["thin", "slight", "lean"], "fat": 1.3 if str(t.get("build", "")) in ["broad", "heavy"] else 1.0}

## The townsfolk's model at their place, idling (one skinned mesh), with its Interactable. Returns the existing one if already there.
func spawn_npc(id: String) -> Node3D:
	if npcs.has(id) and is_instance_valid(npcs[id]): return npcs[id]
	var t: Dictionary = _townsfolk().get(id, {})
	var rig: Rig = Models.build(npc_def(id))
	add_child(rig)
	var pos := npc_point(id)
	rig.position = pos
	var look: Vector3 = NPC_AT[id][1] if NPC_AT.has(id) else Vector3(0, 0, 0)
	var d := look - pos
	rig.rotation.y = atan2(-d.x, -d.z)
	var kind := str(t.get("idle", "stand"))
	if str(t.get("build", "")) == "child" and rig.parts.get("head") is Node3D:
		rig.parts.head.scale *= 1.12   # a child's head is big for the body
	if kind == "listen": rig.stoop = 0.22
	npcs[id] = rig
	npc_pose[id] = kind
	var it = Interactable.new().setup("townsfolk", pos, {"id": id})
	it.prompt = "Speak with %s" % str(t.get("name", id.capitalize()))
	it.radius = 2.4
	return rig

# ------------------------------------------------------------------ data helpers
static var _tf_cache := {}
func _townsfolk() -> Dictionary:
	if Data and "townsfolk" in Data and Data.get("townsfolk") is Dictionary and not Data.get("townsfolk").is_empty():
		return Data.get("townsfolk")
	if _tf_cache.is_empty():
		var f = FileAccess.open("res://data/townsfolk.json", FileAccess.READ)
		if f:
			var js = JSON.parse_string(f.get_as_text())
			if js is Dictionary: _tf_cache = js
	return _tf_cache

func _townsfolk_ids() -> Array:
	var ids: Array = _townsfolk().keys()
	if ids.is_empty(): ids = NPC_AT.keys()
	return ids

func _landmark_prompt(lid: String) -> String:
	return {"fountain": "Look into the Dry Fountain", "clock": "Read the Clock (3:10)", "chapel": "Enter St. Aldric's",
		"inn": "Enter The Last Lantern", "mill": "The Mill on the Black Stream", "graveyard": "Walk the Graveyard",
		"school": "The Schoolhouse", "gate": "Read the Town Gate"}.get(lid, lid.capitalize())

func _visits() -> int:
	var q = Game.profile.get("quests") if Game.profile is Dictionary else null
	if q is Dictionary: return int(q.get("town_visits", 0))
	return 0

func _bump_visits() -> void:
	pass   # townlogic owns profile.quests.town_visits; the graveyard reads it (see _graveyard)

func _xf(pos: Vector3, yaw: float, s: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis().rotated(Vector3.UP, yaw).scaled(s), pos)

## yaw that turns a prop's front (+z) toward target
static func face(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(d.x, d.z)

# ------------------------------------------------------------------ ground: cobbled streets, packed earth yards
func _ground() -> void:
	var w := int(MASK_RECT.size.x); var h := int(MASK_RECT.size.y)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.3, 0.0, 0, 1))
	var street := PackedFloat32Array(); street.resize(w * h)
	var dirt := PackedFloat32Array(); dirt.resize(w * h)
	# the square and the streets off it
	_stamp_disc(street, Vector2(0, 0), 14.5)
	_stamp_line(street, Vector2(0, 12), Vector2(0, 48), 9.0)            # main street to the gate
	_stamp_line(street, Vector2(-4, 1), Vector2(-20, 1.5), 6.0)         # to the inn
	_stamp_line(street, Vector2(4, -4), Vector2(19, -4), 6.0)           # to the chapel door
	_stamp_line(street, Vector2(0, -12), Vector2(0, -15), 6.0)          # to the clock
	_stamp_line(street, Vector2(-8, -10), Vector2(-21, -28), 5.0)       # the mill lane
	_stamp_line(street, Vector2(10, -9), Vector2(24, -12.5), 4.0)       # to the graveyard gate
	_stamp_line(street, Vector2(4, 22), Vector2(13, 22.5), 4.0)         # to the school door
	_stamp_line(street, Vector2(-4, 31), Vector2(-24, 30.5), 3.0)       # back lane west
	_stamp_line(street, Vector2(4, 31), Vector2(28, 29), 3.0)           # back lane east
	# packed earth: graveyard walk, mill yard, schoolyard, kitchen gardens
	for gz in range(-13, -33, -1): _stamp_line(dirt, Vector2(18.5, gz), Vector2(40, gz), 1.6)   # the graveyard is earth and grass
	_stamp_line(dirt, Vector2(24, -13), Vector2(24, -31), 2.6)
	_stamp_line(dirt, Vector2(20, -21), Vector2(38, -21), 2.0)
	_stamp_disc(dirt, Vector2(-21, -29), 4.5)
	_stamp_disc(dirt, Vector2(10, 23), 4.0)
	_stamp_line(dirt, Vector2(0, 46), Vector2(0, 66), 5.0)
	for y in h:
		for x in w:
			var i := y * w + x
			var s := street[i]
			img.set_pixel(x, y, Color(maxf(0.32, s), dirt[i] * (1.0 - s * 0.7), 0, 1))
	_mask = img
	var gm := Props.shader_mat("res://shaders/world_ground.gdshader", {
		"litter_tex": Props.tex(Props.LITTER), "pattern": 3,
		"col_mud": Color.html("#1e1a16"), "col_moss": Color.html("#1e2618"), "col_litter": Color.html("#3e2a18"),
		"col_stone": Color.html("#58554f"), "col_path": Color.html("#352c22"), "litter_amt": 0.4, "moss_amt": 0.6,
		"puddle_amt": 0.55, "pebble_amt": 0.3, "offfloor_dark": 0.5,
		"mask_rect": Vector4(MASK_RECT.position.x, MASK_RECT.position.y, MASK_RECT.size.x, MASK_RECT.size.y),
		"mask_tex": ImageTexture.create_from_image(img)})
	var T := 16.0
	var pm := PlaneMesh.new(); pm.size = Vector2(T, T)
	# south of the stream (the town) and north of it (the far bank), with the stream channel left open
	for tz in range(0, 7):
		for tx in range(-5, 5):
			_tile(pm, gm, Vector3(tx * T + T / 2, 0, STREAM_Z.x + tz * T + T / 2), T)
	var far := PlaneMesh.new(); far.size = Vector2(T * 10, 40.0)
	var fmat := Props.shader_mat("res://shaders/world_ground.gdshader", {
		"litter_tex": Props.tex(Props.LITTER), "pattern": 0, "col_mud": Color.html("#0f0d0b"), "col_moss": Color.html("#111710"),
		"col_litter": Color.html("#3a2816"), "litter_amt": 0.6, "moss_amt": 0.6, "puddle_amt": 0.5, "offfloor_dark": 0.0,
		"mask_rect": Vector4(-1000, -1000, 1, 1), "mask_tex": ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RGBA8))})
	var fm := MeshInstance3D.new(); fm.mesh = far; fm.material_override = fmat; fm.position = Vector3(0, 0, STREAM_Z.y - 20.0)
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(fm)
	var sb := StaticBody3D.new(); sb.collision_layer = 1
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(160, 1, 140); cs.shape = bs; cs.position = Vector3(0, -0.5, 18)
	sb.add_child(cs); add_child(sb)

func _tile(pm: PlaneMesh, mat: Material, pos: Vector3, T: float) -> void:
	# tiles start at the stream's south bank (z = -34) and run south
	var g := MeshInstance3D.new()
	g.mesh = pm; g.material_override = mat
	g.position = Vector3(pos.x, 0, pos.z)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)

func _px(p: Vector2) -> Vector2:
	return p - MASK_RECT.position

func _stamp_disc(buf: PackedFloat32Array, c: Vector2, r: float) -> void:
	var w := int(MASK_RECT.size.x); var h := int(MASK_RECT.size.y)
	var pc := _px(c)
	for y in range(maxi(0, int(pc.y - r - 2)), mini(h, int(pc.y + r + 2))):
		for x in range(maxi(0, int(pc.x - r - 2)), mini(w, int(pc.x + r + 2))):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(pc)
			buf[y * w + x] = maxf(buf[y * w + x], clampf((r - d) / 1.5 + 0.5, 0.0, 1.0))

func _stamp_line(buf: PackedFloat32Array, a: Vector2, b: Vector2, width: float) -> void:
	var L := a.distance_to(b)
	var n := int(L / 0.7) + 1
	for i in n + 1:
		_stamp_disc(buf, a.lerp(b, float(i) / n), width * 0.5)

func _street(p: Vector3) -> float:
	var q := _px(Vector2(p.x, p.z))
	if q.x < 0 or q.y < 0 or q.x >= _mask.get_width() or q.y >= _mask.get_height(): return 0.0
	return _mask.get_pixel(int(q.x), int(q.y)).r

# ------------------------------------------------------------------ edges: the stream bank, the treeline, the road out
func _bounds() -> void:
	var walls := [[Vector3(0, 2, -33.6), Vector3(120, 4, 0.6)], [Vector3(0, 2, 47.0), Vector3(120, 4, 1.0)],
		[Vector3(-47.5, 2, 6.0), Vector3(1.0, 4, 84)], [Vector3(47.5, 2, 6.0), Vector3(1.0, 4, 84)]]
	for wdef in walls:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = wdef[1]; cs.shape = bs; cs.position = wdef[0]
		_solid.add_child(cs)

func _box_col(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size; cs.shape = bs
	cs.transform = Transform3D(Basis().rotated(Vector3.UP, yaw), center + Vector3(0, size.y * 0.5, 0))
	_solid.add_child(cs)

func _stream() -> void:
	var zc := (STREAM_Z.x + STREAM_Z.y) * 0.5
	var wd := absf(STREAM_Z.y - STREAM_Z.x)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float flow = 0.35;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wp.xz;
	vec4 a = texture(noise_tex, p * 0.09 + vec2(TIME * flow * 0.12, 0.0));
	vec4 b = texture(noise_tex, p * 0.21 - vec2(TIME * flow * 0.2, TIME * 0.01));
	float h = a.g * 0.6 + b.b * 0.4;
	ALBEDO = vec3(0.004, 0.005, 0.007) + vec3(0.02, 0.025, 0.03) * smoothstep(0.6, 0.9, b.g);
	ROUGHNESS = 0.05 + 0.1 * a.r;
	METALLIC = 0.0;
	SPECULAR = 0.75;
	vec3 n = normalize(vec3((a.r - 0.5) * 0.35 + (b.g - 0.5) * 0.25, 1.0, (a.b - 0.5) * 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	RIM = 0.2;
}
"""
	_water_mat = ShaderMaterial.new(); _water_mat.shader = sh
	_water_mat.set_shader_parameter("noise_tex", Props.tex(Props.NOISE))
	var pm := PlaneMesh.new(); pm.size = Vector2(150, wd + 0.6)
	var w := MeshInstance3D.new(); w.mesh = pm; w.material_override = _water_mat
	w.position = Vector3(0, -0.32, zc); w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(w)
	# muddy banks dropping to the water, a lip of stones along the town side
	var bank_m := Models.mat(Color(0.07, 0.06, 0.05), 0.95)
	for z in [STREAM_Z.x, STREAM_Z.y]:
		var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(150, 0.7, 0.5); b.mesh = bm
		b.material_override = bank_m; b.position = Vector3(0, -0.33, z + (0.2 if z == STREAM_Z.x else -0.2))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
	var r := RandomNumberGenerator.new(); r.seed = 33
	var rocks: Array = []; var reeds: Array = []
	for i in 120:
		var x := r.randf_range(-70, 70)
		var z := STREAM_Z.x + r.randf_range(-0.6, 0.3) if r.randf() < 0.6 else STREAM_Z.y + r.randf_range(-0.3, 0.6)
		var s := r.randf_range(0.25, 0.6)
		rocks.append(_xf(Vector3(x, -0.15, z), r.randf() * TAU, Vector3(s, s * 0.6, s)))
	for i in int(160 * Props.qv(0.4, 0.7, 1.0)):
		var x := r.randf_range(-70, 70)
		var z := STREAM_Z.x + r.randf_range(-1.6, 0.1) if r.randf() < 0.5 else STREAM_Z.y + r.randf_range(-0.1, 1.8)
		reeds.append(_xf(Vector3(x, 0, z), r.randf() * TAU, Vector3.ONE * r.randf_range(0.8, 1.4)))
	Props.multi(self, "rock_0", rocks, 24.0, 60.0, false)
	Props.multi(self, "grass_dry", reeds, 20.0, 40.0, false)
	# a footbridge that goes north into the fog (nobody remembers what is on the other side)
	Props.add(self, "town_bridge", Vector3(13.0, -0.3, zc), PI / 2)

# ------------------------------------------------------------------ buildings
func _place(name: String, pos: Vector3, yaw: float, col_shrink: float = 0.92, vis: float = 0.0) -> MeshInstance3D:
	var mi := Props.add(self, name, pos, yaw)
	if vis > 0.0: Props.fade(mi, vis * Props.vis_scale())
	Props.add_collider(_solid, name, _xf(pos, yaw), col_shrink, 1.0)
	return mi

func _buildings() -> void:
	# the square
	_place("town_fountain", Vector3(0, 0, 0), 0.0, 0.95)
	_place("town_clock", Vector3(0, 0, -17.0), 0.0, 0.9)
	_light(Vector3(0, 11.0, -14.4), Color(0.95, 0.85, 0.6), 0.6, 6.0, false)   # the dial is lit from somewhere
	# St. Aldric's faces the square from the east; the inn from the west
	_place("town_chapel", Vector3(30.0, 0, -4.0), -PI / 2, 0.9)
	_light(Vector3(17.6, 2.6, -4.0), Color(1.0, 0.7, 0.4), 1.2, 7.0)
	_place("town_inn", Vector3(-24.0, 0, 2.0), PI / 2, 0.9)
	_light(Vector3(-18.6, 2.4, 1.0), Color(1.0, 0.66, 0.34), 1.8, 9.0)
	_light(Vector3(-18.6, 1.6, 4.6), Color(1.0, 0.62, 0.3), 1.1, 6.0)
	var sign := Label3D.new()
	sign.text = "THE LAST LANTERN"; sign.font_size = 48; sign.pixel_size = 0.004; sign.outline_size = 8
	sign.modulate = Color(0.95, 0.82, 0.55); sign.outline_modulate = Color(0.05, 0.03, 0.02)
	sign.position = Vector3(-19.9, 2.75, 2.4); sign.rotation.y = PI / 2
	add_child(sign)
	# the mill on the black stream, its wheel turning in water that does not seem to move it
	var mill_pos := Vector3(-26.0, 0, -30.0)
	_place("town_mill", mill_pos, PI / 2, 0.92)
	_wheel = Node3D.new(); add_child(_wheel)
	_wheel.position = mill_pos + Basis().rotated(Vector3.UP, PI / 2) * Vector3(4.75, 2.3, 0.0)
	_wheel.rotation.y = PI / 2
	Props.add(_wheel, "town_mill_wheel", Vector3.ZERO)
	_light(mill_pos + Vector3(4.6, 3.2, -4.4), Color(1.0, 0.7, 0.4), 1.3, 9.0)   # a lantern on the mill's corner lights the wheel
	# water falling off the chute onto the paddles
	var wf := CPUParticles3D.new(); wf.amount = 40; wf.lifetime = 0.9; wf.direction = Vector3(1, -0.3, 0); wf.spread = 12
	wf.initial_velocity_min = 1.2; wf.initial_velocity_max = 2.0; wf.gravity = Vector3(0, -9.0, 0)
	wf.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; wf.emission_box_extents = Vector3(0.05, 0.05, 0.4)
	var dm := SphereMesh.new(); dm.radius = 0.03; dm.height = 0.12; dm.radial_segments = 4; dm.rings = 2
	dm.material = Models.mat(Color(0.5, 0.55, 0.6), 0.1, 0.4)
	wf.mesh = dm; wf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wf); wf.position = mill_pos + Vector3(-3.3, 5.1, -4.85)
	# the schoolhouse, set back behind its yard
	_place("town_school", Vector3(17.0, 0, 23.0), -PI / 2, 0.92)
	for i in 6:   # a low picket rail round the yard
		Props.add(self, "fence", Vector3(10.2, 0, 16.0 + i * 2.4 + (2.0 if i >= 3 else 0.0)), PI / 2, 1.0, true)
	# shuttered houses: the main street, round the square, the outskirts in the fog
	var houses := [
		["town_house_0", Vector3(-11.6, 0, 36.0), PI / 2], ["town_house_1", Vector3(-11.6, 0, 26.4), PI / 2], ["town_house_2", Vector3(-11.6, 0, 17.8), PI / 2],
		["town_house_2", Vector3(11.6, 0, 36.0), -PI / 2], ["town_house_0", Vector3(12.4, 0, 11.6), -2.3],
		["town_house_1", Vector3(-12.6, 0, 11.8), 2.3], ["town_house_0", Vector3(-16.0, 0, -8.6), 1.08], ["town_house_1", Vector3(11.4, 0, -15.2), -0.62],
		["town_house_2", Vector3(-23.6, 0, -12.0), 0.9], ["town_house_1", Vector3(-25.0, 0, 18.0), PI / 2], ["town_house_0", Vector3(-26.0, 0, 30.0), PI / 2 + 0.2],
		["town_house_2", Vector3(25.0, 0, 9.0), -PI / 2], ["town_house_1", Vector3(30.0, 0, 30.0), -PI / 2 - 0.25], ["town_house_0", Vector3(38.0, 0, 15.0), -PI / 2 + 0.3],
		["town_house_2", Vector3(-38.0, 0, 4.0), PI / 2 - 0.2], ["town_house_0", Vector3(-38.0, 0, -18.0), 0.6]]
	for h in houses:
		var far: bool = Vector2(h[1].x, h[1].z).length() > 30.0
		_place(h[0], h[1], h[2], 0.9, 75.0 if far else 0.0)
		# every door shut: a knock nobody answers
		var front: Vector3 = h[1] + Basis().rotated(Vector3.UP, h[2]) * Vector3(0, 0, 4.6)
		var it = Interactable.new().setup("door", front, {})
		it.prompt = "Knock"
		it.radius = 1.8

func _light(pos: Vector3, col: Color, energy: float, rng: float, flick: bool = true) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col; l.light_energy = energy; l.omni_range = rng; l.omni_attenuation = 1.3
	l.shadow_enabled = false
	add_child(l); l.position = pos
	if flick: flicker.append([l, energy, pos.x * 0.7 + pos.z])
	return l

# ------------------------------------------------------------------ the graveyard (names change between visits)
const GRAVE_NAMES := ["ABEL HART", "RUTH ASHDOWN", "THOMAS WICK", "ELLEN PELL", "JOHN ROOK", "MARY VAIL", "SAMUEL HALE", "ANNA CALLOWAY",
	"JOSEPH KETTERING", "SARAH ASHDOWN", "ISAAC PELL", "HANNAH WICK", "PETER ASHWICK", "MARTHA ROOK", "DANIEL HALE", "ESTHER VAIL",
	"NOBODY", "THE TRAVELLER", "ALDRIC", "YOU"]
func _graveyard() -> void:
	# iron railings along the front and the west side, a gap for the gate
	for i in 8:
		var x := 18.6 + i * 3.1
		if absf(x - 24.0) < 1.6: continue
		Props.add(self, "town_grave_fence", Vector3(x, 0, -11.8), 0.0, 1.0, false)
	for i in 7:
		Props.add(self, "town_grave_fence", Vector3(17.2, 0, -13.4 - i * 3.1), PI / 2, 1.0, false)
	_box_col(Vector3(21.0, 0, -11.8), Vector3(5.6, 1.4, 0.3))
	_box_col(Vector3(32.4, 0, -11.8), Vector3(16.0, 1.4, 0.3))
	_box_col(Vector3(17.2, 0, -22.6), Vector3(0.3, 1.4, 21.6))
	var r := RandomNumberGenerator.new(); r.seed = 77 + _visits() * 131   # the dead rearrange themselves between visits
	var names := ["gravestone_0", "gravestone_1", "town_grave_cross", "gravestone_0", "town_grave_cross"]
	var xs := {}
	var labelled := 0
	for gz in 6:
		for gx in 7:
			var p := Vector3(19.8 + gx * 2.6 + r.randf_range(-0.3, 0.3), 0, -15.4 - gz * 2.8 + r.randf_range(-0.3, 0.3))
			if absf(p.x - 24.0) < 1.6 or absf(p.z + 21.0) < 1.3: continue
			if r.randf() < 0.12: continue
			var nm: String = names[r.randi() % names.size()]
			if not xs.has(nm): xs[nm] = []
			var yaw := r.randf_range(-0.15, 0.15)
			xs[nm].append(_xf(p, yaw, Vector3.ONE * r.randf_range(0.85, 1.1)))
			_box_col(p, Vector3(0.7, 1.0, 0.4), yaw)
			if labelled < 6 and absf(p.x - 24.0) < 4.2 and nm != "town_grave_cross":
				labelled += 1
				var lb := Label3D.new()
				lb.text = GRAVE_NAMES[r.randi() % GRAVE_NAMES.size()]
				lb.font_size = 40; lb.pixel_size = 0.0045; lb.modulate = Color(0.16, 0.15, 0.14); lb.outline_size = 0
				lb.position = p + Vector3(0, 0.8, 0.1).rotated(Vector3.UP, yaw)
				lb.rotation.y = yaw
				lb.shaded = true
				lb.double_sided = false
				add_child(lb)
	for nm in xs: Props.multi(self, nm, xs[nm], 20.0, 0.0, true)
	var gg: Array = []
	for i in int(420 * Props.qv(0.45, 0.75, 1.0)):
		var gp := Vector3(r.randf_range(18.2, 40.0), 0, r.randf_range(-12.6, -32.0))
		if absf(gp.x - 24.0) < 1.1: continue
		var sc := r.randf_range(0.7, 1.3)
		gg.append(_xf(gp, r.randf() * TAU, Vector3(sc, sc * r.randf_range(0.9, 1.4), sc)))
	Props.multi(self, "grass_dry", gg.slice(0, gg.size() / 2), 16.0, 36.0, false)
	Props.multi(self, "grass", gg.slice(gg.size() / 2), 16.0, 36.0, false)
	_place("tomb", Vector3(34.0, 0, -28.0), 0.2)
	_place("tomb", Vector3(30.5, 0, -29.5), -0.1)
	Props.add(self, "urn", Vector3(36.5, 0, -14.6), 0.0)
	Props.add(self, "urn", Vector3(21.5, 0, -30.5), 1.0)
	for tp in [[Vector3(37.0, 0, -22.0), "dead_tree_1"], [Vector3(20.5, 0, -26.0), "dead_tree_2"], [Vector3(29.0, 0, -16.5), "dead_tree_0"]]:
		_place(tp[1], tp[0], r.randf() * TAU, 0.15)
	Props.add(self, "town_signpost", Vector3(25.8, 0, -12.6), PI, 0.8)

# ------------------------------------------------------------------ street furniture and life that is not there
func _dressing() -> void:
	# benches round the fountain, facing it
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		var p := Vector3(cos(a), 0, sin(a)) * 6.2
		var yaw := face(p, Vector3.ZERO)   # the seat faces +z of the model
		Props.add(self, "town_bench", p, yaw)
		_box_col(p, Vector3(1.6, 0.8, 0.5), yaw)
	# market stalls nobody keeps
	for sd in [[Vector3(-9.0, 0, 8.6), "town_stall"], [Vector3(8.8, 0, 8.2), "town_stall_1"], [Vector3(-10.4, 0, -6.6), "town_stall_1"]]:
		var yaw := face(sd[0], Vector3.ZERO)
		_place(sd[1], sd[0], yaw, 0.9)
	# washing lines in the back lanes (pale sheets moving in no wind)
	for wl in [[Vector3(-18.0, 0, 34.8), 0.12], [Vector3(19.0, 0, 33.0), -0.2], [Vector3(-18.6, 0, 22.2), 0.3], [Vector3(16.0, 0, 6.0), 1.2]]:
		Props.add(self, "town_washline", wl[0], wl[1])
	# barrels, crates, a well
	_place("well", Vector3(-6.0, 0, 24.0), 0.4)
	for c in [[Vector3(-19.4, 0, 6.6), "barrel"], [Vector3(-19.2, 0, 7.5), "barrel"], [Vector3(-22.6, 0, -22.4), "crate"], [Vector3(-21.8, 0, -23.4), "barrel"],
			[Vector3(6.2, 0, 31.0), "crate"], [Vector3(-6.4, 0, 14.0), "barrel"], [Vector3(14.6, 0, -1.8), "crate"]]:
		_place(c[1], c[0], c[0].x * 1.3, 0.8)
	# the chapel's twelve candles: one burns for every chapter reached
	var rack := Node3D.new(); add_child(rack); rack.position = Vector3(17.4, 0, -0.8); rack.rotation.y = PI / 2
	Props.add(rack, "town_candles", Vector3.ZERO)
	var lit := _candles_lit()
	for i in 12:
		if i >= lit: continue
		var fp := Vector3(-0.77 + i * 0.14, 1.27 + 0.08 * pow(sin(i * 2.3), 2.0), 0)
		Models.part(rack, "sphere", Vector3(0.05, 0.09, 0.05), fp, Color(1, 0.75, 0.35), {"emit": 4.0, "noshadow": true})
	if lit > 0: flicker.append([_light(Vector3(17.4, 1.6, -0.8), Color(1, 0.72, 0.4), 0.4 + 0.08 * lit, 4.0, false), 0.4 + 0.08 * lit, 3.0])
	# the town gate: where the road from the refuge comes in (and goes back)
	Props.add(self, "town_arch", Vector3(0, 0, 43.2), 0.0)
	_box_col(Vector3(-2.6, 0, 43.2), Vector3(0.9, 3.6, 0.9))
	_box_col(Vector3(2.6, 0, 43.2), Vector3(0.9, 3.6, 0.9))
	var nm := Label3D.new()
	nm.text = "ASHWICK"; nm.font_size = 72; nm.pixel_size = 0.007; nm.outline_size = 8
	nm.modulate = Color(0.78, 0.72, 0.6); nm.outline_modulate = Color(0.06, 0.05, 0.04)
	nm.position = Vector3(0, 3.56, 43.15); nm.rotation.y = PI   # read from inside the town (facing north)
	add_child(nm)
	var nm2: Label3D = nm.duplicate(); nm2.position.z = 43.25; nm2.rotation.y = 0.0; add_child(nm2)
	_light(Vector3(0, 2.8, 43.2), Color(1.0, 0.72, 0.38), 1.6, 9.0)
	# a fallen milestone by the gate (the "gate" landmark)
	Props.add(self, "waystone", Vector3(-4.2, 0, 41.2), 0.6, 0.9)

func _candles_lit() -> int:
	var st = Game.profile.get("story") if Game.profile is Dictionary else null
	var ch := 0
	if st is Dictionary: ch = int(st.get("ch", 0))
	return clampi(ch + 1, 1, 12)

func _lamps() -> void:
	var spots: Array = [[Vector3(-5.4, 0, 38.0), 0.0], [Vector3(5.4, 0, 30.0), PI], [Vector3(-5.4, 0, 22.0), 0.0], [Vector3(5.4, 0, 14.5), PI],
		[Vector3(-14.0, 0, 4.6), PI / 2], [Vector3(14.0, 0, -0.6), PI / 2], [Vector3(-14.4, 0, -19.6), 0.5], [Vector3(19.4, 0, -10.8), PI],
		[Vector3(8.6, 0, 19.2), PI]]
	for k in 4:   # round the square
		var a := PI * 0.0 + k * PI * 0.5 + 0.15
		var p := Vector3(cos(a), 0, sin(a)) * 12.4
		spots.append([p, atan2(p.z, -p.x)])
	for i in spots.size():
		var pos: Vector3 = spots[i][0]; var yaw: float = spots[i][1]
		Props.add(self, "lamp_post", pos, yaw)
		_box_col(pos, Vector3(0.3, 3.0, 0.3))
		if Props.quality == 0 and i % 2 == 1: continue   # phone Low: every other lamp throws light
		var lp := pos + Basis().rotated(Vector3.UP, yaw) * Vector3(0.6, 2.5, 0)
		_light(lp, Color(1.0, 0.7, 0.36), 1.5, 9.5)

func _trees() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 9
	var names := ["dead_tree_0", "dead_tree_1", "dead_tree_2", "pine_0", "pine_1", "dead_tree_0", "pine_2"]
	var xs := {}; var cards: Array = []
	for i in 260:
		var p := Vector3(r.randf_range(-90, 90), -0.1, r.randf_range(-80, 90))
		var inside := absf(p.x) < 47.0 and p.z > -33.0 and p.z < 47.0
		if inside: continue
		if absf(p.x) < 5.0 and p.z > 44.0 and p.z < 70.0: continue   # the road out stays open
		if p.z < STREAM_Z.x + 1.5 and p.z > STREAM_Z.y - 2.0: continue
		var nm: String = names[r.randi() % names.size()]
		var s := r.randf_range(0.9, 1.5)
		var d := maxf(absf(p.x) - 47.0, maxf(p.z - 47.0, -33.0 - p.z))
		if d > 18.0:
			cards.append([p, Props.CARD_COL.get(nm, 0), s])
			continue
		if not xs.has(nm): xs[nm] = []
		xs[nm].append(_xf(p, r.randf() * TAU, Vector3(s, s * r.randf_range(0.95, 1.25), s)))
	for nm in xs: Props.multi(self, nm, xs[nm], 24.0, 80.0, Props.quality > 0)
	Props.cards(self, cards, 40.0, 0.0)
	# a few dead trees inside the town: yards, the mill lane
	for tp in [Vector3(-30.0, 0, 10.0), Vector3(33.0, 0, 22.0), Vector3(-18.0, 0, -22.0), Vector3(22.0, 0, 16.0), Vector3(-33.0, 0, 26.0), Vector3(40.0, 0, -4.0)]:
		_place(["dead_tree_0", "dead_tree_1", "dead_tree_2"][r.randi() % 3], tp, r.randf() * TAU, 0.12)
	# weeds between the cobbles, thicker away from the streets
	var grass: Array = []
	for i in int(900 * Props.qv(0.4, 0.7, 1.0)):
		var p := Vector3(r.randf_range(-46, 46), 0, r.randf_range(-33, 46))
		var s := _street(p)
		if s > 0.6 and r.randf() < 0.92: continue
		var sc := r.randf_range(0.6, 1.2)
		grass.append(_xf(p, r.randf() * TAU, Vector3(sc, sc * r.randf_range(0.8, 1.2), sc)))
	Props.multi(self, "grass_dry", grass, 16.0, 36.0, false)

# ------------------------------------------------------------------ interaction (the same pattern as the refuge)
func nearest_interactable() -> Interactable:
	if not is_instance_valid(player): return null
	var best: Interactable = null; var bd := 1e9
	for n in get_tree().get_nodes_in_group("interactables"):
		var it: Interactable = n
		if it.prompt == "": continue
		var d := Vector2(it.global_position.x - player.global_position.x, it.global_position.z - player.global_position.z).length()
		if d < it.radius and d < bd: bd = d; best = it
	return best

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("interact") and not Game.paused_ui and is_instance_valid(player):
		var it = nearest_interactable()
		if it: it.use(player)

const KNOCK_LINES := ["No one answers. The light inside does not move.", "Somewhere inside, a chair scrapes. No one comes.",
	"You knock. The house holds its breath.", "Nobody answers. You are sure someone is standing just behind the door.",
	"The knock comes back to you a moment late, from inside."]
func on_interact(it: Interactable, p: Player) -> void:
	if it.kind == "door":
		Sfx.play_id_at("door_knock_none", it.global_position, -2.0)
		Game.msg(KNOCK_LINES[randi() % KNOCK_LINES.size()], Color(0.75, 0.72, 0.66))
		return
	if it.kind == "townsfolk" and npcs.has(str(it.data.get("id", ""))):
		# turn to the player
		var rig: Node3D = npcs[str(it.data.id)]
		var d := p.global_position - rig.global_position
		var tw := rig.create_tween()
		tw.tween_property(rig, "rotation:y", rig.rotation.y + angle_difference(rig.rotation.y, atan2(-d.x, -d.z)), 0.35)
	var m = get_tree().get_first_node_in_group("main")
	if m and m.has_method("on_town_interact"):
		m.on_town_interact(it)
		return
	# fallbacks until main wires the town flow
	match it.kind:
		"town_gate":
			if m and m.has_method("go_refuge"): m.go_refuge()
		"townsfolk":
			var t: Dictionary = _townsfolk().get(str(it.data.get("id", "")), {})
			Game.msg("%s, %s, looks at you as if you had always been here." % [t.get("name", "Someone"), str(t.get("role", "")).to_lower()], Color(0.85, 0.8, 0.7))
		"landmark":
			Game.msg(_landmark_prompt(str(it.data.get("id", ""))), Color(0.8, 0.78, 0.7))

func on_player_death() -> void:
	pass
func on_enemy_killed(_e) -> void:
	pass
func find_path(_a: Vector3, _b: Vector3) -> Array:
	return []

# ------------------------------------------------------------------ the town breathing
func _process(dt: float) -> void:
	_t += dt
	var t := Time.get_ticks_msec() * 0.001
	for f in flicker:
		if not is_instance_valid(f[0]): continue
		f[0].light_energy = f[1] * (0.86 + 0.09 * sin(t * 7.0 + f[2]) + 0.05 * sin(t * 19.0 + f[2] * 2.0))
	if _wheel: _wheel.rotate_object_local(Vector3.RIGHT, -dt * 0.55)
	_sounds(dt)

func _physics_process(dt: float) -> void:
	for id in npcs:
		var rig: Rig = npcs[id]
		if not is_instance_valid(rig): continue
		rig.tick(dt, 0.0, 5.0)
		_pose(rig, str(npc_pose.get(id, "stand")), rig.t)

## Idle overlays on top of the rig's breathing (pivots; the merged skeleton follows them).
func _pose(rig: Rig, kind: String, t: float) -> void:
	var armL: Node3D = rig.parts.get("armL"); var armR: Node3D = rig.parts.get("armR")
	var head: Node3D = rig.parts.get("head"); var torso: Node3D = rig.parts.get("torso")
	match kind:
		"polish":   # the innkeeper never stops polishing that cup
			if armR: armR.rotation.x += 0.75 + sin(t * 3.6) * 0.08; armR.rotation.z += 0.25
			if armL: armL.rotation.x += 0.7 + cos(t * 3.6) * 0.1; armL.rotation.z -= 0.3 + sin(t * 3.6) * 0.06
			if head: head.rotation.x += 0.18
		"listen":   # the bell-ringer listens for a bell that has not rung
			if head: head.rotation.z += sin(t * 0.4) * 0.12 + 0.12; head.rotation.y += sin(t * 0.23) * 0.2
		"hold":     # the widow holds the plate to her chest
			if armR: armR.rotation.x += 0.62; armR.rotation.z += 0.32
			if armL: armL.rotation.x += 0.62; armL.rotation.z -= 0.32
			if head: head.rotation.x += 0.12
		"count":    # the boy points at the trees, counting under his breath
			var k := fmod(t, 1.1) / 1.1
			if armR: armR.rotation.x += 1.25 + sin(k * PI) * 0.08; armR.rotation.y += sin(t * 0.21) * 0.35
			if head: head.rotation.y += sin(t * 0.21) * 0.35 - 0.05; head.rotation.x -= 0.12
		"carry":
			if armL: armL.rotation.x += 0.15; armL.rotation.z -= 0.35
		"lean":     # the apprentice leans on the spade
			if torso: torso.rotation.z -= 0.06
			if armR: armR.rotation.x += 0.12
			if head: head.rotation.z -= 0.05
		"stand":    # the schoolmistress, very still; the switch taps her skirt
			if armR: armR.rotation.x += 0.12 + maxf(0.0, sin(t * 1.4)) * 0.12
			if head: head.rotation.y *= 0.3
		"wait":     # the traveller keeps looking back down the road he came in by
			if head: head.rotation.y += sin(t * 0.17) * 0.7
			if torso: torso.rotation.y += sin(t * 0.17) * 0.12

func _sounds(dt: float) -> void:
	if not is_instance_valid(player): return
	_bell_t -= dt
	if _bell_t <= 0.0:
		_bell_t = randf_range(55.0, 95.0)
		Sfx.play_id_at("town_bell", Vector3(30.0, 14.0, -12.8), 4.0)
	_creak_t -= dt
	if _creak_t <= 0.0 and _wheel:
		_creak_t = randf_range(3.2, 5.0)
		if player.global_position.distance_to(_wheel.global_position) < 36.0:
			Sfx.play_id_at("mill_creak", _wheel.global_position, 0.0)
	_clock_t -= dt
	if _clock_t <= 0.0:
		_clock_t = randf_range(14.0, 26.0)
		# the clock tries to move on: one tick, then nothing
		if player.global_position.distance_to(Vector3(0, 0, -17)) < 26.0 and Sfx.has_sound("clock_tick"):
			Sfx.play_id_at("clock_tick", Vector3(0, 11.0, -14.8), -2.0)
