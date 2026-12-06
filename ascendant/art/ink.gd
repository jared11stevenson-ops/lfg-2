class_name Ink
extends RefCounted
## "Illuminated Bestiary" drawing kit: painterly dome/strip meshes with hue-shifted lighting
## and hand-inked outlines. All creature, plant and structure art is built from these primitives.

const LIGHT := Vector3(-0.42, -0.62, 0.66)  # from upper-left, above
static var L: Vector3 = LIGHT.normalized()
## True only while a creature is being drawn (CreatureNode._draw): the quality tier's detail caps apply to creature art, not to rocks, plants or structures, whose fills and outlines must keep matching.
static var lod := false

## Hue-shifted painterly shading: shadows go cool/violet, lights go warm.
static func shade(base: Color, n: Vector3, rot: float = 0.0, amb: float = 0.0) -> Color:
	if rot != 0.0:
		var c := cos(rot); var s := sin(rot)
		n = Vector3(n.x * c - n.y * s, n.x * s + n.y * c, n.z)
	var d := clampf(n.dot(L), 0.0, 1.0)
	d = smoothstep(0.0, 0.95, d)
	var shadow := base.darkened(0.42).lerp(Color(0.16, 0.12, 0.34), 0.22)
	var lit := base.lightened(0.22).lerp(Color(1.0, 0.92, 0.62), 0.14)
	var c2 := shadow.lerp(lit, clampf(d + amb, 0.0, 1.0))
	# rim darkening toward silhouette gives a rounded, inked feel
	var rim := pow(1.0 - clampf(n.z, 0.0, 1.0), 2.5)
	c2 = c2.lerp(shadow.darkened(0.2), rim * 0.55)
	c2.a = base.a
	return c2

## The three colours shade() blends for one base colour: shadow, lit, and the darker shadow used for the rim. Computed once per base colour instead of once per vertex.
static func shade_parts(base: Color) -> Array:
	var shadow := base.darkened(0.42).lerp(Color(0.16, 0.12, 0.34), 0.22)
	var lit := base.lightened(0.22).lerp(Color(1.0, 0.92, 0.62), 0.14)
	return [shadow, lit, shadow.darkened(0.2)]

static func ink_color(base: Color) -> Color:
	var c := base.darkened(0.62)
	c = c.lerp(Color(0.09, 0.07, 0.15), 0.45)
	c.a = base.a
	return c

class Batch:
	extends RefCounted
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	func vert(p: Vector2, c: Color) -> int:
		pts.append(p); cols.append(c)
		return pts.size() - 1
	func tri(a: int, b: int, c: int) -> void:
		idx.append(a); idx.append(b); idx.append(c)
	func quad(a: int, b: int, c: int, d: int) -> void:
		tri(a, b, c); tri(a, c, d)
	func flush(item: RID) -> void:
		if idx.size() > 0:
			RenderingServer.canvas_item_add_triangle_array(item, idx, pts, cols)
		pts.clear(); cols.clear(); idx.clear()

## Radial dome (ellipse) with volumetric shading. axis = angle of the local x-axis.
## Without a pattern the three shading colours are worked out once for the whole dome; with a pattern each vertex has its own base colour and goes through shade().
static func dome(b: Batch, c: Vector2, rx: float, ry: float, axis: float, base: Color, rot: float, seg: int = 20, pat: Callable = Callable()) -> void:
	var ca := cos(axis); var sa := sin(axis)
	var rings := 3
	if lod:
		seg = maxi(6, int(seg * Quality.seg_scale())); rings = Quality.rings()
	var plain := not pat.is_valid()
	var parts: Array = shade_parts(base) if plain else []
	var shadow: Color; var lit: Color; var rim_c: Color
	if plain:
		shadow = parts[0]; lit = parts[1]; rim_c = parts[2]
	var cr := 1.0; var sr := 0.0
	if rot != 0.0: cr = cos(rot); sr = sin(rot)
	var lx_ := L.x; var ly_ := L.y; var lz_ := L.z
	var cs := PackedFloat32Array(); var sn := PackedFloat32Array()
	for i in seg:
		var th := TAU * i / seg
		cs.append(cos(th)); sn.append(sin(th))
	var center := b.vert(c, shade(base, Vector3(0, 0, 1), rot))
	var prev_start := 0
	for r in range(1, rings + 1):
		var u := float(r) / rings
		var nz := sqrt(maxf(0.0, 1.0 - u * u))
		var rimw := pow(1.0 - clampf(nz, 0.0, 1.0), 2.5) * 0.55
		var cur_start := b.pts.size()
		for i in seg:
			var lx := cs[i]; var ly := sn[i]
			var px := lx * rx * u; var py := ly * ry * u
			var wp := Vector2(c.x + px * ca - py * sa, c.y + px * sa + py * ca)
			var nlx := lx * u; var nly := ly * u
			var nwx := nlx * ca - nly * sa; var nwy := nlx * sa + nly * ca
			var col: Color
			if plain:
				if rot != 0.0:
					var tx := nwx * cr - nwy * sr
					nwy = nwx * sr + nwy * cr; nwx = tx
				var d := smoothstep(0.0, 0.95, clampf(nwx * lx_ + nwy * ly_ + nz * lz_, 0.0, 1.0))
				col = shadow.lerp(lit, clampf(d, 0.0, 1.0)).lerp(rim_c, rimw)
				col.a = base.a
			else:
				col = shade(pat.call(wp - c, base), Vector3(nwx, nwy, nz), rot)
			b.pts.append(wp); b.cols.append(col)
		if r == 1:
			for i in seg:
				b.tri(center, cur_start + i, cur_start + (i + 1) % seg)
		else:
			for i in seg:
				var j := (i + 1) % seg
				b.quad(prev_start + i, cur_start + i, cur_start + j, prev_start + j)
		prev_start = cur_start

static func dome_outline(item: CanvasItem, c: Vector2, rx: float, ry: float, axis: float, col: Color, w: float = 1.6, seg: int = 28) -> void:
	if lod: seg = maxi(8, int(seg * Quality.seg_scale()))
	var ca := cos(axis); var sa := sin(axis)
	var pts := PackedVector2Array()
	for i in seg + 1:
		var th := TAU * i / seg
		var p := Vector2(cos(th) * rx, sin(th) * ry)
		pts.append(c + Vector2(p.x * ca - p.y * sa, p.x * sa + p.y * ca))
	item.draw_polyline(pts, col, w, true)

## Smooth (Catmull-Rom) resample of a polyline.
static func smooth(pts: Array, per: int = 4) -> PackedVector2Array:
	if lod: per = mini(per, Quality.per_cap())
	var out := PackedVector2Array()
	var n := pts.size()
	if n < 3:
		for p in pts: out.append(p)
		return out
	for i in n - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, n - 1)]
		for k in per:
			var t := float(k) / per
			var t2 := t * t; var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[n - 1])
	return out

## Body strip along a spine with per-point half-width. rows lateral subdivisions.
## Returns {left:PackedVector2Array, right:PackedVector2Array} for outlining.
## cache + ckey (optional, ckey != 0): the colours of a strip depend only on the creature (palette, belly, pattern), not on its pose, so they are worked out once and kept in `cache`
## (the phenotype keeps one). Every frame then only pays for the lighting, which depends on the heading.
static func strip(b: Batch, spine: PackedVector2Array, widths: PackedFloat32Array, base: Color, rot: float, belly: Color = Color(0, 0, 0, 0), pat: Callable = Callable(), rows: int = 5, cache: Dictionary = {}, ckey: int = 0) -> Dictionary:
	if lod: rows = mini(rows, Quality.rows_cap())
	var n := spine.size()
	var left := PackedVector2Array(); var right := PackedVector2Array()
	var shadow_c: PackedColorArray; var lit_c: PackedColorArray; var rim_c: PackedColorArray; var alpha_c: PackedFloat32Array
	var ck := ckey * 1000003 + n * 31 + rows
	if ckey != 0 and cache.has(ck):
		var cc: Array = cache[ck]
		shadow_c = cc[0]; lit_c = cc[1]; rim_c = cc[2]; alpha_c = cc[3]
	else:
		for i in n:
			for r in rows:
				var u := -1.0 + 2.0 * float(r) / (rows - 1)
				var col := base
				if belly.a > 0.0: col = base.lerp(belly, smoothstep(0.55, 1.0, absf(u)) * 0.85)
				if pat.is_valid(): col = pat.call(float(i) / (n - 1), u, col)
				var parts := shade_parts(col)
				shadow_c.append(parts[0]); lit_c.append(parts[1]); rim_c.append(parts[2]); alpha_c.append(col.a)
		if ckey != 0: cache[ck] = [shadow_c, lit_c, rim_c, alpha_c]
	# per-row constants (the normal's z and the rim weight depend only on the position across the body)
	var us := PackedFloat32Array(); var nzs := PackedFloat32Array(); var rimw := PackedFloat32Array()
	for r in rows:
		var u := -1.0 + 2.0 * float(r) / (rows - 1)
		var nz := sqrt(maxf(0.0, 1.0 - u * u))
		us.append(u); nzs.append(nz); rimw.append(pow(1.0 - clampf(nz, 0.0, 1.0), 2.5) * 0.55)
	var cr := 1.0; var sr := 0.0
	if rot != 0.0: cr = cos(rot); sr = sin(rot)
	var lx := L.x; var ly := L.y; var lz := L.z
	var b0 := b.pts.size()
	for i in n:
		var dir: Vector2
		if i == 0: dir = spine[1] - spine[0]
		elif i == n - 1: dir = spine[n - 1] - spine[n - 2]
		else: dir = spine[i + 1] - spine[i - 1]
		dir = dir.normalized()
		var lat := Vector2(-dir.y, dir.x)
		for r in rows:
			var u := us[r]
			var p := spine[i] + lat * (u * widths[i])
			var nx := lat.x * u; var ny := lat.y * u
			if rot != 0.0:
				var tx := nx * cr - ny * sr
				ny = nx * sr + ny * cr; nx = tx
			var d := smoothstep(0.0, 0.95, clampf(nx * lx + ny * ly + nzs[r] * lz, 0.0, 1.0))
			var k := i * rows + r
			var c2 := shadow_c[k].lerp(lit_c[k], clampf(d, 0.0, 1.0))
			c2 = c2.lerp(rim_c[k], rimw[r])
			c2.a = alpha_c[k]
			b.pts.append(p); b.cols.append(c2)
			if r == 0: left.append(p)
			if r == rows - 1: right.append(p)
	# vertices were appended row by row: the index of (i, r) is b0 + i * rows + r
	for i in n - 1:
		for r in rows - 1:
			var a0 := b0 + i * rows + r
			b.quad(a0, a0 + rows, a0 + rows + 1, a0 + 1)
	return {"left": left, "right": right}

## Tapered limb segment (capsule-like) between two points.
static func limb(b: Batch, a: Vector2, c: Vector2, wa: float, wc: float, base: Color, rot: float) -> void:
	var sp := PackedVector2Array([a, a.lerp(c, 0.5), c])
	var ws := PackedFloat32Array([wa, (wa + wc) * 0.5, wc])
	strip(b, sp, ws, base, rot, Color(0, 0, 0, 0), Callable(), 3)

static func outline_poly(item: CanvasItem, left: PackedVector2Array, right: PackedVector2Array, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	pts.append_array(left)
	var r2 := right.duplicate()
	r2.reverse()
	pts.append_array(r2)
	if pts.size() > 2:
		pts.append(pts[0])
		item.draw_polyline(pts, col, w, true)

## Harmonised palette from three heritable colour loci. Constrains saturation/value to a
## "dusk watercolour" gamut so random genetics cannot yield garish or muddy animals.
static func palette(hue: float, sat: float, val: float, acc: float, pat_i: float) -> Dictionary:
	var h := fmod(hue, 1.0)
	var s := lerpf(0.16, 0.5, sat)
	var v := lerpf(0.34, 0.78, val)
	var base := Color.from_hsv(h, s, v)
	var belly := Color.from_hsv(fmod(h + 0.03, 1.0), s * 0.45, minf(v + 0.28, 0.95))
	# accent snaps to harmony angles: analogous / split-complement / complement
	var snaps := [0.06, -0.06, 0.12, -0.12, 0.17]
	var ang: float = snaps[int(acc * 4.999)]
	var accent := Color.from_hsv(fmod(h + ang + 1.0, 1.0), clampf(s * 0.8 + 0.04, 0.0, 0.38), clampf(v + 0.08, 0.3, 0.88))
	var dark := base.darkened(0.35)
	var eye := Color.from_hsv(fmod(h + 0.5, 1.0), 0.55, 0.9)
	return {"base": base, "belly": belly, "accent": accent, "dark": dark, "ink": ink_color(base), "eye": eye}
