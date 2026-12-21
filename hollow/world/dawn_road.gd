class_name DawnRoad
extends Node3D
## v1.0 chapter IX "Roads That Return": the Dawn Road. A hand-built (never random) walk out of the woods at
## first light. Everyone you brought home walks with you; the fog lifts as you go; each survivor says one
## thing; the last Watchers kneel or turn away; then the treeline breaks onto an open field and a crossroads
## sign that reads ASHWICK both ways. Reaching the sign hands over to the ending (world/ending.gd).
## Built from the same props, ground shader and atmosphere as the woods. Nothing here can hurt you.

signal reached_end

const WALK_SPEED := 3.7        # a walk, not a run: the road should take about forty seconds
const FIELD_S := 117.0         # where the trees give out
const LINE_EVERY := 12.5
const CTRL := [Vector3(0, 0, 10), Vector3(0, 0, 0), Vector3(2.6, 0, -24), Vector3(-3.0, 0, -51), Vector3(1.4, 0, -78),
	Vector3(3.6, 0, -101), Vector3(0.6, 0, -124), Vector3(0, 0, -146), Vector3(0, 0, -170)]

var main
var player: Player
var atmos: Atmos
var env: Environment
var pts := PackedVector3Array()
var cum := PackedFloat32Array()
var L := 0.0
var prog := 0.0                # furthest point walked (metres along the road)
var walkers: Array = []        # {sid, rig, back, side, pos, said, at, lamp}
var watchers: Array = []       # {rig, at, mode, t, base, yaw, done}
var autowalk := false          # the bot walks (finale_test, screenshots)
var lines_said := 0
var watchers_done := 0
var ended := false
var ending: Node = null
var sign_pos := Vector3.ZERO
var lamps: Array = []          # emissive lantern heads along the road (dim as the light comes)
var ui: CanvasLayer
var _sub: Control
var _subs: Array = []          # queued subtitles {name, text, color}
var _sub_cur := {}
var _sub_t := 0.0
var _pidx := 0
var _k := 0.0
var _base := {}
var _sky_step := -1
var _rng := RandomNumberGenerator.new()

func build(_story = null) -> void:
	Game.world = self
	_rng.seed = 1611
	_build_path()
	sign_pos = at(L - 3.0) + right(L - 3.0) * 2.6
	atmos = Atmos.new()
	var vis: Dictionary = Atmos.REFUGE.duplicate()
	for kv in [["zenith", "#04060c"], ["horizon", "#141a26"], ["cloud", "#161a24"], ["fog", "#121722"], ["fog_density", 0.05],
			["ambient", "#38405a"], ["ambient_energy", 0.6], ["moonlight", "#8a9cc4"], ["moonlight_energy", 0.4],
			["particles", "dust"], ["mist", "#56607a"], ["mist_density", 0.18], ["moss", "#26321a"], ["moss_amt", 0.45], ["wet", 0.35]]:
		vis[kv[0]] = kv[1]
	env = atmos.build(self, vis)
	Models.ashen_grade(env, self)
	_ground()
	_trees()
	_dressing()
	_field()
	_sign()
	var sb = StaticBody3D.new(); sb.collision_layer = 1
	var cs = CollisionShape3D.new(); var bs = BoxShape3D.new(); bs.size = Vector3(200, 1, 260); cs.shape = bs; cs.position = Vector3(0, -0.5, -80)
	sb.add_child(cs); add_child(sb)
	player = Player.new()
	add_child(player)
	player.global_position = at(1.5) + Vector3(0, 0.1, 0)
	player.yaw = 0.0
	player.hp = player.max_hp
	_walkers()
	_watchers()
	ui = CanvasLayer.new(); ui.layer = 6; add_child(ui)
	_sub = Control.new(); _sub.set_anchors_preset(Control.PRESET_FULL_RECT); _sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub.draw.connect(_draw_sub); ui.add_child(_sub)
	Sfx.stop_drone()
	if Sfx.has_method("_set_music"):
		Sfx._set_music("mus_dawn", 4.0)
		Sfx._set_amb(["amb_forest"], 3.0)
	_apply_light(0.0)
	say("", "The road behind the milepost goes down into the trees. Everyone you brought home is behind you.", UiTheme.BONE_DIM)

# ------------------------------------------------------------------ the road itself
func _build_path() -> void:
	pts = PackedVector3Array(); cum = PackedFloat32Array()
	for i in range(1, CTRL.size() - 2):
		var p0: Vector3 = CTRL[i - 1]; var p1: Vector3 = CTRL[i]; var p2: Vector3 = CTRL[i + 1]; var p3: Vector3 = CTRL[i + 2]
		var n := 48
		for j in n:
			var t := float(j) / n
			var t2 := t * t; var t3 := t2 * t
			pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	pts.append(CTRL[CTRL.size() - 2])
	cum.append(0.0)
	for i in range(1, pts.size()): cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
	L = cum[cum.size() - 1]

func _idx(s: float) -> int:
	var lo := 0; var hi := cum.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if cum[mid] <= s: lo = mid
		else: hi = mid
	return lo

func at(s: float) -> Vector3:
	s = clampf(s, 0.0, L)
	var i := _idx(s)
	if i >= pts.size() - 1: return pts[pts.size() - 1]
	var k := (s - cum[i]) / maxf(cum[i + 1] - cum[i], 0.0001)
	return pts[i].lerp(pts[i + 1], k)

func tangent(s: float) -> Vector3:
	var a := at(s - 1.0); var b := at(s + 1.0)
	var d := b - a
	return d.normalized() if d.length() > 0.001 else Vector3.FORWARD

func right(s: float) -> Vector3:
	return tangent(s).cross(Vector3.UP).normalized()

## (s, lateral) of a world point, searched near the last answer (the walk is continuous).
func project(p: Vector3) -> Vector2:
	var best := 1e9; var bi := _pidx
	for i in range(maxi(0, _pidx - 60), mini(pts.size(), _pidx + 60)):
		var d := Vector2(pts[i].x - p.x, pts[i].z - p.z).length_squared()
		if d < best: best = d; bi = i
	_pidx = bi
	var s := cum[bi]
	var lat := (p - pts[bi]).dot(right(s))
	return Vector2(s, lat)

# ------------------------------------------------------------------ ground
func _ground() -> void:
	var x0 := -70.0; var z0 := -200.0; var W := 140; var H := 230
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var clear := PackedFloat32Array(); clear.resize(W * H)
	var path := PackedFloat32Array(); path.resize(W * H)
	var wn := FastNoiseLite.new(); wn.frequency = 0.09; wn.seed = 3
	var s := 0.0
	while s <= L:
		var p := at(s)
		var pw := 1.6 + 0.35 * wn.get_noise_1d(s * 3.0)
		_stamp(clear, W, H, p.x - x0, p.z - z0, 5.5 + 2.0 * clampf((s - 90.0) / 30.0, 0.0, 1.0), 2.5)
		_stamp(path, W, H, p.x - x0, p.z - z0, pw, 1.0)
		s += 0.5
	# the crossroad at the end of the walk
	var cz := at(L).z
	for xi in W:
		var wob := 0.6 * wn.get_noise_1d(xi * 2.0)
		_stamp(path, W, H, xi, cz - z0 + wob, 1.5, 1.0)
	for y in H:
		var wz := z0 + y
		for x in W:
			var c := clear[y * W + x]
			var fk := clampf((-(wz) - (FIELD_S + 2.0)) / 10.0, 0.0, 1.0)   # open field past the treeline
			c = maxf(c, fk * (0.85 + 0.15 * wn.get_noise_2d(x * 3.0, y * 3.0)))
			img.set_pixel(x, y, Color(clampf(c, 0, 1), clampf(path[y * W + x], 0, 1), 0, 1))
	var gm: ShaderMaterial = Props.shader_mat("res://shaders/world_ground.gdshader", {
		"litter_tex": Props.tex(Props.LITTER), "pattern": 0,
		"col_mud": Color.html("#221c16"), "col_moss": Color.html("#26301a"), "col_litter": Color.html("#3e2a18"),
		"col_stone": Color.html("#4a4842"), "col_path": Color.html("#3d3125"), "litter_amt": 0.6, "moss_amt": 0.6,
		"puddle_amt": 0.35, "pebble_amt": 0.35, "mask_rect": Vector4(x0, z0, W, H),
		"mask_tex": ImageTexture.create_from_image(img)})
	var T := 20.0
	var pm := PlaneMesh.new(); pm.size = Vector2(T, T)
	for ty in int(H / T):
		for tx in int(W / T):
			var g := MeshInstance3D.new()
			g.mesh = pm; g.material_override = gm
			g.position = Vector3(x0 + tx * T + T / 2, 0, z0 + ty * T + T / 2)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(g)

func _stamp(buf: PackedFloat32Array, W: int, H: int, cx: float, cy: float, r: float, soft: float) -> void:
	var R := int(ceil(r + soft)) + 1
	for dy in range(-R, R + 1):
		for dx in range(-R, R + 1):
			var px := int(cx) + dx; var py := int(cy) + dy
			if px < 0 or py < 0 or px >= W or py >= H: continue
			var d := Vector2(px + 0.5 - cx, py + 0.5 - cy).length()
			var v := clampf(1.0 - (d - r) / soft, 0.0, 1.0)
			buf[py * W + px] = maxf(buf[py * W + px], v)

# ------------------------------------------------------------------ woods
func _trees() -> void:
	var by := {}
	var cards: Array = []
	var s := 1.0
	while s < FIELD_S + 6.0:
		for side in [-1.0, 1.0]:
			var edge := 1.0 - clampf((s - (FIELD_S - 14.0)) / 20.0, 0.0, 1.0)   # the trees thin out before the field
			for row in 3:
				if _rng.randf() > 0.55 + 0.4 * edge: continue
				var lat: float = [_rng.randf_range(5.2, 8.0), _rng.randf_range(8.5, 13.0), _rng.randf_range(13.5, 20.0)][row]
				lat += (1.0 - edge) * 6.0
				var ss := s + _rng.randf_range(-1.2, 1.2)
				var p: Vector3 = at(ss) + right(ss) * lat * side
				# dead trees on the first stretch, living pines as the light comes
				var dead_k := 1.0 - clampf(ss / 90.0, 0.0, 1.0)
				var nm: String = ("dead_tree_%d" % _rng.randi_range(0, 2)) if _rng.randf() < 0.25 + 0.5 * dead_k else ("pine_%d" % _rng.randi_range(0, 2))
				var sc := _rng.randf_range(0.95, 1.55) * (1.0 + 0.15 * row)
				if not by.has(nm): by[nm] = []
				by[nm].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), p))
			# far forest as baked cards
			for k in 2:
				var lat2 := _rng.randf_range(20.0, 44.0) + (1.0 - edge) * 10.0
				var ss2 := s + _rng.randf_range(-2.0, 2.0)
				cards.append([at(ss2) + right(ss2) * lat2 * side, _rng.randi_range(0, 3), _rng.randf_range(1.0, 1.6)])
		s += _rng.randf_range(2.3, 3.2)
	# the far side of the field: a low dark treeline under the sunrise, and the wood you came out of
	var endz := at(L).z
	for i in 70:
		var x := -66.0 + i * 1.9 + _rng.randf_range(-0.8, 0.8)
		cards.append([Vector3(x, 0, endz - 44.0 - _rng.randf_range(0, 10)), _rng.randi_range(0, 2), _rng.randf_range(0.8, 1.3)])
	for i in 36:
		var x2 := -66.0 + i * 3.7
		if absf(x2) < 6.0: continue
		cards.append([Vector3(x2, 0, -(FIELD_S - 4.0) + _rng.randf_range(-3, 5)), _rng.randi_range(0, 3), _rng.randf_range(1.2, 1.8)])
	for nm in by: Props.multi(self, nm, by[nm], 24.0, 0.0, true)
	Props.cards(self, cards, 40.0, 0.0)

func _dressing() -> void:
	var xfs := {"fern": [], "rock_0": [], "rock_1": [], "stump": [], "dead_log": [], "mushrooms": [], "grass_dry": []}
	var s := 3.0
	while s < FIELD_S:
		for side in [-1.0, 1.0]:
			var lat := _rng.randf_range(2.6, 5.0)
			var p: Vector3 = at(s) + right(s) * lat * side
			var r := _rng.randf()
			var nm := "fern" if r < 0.45 else ("grass_dry" if r < 0.65 else ("rock_%d" % _rng.randi_range(0, 1) if r < 0.82 else ("mushrooms" if r < 0.92 else "stump")))
			xfs[nm].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.3)), p))
		if _rng.randf() < 0.18:
			var sd := -1.0 if _rng.randf() < 0.5 else 1.0
			xfs["dead_log"].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), at(s) + right(s) * sd * _rng.randf_range(4.5, 6.5)))
		s += _rng.randf_range(1.6, 2.6)
	for nm in xfs: Props.multi(self, nm, xfs[nm], 24.0, 40.0, nm in ["rock_0", "rock_1", "stump", "dead_log"])
	# lanterns nobody lit, all the way down (emissive heads: no light cost)
	var i := 0
	var lamp_mat: StandardMaterial3D = null
	s = 8.0
	while s < FIELD_S - 4.0:
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := at(s) + right(s) * side * 2.4
		Models.part(self, "box", Vector3(0.1, 1.5, 0.1), p + Vector3(0, 0.75, 0), Color(0.16, 0.12, 0.09), {})
		var head := Models.part(self, "sphere", Vector3(0.2, 0.26, 0.2), p + Vector3(0, 1.6, 0), Color(1.0, 0.72, 0.38), {"emit": 5.0, "noshadow": true})
		if lamp_mat == null: lamp_mat = (head.material_override as StandardMaterial3D).duplicate()
		head.material_override = lamp_mat
		lamps.append(head)
		i += 1
		s += 19.0
	# the milepost's twin at the start, so you know where you set out from
	Props.add(self, "milepost", at(4.0) + right(4.0) * 2.8, 0.4, 1.0)
	var gl := OmniLight3D.new(); gl.light_color = Color(1, 0.66, 0.34); gl.light_energy = 2.2; gl.omni_range = 9.0
	add_child(gl); gl.position = at(4.0) + right(4.0) * 2.4 + Vector3(0, 2.4, 0)
	# shafts of first light where the canopy opens
	for sv in [52.0, 74.0, 96.0, 108.0]:
		var sd2 := -1.0 if int(sv) % 2 == 0 else 1.0
		atmos.godray(self, at(sv) + right(sv) * sd2 * 3.5, 15.0, 3.5, Color(0.95, 0.78, 0.55), 0.06 + 0.05 * (sv - 50.0) / 60.0)

func _field() -> void:
	var gx := {"grass": [], "grass_long": [], "grass_dry": [], "rock_2": [], "boulder": []}
	var endz := at(L).z
	for i in 420:
		var p := Vector3(_rng.randf_range(-48, 48), 0, _rng.randf_range(-(FIELD_S - 2.0), endz - 30.0))
		var pr := project_static(p)
		if absf(pr.y) < 2.4 or absf(p.z - endz) < 1.8: continue
		var r := _rng.randf()
		var nm := "grass_long" if r < 0.45 else ("grass" if r < 0.8 else ("grass_dry" if r < 0.96 else ("rock_2" if r < 0.99 else "boulder")))
		gx[nm].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.5)), p))
	for nm in gx: Props.multi(self, nm, gx[nm], 24.0, 60.0, nm in ["rock_2", "boulder"])
	# a broken fence along the last stretch and a standing stone at the crossing
	var s := FIELD_S + 4.0
	while s < L - 8.0:
		for side in [-1.0, 1.0]:
			if _rng.randf() < 0.75:
				var p: Vector3 = at(s) + right(s) * side * 3.4
				var yaw := atan2(tangent(s).x, tangent(s).z) + PI / 2
				Props.add(self, "fence", p, yaw, 1.0)
		s += 4.2
	Props.add(self, "standing_stone", at(L) + Vector3(-7.0, 0, -3.0), 0.4, 1.1)
	Props.add(self, "dead_tree_1", at(L) + Vector3(11.0, 0, -6.0), 1.2, 1.5)

## project() without disturbing the walk's search window (used while building).
func project_static(p: Vector3) -> Vector2:
	var best := 1e9; var bi := 0
	for i in range(0, pts.size(), 4):
		var d := Vector2(pts[i].x - p.x, pts[i].z - p.z).length_squared()
		if d < best: best = d; bi = i
	return Vector2(cum[bi], (p - pts[bi]).dot(right(cum[bi])))

func _sign() -> void:
	var root := Node3D.new(); add_child(root)
	root.position = sign_pos
	var wood := Color(0.27, 0.2, 0.14)
	Models.part(root, "box", Vector3(0.22, 3.2, 0.22), Vector3(0, 1.6, 0), wood, {})
	Models.part(root, "box", Vector3(0.5, 0.12, 0.5), Vector3(0, 0.06, 0), wood.darkened(0.3), {})
	for b in [[-1.0, 2.55, -0.06], [1.0, 2.05, 0.04]]:
		var dir: float = b[0]
		var board := Node3D.new(); root.add_child(board)
		board.position = Vector3(dir * 1.08, b[1], 0.0)
		board.rotation.y = b[2]
		Models.part(board, "box", Vector3(1.95, 0.42, 0.07), Vector3.ZERO, Color(0.36, 0.28, 0.2), {})
		# the pointed end of the arrow
		Models.part(board, "box", Vector3(0.3, 0.3, 0.07), Vector3(dir * 1.02, 0, 0), Color(0.36, 0.28, 0.2), {"rot": Vector3(0, 0, PI / 4)})
		for face in [1.0, -1.0]:
			var lb := Label3D.new()
			lb.text = "ASHWICK"
			lb.font = UiTheme.serif(); lb.font_size = 96; lb.pixel_size = 0.0025
			lb.modulate = Color(0.9, 0.82, 0.66); lb.outline_size = 0
			lb.position = Vector3(-dir * 0.04, 0, 0.05 * face)
			lb.rotation.y = 0.0 if face > 0 else PI
			lb.shaded = true
			board.add_child(lb)
	# the post leans a little: it has stood here a long time
	root.rotation = Vector3(0.0, 0.0, 0.03)

# ------------------------------------------------------------------ the people
const ORDER := ["quartermaster", "scout", "blacksmith", "physician", "carpenter", "occultist", "researcher", "cook"]
## [metres behind you (negative: ahead), metres to the side]. Marta keeps at your shoulder; Wren goes on ahead.
const SLOTS := [[0.3, -1.7], [-4.0, 1.1], [1.8, 1.8], [3.0, -1.4], [4.2, 1.3], [5.4, -1.6], [6.6, 0.7], [7.8, -0.6]]

func _walkers() -> void:
	var have: Array = Game.profile.get("survivors", []) if not Game.profile.is_empty() else []
	var k := 0
	for sid in ORDER:
		if not (sid in have) or not Data.survivors.has(sid): continue
		var sv: Dictionary = Data.survivors[sid]
		var d := {"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": str(sv.get("color", "#777777")), "hair": "#3a2a1a", "eyes": "#201010"}
		for mid in (["npc_%s_road5" % sid] if Kindred.rank(sid) >= 5 else []) + ["npc_%s_road" % sid, "npc_%s" % sid]:
			if Models.model_scene(mid) != null:
				d["id"] = mid; break
		var rig: Rig = Models.build(d)
		add_child(rig)
		var slot: Array = SLOTS[k % SLOTS.size()]
		var back: float = slot[0] + 2.0 * int(k / SLOTS.size())
		var w := {"sid": sid, "rig": rig, "back": back, "side": slot[1], "said": false, "at": 9.0 + LINE_EVERY * k, "spd": 0.0}
		rig.position = at(maxf(0.0, 1.5 - back)) + right(0.0) * slot[1] + Vector3(0, 0, back * 0.0)
		rig.rotation.y = 0.0
		# two of them carry lanterns (the only lights that travel with the group)
		if sid in ["quartermaster", "researcher"]:
			var lp := OmniLight3D.new(); lp.light_color = Color(1, 0.7, 0.38); lp.light_energy = 1.4; lp.omni_range = 6.5
			lp.position = Vector3(0.35, 1.3, -0.2); rig.add_child(lp)
			Models.part(rig, "sphere", Vector3(0.14, 0.18, 0.14), Vector3(0.35, 1.05, -0.2), Color(1, 0.75, 0.4), {"emit": 4.0, "noshadow": true})
			w["lamp"] = lp
		walkers.append(w)
		k += 1

## The last of the Watchers: they stand among the trees as you pass. Some kneel. Some turn away.
func _watchers() -> void:
	var plan := [[38.0, -1.0, "weeping_statue", "kneel"], [58.0, 1.0, "averted_face", "turn"], [80.0, -1.0, "averted_face", "kneel"],
		[84.0, 1.0, "weeping_statue", "turn"], [104.0, -1.0, "pilgrim", "kneel"], [111.0, 1.0, "averted_face", "turn"]]
	for w in plan:
		if not Data.creatures.has(w[2]): continue
		var rig: Rig = Models.build(Data.creatures[w[2]].model)
		add_child(rig)
		var s: float = w[0]
		var pos: Vector3 = at(s + 4.0) + right(s + 4.0) * w[1] * _rng.randf_range(7.0, 8.5)
		rig.position = pos
		var to_road: Vector3 = (at(s) - pos); to_road.y = 0
		var yaw := atan2(-to_road.x, -to_road.z)   # rigs face -Z
		rig.rotation.y = yaw
		watchers.append({"rig": rig, "at": s, "mode": w[3], "t": -1.0, "base": pos, "yaw": yaw, "done": false, "side": w[1]})

# ------------------------------------------------------------------ subtitles
func say(who_name: String, text: String, col: Color = UiTheme.BONE) -> void:
	_subs.append({"name": who_name, "text": text, "color": col})

func _tick_subs(dt: float) -> void:
	if _sub_cur.is_empty():
		if _subs.is_empty(): return
		_sub_cur = _subs.pop_front(); _sub_t = 0.0
	_sub_t += dt
	var dur := 2.6 + str(_sub_cur.text).length() * 0.045
	if _sub_t > dur: _sub_cur = {}
	if _sub: _sub.queue_redraw()

func _draw_sub() -> void:
	if _sub_cur.is_empty(): return
	var vs := _sub.size
	var dur := 2.6 + str(_sub_cur.text).length() * 0.045
	var a := clampf(_sub_t / 0.4, 0.0, 1.0) * clampf((dur - _sub_t) / 0.5, 0.0, 1.0)
	var ts := float(Game.settings.get("text_scale", 1.0))
	var f := UiTheme.serif()
	var fs := int(40 * ts)
	var w := minf(vs.x * 0.7, 1500.0)
	var y := vs.y * 0.80
	var lines := _wrap(f, str(_sub_cur.text), fs, w)
	var h := lines.size() * fs * 1.3 + (fs * 1.1 if str(_sub_cur.name) != "" else 0.0)
	var bg := Rect2((vs.x - w) * 0.5 - 40, y - 30, w + 80, h + 50)
	_sub.draw_rect(bg, Color(0.01, 0.012, 0.016, 0.46 * a))
	var yy := y + fs * 0.6
	if str(_sub_cur.name) != "":
		Widgets.text(_sub, Vector2((vs.x - w) * 0.5, yy), str(_sub_cur.name).to_upper(), int(fs * 0.62), Color(_sub_cur.color, a), HORIZONTAL_ALIGNMENT_CENTER, w, f, 5)
		yy += fs * 1.1
	for ln in lines:
		Widgets.text(_sub, Vector2((vs.x - w) * 0.5, yy + fs * 0.35), ln, fs, Color(UiTheme.BONE if str(_sub_cur.name) != "" else UiTheme.BONE_DIM, a), HORIZONTAL_ALIGNMENT_CENTER, w, f, 6)
		yy += fs * 1.3

static func _wrap(f: Font, text: String, fs: int, w: float) -> Array:
	var out: Array = []; var cur := ""
	for word in text.split(" "):
		var t := word if cur == "" else cur + " " + word
		if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
			out.append(cur); cur = word
		else: cur = t
	if cur != "": out.append(cur)
	return out

# ------------------------------------------------------------------ light
## k 0..1 over the walk: night woods -> grey dawn -> gold over the field.
func _apply_light(k: float) -> void:
	_k = k
	if atmos == null: return
	var before := atmos._tod
	atmos.set_tod(0.4 * smoothstep(0.0, 0.85, k), true)
	if atmos._tod != before or _base.is_empty():
		# set_tod only writes on a real change: keep what it wrote and add the gold on top (never accumulate)
		_sky_step = -1
		_base = {"exp": env.tonemap_exposure, "sat": env.adjustment_saturation, "amb": env.ambient_light_energy,
			"me": atmos.moon.light_energy if atmos.moon else 0.0, "mc": atmos.moon.light_color if atmos.moon else Color.WHITE}
	env.fog_density = lerpf(0.05, 0.006, pow(k, 0.9))
	var gold := smoothstep(0.7, 1.0, k)
	env.ambient_light_energy = lerpf(float(_base.amb), 0.9, gold * 0.5)
	env.tonemap_exposure = float(_base.exp) + 0.06 * gold
	env.adjustment_saturation = float(_base.sat) + 0.05 * gold
	if atmos.moon:
		atmos.moon.light_energy = lerpf(float(_base.me), 1.05, gold)
		atmos.moon.light_color = (_base.mc as Color).lerp(Color(1.0, 0.82, 0.6), gold * 0.6)
	# the sky warms toward gold over the field (in steps: each change re-lights the sky)
	var step := int(gold * 10.0)
	if step != _sky_step and atmos._sky_mat:
		_sky_step = step
		var g := step / 10.0
		var sm: ShaderMaterial = atmos._sky_mat
		sm.set_shader_parameter("horizon_col", Color.html(Atmos.DAWN.horizon).lerp(Color(0.86, 0.62, 0.36), g * 0.8))
		sm.set_shader_parameter("zenith_col", Color.html(Atmos.DAWN.zenith).lerp(Color(0.24, 0.3, 0.42), g * 0.7))
		sm.set_shader_parameter("cloud_col", Color.html(Atmos.DAWN.cloud).lerp(Color(0.78, 0.56, 0.42), g * 0.7))
		sm.set_shader_parameter("moon_col", Color.html(Atmos.DAWN.moon).lerp(Color(1.0, 0.86, 0.6), g))
		env.fog_light_color = Color.html(Atmos.DAWN.fog).lerp(Color(0.62, 0.52, 0.42), g * 0.8)
	elif step == _sky_step and step > 0:
		env.fog_light_color = Color.html(Atmos.DAWN.fog).lerp(Color(0.62, 0.52, 0.42), (step / 10.0) * 0.8)
	if atmos.mist: atmos.mist.visible = k < 0.8
	if not lamps.is_empty() and is_instance_valid(lamps[0]) and lamps[0].material_override is StandardMaterial3D:
		(lamps[0].material_override as StandardMaterial3D).emission_energy_multiplier = lerpf(5.0, 0.6, k)

# ------------------------------------------------------------------ walk
func _physics_process(dt: float) -> void:
	if player == null or not is_instance_valid(player): return
	if not ended:
		player.move_speed = WALK_SPEED
		if autowalk:
			player.bot = true
			var aim := at(prog + 5.0) - player.global_position; aim.y = 0
			var dv := aim.normalized() if aim.length() > 0.2 else Vector3.ZERO
			player.bot_move = Vector2(dv.x, dv.z)
			player.yaw = lerp_angle(player.yaw, atan2(-dv.x, -dv.z), dt * 2.0)
	var pr := project(player.global_position)
	# keep to the road (wider once in the open field); never back into the dark
	var maxlat := 4.2 if pr.x < FIELD_S else 9.0
	if absf(pr.y) > maxlat or pr.x < 0.5:
		var s := maxf(pr.x, 0.5)
		var fix := at(s) + right(s) * clampf(pr.y, -maxlat, maxlat)
		player.global_position = Vector3(fix.x, player.global_position.y, fix.z)
	prog = maxf(prog, pr.x)
	_apply_light(clampf(prog / (L - 10.0), 0.0, 1.0))
	if not ended and prog >= L - 9.0:
		_reach_end()

func _process(dt: float) -> void:
	_tick_subs(dt)
	if player == null or not is_instance_valid(player): return
	var ps := project_static_fast(player.global_position)
	for w in walkers:
		var rig: Rig = w.rig
		if not is_instance_valid(rig): continue
		var target: Vector3
		if w.has("goal"): target = w.goal
		else:
			var s := maxf(ps - float(w.back), 0.0)
			target = at(s) + right(s) * float(w.side)
		var d := target - rig.position; d.y = 0
		var spd := 0.0
		if d.length() > 0.08:
			spd = clampf(d.length() * 1.6, 0.0, WALK_SPEED * 1.25)
			var step := d.normalized() * minf(spd * dt, d.length())
			rig.position += step
			rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-d.x, -d.z), dt * 5.0)
		elif w.has("face"):
			rig.rotation.y = lerp_angle(rig.rotation.y, float(w.face), dt * 3.0)
		w.spd = lerpf(float(w.spd), spd, dt * 6.0)
		rig.tick(dt, w.spd, 4.0)
		if not w.said and prog >= float(w.at) and not ended:
			w.said = true
			_speak(w.sid)
	for wt in watchers: _tick_watcher(wt, dt)

func project_static_fast(p: Vector3) -> float:
	var best := 1e9; var bi := _pidx
	for i in range(maxi(0, _pidx - 40), mini(pts.size(), _pidx + 40)):
		var d := Vector2(pts[i].x - p.x, pts[i].z - p.z).length_squared()
		if d < best: best = d; bi = i
	return cum[bi]

func _speak(sid: String) -> void:
	var st = Story.find(get_tree())
	var text := ""
	if st: text = st.dawn_line(sid)
	if text == "": return
	var sv: Dictionary = Data.survivors.get(sid, {})
	say(str(sv.get("name", sid)), text, Color.html(str(sv.get("color", "#c9a45a"))).lerp(UiTheme.BONE, 0.35))
	lines_said += 1

func _tick_watcher(wt: Dictionary, dt: float) -> void:
	var rig: Rig = wt.rig
	if not is_instance_valid(rig): return
	if wt.t < 0.0:
		rig.tick(dt, 0.0)
		if prog >= float(wt.at) - 6.0:
			wt.t = 0.0
			if watchers_done == 0:
				var st = Story.find(get_tree())
				say("", st.dawn_line("watchers") if st else "", UiTheme.BONE_DIM)
		return
	wt.t += dt
	var t: float = wt.t
	if wt.mode == "kneel":
		var k := smoothstep(0.0, 2.6, t)
		rig.tick(dt, 0.0)
		rig.position = wt.base + Vector3(0, -0.42 * k, 0)
		var legL: Node3D = rig.parts.get("legL"); var legR: Node3D = rig.parts.get("legR")
		var torso: Node3D = rig.parts.get("torso"); var head: Node3D = rig.parts.get("head")
		if legL: legL.rotation.x = lerpf(legL.rotation.x, 1.25, k)
		if legR: legR.rotation.x = lerpf(legR.rotation.x, -0.55, k)
		if torso: torso.rotation.x = lerpf(torso.rotation.x, -0.45, k)
		if head: head.rotation.x = lerpf(head.rotation.x, -0.5, k)
		for arm in ["armL", "armR"]:
			var a: Node3D = rig.parts.get(arm)
			if a: a.rotation.x = lerpf(a.rotation.x, 0.1, k)
	else:
		# turns its face from you and goes back in among the trees
		var k2 := smoothstep(0.0, 2.0, t)
		rig.rotation.y = lerp_angle(float(wt.yaw), float(wt.yaw) + PI, k2)
		var away := Vector3(-sin(rig.rotation.y), 0, -cos(rig.rotation.y))
		var walk := clampf((t - 1.8) / 5.0, 0.0, 1.0)
		rig.position = wt.base + away * 5.0 * walk
		rig.tick(dt, 1.6 if walk > 0.0 and walk < 1.0 else 0.0, 4.0)
		if walk >= 1.0: rig.visible = false
	if not wt.done and t > 2.6:
		wt.done = true
		watchers_done += 1

# ------------------------------------------------------------------ the end of the road
func _reach_end() -> void:
	ended = true
	player.bot = true; player.bot_move = Vector2.ZERO   # the ending walks you to your place in the line
	# everyone comes up and stands in a line facing the sunrise
	var n := walkers.size()
	var base := at(L - 6.0)
	var fwd := tangent(L - 6.0); var rt := right(L - 6.0)
	for i in n:
		var w: Dictionary = walkers[i]
		var half := n / 2
		var slot := (i - half) if i < half else (i - half + 1)   # the middle is yours
		var off := float(slot) * 1.3
		w["goal"] = base + rt * off - fwd * (0.4 * absf(off) * 0.25)
		w["face"] = atan2(-fwd.x, -fwd.z)
	reached_end.emit()
	_subs.clear(); _sub_cur = {}   # the ending has its own narration; no road subtitle under it
	if _sub: _sub.queue_redraw()
	var e = load("res://world/ending.gd").new()
	ending = e
	add_child(e)
	e.start(self)

## Line-up points, the player's mark and the sun's direction for the ending's cameras.
func end_frame() -> Dictionary:
	return {"base": at(L - 6.0), "fwd": tangent(L - 6.0), "right": right(L - 6.0), "sign": sign_pos,
		"wood": at(FIELD_S - 6.0), "sun": (atmos.moon.global_transform.basis.z if atmos and atmos.moon else Vector3(0.6, 0.24, -0.8)).normalized()}

## Called by the ending once the credits have rolled: chapter IX is done, the profile goes home at dawn.
func finish() -> void:
	var st = Story.find(get_tree())
	if st: st.on_dawn_done()
	var m = main if main else get_tree().get_first_node_in_group("main")
	if m and m.has_method("go_refuge"): m.go_refuge()

## Screenshot/test helper: place the walk at s metres (the group catches up instantly).
func jump_to(s: float) -> void:
	prog = s
	_pidx = _idx(s)
	player.global_position = at(s) + Vector3(0, 0.1, 0)
	var tg := tangent(s)
	player.yaw = atan2(-tg.x, -tg.z)
	for w in walkers:
		var ws := maxf(s - float(w.back), 0.0)
		w.rig.position = at(ws) + right(ws) * float(w.side)
		w.rig.rotation.y = player.yaw
		w.said = float(w.at) < s - 4.0
	for wt in watchers:
		if float(wt.at) < s - 12.0:
			wt.t = 99.0; wt.done = true
			if wt.mode == "turn": wt.rig.visible = false
	_apply_light(clampf(prog / (L - 10.0), 0.0, 1.0))

# ------------------------------------------------------------------ the way in: a lit gap behind the milepost
## Placed in the refuge by Story while chapter IX waits.
class Gate extends Interactable:
	var on_use: Callable
	func _build() -> void:
		prompt = "Walk the Dawn Road"
		radius = 3.2
		for sd in [-1.6, 1.6]:
			Models.part(self, "box", Vector3(0.16, 2.2, 0.16), Vector3(sd, 1.1, 0), Color(0.2, 0.15, 0.1), {})
			Models.part(self, "box", Vector3(0.5, 0.08, 0.08), Vector3(sd - 0.2 * signf(sd), 2.15, 0), Color(0.2, 0.15, 0.1), {})
			Models.part(self, "sphere", Vector3(0.22, 0.3, 0.22), Vector3(sd - 0.4 * signf(sd), 1.85, 0), Color(1, 0.78, 0.45), {"emit": 6.0, "noshadow": true})
		Models.part(self, "cyl", Vector3(2.2, 7.0, 2.2), Vector3(0, 3.6, -1.2), Color(1, 0.86, 0.6, 0.12), {"emit": 1.6, "alpha": 0.12, "noshadow": true, "top": 2.8})
		_light = OmniLight3D.new(); _light.light_color = Color(1, 0.78, 0.5); _light.light_energy = 2.0; _light.omni_range = 8.0; _light.position = Vector3(0, 2.2, -0.5)
		add_child(_light)
	func use(_p: Player) -> void:
		if on_use.is_valid(): on_use.call()
