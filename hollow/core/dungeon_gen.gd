class_name DungeonGen
extends RefCounted
## Procedural layouts. Produces a grid (1 = floor) and a list of rooms with roles.
## Layouts: "rooms" (rectangular chambers + corridors) and "cave" (cellular automata + carved clearings).

const CELL := 3.0

var w = 54
var h := 54
var grid := PackedByteArray()
var rooms: Array = []     # {c: Vector2i (center cell), r: int (radius in cells), role: String, rect: Rect2i, id: int}
var start_room := 0
var boss_room := 0
var rng := RandomNumberGenerator.new()
var layout := "rooms"
var dist_from_start := {}

func idx(x: int, y: int) -> int:
	return y * w + x

func is_floor(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h and grid[idx(x, y)] == 1

func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * CELL, 0.0, (c.y + 0.5) * CELL)

func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))

func generate(biome: Dictionary, seed_: int, n_rooms: int = 13) -> void:
	rng.seed = seed_
	layout = biome.layout
	w = biome.size[0]; h = biome.size[1]
	grid.resize(w * h)
	grid.fill(0)
	rooms.clear()
	if layout == "rooms":
		_gen_rooms(n_rooms)
	else:
		_gen_cave(n_rooms)
	_assign_roles(n_rooms)

# ------------------------------------------------------------------ rooms layout
func _carve_rect(r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if x > 0 and y > 0 and x < w - 1 and y < h - 1:
				grid[idx(x, y)] = 1

func _gen_rooms(n: int) -> void:
	var tries = 0
	while rooms.size() < n and tries < 600:
		tries += 1
		var rw = rng.randi_range(7, 13)
		var rh = rng.randi_range(7, 13)
		var rx = rng.randi_range(2, w - rw - 3)
		var ry = rng.randi_range(2, h - rh - 3)
		var rect = Rect2i(rx, ry, rw, rh)
		var ok = true
		for o in rooms:
			if rect.grow(3).intersects(o.rect): ok = false; break
		if not ok: continue
		rooms.append({"rect": rect, "c": Vector2i(rx + rw / 2, ry + rh / 2), "r": mini(rw, rh) / 2, "role": "fight", "id": rooms.size()})
		_carve_rect(rect)
	# connect: minimum spanning-ish chain by nearest neighbour + a few extra loops
	var connected = [0]
	var remaining = range(1, rooms.size())
	while not remaining.is_empty():
		var best_a = 0; var best_b = 0; var bd = 1e9
		for a in connected:
			for b in remaining:
				var d: float = Vector2(rooms[a].c).distance_to(Vector2(rooms[b].c))
				if d < bd: bd = d; best_a = a; best_b = b
		_corridor(rooms[best_a].c, rooms[best_b].c)
		connected.append(best_b)
		remaining.erase(best_b)
	for i in 3:
		var a2 = rng.randi() % rooms.size()
		var b2 = rng.randi() % rooms.size()
		if a2 != b2: _corridor(rooms[a2].c, rooms[b2].c)

func _corridor(a: Vector2i, b: Vector2i) -> void:
	var x = a.x; var y = a.y
	var horiz_first = rng.randf() < 0.5
	var width = 2
	var steps = 0
	while (x != b.x or y != b.y) and steps < 400:
		steps += 1
		if horiz_first and x != b.x: x += signi(b.x - x)
		elif y != b.y: y += signi(b.y - y)
		elif x != b.x: x += signi(b.x - x)
		for dx in width:
			for dy in width:
				var cx = x + dx; var cy = y + dy
				if cx > 0 and cy > 0 and cx < w - 1 and cy < h - 1: grid[idx(cx, cy)] = 1
		if rng.randf() < 0.08: horiz_first = not horiz_first

# ------------------------------------------------------------------ cave layout
func _gen_cave(n: int) -> void:
	# poisson-ish clearings
	var pts: Array[Vector2i] = []
	var tries = 0
	while pts.size() < n and tries < 1000:
		tries += 1
		var p = Vector2i(rng.randi_range(8, w - 9), rng.randi_range(8, h - 9))
		var ok = true
		for q in pts:
			if Vector2(p).distance_to(Vector2(q)) < 13.0: ok = false; break
		if ok: pts.append(p)
	# noise fill
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			grid[idx(x, y)] = 1 if rng.randf() < 0.52 else 0
	for it in 4:
		var ng = grid.duplicate()
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				var n8 = 0
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if (dx != 0 or dy != 0) and is_floor(x + dx, y + dy): n8 += 1
				ng[idx(x, y)] = 1 if (n8 >= 5 or (n8 >= 4 and grid[idx(x, y)] == 1)) else 0
		grid = ng
	# carve clearings
	for p in pts:
		var rad = rng.randi_range(4, 6)
		for y in range(p.y - rad, p.y + rad + 1):
			for x in range(p.x - rad, p.x + rad + 1):
				if Vector2(x, y).distance_to(Vector2(p)) <= rad and x > 0 and y > 0 and x < w - 1 and y < h - 1:
					grid[idx(x, y)] = 1
		rooms.append({"c": p, "r": rad, "rect": Rect2i(p.x - rad, p.y - rad, rad * 2, rad * 2), "role": "fight", "id": rooms.size()})
	# connect with wandering tunnels (guarantee connectivity)
	var connected = [0]
	var remaining = range(1, rooms.size())
	while not remaining.is_empty():
		var ba = 0; var bb = 0; var bd = 1e9
		for a in connected:
			for b in remaining:
				var d: float = Vector2(rooms[a].c).distance_to(Vector2(rooms[b].c))
				if d < bd: bd = d; ba = a; bb = b
		_tunnel(rooms[ba].c, rooms[bb].c)
		connected.append(bb)
		remaining.erase(bb)
	for i in 2:
		var a2 = rng.randi() % rooms.size(); var b2 = rng.randi() % rooms.size()
		if a2 != b2: _tunnel(rooms[a2].c, rooms[b2].c)
	# remove isolated pockets: keep only region connected to room 0
	var reach = _flood(rooms[0].c)
	for i in grid.size():
		if grid[i] == 1 and not reach.has(i): grid[i] = 0

func _tunnel(a: Vector2i, b: Vector2i) -> void:
	var p = Vector2(a)
	var steps = 0
	while p.distance_to(Vector2(b)) > 1.5 and steps < 500:
		steps += 1
		var dir = (Vector2(b) - p).normalized()
		dir = (dir + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))).normalized()
		p += dir
		var rad = 1
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				var cx = int(p.x) + dx; var cy = int(p.y) + dy
				if cx > 0 and cy > 0 and cx < w - 1 and cy < h - 1: grid[idx(cx, cy)] = 1

func _flood(from: Vector2i) -> Dictionary:
	var seen = {}
	var q = [from]
	seen[idx(from.x, from.y)] = true
	var dist = {idx(from.x, from.y): 0}
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if is_floor(n.x, n.y) and not seen.has(idx(n.x, n.y)):
				seen[idx(n.x, n.y)] = true
				dist[idx(n.x, n.y)] = dist[idx(c.x, c.y)] + 1
				q.append(n)
	dist_from_start = dist
	return seen

# ------------------------------------------------------------------ roles
func _assign_roles(n: int) -> void:
	_flood(rooms[0].c)
	# start = room with smallest id by default; choose boss as farthest room by path distance
	var far = 0; var fd = -1
	for r in rooms:
		var d: int = dist_from_start.get(idx(r.c.x, r.c.y), 0)
		if d > fd: fd = d; far = r.id
	start_room = 0
	boss_room = far
	if boss_room == start_room and rooms.size() > 1: boss_room = rooms.size() - 1
	if layout == "rooms":
		# boss room enlarged
		var br: Dictionary = rooms[boss_room]
		var c: Vector2i = br.c
		var rect = Rect2i(c.x - 7, c.y - 7, 15, 15)
		_carve_rect(rect)
		br.rect = rect; br.r = 7
	else:
		var bc: Dictionary = rooms[boss_room]
		var c2: Vector2i = bc.c
		for y in range(c2.y - 8, c2.y + 9):
			for x in range(c2.x - 8, c2.x + 9):
				if Vector2(x, y).distance_to(Vector2(c2)) <= 8.0 and x > 0 and y > 0 and x < w - 1 and y < h - 1:
					grid[idx(x, y)] = 1
		bc.r = 8
	rooms[start_room].role = "start"
	rooms[boss_room].role = "boss"
	_flood(rooms[0].c)
	var pool = ["treasure", "shrine", "lore", "elite", "ambush", "fight", "fight", "fight", "fight", "treasure", "lore", "shrine", "fight", "fight"]
	var others = []
	for r in rooms:
		if r.role == "fight": others.append(r)
	# shuffle
	for i in range(others.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var t = others[i]; others[i] = others[j]; others[j] = t
	for i in others.size():
		others[i].role = pool[i % pool.size()]
	# reserve one room for a captive survivor (decided by dungeon)
	if others.size() > 2:
		others[others.size() - 1].role = "captive"

func random_floor_in(room: Dictionary, margin: int = 1) -> Vector2i:
	for k in 30:
		var c: Vector2i = room.c + Vector2i(rng.randi_range(-room.r + margin, room.r - margin), rng.randi_range(-room.r + margin, room.r - margin))
		if is_floor(c.x, c.y): return c
	return room.c

func path_dist(c: Vector2i) -> int:
	return dist_from_start.get(idx(c.x, c.y), 9999)
