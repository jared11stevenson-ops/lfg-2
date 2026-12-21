class_name Dungeon
extends Node3D
## A procedurally generated expedition: geometry, props, population, loot, dread, extraction.

var gen: DungeonGen
var biome: Dictionary
var road: Dictionary
var rng = RandomNumberGenerator.new()
var player: Player
var astar: AStarGrid2D
var explored = PackedByteArray()
var boss: Boss
var env: Environment
var exit_node: Interactable
var extract_t = -1.0
var elapsed = 0.0
var tier = 1
var area_lvl = 1
var hunter_spawned = false
var dead_t = -1.0
var finished = false
var markers: Array = []   # {pos, kind}
var boss_room_center = Vector3.ZERO
var base_fog = 0.03
var done_cb: Callable
# v0.8 Deeper Woods (woodslogic): gameplay water level (metres above the floor), landings, and the rules node
var water_y := 0.0
var landings: Array = []
var woods: Woods
var woods_vis: WoodsVis   # v0.8 woodsart visuals (orchard / mill)

func build(r: Dictionary) -> void:
	road = r
	biome = Data.biomes[r.biome]
	tier = r.tier
	area_lvl = Data.area_level(tier, Game.profile.cycle)
	Game.world = self
	Game.begin_run(r)
	rng.seed = r.seed
	gen = DungeonGen.new()
	gen.generate(biome, r.seed, 12 + mini(tier / 3, 3))
	explored.resize(gen.w * gen.h)
	explored.fill(0)
	_build_env()
	_build_geometry()
	_build_astar()
	_build_props()
	player = Player.new()
	add_child(player)
	_collide_with_props(player)
	player.global_position = gen.cell_to_world(gen.rooms[gen.start_room].c) + Vector3(2, 0.1, 2)
	player.yaw = 0.0
	_apply_road_mods()
	Kindred.begin_road(self)   # v0.9: the companion picked at the milepost walks out with you (before quests populate)
	_populate()
	woods = Woods.new(); woods.name = "Woods"; add_child(woods); woods.setup(self)   # v0.8 grasp / water / road mods
	if WoodsVis.wants(str(r.biome)):   # v0.8 woodsart: orchard rows / mill wheels, flood sheet, landings
		woods_vis = WoodsVis.new(); woods_vis.build(self)
	_weight_blocked_cells()   # again: the boss ring is staged during _populate
	Endless.apply_road(self)   # v0.95: curses (and a Tallied Road's own) after road mods, companion and Woods rules
	Sfx.start_drone(biome.drone / 55.0)
	Game.msg("%s — %s" % [r.name, biome.name], Color(0.9, 0.85, 0.7))
	Game.msg(biome.desc, Color(0.7, 0.7, 0.75))
	Warmup.road(self)   # v1.0.2 tech: compile every shader/pipeline the road uses now, behind a black cover

func _apply_road_mods() -> void:
	var run = Game.run
	run.edmg = 1.0; run.espeed = 0.0
	for m in road.mods:
		var md = Data.mods.road[m]
		run.loot_bonus += md.get("loot", 0.0)
		if md.has("dmg"): run.edmg += md.dmg
		if md.has("fog"): base_fog *= md.fog
		if md.has("light"): player.lantern_dim *= float(md.light)   # v0.8 Rain
		if md.has("hunter"): run.dread = 55.0
	player.recalc()

# ------------------------------------------------------------------ environment & geometry
var vis: Dictionary
var amb_e = 0.6
var amb_c = Color.WHITE
var ground_mat: ShaderMaterial
var flicker: Array = []   # [OmniLight3D, base energy, phase]
var flames: Array = []
var atmos: Atmos

func _build_env() -> void:
	vis = Atmos.vis_for(biome)
	_mod_vis()
	atmos = Atmos.new()
	env = atmos.build(self, vis)
	Models.ashen_grade(env, self)   # v0.95 Ashen colour grade (style)
	base_fog = vis.fog_density
	amb_e = env.ambient_light_energy
	amb_c = env.ambient_light_color

## v0.8 road modifiers you can see: Rain (falling rain, wetter stone, more puddles), Harvest Moon (a fat orange moon).
func _mod_vis() -> void:
	var mods: Array = road.get("mods", [])
	if "rain" in mods:
		if vis.get("sky", false): vis.particles = "rain"
		vis.wet = clampf(float(vis.get("wet", 0.3)) + 0.35, 0.0, 1.0)
		var g: Dictionary = vis.get("ground", {}).duplicate()
		g["puddle"] = clampf(float(g.get("puddle", 0.3)) + 0.35, 0.0, 1.0)
		vis.ground = g
		vis.clouds = maxf(float(vis.get("clouds", 0.5)), 0.85)
	if "harvest_moon" in mods:
		vis.moon = "#ffa050"; vis.moon_energy = float(vis.get("moon_energy", 7.0)) * 1.5
		vis.moonlight = "#f0a060"; vis.moonlight_energy = float(vis.get("moonlight_energy", 0.45)) * 1.25
		vis.horizon = "#3a2014"

func _wall_mat() -> ShaderMaterial:
	var wv: Dictionary = vis.get("wall", {})
	return Props.shader_mat("res://shaders/world_wall.gdshader", {
		"style": int(wv.get("style", 0)), "col_a": Color.html(wv.get("a", "#3a3834")), "col_b": Color.html(wv.get("b", "#16140f")),
		"col_vein": Color.html(wv.get("vein", "#a01820")), "moss_amt": wv.get("moss", 0.5), "glow": wv.get("glow", 0.0),
		"fill": wv.get("fill", 0.0), "fill_col": Color.html(vis.get("moonlight", "#8fa2c8")),
		"wall_h": float(vis.get("wall_h", 5.0 if gen.layout == "rooms" else 6.0))})

func _build_geometry() -> void:
	var cs = DungeonGen.CELL
	var W = gen.w * cs; var H = gen.h * cs
	# floor (visual extends past the map so nothing ends at a hard edge)
	var gv: Dictionary = vis.get("ground", {})
	ground_mat = Props.shader_mat("res://shaders/world_ground.gdshader", {
		"litter_tex": Props.tex(Props.LITTER), "pattern": int(gv.get("pattern", 0)),
		"col_mud": Color.html(gv.get("mud", "#221c16")), "col_moss": Color.html(gv.get("moss", "#1c2414")),
		"col_litter": Color.html(gv.get("litter", "#4a3018")), "col_stone": Color.html(gv.get("stone", "#4a4842")),
		"col_path": Color.html(gv.get("path", "#2e261c")), "litter_amt": gv.get("litter_amt", 0.5), "moss_amt": gv.get("moss_amt", 0.5),
		"puddle_amt": gv.get("puddle", 0.3), "pebble_amt": gv.get("pebble", 0.3), "tile_size": gv.get("tile", 1.6),
		"mask_rect": Vector4(0, 0, W, H)})
	# tiled so each tile gets its own light list (Mobile renderer: 8 omni lights per mesh instance)
	var T = 18.0
	var tpm = PlaneMesh.new(); tpm.size = Vector2(T, T); tpm.subdivide_width = 1; tpm.subdivide_depth = 1
	var outdoor0: bool = vis.get("sky", false)
	for ty in range(-2, int(ceil(H / T)) + 2):
		for tx in range(-2, int(ceil(W / T)) + 2):
			# only tiles someone can see: over/near walkable cells (indoors nothing past the wall line shows)
			if not _tile_near_floor(tx, ty, T, 4 if outdoor0 else 1): continue
			var fl = MeshInstance3D.new()
			Props.fade(fl, 75.0 * Props.vis_scale())
			fl.mesh = tpm
			fl.material_override = ground_mat
			fl.position = Vector3(tx * T + T / 2, 0, ty * T + T / 2)
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(fl)
	# walls from boundary edges: flat quads for collision (unchanged), a subdivided, rock-displaced skin for looks
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vchunks := {}
	var wh = 5.0 if gen.layout == "rooms" else 4.5
	var cave = gen.layout == "cave"
	var style = int(vis.get("wall", {}).get("style", 0))
	var amp = 0.55 if style == 0 and cave else 0.7 if style == 3 else 0.35 if style == 0 else 0.04 if style == 1 else 0.0
	var outdoor: bool = vis.get("sky", false)
	var vh_extra = 2.5 if (outdoor and cave) else 0.0
	if vis.has("wall_h"):   # v0.8 orchard: low field banks you can see the rows over (still above eye height)
		wh = float(vis.wall_h); vh_extra = float(vis.get("wall_extra", 0.0)); amp *= float(vis.get("wall_amp", 1.0))
	var wn = FastNoiseLite.new(); wn.seed = road.seed % 1000; wn.frequency = 0.22; wn.fractal_octaves = 3
	var wchunk = 24.0 if cave else 16.0   # lit room layouts: smaller chunks keep each under the Mobile 8-light limit
	# per-corner averaged wall normals so welded corners clamp identically on both faces
	var cnrm := {}
	for y in gen.h:
		for x in gen.w:
			if gen.grid[gen.idx(x, y)] == 0: continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if gen.is_floor(x + d.x, y + d.y): continue
				var e = _edge(x, y, d)
				for k in [e[0], e[1]]:
					if not cnrm.has(k): cnrm[k] = []
					if not e[2] in cnrm[k]: cnrm[k].append(e[2])
	for y in gen.h:
		for x in gen.w:
			if gen.grid[gen.idx(x, y)] == 0: continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx = x + d.x; var ny = y + d.y
				if gen.is_floor(nx, ny): continue
				var a: Vector2; var b: Vector2; var nrm: Vector3
				if d == Vector2i(1, 0): a = Vector2(x + 1, y + 1); b = Vector2(x + 1, y); nrm = Vector3(-1, 0, 0)
				elif d == Vector2i(-1, 0): a = Vector2(x, y); b = Vector2(x, y + 1); nrm = Vector3(1, 0, 0)
				elif d == Vector2i(0, 1): a = Vector2(x, y + 1); b = Vector2(x + 1, y + 1); nrm = Vector3(0, 0, -1)
				else: a = Vector2(x + 1, y); b = Vector2(x, y); nrm = Vector3(0, 0, 1)
				var pa = _vert(a, cave) * cs; var pb = _vert(b, cave) * cs
				var ha = wh + (_hash2(a) * 1.5 if cave else 0.0); var hb = wh + (_hash2(b) * 1.5 if cave else 0.0)
				var v0 = Vector3(pa.x, 0, pa.y); var v1 = Vector3(pb.x, 0, pb.y)
				var v2 = Vector3(pb.x, hb, pb.y); var v3 = Vector3(pa.x, ha, pa.y)
				st.set_normal(nrm)
				for v in [v0, v1, v2, v0, v2, v3]:
					st.set_uv(Vector2(v.x, v.y) * 0.2); st.add_vertex(v)
				# visual skin: 3 x 5 grid, displaced by a world-space noise field (shared corners stay welded)
				var nu = 4 if amp > 0.5 else 3; var nv = 6 if amp > 0.5 else 5   # finer skin where the rock bulges hardest
				var ck = Vector2i(int(floor(pa.x / wchunk)), int(floor(pa.y / wchunk)))
				if not vchunks.has(ck):
					var nst = SurfaceTool.new(); nst.begin(Mesh.PRIMITIVE_TRIANGLES); vchunks[ck] = nst
				var vs: SurfaceTool = vchunks[ck]
				var grid = []
				for j in nv + 1:
					var row = []
					var fv = float(j) / nv
					for i in nu + 1:
						var fu = float(i) / nu
						var bot = v0.lerp(v1, fu)
						var top_h = lerpf(ha, hb, fu) + vh_extra
						var p = bot + Vector3(0, top_h * fv, 0)
						if amp > 0.0:
							var o = Vector3(wn.get_noise_3d(p.x, p.y, p.z), wn.get_noise_3d(p.x + 71.0, p.y, p.z) * 0.4, wn.get_noise_3d(p.x, p.y + 33.0, p.z - 17.0))
							o += Vector3(wn.get_noise_3d(p.x * 3.1, p.y * 3.1, p.z * 3.1), 0, wn.get_noise_3d(p.x * 3.1 + 9.0, p.y * 3.1, p.z * 3.1)) * 0.35
							var bulge = smoothstep(0.0, 0.45, fv) * (1.0 - fv * 0.35)
							var dsp = o * amp * 3.6 * bulge
							# never let the rock skin hang over the walkway: at most 0.18 m in front of the collision plane
							if i == 0 or i == nu:
								# welded corner: same inputs from both faces, damped and clamped against every face meeting there
								dsp = Vector3(dsp.x * 0.4, dsp.y, dsp.z * 0.4)
								for cn in cnrm.get(a if i == 0 else b, [nrm]):
									var al = dsp.dot(cn)
									if al > 0.1: dsp -= cn * (al - 0.1)
							else:
								# slide along the face only a little (so nothing pokes round an outer corner)
								var nd = nrm * dsp.dot(nrm)
								var tg = dsp - nd - Vector3(0, dsp.y, 0)
								dsp = Vector3(0, dsp.y, 0) + tg * 0.15 + nd
								var along = dsp.dot(nrm)
								if along > 0.1: dsp -= nrm * (along - 0.1)
							p += dsp
						row.append(p)
					grid.append(row)
				for j in nv:
					for i in nu:
						var q0 = grid[j][i]; var q1 = grid[j][i + 1]; var q2 = grid[j + 1][i + 1]; var q3 = grid[j + 1][i]
						for v in [q0, q1, q2, q0, q2, q3]:
							if amp <= 0.2: vs.set_normal(nrm)
							vs.add_vertex(v)
	var wm = st.commit()
	var wmat = _wall_mat()
	for ck in vchunks:
		var vs: SurfaceTool = vchunks[ck]
		if amp > 0.2:
			vs.index(); vs.generate_normals()
		var wi = MeshInstance3D.new()
		wi.mesh = vs.commit()
		wi.material_override = wmat
		Props.fade(wi, 85.0 * Props.vis_scale())
		add_child(wi)
	var body = StaticBody3D.new()
	body.collision_layer = 1; body.collision_mask = 0
	var cshape = CollisionShape3D.new()
	cshape.shape = wm.create_trimesh_shape()
	body.add_child(cshape)
	add_child(body)
	# floor collision (flat)
	var fb = StaticBody3D.new()
	var fc = CollisionShape3D.new()
	var bs = BoxShape3D.new(); bs.size = Vector3(W, 1, H)
	fc.shape = bs; fc.position = Vector3(W / 2, -0.5, H / 2)
	fb.add_child(fc); add_child(fb)
	# indoors: a vaulted ceiling over everything (outdoors the sky shows over the treeline)
	if not outdoor:
		var cp = PlaneMesh.new(); cp.size = Vector2(T, T)
		for ty in range(-1, int(ceil(H / T)) + 1):
			for tx in range(-1, int(ceil(W / T)) + 1):
				if not _tile_near_floor(tx, ty, T, 1): continue
				var cap = MeshInstance3D.new()
				Props.fade(cap, 80.0 * Props.vis_scale())
				cap.mesh = cp
				cap.position = Vector3(tx * T + T / 2, wh - 0.05, ty * T + T / 2)
				cap.material_override = wmat
				cap.rotation.x = PI
				cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(cap)

## Wall edge of floor cell (x,y) toward non-floor neighbour d: [corner a, corner b, inward normal].
func _edge(x: int, y: int, d: Vector2i) -> Array:
	if d == Vector2i(1, 0): return [Vector2(x + 1, y + 1), Vector2(x + 1, y), Vector3(-1, 0, 0)]
	elif d == Vector2i(-1, 0): return [Vector2(x, y), Vector2(x, y + 1), Vector3(1, 0, 0)]
	elif d == Vector2i(0, 1): return [Vector2(x, y + 1), Vector2(x + 1, y + 1), Vector3(0, 0, -1)]
	return [Vector2(x + 1, y), Vector2(x, y), Vector3(0, 0, 1)]

## Does the T-sized ground tile (tx,ty) come within `margin` cells of a walkable cell?
func _tile_near_floor(tx: int, ty: int, T: float, margin: int) -> bool:
	var cs = DungeonGen.CELL
	var x0 = int(floor(tx * T / cs)) - margin; var x1 = int(ceil((tx + 1) * T / cs)) + margin
	var y0 = int(floor(ty * T / cs)) - margin; var y1 = int(ceil((ty + 1) * T / cs)) + margin
	for y in range(maxi(y0, 0), mini(y1, gen.h)):
		for x in range(maxi(x0, 0), mini(x1, gen.w)):
			if gen.is_floor(x, y): return true
	return false

func _hash2(p: Vector2) -> float:
	return fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0)

func _vert(p: Vector2, jitter: bool) -> Vector2:
	if not jitter: return p
	return p + Vector2(_hash2(p) - 0.5, _hash2(p + Vector2(7, 3)) - 0.5) * 0.7

func _build_astar() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, gen.w, gen.h)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in gen.h:
		for x in gen.w:
			if not gen.is_floor(x, y): astar.set_point_solid(Vector2i(x, y), true)
			else:
				var near = false
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if not gen.is_floor(x + d.x, y + d.y): near = true
				if near: astar.set_point_weight_scale(Vector2i(x, y), 3.0)

func find_path(from: Vector3, to: Vector3) -> Array:
	var a = gen.world_to_cell(from); var b = gen.world_to_cell(to)
	if not gen.is_floor(a.x, a.y) or not gen.is_floor(b.x, b.y): return []
	var ids = astar.get_id_path(a, b)
	var out = []
	for i in range(1, ids.size()): out.append(gen.cell_to_world(ids[i]))
	return out

func path_dir() -> void:
	pass

func clamp_to_floor(p: Vector3) -> Vector3:
	var c = gen.world_to_cell(p)
	if gen.is_floor(c.x, c.y): return p
	for r in range(1, 8):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if gen.is_floor(c.x + dx, c.y + dy): return gen.cell_to_world(Vector2i(c.x + dx, c.y + dy))
	return p

# ------------------------------------------------------------------ props
func _floor_mask() -> void:
	var img = Image.create(gen.w, gen.h, false, Image.FORMAT_RGBA8)
	var pathc = {}
	var roles_done = 0
	for r in gen.rooms:
		if r.role == "start": continue
		var ids = astar.get_id_path(gen.rooms[gen.start_room].c, r.c)
		for c in ids: pathc[c] = true
		roles_done += 1
		if roles_done > 4 and r.role != "boss": continue
	for y in gen.h:
		for x in gen.w:
			var f = 1.0 if gen.is_floor(x, y) else 0.0
			var pth = 0.0
			if pathc.has(Vector2i(x, y)): pth = 1.0
			img.set_pixel(x, y, Color(f, pth, 0, 1))
	ground_mat.set_shader_parameter("mask_tex", ImageTexture.create_from_image(img))

func _near_wall_dir(x: int, y: int) -> Vector2i:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if not gen.is_floor(x + d.x, y + d.y): return d
	return Vector2i.ZERO

## A non-floor cell exactly 3 cells from the nearest floor: room for a house behind the wall line.
func _far_ring(x: int, y: int) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if gen.is_floor(x + dx, y + dy): return false
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			if gen.is_floor(x + dx, y + dy): return true
	return false

func _face_floor(x: int, y: int) -> float:
	var acc = Vector2.ZERO
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			if gen.is_floor(x + dx, y + dy): acc += Vector2(dx, dy)
	return atan2(acc.x, acc.y)

func _xf(pos: Vector3, yaw: float, s: Vector3) -> Transform3D:
	return Transform3D(Basis().rotated(Vector3.UP, yaw).scaled(s), pos)

func _build_props() -> void:
	_floor_mask()
	var cs = DungeonGen.CELL
	var pr = RandomNumberGenerator.new(); pr.seed = road.seed + 99
	var trees: Array = vis.get("trees", [])
	var tree_x := {}
	var rocks := {"rock_0": [], "rock_1": [], "rock_2": []}
	var boulders = []; var bones = []
	var clutter: Dictionary = vis.get("clutter", {})
	var cl := {}
	for k in clutter: cl[k] = []
	var deco: Array = []   # [name, xf]
	var cave = gen.layout == "cave"
	var cn = FastNoiseLite.new(); cn.seed = road.seed % 977; cn.frequency = 0.08
	var fd = _floor_dist(6)
	var tree_far := {}            # shadowless second-row trees
	var card_items: Array = []    # far forest impostors
	var outdoor: bool = vis.get("sky", false)
	var p_near = Props.qv(0.42, 0.55, 0.7); var p_mid = Props.qv(0.14, 0.26, 0.4); var p_card = Props.qv(0.3, 0.45, 0.6)
	var houses: Array = vis.get("houses", [])
	for y in range(-6, gen.h + 6):
		for x in range(-6, gen.w + 6):
			var inside = x >= 0 and y >= 0 and x < gen.w and y < gen.h
			var f = inside and gen.is_floor(x, y)
			if not f:
				var d = fd.get(Vector2i(x, y), 99)
				if d > 5: continue
				if not houses.is_empty() and d == 3 and inside and _far_ring(x, y) and pr.randf() < 0.18:
					var hn: String = houses[pr.randi() % houses.size()]
					var hp = Vector3((x + 0.5) * cs, 0, (y + 0.5) * cs)
					if not tree_x.has(hn): tree_x[hn] = []
					tree_x[hn].append(_xf(hp, _face_floor(x, y), Vector3.ONE))
				elif trees.is_empty():
					continue
				elif d <= 2 and pr.randf() < (p_near if d == 1 else p_mid):
					var nm: String = trees[pr.randi() % trees.size()]
					var s = pr.randf_range(0.9, 1.5) if d > 1 else pr.randf_range(0.85, 1.25)
					var pos = Vector3((x + pr.randf()) * cs, -0.1, (y + pr.randf()) * cs)
					if d == 1:
						# first-row trunks lean back from the walkway so boughs don't hang over the path
						var away = Vector2.ZERO
						for oy in range(-1, 2):
							for ox in range(-1, 2):
								if gen.is_floor(x + ox, y + oy): away -= Vector2(ox, oy)
						away = away.normalized()
						pos = Vector3((x + 0.5 + away.x * 0.4 + pr.randf_range(-0.15, 0.15)) * cs, -0.1, (y + 0.5 + away.y * 0.4 + pr.randf_range(-0.15, 0.15)) * cs)
					var dst = tree_x if d == 1 else tree_far
					if not dst.has(nm): dst[nm] = []
					dst[nm].append(_xf(pos, pr.randf() * TAU, Vector3(s, s * pr.randf_range(0.95, 1.3), s)))
				elif d >= 3 and outdoor and pr.randf() < p_card:
					var nm2: String = trees[pr.randi() % trees.size()]
					card_items.append([Vector3((x + pr.randf()) * cs, 0.0, (y + pr.randf()) * cs), Props.CARD_COL.get(nm2, 0), pr.randf_range(1.0, 1.5)])
			else:
				var pos3 = Vector3((x + pr.randf()) * cs, 0, (y + pr.randf()) * cs)
				var r = pr.randf()
				var wd = _near_wall_dir(x, y)
				if r < 0.03:
					var s2 = pr.randf_range(0.35, 0.8)
					rocks["rock_%d" % (pr.randi() % 3)].append(_xf(pos3, pr.randf() * TAU, Vector3(s2, s2 * pr.randf_range(0.7, 1.1), s2)))
				elif r < 0.05 and biome.props.has("bones"):
					bones.append(_xf(pos3, pr.randf() * TAU, Vector3.ONE * pr.randf_range(0.8, 1.2)))
				if wd != Vector2i.ZERO and cave and pr.randf() < 0.22:
					# boulders sit on the wall line (centre just behind it), sliding only along the wall
					var tng = Vector3(wd.y, 0, wd.x) * pr.randf_range(-1.0, 1.0)
					var bp = Vector3((x + 0.5 + wd.x * 0.62) * cs, -0.2, (y + 0.5 + wd.y * 0.62) * cs) + tng
					var bs2 = pr.randf_range(0.7, 1.5)
					boulders.append(_xf(bp, pr.randf() * TAU, Vector3(bs2, bs2 * pr.randf_range(0.7, 1.3), bs2)))
				# ground clutter, clustered by noise, never on the trodden path cells handled by the mask
				var dens = cn.get_noise_2d(x * 3.0, y * 3.0) * 0.5 + 0.5
				for k in clutter:
					var want: float = clutter[k] * dens * 2.0 * Props.qv(0.4, 0.7, 1.0)
					var n = int(want) + (1 if pr.randf() < fmod(want, 1.0) else 0)
					for i in mini(n, 4):
						var cp = Vector3((x + pr.randf()) * cs, 0, (y + pr.randf()) * cs)
						var sc = pr.randf_range(0.7, 1.4)
						cl[k].append(_xf(cp, pr.randf() * TAU, Vector3(sc, sc * pr.randf_range(0.8, 1.3), sc)))
	for nm in tree_x: Props.multi(self, nm, tree_x[nm], 30.0, 80.0 if houses.has(nm) else 66.0, true)
	for nm in tree_far: Props.multi(self, nm, tree_far[nm], 30.0, 60.0, false)
	Props.cards(self, card_items, 40.0, 140.0)
	for nm in rocks: Props.multi(self, nm, rocks[nm], 24.0, 50.0, Props.quality > 0)
	Props.multi(self, "boulder", boulders, 24.0, 70.0, true)
	for xf in boulders: _collide("boulder", xf, 0.55, 0.4)
	Props.multi(self, "bones", bones, 24.0, 36.0, false)
	for k in cl: Props.multi(self, k, cl[k], 16.0, 30.0 if k.begins_with("grass") else 34.0, false)
	_biome_decor(pr)
	# braziers in rooms (the lit places)
	var lights = 0
	for r in gen.rooms:
		if r.role == "start": continue
		var n = 2 if r.role in ["boss", "shrine", "treasure"] else 1
		for i in n:
			if lights > Props.qv(10, 16, 22): break
			lights += 1
			var c = gen.cell_to_world(gen.random_floor_in(r, 1))
			_brazier(c)
	# start light
	_brazier(gen.cell_to_world(gen.rooms[gen.start_room].c) + Vector3(-3, 0, 0))
	_wall_lights(pr)
	# black pools in the biggest clearings (visual only: shallow enough to wade)
	var pools = int(vis.get("pools", 0))
	if pools > 0:
		var wm = Props.shader_mat("res://shaders/world_water.gdshader", {})
		var placed = 0
		for r in gen.rooms:
			if placed >= pools or r.role in ["start", "boss"] or r.r < 4: continue
			placed += 1
			var wc = gen.cell_to_world(gen.random_floor_in(r, 2))
			var q = MeshInstance3D.new()
			var qm = QuadMesh.new(); qm.size = Vector2(1, 1); qm.orientation = PlaneMesh.FACE_Y
			q.mesh = qm; q.material_override = wm
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(q)
			q.position = wc + Vector3(0, 0.03, 0)
			q.rotation.y = pr.randf() * TAU
			q.scale = Vector3(pr.randf_range(6.0, 10.0), 1, pr.randf_range(5.0, 8.0))
	# shafts of light: moonlight through the canopy outdoors, cold beams from ceiling cracks indoors
	var rays = 0
	var rcol = Color.html(vis.get("ray", vis.get("moonlight", "#8fa2c8")))
	for r in gen.rooms:
		if rays >= 7 or r.role == "start" or pr.randf() > 0.6: continue
		rays += 1
		var rp = gen.cell_to_world(gen.random_floor_in(r, 1))
		if vis.get("sky", false): atmos.godray(self, rp, 16.0, 3.2, rcol, 0.1)
		else: atmos.godray(self, rp, 5.0, 1.6, rcol, 0.14)
	_weight_blocked_cells()
	# pillars / statues with collision in rooms
	if gen.layout == "rooms" or biome.props.has("statue"):
		for r in gen.rooms:
			if r.role in ["start"]: continue
			for k in 3:
				var c2 = gen.random_floor_in(r, 2)
				var wp = gen.cell_to_world(c2)
				if r.role == "boss" and wp.distance_to(gen.cell_to_world(r.c)) < 5.0: continue
				_pillar(wp)

## Chebyshev distance (in cells) from every cell within `maxd` of the walkable area to the nearest floor cell.
func _floor_dist(maxd: int) -> Dictionary:
	var out := {}
	var q: Array = []
	for y in gen.h:
		for x in gen.w:
			if gen.is_floor(x, y): out[Vector2i(x, y)] = 0; q.append(Vector2i(x, y))
	var head = 0
	while head < q.size():
		var c: Vector2i = q[head]; head += 1
		var dc: int = out[c]
		if dc >= maxd: continue
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var n = c + Vector2i(dx, dy)
				if not out.has(n): out[n] = dc + 1; q.append(n)
	return out

## Solid props block bodies on their own physics layer (PROP_LAYER) so the camera arm and
## line-of-sight rays (mask 1) pass through them; player/enemies get the bit added on spawn.
const PROP_LAYER := 16
var prop_body: StaticBody3D

func _collide(nm: String, xf: Transform3D, shrink: float = 0.8, min_h: float = 0.6) -> void:
	if prop_body == null:
		prop_body = StaticBody3D.new()
		prop_body.collision_layer = PROP_LAYER; prop_body.collision_mask = 0
		add_child(prop_body)
	Props.add_collider(prop_body, nm, xf, shrink, min_h)

## Cells whose centre a solid prop crowds get a high AStar cost, so chase paths route around props
## instead of sliding along them (the cells stay walkable).
func _weight_blocked_cells() -> void:
	if prop_body == null: return
	for cs in prop_body.get_children():
		var bs: BoxShape3D = cs.shape
		var r = maxf(bs.size.x, bs.size.z) * 0.5 + 0.5
		var c0 = gen.world_to_cell(cs.global_position - Vector3(r, 0, r)); var c1 = gen.world_to_cell(cs.global_position + Vector3(r, 0, r))
		for y in range(c0.y, c1.y + 1):
			for x in range(c0.x, c1.x + 1):
				if not gen.is_floor(x, y): continue
				var lp = cs.global_transform.affine_inverse() * (gen.cell_to_world(Vector2i(x, y)) + Vector3(0, cs.global_position.y, 0))
				if absf(lp.x) < bs.size.x * 0.5 + 0.45 and absf(lp.z) < bs.size.z * 0.5 + 0.45:
					astar.set_point_weight_scale(Vector2i(x, y), 12.0)

func _collide_with_props(a: CollisionObject3D) -> void:
	if is_instance_valid(a): a.collision_mask |= PROP_LAYER

## Props that read as solid get a collider; small litter (candles, bones, debris, rocks) stays walk-through.
const SOLID_DECOR := ["tomb", "urn", "pillar_broken", "crate", "locker", "barrel", "pipe_run", "standing_stone",
	"gravestone_0", "gravestone_1", "fence", "lamp_post", "stump", "dead_log", "flesh_sac", "tendril", "rock_1", "brazier", "pillar_concrete",
	"hay_bale", "sacks", "millstone", "sluice_gate", "mill_cog", "orchard_post"]   # v0.8 orchard / mill

## Biome set-dressing hugging the walls (solid pieces collide; they sit between the wall line and the cell centre,
## never on the cell centres the AStar corridors run through).
func _biome_decor(pr: RandomNumberGenerator) -> void:
	var cs = DungeonGen.CELL
	var opts: Array = vis.get("decor", [])
	if opts.is_empty(): return
	var by := {}
	for y in gen.h:
		for x in gen.w:
			if not gen.is_floor(x, y): continue
			var wd = _near_wall_dir(x, y)
			if wd == Vector2i.ZERO or pr.randf() > vis.get("decor_rate", 0.12): continue
			var nm: String = opts[pr.randi() % opts.size()]
			var p = Vector3((x + 0.5 + wd.x * 0.36) * cs, 0, (y + 0.5 + wd.y * 0.36) * cs)
			p += Vector3(wd.y, 0, wd.x) * pr.randf_range(-0.8, 0.8)
			var yaw = atan2(float(-wd.x), float(-wd.y)) + pr.randf_range(-0.25, 0.25)
			if not by.has(nm): by[nm] = []
			var xf = _xf(p, yaw, Vector3.ONE * pr.randf_range(0.85, 1.15))
			by[nm].append(xf)
			if nm in SOLID_DECOR: _collide(nm, xf, 0.75)
	for nm in by: Props.multi(self, nm, by[nm], 24.0, 46.0, Props.quality > 0 or nm in SOLID_DECOR)

## Sconces/lamps on straight walls (rooms layouts): emissive props everywhere, real lights on a spaced subset.
func _wall_lights(pr: RandomNumberGenerator) -> void:
	var nm: String = vis.get("wall_light", "")
	if nm == "" or gen.layout != "rooms": return
	var cs = DungeonGen.CELL
	var placed: Array = []
	var lit = 0
	var max_lit = Props.qv(10, 18, 26)
	var xfs: Array = []
	var lc = Color.html(vis.get("wall_light_col", biome.light))
	for y in gen.h:
		for x in gen.w:
			if not gen.is_floor(x, y): continue
			var wd = _near_wall_dir(x, y)
			if wd == Vector2i.ZERO or pr.randf() > 0.2: continue
			var p = Vector3((x + 0.5 + wd.x * 0.5) * cs, 0, (y + 0.5 + wd.y * 0.5) * cs)
			var ok = true
			for q in placed:
				if q.distance_to(p) < 8.0: ok = false; break
			if not ok: continue
			placed.append(p)
			var fwd = Vector3(-wd.x, 0, -wd.y)
			xfs.append(_xf(p, atan2(fwd.x, fwd.z), Vector3.ONE))
			# every other sconce carries a real light (fewer on low quality); the rest only glow
			if lit < max_lit:
				lit += 1
				var l = OmniLight3D.new()
				l.light_color = lc; l.light_energy = 1.5; l.omni_range = 8.0; l.omni_attenuation = 1.6
				add_child(l)
				l.position = p + fwd * 0.6 + Vector3(0, 2.6, 0)
				Props.light_fade(l, 50.0)
				if nm == "torch": flicker.append([l, l.light_energy, pr.randf() * 10.0])
	Props.multi(self, nm, xfs, 14.0, 70.0, false)

func _brazier(pos: Vector3) -> void:
	var n = Node3D.new()
	add_child(n)
	n.global_position = pos
	var lc = Color.html(biome.light)
	var nm: String = vis.get("light_prop", "brazier")
	var bmi = Props.add(n, nm, Vector3.ZERO, randf() * TAU)
	_collide(nm, Transform3D(bmi.basis, pos), 0.6)
	if nm == "brazier":
		var fl = Props.add(n, "flame", Vector3(0, 1.08, 0), randf() * TAU, 0.6, false)
		flames.append(fl)
	var l = OmniLight3D.new()
	l.light_color = lc; l.light_energy = 1.9; l.omni_range = 12.0; l.position.y = 1.5; l.omni_attenuation = 1.4
	Props.light_fade(l, 56.0)
	n.add_child(l)
	flicker.append([l, l.light_energy, randf() * 10.0])

func _pillar(pos: Vector3) -> void:
	var sb = StaticBody3D.new()
	sb.collision_layer = 1
	add_child(sb)
	sb.global_position = pos
	var cs = CollisionShape3D.new()
	var sh = CylinderShape3D.new(); sh.radius = 0.7; sh.height = 5.0
	cs.shape = sh; cs.position.y = 2.5
	sb.add_child(cs)
	if biome.props.has("statue") and rng.randf() < 0.6:
		# statues never move: the rig is baked once into one mesh (one surface per material, not 25+ part draws)
		var smi = MeshInstance3D.new()
		smi.mesh = _statue_mesh()
		sb.add_child(smi)
		smi.rotation.y = rng.randf() * TAU
		Props.fade(smi, 70.0 * Props.vis_scale())
		Props.add(sb, "plinth", Vector3.ZERO, 0.0)
	else:
		var nm: String = vis.get("pillar", "pillar")
		Props.add(sb, nm, Vector3.ZERO, float(hash(pos)) * 0.001)

static var _statue_cache: ArrayMesh

static func _statue_mesh() -> ArrayMesh:
	if _statue_cache: return _statue_cache
	var rg = Models.build({"rig": "humanoid", "scale": 1.15, "skin": "#8a8a86", "cloth": "#77777a", "stone": true, "eyes": "#222222"})
	var groups := {}
	var order: Array = []
	var stack: Array = [[rg, rg.transform]]
	while not stack.is_empty():
		var it = stack.pop_back()
		var nd: Node = it[0]; var xf: Transform3D = it[1]
		if nd is MeshInstance3D and nd.visible and nd.mesh:
			for i in nd.mesh.get_surface_count():
				var m: Material = nd.material_override
				if m == null: m = nd.get_surface_override_material(i)
				if m == null: m = nd.mesh.surface_get_material(i)
				if not groups.has(m):
					var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
					groups[m] = st; order.append(m)
				groups[m].append_from(nd.mesh, i, xf)
		for c in nd.get_children():
			if c is Node3D: stack.append([c, xf * c.transform])
	# through ImporterMesh so the baked statue gets LODs like the imported props do
	var im = ImporterMesh.new()
	for m in order:
		groups[m].index()
		# v1.0: since v0.95 a character is one skinned mesh; its bone/weight and custom channels made add_surface
		# reject the arrays ("Invalid array format for surface") and crypt statues came out empty. A statue is static.
		var arr: Array = groups[m].commit_to_arrays()
		for ai in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arr[ai] = null
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m)
	im.generate_lods(25.0, 60.0, [])
	rg.free()
	_statue_cache = im.get_mesh()
	return _statue_cache

func _process(dt: float) -> void:
	var t = Time.get_ticks_msec() * 0.001
	for f in flicker:
		var l: OmniLight3D = f[0]
		if is_instance_valid(l):
			l.light_energy = f[1] * (0.86 + 0.09 * sin(t * 9.0 + f[2]) + 0.05 * sin(t * 23.0 + f[2] * 3.0))
	for i in flames.size():
		var fl: Node3D = flames[i]
		fl.scale = Vector3(0.6 + 0.04 * sin(t * 11.0 + i), 0.55 + 0.12 * sin(t * 7.3 + i * 1.7), 0.6 + 0.04 * cos(t * 9.0 + i))

# ------------------------------------------------------------------ population
func spawn_creature(cid: String, pos: Vector3, lvl: int, team: String = "enemy") -> Enemy:
	var e = Enemy.new()
	add_child(e)
	e.setup(cid, lvl, team, clamp_to_floor(pos))
	_collide_with_props(e)
	return e

func _pick_creature(pool: Dictionary) -> String:
	var total = 0.0
	for k in pool: total += pool[k]
	var r = rng.randf() * total
	for k in pool:
		r -= pool[k]
		if r <= 0.0: return k
	return pool.keys()[0]

func _pack_size(cid: String) -> int:
	var d = Data.creatures[cid]
	if "elite" in d.tags: return 1
	var hp = d.hp
	if hp < 30: return rng.randi_range(4, 7)
	if hp < 80: return rng.randi_range(2, 5)
	if hp < 160: return rng.randi_range(1, 3)
	return 1

func _spawn_pack(room: Dictionary, count_mult: float = 1.0) -> void:
	var pool = biome.creatures.duplicate()
	if "anomalous" in road.mods:
		for k in ["weeping_statue", "averted_face", "doppel", "unlit"]: pool[k] = pool.get(k, 0) + 6
	var cid = _pick_creature(pool)
	var n = maxi(1, int(round(_pack_size(cid) * count_mult * Endless.pack_mult(road))))   # v0.95 Every Pew Full
	if "blood_moon" in road.mods: n = int(ceil(n * 1.4))
	var center = gen.cell_to_world(gen.random_floor_in(room, 2))
	for i in n:
		var e = spawn_creature(cid, center + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5)), area_lvl + rng.randi_range(-1, 1))
		e.home = center
		if cid == "mimic": pass
		var ec = (0.07 + tier * 0.012) * _elite_mult()
		if "elite" not in e.tags and rng.randf() < ec:
			var mods = Data.mods.elite.keys()
			var picks = [mods[rng.randi() % mods.size()]]
			if tier >= 4 and rng.randf() < 0.5:
				var m2 = mods[rng.randi() % mods.size()]
				if m2 not in picks: picks.append(m2)
			e.make_elite(picks)

## v0.8 Harvest Moon doubles elites (read from the road before the Woods node exists).
func _elite_mult() -> float:
	var m := 1.0
	for rm in road.mods: m *= float(Data.mods.road.get(rm, {}).get("elite", 1.0))
	return m * Endless.elite_mult(road)   # v0.95 Crowns for the Wicked

func _populate() -> void:
	var rooms = gen.rooms
	var unres = []
	for sid in Data.survivors:
		if not Game.has_survivor(sid): unres.append(sid)
	for r in rooms:
		var c = gen.cell_to_world(r.c)
		match r.role:
			"fight": _spawn_pack(r); if rng.randf() < 0.6: _spawn_pack(r)
			"ambush": _spawn_pack(r, 1.0 + 0.1 * mini(tier, 5)); _spawn_pack(r, 0.6 + 0.08 * mini(tier, 5))
			"elite":
				_spawn_pack(r)
				var cid = _pick_creature(biome.creatures)
				var e = spawn_creature(cid, c, area_lvl + 1)
				e.make_elite([Data.mods.elite.keys()[rng.randi() % Data.mods.elite.size()]])
			"treasure":
				var nch = 1 + (Data.mods.road.bountiful.chests if "bountiful" in road.mods else 0)
				for i in nch:
					var cpos = gen.cell_to_world(gen.random_floor_in(r, 2))
					if biome.creatures.has("mimic") and rng.randf() < 0.35:
						var m = spawn_creature("mimic", cpos, area_lvl)
						m.home = cpos
					else:
						Interactable.new().setup("chest", cpos, {})
				_spawn_pack(r, 0.7)
			"shrine":
				var ids = Data.mods.shrine.keys()
				Interactable.new().setup("shrine", c, {"id": ids[rng.randi() % ids.size()]})
				_spawn_pack(r, 0.8)
			"lore":
				Interactable.new().setup("note", gen.cell_to_world(gen.random_floor_in(r, 2)), {"id": _pick_note()})
				_spawn_pack(r, 0.6)
			"captive":
				var pick = ""
				for sid in unres:
					if Data.survivors[sid].get("biome", "") == biome.lore or Data.survivors[sid].get("biome", "") == road.biome: pick = sid
				if pick == "" and not unres.is_empty() and rng.randf() < 0.6: pick = unres[0]
				if pick != "":
					Interactable.new().setup("cage", c, {"sid": pick})
					_spawn_pack(r, 1.3); _spawn_pack(r, 1.0)
				else:
					_spawn_pack(r)
			"boss":
				boss_room_center = c
				var bid = biome.bosses[rng.randi() % biome.bosses.size()]
				boss = Boss.new()
				add_child(boss)
				boss.setup_boss(bid, area_lvl + 2, c)
				_collide_with_props(boss)
				for k in 3: _spawn_notes_decor(c, k)
			"start":
				exit_node = Interactable.new().setup("exit", c + Vector3(0, 0, -2), {})
	# stray notes
	for i in 2:
		var rr = rooms[rng.randi() % rooms.size()]
		if rr.role not in ["boss", "start"]:
			Interactable.new().setup("note", gen.cell_to_world(gen.random_floor_in(rr, 2)), {"id": _pick_note()})
	Quests.populate(self)   # v0.7: quest items, marked places, quest letters, bounty elites
	Wayside.populate(self)   # v1.0.2 depth: wayside encounters, relic shard drops, carried consequences

## The boss arena is staged: a broken ring of pillars/stones with candle clusters, laid out once (k == 0).
func _spawn_notes_decor(c: Vector3, k: int) -> void:
	if k != 0: return
	var ring_prop: String = vis.get("boss_ring", "pillar_broken")
	var n = 10
	for i in n:
		var a = TAU * i / n + 0.2
		var p = c + Vector3(cos(a), 0, sin(a)) * 10.5
		var cc = gen.world_to_cell(p)
		if not gen.is_floor(cc.x, cc.y) or _near_wall_dir(cc.x, cc.y) != Vector2i.ZERO: continue
		if i % 2 == 0:
			var rmi = Props.add(self, ring_prop, p, a + PI / 2, 0.75)
			_collide(ring_prop, rmi.transform, 0.7)
		else: Props.add(self, "candles", p, a, 1.3, false)

func _pick_note() -> String:
	var cand = []
	for id in Data.codex_order:
		var e = Data.codex[id]
		if e.kind == "note" and (e.biome == biome.lore or e.biome == "any" or e.biome == road.biome) and not (id in Game.profile.codex):
			cand.append(id)
	if cand.is_empty():
		for id in Data.codex_order:
			if Data.codex[id].kind == "artifact" and not (id in Game.profile.codex): cand.append(id)
	if cand.is_empty(): return "g_milestone"
	return cand[rng.randi() % cand.size()]

# ------------------------------------------------------------------ frame loop
func _physics_process(dt: float) -> void:
	if finished or not is_instance_valid(player): return
	elapsed += dt
	var run = Game.run
	if run.is_empty(): return
	run.elapsed = elapsed
	run.dread = minf(120.0, run.dread + dt * 0.16 * float(run.get("dread_rate", 1.0)))
	_sleep_and_triggers()
	Endless.tick(self)   # v0.95: creatures seen for the book, blows taken in the boss fight
	_reveal()
	_dread_effects(dt)
	_extract_tick(dt)
	if player.alive == false and dead_t >= 0.0:
		dead_t += dt
		if dead_t > 2.5: _finish(false)
	var f = clampf(run.dread / 100.0, 0.0, 1.0)
	if env: env.fog_density = base_fog * (1.0 + f * 0.9) * (1.0 + (1.0 if boss and boss.phases[maxi(boss.phase_idx, 0)].get("fog", false) else 0.0))

func _sleep_and_triggers() -> void:
	if Engine.get_physics_frames() % 20 != 0: return
	var pp = player.global_position
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and not (e is Boss):
			e.asleep = e.alive and e.global_position.distance_to(pp) > 60.0
	if boss and not boss.active and boss.alive and boss.global_position.distance_to(pp) < 17.0:
		boss.activate()

func _reveal() -> void:
	if Engine.get_physics_frames() % 10 != 0: return
	var c = gen.world_to_cell(player.global_position)
	for dy in range(-8, 9):
		for dx in range(-8, 9):
			if dx * dx + dy * dy <= 64:
				var x = c.x + dx; var y = c.y + dy
				if x >= 0 and y >= 0 and x < gen.w and y < gen.h: explored[gen.idx(x, y)] = 1

func _dread_effects(dt: float) -> void:
	var run = Game.run
	if run.dread >= 100.0 and not hunter_spawned and not run.boss_dead:
		hunter_spawned = true
		var pos = clamp_to_floor(player.global_position + Vector3(-sin(player.yaw), 0, -cos(player.yaw)) * -18.0)
		var h = spawn_creature("tallyman", pos, area_lvl + 3)
		h.aware = true; h.target = player
		h.tags.append("boss_like")
		Game.msg("THE TALLYMAN IS COUNTING YOU.", Color(1, 0.4, 0.2))
		Sfx.play("bell")
		run.hunter = true
	elif run.dread >= 70.0 and not run.get("warned", false):
		run.warned = true
		Game.msg("Dread rises. Something is walking the road toward you.", Color(0.9, 0.6, 0.4))

func _extract_tick(dt: float) -> void:
	if extract_t < 0.0: return
	var near_enemy = false
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and e.alive and e.aware and e.global_position.distance_to(player.global_position) < 9.0 and not (e is Boss and not e.active): near_enemy = true
	var node = exit_node if not (boss and not boss.alive and player.global_position.distance_to(boss_room_center) < 40.0) else exit_node
	if near_enemy or player.global_position.distance_to(_extract_origin) > 4.0:
		extract_t = -1.0
		Game.msg("Extraction interrupted.", Color(1, 0.6, 0.4))
		return
	extract_t += dt
	if extract_t >= 3.5: _finish(true)

var _extract_origin = Vector3.ZERO

# ------------------------------------------------------------------ interaction
func nearest_interactable() -> Interactable:
	var best: Interactable = null
	var bd = 1e9
	for n in get_tree().get_nodes_in_group("interactables"):
		var it: Interactable = n
		if it.prompt == "": continue
		var d = Vector2(it.global_position.x - player.global_position.x, it.global_position.z - player.global_position.z).length()
		if d < it.radius and d < bd: bd = d; best = it
	return best

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("interact") and not Game.paused_ui and is_instance_valid(player) and player.alive:
		var it = nearest_interactable()
		if it: it.use(player)

func on_interact(it: Interactable, p: Player) -> void:
	match it.kind:
		"chest":
			it.mark_used()
			Sfx.play("door")
			var n = rng.randi_range(1, 3) + (1 if "bountiful" in road.mods else 0)
			for i in n: _drop_item(it.global_position, area_lvl + 1, rng.randf() < 0.3)
			Loot.drop(it.global_position, "silver", int((8 + area_lvl * 3) * rng.randf_range(0.8, 1.6)))
			_drop_mat(it.global_position, 2)
		"note":
			it.mark_used()
			var e = Data.codex[it.data.id]
			Game.unlock_codex(it.data.id)
			Game.run.notes += 1
			_show_text(e.title, e.text)
		"shrine":
			_shrine(it)
		"cage":
			it.mark_used()
			var sid = it.data.sid
			Game.rescue(sid)
			Game.run.rescued = sid
			var sv = Data.survivors[sid]
			_show_text(sv.name + " — " + sv.role, "\"" + sv.lines[0] + "\"\n\n" + sv.desc + "\n\nThey will be waiting at the refuge.")
		"quest_item", "quest_mark":   # v0.7
			Quests.on_interact(it, self)
		"breaker":
			it.mark_used()
			if boss: boss.restore_light()
		"sluice":   # v0.8 Drowned Mill
			if woods: woods.use_sluice(it)
		"exit", "altar_exit":
			if extract_t < 0.0:
				extract_t = 0.0
				_extract_origin = p.global_position
				Game.msg("Hold still. The road is opening...", Color(1, 0.85, 0.5))
				Sfx.play("bell", -6)

func _show_text(t: String, body: String) -> void:
	var m = get_tree().get_first_node_in_group("main")
	if m: m.show_text(t, body)

func _shrine(it: Interactable) -> void:
	var sd = Data.mods.shrine[it.data.id]
	var m = get_tree().get_first_node_in_group("main")
	if m == null: return
	m.confirm(sd.name, sd.desc + "\n\nAccept the bargain?", func():
		it.mark_used()
		_apply_shrine(it.data.id, it.global_position))

func _apply_shrine(id: String, pos: Vector3) -> void:
	var run = Game.run
	match id:
		"blood": player.hp = maxf(1.0, player.hp - player.max_hp * 0.25); run.dmg_bonus *= 1.3; player.recalc()
		"greed": run.edmg *= 1.25; run.loot_bonus += 0.5
		"dread": run.dread = minf(110.0, run.dread + 30.0); for i in 3: _drop_item(pos, area_lvl + 2, true)
		"mending": player.hp = player.max_hp; player.spirit = player.max_spirit; player.flask_charges = player.flask_max; player.spirit_charges = player.spirit_max
		"haste": run.espeed += 0.1; player.stats.push(["move", "inc", 15.0]); player.buffs.append({"id": "haste_shrine", "t": 9999.0, "dur": 9999.0, "mods": [["move", "inc", 15.0]], "flags": [], "color": Color.WHITE}); player.recalc()
		"anomaly":
			for i in 3: spawn_creature(["weeping_statue", "doppel", "unlit"][rng.randi() % 3], pos + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8)), area_lvl).aware = true
			for i in 2: _drop_item(pos, area_lvl + 2, true)
			_drop_mat(pos, 3, "residue")
	Fx.ring(pos, 5.0, Color(1, 0.8, 0.4), 0.6)
	Sfx.play("holy")

# ------------------------------------------------------------------ loot
func _drop_mat(pos: Vector3, n: int, forced: String = "") -> void:
	var opts = {"pines": ["timber", "timber", "iron"], "crypt": ["cloth", "salt", "iron"], "flesh": ["ichor", "ichor", "salt"], "site": ["iron", "iron", "residue"], "barrow": ["salt", "iron", "timber"], "parish": ["timber", "cloth", "iron", "residue"]}.get(road.biome, biome.get("mats", ["timber", "iron", "salt"]))
	var id = forced if forced != "" else opts[rng.randi() % opts.size()]
	Loot.drop(pos, "mat", [id, n + rng.randi() % 2])

func _drop_item(pos: Vector3, ilvl: int, good: bool = false) -> void:
	var run = Game.run
	var mf = player.stats.i("mf") + run.loot_bonus * 100.0
	var rar = Items.roll_rarity(rng, 0.0, mf)
	if good and rar in ["normal", "magic"]: rar = "rare"
	Loot.drop(pos, "item", Items.generate(ilvl, rng, rar, mf))

func on_enemy_killed(e: Enemy) -> void:
	var run = Game.run
	if run.is_empty(): return
	run.kills += 1
	Quests.on_kill(e)   # v0.7 kill quests / bounty elites
	if woods: woods.on_enemy_killed(e)   # v0.8 Echoes
	Kindred.on_enemy_killed(e, self)   # v0.9 bond XP, kill streaks, Pryce's samples
	Endless.on_kill(e)   # v0.95 slain tallies for the book
	run.dread = minf(120.0, run.dread + 0.25)
	var elite = "elite" in e.tags
	Game.grant_xp(e.xp_value * (1.0 + 0.04 * (e.level - player.level)) * 1.0)
	var pos = e.global_position
	var bonus = 1.0 + run.loot_bonus + player.stats.i("mf") / 100.0
	var lw = e.def.get("lootw", 1.0)
	if lw <= 0.0: return
	if rng.randf() < 0.45 * minf(lw, 2.0): Loot.drop(pos, "silver", int((2 + e.level * 1.1) * rng.randf_range(0.6, 1.5) * (3 if elite else 1) * (1.0 + (Data.mods.road.hollow.silver if "hollow" in road.mods else 0.0))))
	if rng.randf() < 0.14 * lw: _drop_mat(pos, 1)
	if rng.randf() < (0.09 * lw * bonus + (0.7 if elite else 0.0)): _drop_item(pos, e.level + (2 if elite else 0), elite)
	if rng.randf() < 0.025 * bonus * (3 if elite else 1): Loot.drop(pos, "item", Items.random_verse(rng))
	if rng.randf() < 0.012 * bonus * (3 if elite else 1):
		var t = Items.random_tome(rng, Game.ch().known)
		if not t.is_empty(): Loot.drop(pos, "item", t)
	if rng.randf() < 0.07: Loot.drop(pos, "orb", 1)
	if e.cid == "tallyman":
		run.dread = 30.0; hunter_spawned = false
		for i in 3: _drop_item(pos, e.level + 3, true)
		Game.msg("The Tallyman falls. The count resets — for now.", Color(1, 0.8, 0.5))

func on_boss_killed(b: Boss) -> void:
	var run = Game.run
	run.boss_dead = true
	var pos = b.global_position
	Game.profile.bosses[b.bid] = Game.profile.bosses.get(b.bid, 0) + 1
	Game.unlock_codex(b.bdef.lore)
	var seal = b.bdef.get("seal", "")
	if seal != "" and not (seal in Game.profile.seals):
		Game.profile.seals.append(seal)
		Game.msg("A Seal is taken: " + seal.replace("seal_", "").capitalize(), Color(1, 0.85, 0.4))
	Game.grant_xp(b.xp_value)
	for i in 3: _drop_item(pos + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), b.level + 3, true)
	var drops = b.bdef.drops
	if rng.randf() < 0.75:
		var u = Items.random_unique(b.level, rng, drops)
		if not u.is_empty(): Loot.drop(pos, "item", u)
	if rng.randf() < 0.3:
		var ks = Data.items.set_pieces.keys()
		Loot.drop(pos, "item", Items.make_set_piece(ks[rng.randi() % ks.size()], rng))
	Loot.drop(pos, "silver", 40 + b.level * 12)
	_drop_mat(pos, 4); _drop_mat(pos, 3)
	var apos = clamp_to_floor(pos + Vector3(0, 0, 4))
	if apos.distance_to(boss_room_center) > 9.0: apos = clamp_to_floor(boss_room_center.lerp(pos, 0.5))
	var ex = Interactable.new().setup("altar_exit", apos, {})
	if b.bid == "tally_keeper":
		Game.profile.cycle += 1
		Game.profile.ended = true
		Game.msg("The road is open. It leads to the lodge. A new candle burns.", Color(1, 0.85, 0.5))
	Game.msg("%s is defeated." % b.bdef.name, Color(1, 0.9, 0.6))
	Endless.on_boss_killed(b, self)   # v0.95: book, no-hit feat, Ascension at a new cycle, feats

# ------------------------------------------------------------------ end of run
func on_player_death() -> void:
	dead_t = 0.0
	Game.msg("YOU DIED", Color(1, 0.2, 0.2))

func _finish(ok: bool) -> void:
	if finished: return
	finished = true
	Sfx.stop_drone()
	Quests.on_run_finish(ok, Game.run)   # v0.7: carried quest items, bounties, bounty week
	if woods: woods.on_finish(ok)   # v0.8: Short Night bonus, pilgrim reward
	Kindred.on_finish(ok)   # v0.9: Marta's ledger, shaken companions, bond XP (before the take is booked)
	var en_info: Dictionary = Endless.on_finish(ok, self)   # v0.95: extraction tallies, Tallied Road score
	var summary = Game.end_run_success() if ok else Game.end_run_death()
	summary["ok"] = ok
	summary.merge(en_info)
	summary["feats"] = Endless.earned_log.duplicate()
	if done_cb.is_valid(): done_cb.call(summary)

## v0.9 Pryce's field notes: the whole road is drawn on the map.
func reveal_all() -> void:
	for y in gen.h:
		for x in gen.w:
			if gen.is_floor(x, y):
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var xx = x + dx; var yy = y + dy
						if xx >= 0 and yy >= 0 and xx < gen.w and yy < gen.h: explored[gen.idx(xx, yy)] = 1

func minimap_image() -> Image:
	var img = Image.create(gen.w, gen.h, false, Image.FORMAT_RGBA8)
	for y in gen.h:
		for x in gen.w:
			if explored[gen.idx(x, y)] == 1 and gen.is_floor(x, y): img.set_pixel(x, y, Color(0.45, 0.45, 0.5, 0.9))
			elif explored[gen.idx(x, y)] == 1: img.set_pixel(x, y, Color(0.1, 0.1, 0.12, 0.7))
			else: img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img

func boss_fog(on: bool) -> void:
	pass
func boss_dark(on: bool) -> void:
	player.lantern_dim = 0.5 if on else 1.0
	env.ambient_light_energy = amb_e * (0.2 if on else 1.0)
func boss_moon(on: bool) -> void:
	env.ambient_light_color = Color(0.5, 0.3, 0.4) if on else amb_c
	env.ambient_light_energy = amb_e * (1.8 if on else 1.0)
func spawn_breaker(pos: Vector3, b: Boss) -> Interactable:
	return Interactable.new().setup("breaker", pos, {})

# ------------------------------------------------------------------ v0.8 water visuals (woodsart)
## The flood's visual level: the rules set water_y and call this; the sheet tweens there over dur seconds.
func set_water_level(y: float, dur: float = 2.0) -> void:
	if woods_vis: woods_vis.set_level(y, dur)

## Height of the water surface at a point (flat sheet: the current visual level; 0 where there is no flood).
func water_surface_at(_p: Vector3) -> float:
	return woods_vis.surface_at(_p) if woods_vis else water_y

