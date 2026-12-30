class_name Hollow extends Forest
## The inside of a hollow tree: up to three round chambers joined by short throats, cut out of solid wood. Stands in for the forest while the hero is inside.
const WALL := 3.4
var rooms: Array = []; var links: Array = []; var open := 0; var plugs: Array = []; var glow := Color("ffb060")
func carve(biome: Dictionary, sd: int, radii: Array) -> void:
	b = biome.duplicate(); rng.seed = sd; density = 0.0; mask = Image.create(260, 260, false, Image.FORMAT_RGB8); b.c0 = Color(b.c0).darkened(0.35).to_html(false); b.c1 = Color(b.path).darkened(0.3).to_html(false); b.path = Color(b.path).darkened(0.1).to_html(false); glow = Color("ff7a30") if b.ember else Color(b.get("mote", "d8d890")).lerp(Color("ffb060"), 0.5)
	var c := Vector3.ZERO; var a := -PI / 2 + rng.randf_range(-0.5, 0.5)
	for i in radii.size():
		var r: float = radii[i]
		if i > 0: var o := c; c += Vector3(cos(a), 0, sin(a)) * (radii[i - 1] + r + 6.0); links.append([o, c]); a = -PI / 2 + rng.randf_range(-0.9, 0.9)
		rooms.append({"c": c, "r": r})
	for m in rooms: _dab(m.c, m.r * 0.75, 0)
	for l in links: for i in 9: _dab(l[0].lerp(l[1], i / 8.0), 3.0, 0)
	_ground(); _atmos(); _walls(); open = 0
	for i in links.size(): # living roots hold each throat shut until the chamber before it is quiet
		var l: Array = links[i]; var d: Vector3 = (l[1] - l[0]).normalized(); var p: Vector3 = l[0] + d * (rooms[i].r + 2.2); var g := Node3D.new(); add_child(g)
		for k in 3: var n := Models.inst("roots"); g.add_child(n); n.position = p + d.cross(Vector3.UP) * (k - 1) * 1.9; n.rotation.y = rng.randf() * TAU; n.scale = Vector3(1.5, 2.6, 1.5)
		plugs.append(g)
	for m in rooms:
		_glow(m.c + Vector3(0, 5, 0), m.r * 1.7, 2.2)
		for i in 5:
			var an := i * TAU / 5 + rng.randf(); var p: Vector3 = m.c + Vector3(cos(an), 0, sin(an)) * (m.r - 0.9)
			if range(links.size()).any(func(l): return Vector2(p.x, p.z).distance_to(_on(l, Vector2(p.x, p.z))) < 4.6): continue # keep the doorways clear
			prop(["lantern", "rock1", "stump", "bone", "roots"][i], p, rng.randf() * TAU, 0.6 if i else 0.0); if i == 0: _glow(p + Vector3.UP * 0.7, 6.0, 1.6)
func _glow(p: Vector3, r: float, e: float) -> void: var l := OmniLight3D.new(); l.light_color = glow; l.light_energy = e; l.omni_range = r; l.position = p; add_child(l)
func _atmos() -> void:
	super(); air.weather = "clear"; air.wetness = 0.0; for c in air.get_children(): if c is MeshInstance3D and c != air.rtq and not c in air.mirrors: c.queue_free() # no sunbeams, mist or rain in here
	var fg := Color("14100f").lerp(glow, 0.07); env.background_color = Color("050406"); air.base.merge({"sun_e": air.base.sun_e * 0.38, "sun": (air.base.sun as Color).lerp(glow, 0.45), "amb": air.base.amb * 0.9, "fog": fg, "near": 14.0, "far": 42.0, "cloud": 0.0, "wet": 0.0}, true); air.m = air.base.duplicate(); air.shafts.clear(); air._apply()
func gap(x: float, z: float, all := false) -> float: ## metres outside the open space; negative inside
	var m := INF; var p := Vector2(x, z)
	for i in rooms.size(): if all or i <= open: m = minf(m, p.distance_to(Vector2(rooms[i].c.x, rooms[i].c.z)) - rooms[i].r)
	for i in links.size(): if all or i < open: m = minf(m, p.distance_to(_on(i, p)) - 3.2)
	return m
func room_at(p: Vector3) -> int: ## the chamber a point is in, or nearest to
	var bi := 0; for i in rooms.size(): if p.distance_to(rooms[i].c) - rooms[i].r < p.distance_to(rooms[bi].c) - rooms[bi].r: bi = i
	return bi
func _on(i: int, p: Vector2) -> Vector2: return Geometry2D.get_closest_point_to_segment(p, Vector2(links[i][0].x, links[i][0].z), Vector2(links[i][1].x, links[i][1].z))
func high(_x: float, _z: float) -> float: return 0.0
func push(x: float, z: float, r: float, _climbs := false) -> Vector2:
	var p := super(x, z, r); var bd := INF; var bc := Vector2.ZERO; var br := 1.0
	for i in rooms.size(): if i <= open: var c := Vector2(rooms[i].c.x, rooms[i].c.z); var d: float = p.distance_to(c) - rooms[i].r; if d < bd: bd = d; bc = c; br = rooms[i].r
	for i in links.size(): if i < open: var c := _on(i, p); var d := p.distance_to(c) - 3.2; if d < bd: bd = d; bc = c; br = 3.2
	return p if bd <= -r else bc + (p - bc).normalized() * maxf(0.1, br - r)
func unplug() -> void: ## the way on opens
	if open >= links.size(): return
	var g: Node3D = plugs[open]; open += 1; var t := g.create_tween(); t.tween_property(g, "position:y", -5.0, 0.9).set_ease(Tween.EASE_IN); t.tween_callback(g.queue_free)
func _walls() -> void: # a height field that climbs steeply out of the floor, ribbed like the inside of a trunk
	var lo := Vector2(INF, INF); var hi := -lo; var S := 0.62
	for m in rooms: lo = lo.min(Vector2(m.c.x - m.r, m.c.z - m.r)); hi = hi.max(Vector2(m.c.x + m.r, m.c.z + m.r))
	lo -= Vector2(13, 11); hi += Vector2(13, 15); var nx := int((hi.x - lo.x) / S) + 1; var nz := int((hi.y - lo.y) / S) + 1; var H := PackedFloat32Array(); H.resize(nx * nz); var fn := FastNoiseLite.new(); fn.seed = rng.randi(); fn.frequency = 0.11; var f2 := FastNoiseLite.new(); f2.frequency = 0.2
	for j in nz: for i in nx: var x := lo.x + i * S; var z := lo.y + j * S; var g := gap(x, z, true) + f2.get_noise_2d(x, z) * 0.7; H[j * nx + i] = -0.4 + smoothstep(-0.05, 0.75, g) * (WALL + 0.4 + fn.get_noise_2d(x, z) * 0.9) + smoothstep(0.7, 5.0, g) * 1.3
	var V := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var U := PackedVector2Array(); var I := PackedInt32Array(); var ca := Color(b.get("path", "4a3a2a")).lerp(Color("4a3626"), 0.6)
	for j in nz: for i in nx:
		var h := H[j * nx + i]; var hx := H[j * nx + mini(i + 1, nx - 1)] - H[j * nx + maxi(i - 1, 0)]; var hz := H[mini(j + 1, nz - 1) * nx + i] - H[maxi(j - 1, 0) * nx + i]; V.append(Vector3(lo.x + i * S, h, lo.y + j * S)); N.append(Vector3(-hx, 2 * S, -hz).normalized()); C.append(Color(ca * lerpf(0.34, 0.6, smoothstep(0.0, WALL * 0.7, h)) * lerpf(1.0, 0.16, smoothstep(WALL * 0.8, WALL + 0.7, h)), 1.0)); U.append(Vector2(9, 0))
	for j in nz - 1: for i in nx - 1:
		var q := j * nx + i; if maxf(maxf(H[q], H[q + 1]), maxf(H[q + nx], H[q + nx + 1])) > -0.1: I.append_array(PackedInt32Array([q, q + 1, q + nx, q + 1, q + nx + 1, q + nx]))
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_NORMAL] = N; A[Mesh.ARRAY_COLOR] = C; A[Mesh.ARRAY_TEX_UV2] = U; A[Mesh.ARRAY_INDEX] = I; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); var mi := MeshInstance3D.new(); mi.mesh = am; mi.material_override = Models.surface({"occlude": 1.0, "stump": 0.25}); add_child(mi)
