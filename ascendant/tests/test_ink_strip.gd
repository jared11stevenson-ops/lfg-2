extends "res://tests/test_case.gd"
## Ink.strip and Ink.dome were optimised (colours cached per creature, constants hoisted): they must still produce what the straightforward versions produced.

## The straightforward version, kept here as the reference.
func _ref_strip(b: Ink.Batch, spine: PackedVector2Array, widths: PackedFloat32Array, base: Color, rot: float, belly: Color, pat: Callable, rows: int) -> void:
	var n := spine.size()
	var grid: Array = []
	for i in n:
		var dir: Vector2
		if i == 0: dir = spine[1] - spine[0]
		elif i == n - 1: dir = spine[n - 1] - spine[n - 2]
		else: dir = spine[i + 1] - spine[i - 1]
		dir = dir.normalized()
		var lat := Vector2(-dir.y, dir.x)
		var row: Array = []
		for r in rows:
			var u := -1.0 + 2.0 * float(r) / (rows - 1)
			var p := spine[i] + lat * (u * widths[i])
			var nz := sqrt(maxf(0.0, 1.0 - u * u))
			var nl := lat * u
			var col := base
			if belly.a > 0.0: col = base.lerp(belly, smoothstep(0.55, 1.0, absf(u)) * 0.85)
			if pat.is_valid(): col = pat.call(float(i) / (n - 1), u, col)
			row.append(b.vert(p, Ink.shade(col, Vector3(nl.x, nl.y, nz), rot)))
		grid.append(row)
	for i in n - 1:
		for r in rows - 1:
			b.quad(grid[i][r], grid[i + 1][r], grid[i + 1][r + 1], grid[i][r + 1])

func _spine(n: int, bend: float) -> Array:
	var sp := PackedVector2Array(); var ws := PackedFloat32Array()
	for i in n:
		var t := float(i) / (n - 1)
		sp.append(Vector2(40.0 * (0.5 - t), sin(t * 5.0 + bend) * 6.0)); ws.append(3.0 + 7.0 * sin(t * PI))
	return [sp, ws]

func _same(a: Ink.Batch, b: Ink.Batch) -> bool:
	if a.pts.size() != b.pts.size() or a.idx != b.idx or a.cols.size() != b.cols.size(): return false
	for i in a.pts.size():
		if a.pts[i].distance_to(b.pts[i]) > 1e-4: return false
	for i in a.cols.size():
		var x := a.cols[i]; var y := b.cols[i]
		if absf(x.r - y.r) > 1e-4 or absf(x.g - y.g) > 1e-4 or absf(x.b - y.b) > 1e-4 or absf(x.a - y.a) > 1e-4: return false
	return true

func test_optimised_strip_matches_the_reference() -> void:
	Quality.set_tier(0); Ink.lod = false
	var pat := func(t: float, u: float, col: Color) -> Color:
		return col.lerp(Color(0.1, 0.1, 0.2), 0.5) if sin(t * 20.0) > 0.3 else col
	var base := Color(0.55, 0.38, 0.3); var belly := Color(0.85, 0.75, 0.6)
	for cfg in [[18, 5, 0.0, true, true], [52, 5, 0.7, true, true], [22, 3, 1.9, false, false], [9, 4, -2.4, true, false], [52, 5, 3.0, false, true]]:
		var sw: Array = _spine(int(cfg[0]), float(cfg[2]))
		var rows: int = cfg[1]; var rot: float = float(cfg[2])
		var bl: Color = belly if cfg[3] else Color(0, 0, 0, 0)
		var pf: Callable = pat if cfg[4] else Callable()
		var ref := Ink.Batch.new(); _ref_strip(ref, sw[0], sw[1], base, rot, bl, pf, rows)
		var fast := Ink.Batch.new(); Ink.strip(fast, sw[0], sw[1], base, rot, bl, pf, rows)
		check(_same(ref, fast), "no cache: n=%d rows=%d rot=%.1f matches" % [cfg[0], rows, rot])
		var cache := {}
		var c1 := Ink.Batch.new(); Ink.strip(c1, sw[0], sw[1], base, rot, bl, pf, rows, cache, 7)
		var c2 := Ink.Batch.new(); Ink.strip(c2, sw[0], sw[1], base, rot + 0.9, bl, pf, rows, cache, 7)     # second call: cache hit, different heading
		var ref2 := Ink.Batch.new(); _ref_strip(ref2, sw[0], sw[1], base, rot + 0.9, bl, pf, rows)
		check(_same(ref, c1) and cache.size() == 1, "first cached call matches and fills the cache")
		check(_same(ref2, c2), "a cache hit at another heading still matches the reference")

func test_cache_keys_keep_strips_of_different_size_apart() -> void:
	Ink.lod = false; Quality.set_tier(0)
	var cache := {}
	var a: Array = _spine(18, 0.0); var b: Array = _spine(22, 0.0)
	var base := Color(0.4, 0.5, 0.3)
	var x := Ink.Batch.new(); Ink.strip(x, a[0], a[1], base, 0.3, Color(0, 0, 0, 0), Callable(), 5, cache, 1)
	var y := Ink.Batch.new(); Ink.strip(y, b[0], b[1], base, 0.3, Color(0, 0, 0, 0), Callable(), 5, cache, 1)
	check(cache.size() == 2 and x.pts.size() == 18 * 5 and y.pts.size() == 22 * 5, "a different spine length or row count gets its own cache entry")
	Quality.set_tier(2); Ink.lod = true
	var z := Ink.Batch.new(); Ink.strip(z, a[0], a[1], base, 0.3, Color(0, 0, 0, 0), Callable(), 5, cache, 1)
	check(z.pts.size() == 18 * 3 and cache.size() == 3, "the detail cap changes the row count, so it uses another entry")
	Ink.lod = false; Quality.set_tier(0)

## The straightforward dome, kept as the reference.
func _ref_dome(b: Ink.Batch, c: Vector2, rx: float, ry: float, axis: float, base: Color, rot: float, seg: int, pat: Callable) -> void:
	var ca := cos(axis); var sa := sin(axis)
	var rings := 3
	var center := b.vert(c, Ink.shade(base, Vector3(0, 0, 1), rot))
	var prev: Array = []
	for r in range(1, rings + 1):
		var u := float(r) / rings
		var cur: Array = []
		for i in seg:
			var th := TAU * i / seg
			var lx := cos(th); var ly := sin(th)
			var p := Vector2(lx * rx * u, ly * ry * u)
			var wp := c + Vector2(p.x * ca - p.y * sa, p.x * sa + p.y * ca)
			var nz := sqrt(maxf(0.0, 1.0 - u * u))
			var nl := Vector3(lx * u, ly * u, nz)
			var nw := Vector3(nl.x * ca - nl.y * sa, nl.x * sa + nl.y * ca, nl.z)
			var col := base
			if pat.is_valid():
				col = pat.call(wp - c, base)
			cur.append(b.vert(wp, Ink.shade(col, nw, rot)))
		if r == 1:
			for i in seg:
				b.tri(center, cur[i], cur[(i + 1) % seg])
		else:
			for i in seg:
				var j := (i + 1) % seg
				b.quad(prev[i], cur[i], cur[j], prev[j])
		prev = cur

func test_optimised_dome_matches_the_reference() -> void:
	Quality.set_tier(0); Ink.lod = false
	var pat := func(p: Vector2, col: Color) -> Color:
		return col.lerp(Color(0.9, 0.7, 0.2), 0.5) if sin(p.x * 0.45) > 0.3 else col
	var base := Color(0.5, 0.35, 0.28, 0.9)
	for cfg in [[Vector2(3, -2), 10.0, 7.0, 0.0, 0.0, 20, false], [Vector2.ZERO, 14.0, 9.0, 0.6, 1.3, 24, false], [Vector2(-5, 8), 6.0, 11.0, -1.2, -2.6, 10, true], [Vector2(1, 1), 9.0, 9.0, 2.2, 0.0, 22, true]]:
		var ref := Ink.Batch.new(); _ref_dome(ref, cfg[0], cfg[1], cfg[2], cfg[3], base, cfg[4], cfg[5], pat if cfg[6] else Callable())
		var fast := Ink.Batch.new(); Ink.dome(fast, cfg[0], cfg[1], cfg[2], cfg[3], base, cfg[4], cfg[5], pat if cfg[6] else Callable())
		check(ref.pts.size() == fast.pts.size() and ref.idx == fast.idx, "dome seg=%d rot=%.1f pattern=%s: same vertices and triangles" % [cfg[5], cfg[4], str(cfg[6])])
		check(_same(ref, fast), "dome seg=%d rot=%.1f pattern=%s: same positions and colours" % [cfg[5], cfg[4], str(cfg[6])])
	# drawn after other geometry, the indices must still point at this dome's own vertices
	var pre := Ink.Batch.new(); pre.vert(Vector2.ZERO, Color.WHITE); pre.vert(Vector2.ONE, Color.WHITE)
	var d := Ink.Batch.new(); d.vert(Vector2.ZERO, Color.WHITE); d.vert(Vector2.ONE, Color.WHITE)
	_ref_dome(pre, Vector2(2, 2), 8.0, 5.0, 0.4, base, 0.8, 16, Callable())
	Ink.dome(d, Vector2(2, 2), 8.0, 5.0, 0.4, base, 0.8, 16, Callable())
	check(pre.idx == d.idx and _same(pre, d), "a dome appended to a non-empty batch keeps correct indices")
