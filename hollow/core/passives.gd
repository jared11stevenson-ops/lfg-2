class_name Passives
extends RefCounted
## Procedurally lays out the interconnected passive tree from data/passives.json.
## 14 sectors (7 class sectors, 7 hybrid bridge sectors) in 6 rings plus a core of 4 keystones.

static var nodes := {}        # id -> {id,pos,type,name,mods,desc,sector,ring,links:[],keystone:id}
static var built := false
static var start_of := {}     # class id -> node id

const NOTABLE_SLOTS := [[2, 2], [3, 5], [4, 2], [5, 7]]

static func build() -> void:
	if built: return
	built = true
	var P: Dictionary = Data.passives
	var sizes: Array = P.ring_sizes
	var nsec: int = P.sectors.size()
	var next_id = 0
	var grid = {}   # "s,r,j" -> id
	for s in nsec:
		var sec: Dictionary = P.sectors[s]
		var base_a = float(s) / nsec * TAU - PI / 2.0
		var wid = TAU / nsec * 0.9
		for r in range(1, sizes.size() + 1):
			var n: int = sizes[r - 1]
			for j in n:
				var a = base_a + wid * ((j + 0.5) / n - 0.5)
				var rad = 160.0 + r * 125.0 + (10.0 if j % 2 == 1 else 0.0)
				var nd = {"id": next_id, "pos": Vector2(cos(a), sin(a)) * rad, "type": "minor", "sector": s, "ring": r, "links": [], "color": sec.color}
				var mid = (n - 1) / 2
				var assigned = false
				if r == sizes.size() and j == mid:
					var k: Dictionary = sec.keystone
					nd.type = "keystone"; nd.name = k.name; nd.mods = k.mods; nd.desc = k.desc; nd.kid = k.id
					assigned = true
				if not assigned:
					for ni in NOTABLE_SLOTS.size():
						var slot: Array = NOTABLE_SLOTS[ni]
						if slot[0] == r and (slot[1] % n) == j:
							var nt: Dictionary = sec.notables[ni]
							nd.type = "notable"; nd.name = nt.name; nd.mods = nt.mods
							nd.desc = "\n".join(nt.mods.map(func(m): return Items.mod_text(m)))
							assigned = true
				if not assigned:
					var mm: Array = sec.minors[(r + j) % sec.minors.size()]
					nd.mods = [mm]
					nd.name = Items.mod_text(mm)
					nd.desc = nd.name
				grid["%d,%d,%d" % [s, r, j]] = next_id
				nodes[next_id] = nd
				next_id += 1
	# ring chain links + radial links
	for s in nsec:
		for r in range(1, sizes.size() + 1):
			var n: int = sizes[r - 1]
			for j in n:
				var id: int = grid["%d,%d,%d" % [s, r, j]]
				if j + 1 < n:
					_link(id, grid["%d,%d,%d" % [s, r, j + 1]])
				elif r % 2 == 1:
					var s2 = (s + 1) % nsec
					_link(id, grid["%d,%d,%d" % [s2, r, 0]])
				if r > 1:
					var pn: int = sizes[r - 2]
					var pj = clampi(roundi((j + 0.5) / n * pn - 0.5), 0, pn - 1)
					_link(id, grid["%d,%d,%d" % [s, r - 1, pj]])
					if r % 2 == 0 and j % 2 == 0:
						var pj2 = clampi(pj + 1, 0, pn - 1)
						_link(id, grid["%d,%d,%d" % [s, r - 1, pj2]])
	# cores
	for c in Data.passives.core.size():
		var cd: Dictionary = Data.passives.core[c]
		var a = float(c) / Data.passives.core.size() * TAU + 0.4
		var nd = {"id": next_id, "pos": Vector2(cos(a), sin(a)) * 95.0, "type": "core", "sector": -1, "ring": 0, "links": [], "name": cd.name, "mods": cd.mods, "desc": cd.desc, "color": "#e8d8a0", "kid": cd.id}
		nodes[next_id] = nd
		for s in nsec:
			if s % Data.passives.core.size() == c:
				_link(next_id, grid["%d,1,1" % s])
		next_id += 1
	# class starts
	for cid in Data.class_order:
		var cl: Dictionary = Data.classes[cid]
		var sid: int = grid["%d,1,1" % cl.start_node]
		nodes[sid].type = "start"
		nodes[sid].name = cl.name
		nodes[sid].class_id = cid
		# QA r3: frail callings (low Might = low base life) get a bigger start-node life bonus, so the first
		# road's boss doesn't two-shot a level-1 Prophet (151 life before, 196 now)
		var life_bonus = 20.0 + maxf(0.0, 18.0 - float(cl.stats.might)) * 2.5
		nodes[sid].mods = [["life", "add", life_bonus]]
		nodes[sid].desc = "Starting position of %s.\n+%d life" % [cl.name, int(life_bonus)]
		start_of[cid] = sid

static func _link(a: int, b: int) -> void:
	if a == b: return
	if not (b in nodes[a].links): nodes[a].links.append(b)
	if not (a in nodes[b].links): nodes[b].links.append(a)

static func can_allocate(alloc: Array, id: int) -> bool:
	if id in alloc: return false
	for l in nodes[id].links:
		if l in alloc: return true
	return false

## Can this allocated node be removed without disconnecting any allocated node from the start?
static func can_refund(alloc: Array, id: int, class_id: String) -> bool:
	if not (id in alloc): return false
	if nodes[id].type == "start": return false
	var start: int = start_of[class_id]
	var seen = {start: true}
	var q = [start]
	while not q.is_empty():
		var c: int = q.pop_back()
		for l in nodes[c].links:
			if l != id and (l in alloc) and not seen.has(l):
				seen[l] = true
				q.append(l)
	return seen.size() == alloc.size() - 1

static func mods_for(alloc: Array) -> Array:
	var out = []
	for id in alloc:
		if nodes.has(id):
			out.append_array(nodes[id].mods)
	return out
