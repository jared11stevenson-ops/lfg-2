class_name HuntSim
extends RefCounted
## Turn-based tile field. Walk a bug next to a wild one and Link with it; a link is a rhythm lane whose
## score fills that bug's meter. The meter mostly survives between turns, so a hard bug can take several tries.
const W := 9; const H := 7; const TURNS := 10; const LINK_FULL := 100.0
var height := PackedInt32Array(); var block := PackedInt32Array(); var units: Array = []; var turn := 1; var phase := "player"; var rng := RandomNumberGenerator.new(); var caught: Array = []; var log_: Array = []
var cover := PackedInt32Array(); var baits := 0; var bait := Vector2i(-1, -1)   # tall grass hides; bait calls

func setup(region: Dictionary, team: Array, sd: int, first := false, luck := 0.0) -> void:
	rng.seed = sd; height.resize(W * H); block.resize(W * H); cover.resize(W * H); baits = 0 if first else 2; var a := rng.randf_range(0, TAU)
	while true:
		for y in H: for x in W:
			var h := sin(x * .8 + a) + cos(y * .9 + a * 1.7) + rng.randf_range(-.5, .5); height[y * W + x] = clampi(int(round((h + 1.2) * .55)), 0, 2); block[y * W + x] = 1 if rng.randf() < .12 and x > 1 and x < W - 1 else 0
		if _connected(): break
	if not first:   # clumps of tall grass, never on the starting column
		for k in 5:
			var c := Vector2i(rng.randi_range(1, W - 2), rng.randi_range(0, H - 1))
			for o in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var g: Vector2i = c + o; if inside(g) and g.x > 0 and not block[g.y * W + g.x] and (o == Vector2i.ZERO or rng.randf() < .6): cover[g.y * W + g.x] = 1
	var spots := [Vector2i(0, 3), Vector2i(0, 1), Vector2i(0, 5)]; for s in spots: block[s.y * W + s.x] = 0
	for i in mini(3, team.size()): units.append(_unit(team[i], 0, spots[i]))
	var keys: Array = []; for k in region.wild: for n in region.wild[k]: keys.append(k)
	var n := 3 if first else rng.randi_range(3, 4)
	for i in n:
		var sp: String = ["formaul", "goliarch", "manthrax"][i] if first else keys[rng.randi() % keys.size()]; var lv: int = 1 if first else rng.randi_range(region.levels[0], region.levels[1]); var b := {"species": sp, "level": lv, "gear": {}}; if rng.randf() < luck: b.morph = Data.MORPHS.keys()[rng.randi() % Data.MORPHS.size()]
		var p := Vector2i(0, 0); for tries in 200: p = Vector2i(rng.randi_range(3 if first else 4, W - 1), rng.randi_range(0, H - 1)); if vacant(p): break
		var u := _unit(b, 1, p); u.mood = "calm" if first else ["skittish", "bold", "bold", "calm"][rng.randi() % 4]; units.append(u)

func _unit(b: Dictionary, side: int, p: Vector2i) -> Dictionary:
	var s := Data.stats(b); return {"id": units.size(), "bug": b, "side": side, "pos": p, "hp": s.hp, "max": s.hp, "mov": 3 + (1 if s.swift >= 11 else 0), "atk": s.might * (1.6 + (s.dmg - 1.0)), "guard": s.guard, "link": 0.0, "moved": false, "done": false, "out": false, "mood": "calm", "best": 0.0}
func _connected() -> bool:
	var st := Vector2i(0, 3); if block[st.y * W]: return false
	var q := [st]; var seen := {st: 1}
	while q.size(): var c: Vector2i = q.pop_back(); for n in _nb(c): if not seen.has(n) and not block[n.y * W + n.x] and absi(ht(n) - ht(c)) < 2: seen[n] = 1; q.append(n)
	return seen.size() >= W * H - Array(block).count(1)
func _nb(c: Vector2i) -> Array: return [Vector2i(c.x + 1, c.y), Vector2i(c.x - 1, c.y), Vector2i(c.x, c.y + 1), Vector2i(c.x, c.y - 1)].filter(func(n): return inside(n))
func inside(p: Vector2i) -> bool: return p.x >= 0 and p.y >= 0 and p.x < W and p.y < H
func ht(p: Vector2i) -> int: return height[p.y * W + p.x]
func at(p: Vector2i) -> Dictionary:
	for u in units: if u.pos == p and not u.out: return u
	return {}
func vacant(p: Vector2i) -> bool: return inside(p) and not block[p.y * W + p.x] and at(p).is_empty()
## tile -> previous tile for everything reachable this move
func reach(u: Dictionary, extra := 0) -> Dictionary:
	var from := {u.pos: u.pos}; var front := [u.pos]
	for s in u.mov + extra:
		var nx := []; for c in front: for n in _nb(c): if not from.has(n) and vacant(n) and absi(ht(n) - ht(c)) < 2: from[n] = c; nx.append(n)
		front = nx
	return from
func path(u: Dictionary, to: Vector2i) -> Array:
	var f := reach(u); var o := []; var c := to; if not f.has(to): return o
	while c != u.pos: o.push_front(c); c = f[c]
	return o
func hidden(u: Dictionary) -> bool: return cover[u.pos.y * W + u.pos.x] == 1
func can_bait(u: Dictionary, c: Vector2i) -> bool: return baits > 0 and bait.x < 0 and vacant(c) and dist(u.pos, c) <= 4
func throw_bait(u: Dictionary, c: Vector2i) -> bool:   # costs no action; it works on the wild turn that follows
	if not can_bait(u, c): return false
	baits -= 1; bait = c; return true
func dist(a: Vector2i, b: Vector2i) -> int: return absi(a.x - b.x) + absi(a.y - b.y)
func adjacent(u: Dictionary) -> Array: return units.filter(func(o): return o.side != u.side and not o.out and dist(o.pos, u.pos) == 1)
func move(u: Dictionary, to: Vector2i) -> bool:
	if u.moved or u.done or not reach(u).has(to): return false
	u.pos = to; u.moved = true; return true
func undo(u: Dictionary, back: Vector2i) -> bool:   # a step can be taken back until the bug acts
	if not u.moved or u.done or not (vacant(back) or back == u.pos): return false
	u.pos = back; u.moved = false; return true
func strike(u: Dictionary, o: Dictionary) -> Dictionary:
	var hi := 1.0 + .15 * (ht(u.pos) - ht(o.pos)); var d: float = u.atk * hi * (22.0 / (12.0 + o.guard)) * rng.randf_range(.9, 1.1); o.hp -= d; u.done = true; var r := {"dmg": int(round(d)), "out": false}
	if o.hp <= 0: o.hp = 0; o.out = true; r.out = true   # wild: scared off. yours: too hurt to go on, but safe
	elif o.side == 1: o.mood = "bold"
	return r
## how much a flawless lane would add. Weakened and calm bugs listen better.
func link_power(u: Dictionary, o: Dictionary) -> float:
	var lv := clampf(1.0 - (o.bug.level - u.bug.level) * .05, .45, 1.25); return 62.0 * lv * (1.0 + .75 * (1.0 - o.hp / o.max)) * (1.15 if o.mood == "calm" else 1.0) * (1.2 if u.bug.species == o.bug.species else 1.0) * (1.2 if hidden(u) else 1.0)
func link(u: Dictionary, o: Dictionary, score: float) -> bool:   # score 0..1 from the lane
	u.done = true; o.link = minf(LINK_FULL, o.link + link_power(u, o) * score); o.best = maxf(o.best, score); o.attempts = o.get("attempts", 0) + 1
	if o.link >= LINK_FULL - .01: o.out = true; o.grade = 2 if o.best > .93 else (1 if o.best > .75 else 0); caught.append(o); return true
	return false
func team_done() -> bool: return units.all(func(u): return u.side == 1 or u.out or u.done)
func over() -> bool: return turn > TURNS or not units.any(func(u): return u.side == 1 and not u.out) or not units.any(func(u): return u.side == 0 and not u.out)
## wild turn: returns [{u, path, target, res}] for the view to play back
func wild_turn() -> Array:
	var acts := []
	for u in units:
		if u.side == 0 or u.out: continue
		var foes := units.filter(func(o): return o.side == 0 and not o.out); if foes.is_empty(): break
		var seen := foes.filter(func(o): return not hidden(o)); if seen.size(): foes = seen
		foes.sort_custom(func(a, b): return dist(a.pos, u.pos) < dist(b.pos, u.pos)); var t: Dictionary = foes[0]; var r := reach(u, -1 if u.mood == "calm" else 0); var best: Vector2i = u.pos; var act := {"u": u, "path": [], "target": {}, "res": {}}; u.link = maxf(0, u.link - 5.0)
		if u.mood == "calm" and rng.randf() < .5: r = {u.pos: u.pos}
		var lured: bool = bait.x >= 0 and dist(u.pos, bait) <= 6 and not u.get("fed", false); if lured: r = reach(u)
		for c in r:
			var d := dist(c, t.pos); var bd := dist(best, t.pos)
			if lured:
				if dist(c, bait) < dist(best, bait): best = c
				continue
			if seen.is_empty() and u.mood != "calm": continue   # nothing in sight: it stays put and listens
			if u.mood == "bold" and d >= 1 and d < bd: best = c
			elif u.mood == "skittish" and d > bd: best = c
			elif u.mood == "calm" and rng.randf() < .2: best = c
		act.path = path(u, best); u.pos = best
		if lured and dist(u.pos, bait) <= 1: u.fed = true; u.mood = "calm"; act.ate = true
		elif u.mood == "bold" and not lured and seen.size() and dist(u.pos, t.pos) == 1: act.target = t; act.res = strike(u, t)
		u.done = false; acts.append(act)
	bait = Vector2i(-1, -1); turn += 1; for u in units: u.done = false; u.moved = false
	return acts
