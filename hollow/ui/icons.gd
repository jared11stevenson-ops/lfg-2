class_name Icons
extends RefCounted
## Hand-drawn vector icon set (drawn with CanvasItem calls, so crisp at any size, no assets).
## Icons.draw(ci, "slam", centre, half_size, colour)

static func _ln(ci: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	ci.draw_line(a, b, col, w, true)
	ci.draw_circle(a, w * 0.5, col, true, -1.0, true)
	ci.draw_circle(b, w * 0.5, col, true, -1.0, true)

static func _poly(ci: CanvasItem, pts: Array, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), col)

static func _arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, w: float, col: Color, seg: int = 24) -> void:
	ci.draw_arc(c, r, a0, a1, seg, col, w, true)

## Returns the icon name used for a skill dictionary.
static func for_skill(s: Dictionary) -> String:
	var k: String = s.get("kind", "")
	if k == "buff":
		var tags: Array = s.get("tags", [])
		if "stance" in tags: return "shield"
	return k if k != "" else "rune"

static func for_item(it: Dictionary) -> String:
	var k = it.get("kind", "gear")
	if k == "tome": return "codex"
	if k == "verse": return "rune"
	var sl = str(it.get("slot", ""))
	return {"weapon": "melee_arc", "offhand": "shield", "head": "helm", "chest": "chest", "hands": "hands", "feet": "feet", "amulet": "amulet", "ring": "ring", "ring1": "ring", "ring2": "ring"}.get(sl, "rune")

static func draw(ci: CanvasItem, name: String, c: Vector2, r: float, col: Color) -> void:
	var w = maxf(2.0, r * 0.16)
	match name:
		"melee_arc":
			# sword + swoosh
			_ln(ci, c + Vector2(-0.55, 0.55) * r, c + Vector2(0.55, -0.6) * r, w * 1.1, col)
			_ln(ci, c + Vector2(-0.62, 0.2) * r, c + Vector2(-0.2, 0.62) * r, w, col)
			_arc(ci, c + Vector2(-0.1, 0.1) * r, r * 0.95, -PI * 0.15, PI * 0.55, w * 0.6, Color(col, 0.6))
		"slam":
			ci.draw_rect(Rect2(c + Vector2(-0.55, -0.75) * r, Vector2(1.1, 0.5) * r), col)
			_ln(ci, c + Vector2(0, -0.25) * r, c + Vector2(0, 0.25) * r, w, col)
			_ln(ci, c + Vector2(-0.85, 0.72) * r, c + Vector2(0.85, 0.72) * r, w, col)
			for x in [-0.55, 0.0, 0.55]:
				_ln(ci, c + Vector2(x * 1.0, 0.55) * r, c + Vector2(x * 1.5, 0.35) * r, w * 0.7, Color(col, 0.75))
		"grapple", "interact":
			# open hand
			ci.draw_rect(Rect2(c + Vector2(-0.45, -0.05) * r, Vector2(0.9, 0.7) * r), col)
			ci.draw_circle(c + Vector2(0, 0.45) * r, r * 0.45, col, true, -1.0, true)
			for i in 4:
				var x = -0.34 + i * 0.23
				_ln(ci, c + Vector2(x, -0.05) * r, c + Vector2(x, -0.72 + absf(i - 1.5) * 0.12) * r, w * 1.15, col)
			_ln(ci, c + Vector2(-0.45, 0.25) * r, c + Vector2(-0.82, -0.12) * r, w * 1.15, col)
		"buff":
			_poly(ci, [c + Vector2(0, -0.9) * r, c + Vector2(0.45, -0.1) * r, c + Vector2(0.55, 0.35) * r, c + Vector2(0.3, 0.75) * r, c + Vector2(-0.3, 0.75) * r, c + Vector2(-0.55, 0.35) * r, c + Vector2(-0.45, -0.1) * r], col)
			_poly(ci, [c + Vector2(0, -0.2) * r, c + Vector2(0.25, 0.35) * r, c + Vector2(0, 0.62) * r, c + Vector2(-0.25, 0.35) * r], Color(0, 0, 0, 0.45))
		"shield":
			_poly(ci, [c + Vector2(-0.65, -0.7) * r, c + Vector2(0.65, -0.7) * r, c + Vector2(0.6, 0.05) * r, c + Vector2(0, 0.85) * r, c + Vector2(-0.6, 0.05) * r], col)
			_ln(ci, c + Vector2(0, -0.5) * r, c + Vector2(0, 0.5) * r, w * 0.7, Color(0, 0, 0, 0.45))
			_ln(ci, c + Vector2(-0.4, -0.15) * r, c + Vector2(0.4, -0.15) * r, w * 0.7, Color(0, 0, 0, 0.45))
		"projectile":
			_ln(ci, c + Vector2(-0.7, 0.7) * r, c + Vector2(0.55, -0.55) * r, w, col)
			_poly(ci, [c + Vector2(0.8, -0.8) * r, c + Vector2(0.25, -0.62) * r, c + Vector2(0.62, -0.25) * r], col)
			_ln(ci, c + Vector2(-0.7, 0.7) * r, c + Vector2(-0.75, 0.3) * r, w * 0.7, col)
			_ln(ci, c + Vector2(-0.7, 0.7) * r, c + Vector2(-0.3, 0.75) * r, w * 0.7, col)
		"dash":
			for i in 3:
				var x = -0.65 + i * 0.5
				var a = 1.0 - i * 0.0
				_ln(ci, c + Vector2(x, -0.55) * r, c + Vector2(x + 0.38, 0) * r, w, Color(col, 0.45 + 0.27 * i * a))
				_ln(ci, c + Vector2(x + 0.38, 0) * r, c + Vector2(x, 0.55) * r, w, Color(col, 0.45 + 0.27 * i * a))
		"mark":
			_arc(ci, c, r * 0.6, 0, TAU, w * 0.8, col, 32)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_ln(ci, c + d * r * 0.35, c + d * r * 0.9, w * 0.8, col)
			ci.draw_circle(c, r * 0.13, col, true, -1.0, true)
		"nova":
			for i in 8:
				var a = TAU * i / 8.0
				var d = Vector2(cos(a), sin(a))
				_ln(ci, c + d * r * 0.42, c + d * r * (0.9 if i % 2 == 0 else 0.7), w * 0.8, col)
			ci.draw_circle(c, r * 0.28, col, true, -1.0, true)
		"ground_aoe":
			ci.draw_set_transform(c + Vector2(0, 0.45) * r, 0, Vector2(1, 0.38))
			ci.draw_arc(Vector2.ZERO, r * 0.85, 0, TAU, 32, col, w * 1.6, true)
			ci.draw_arc(Vector2.ZERO, r * 0.4, 0, TAU, 24, Color(col, 0.7), w * 1.6, true)
			ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			for x in [-0.4, 0.05, 0.45]:
				_ln(ci, c + Vector2(x + 0.25, -0.85) * r, c + Vector2(x, 0.1) * r, w * 0.75, col)
		"zone":
			_arc(ci, c, r * 0.82, 0, TAU, w * 0.7, col, 36)
			var tri = []
			for i in 3:
				var a = -PI / 2 + TAU * i / 3.0
				tri.append(c + Vector2(cos(a), sin(a)) * r * 0.82)
			for i in 3: _ln(ci, tri[i], tri[(i + 1) % 3], w * 0.6, col)
			ci.draw_circle(c, r * 0.14, col, true, -1.0, true)
		"summon":
			# hooded spirit
			_poly(ci, [c + Vector2(0, -0.85) * r, c + Vector2(0.45, -0.55) * r, c + Vector2(0.55, 0.0) * r, c + Vector2(0.65, 0.8) * r, c + Vector2(0.3, 0.55) * r, c + Vector2(0, 0.85) * r, c + Vector2(-0.3, 0.55) * r, c + Vector2(-0.65, 0.8) * r, c + Vector2(-0.55, 0.0) * r, c + Vector2(-0.45, -0.55) * r], col)
			ci.draw_circle(c + Vector2(-0.18, -0.3) * r, r * 0.1, Color(0, 0, 0, 0.7), true, -1.0, true)
			ci.draw_circle(c + Vector2(0.18, -0.3) * r, r * 0.1, Color(0, 0, 0, 0.7), true, -1.0, true)
		"trap":
			_arc(ci, c + Vector2(0, 0.1) * r, r * 0.75, PI, TAU, w, col)
			_arc(ci, c + Vector2(0, -0.1) * r, r * 0.75, 0, PI, w, col)
			for i in 5:
				var x = -0.6 + i * 0.3
				_poly(ci, [c + Vector2(x - 0.1, 0.1) * r, c + Vector2(x + 0.1, 0.1) * r, c + Vector2(x, -0.25) * r], col)
		"chain":
			var pts = [Vector2(0.2, -0.9), Vector2(-0.35, 0.0), Vector2(0.1, 0.0), Vector2(-0.25, 0.9), Vector2(0.45, -0.15), Vector2(0.0, -0.15), Vector2(0.4, -0.9)]
			var pp = []
			for p in pts: pp.append(c + p * r)
			_poly(ci, pp, col)
		"cone":
			_poly(ci, [c + Vector2(-0.75, 0.0) * r, c + Vector2(0.75, -0.7) * r, c + Vector2(0.75, 0.7) * r], Color(col, 0.35))
			for a in [-0.7, 0.0, 0.7]:
				_ln(ci, c + Vector2(-0.75, 0) * r, c + Vector2(0.75, a) * r, w * 0.75, col)
		"drain":
			_poly(ci, [c + Vector2(0, -0.85) * r, c + Vector2(0.45, -0.05) * r, c + Vector2(0.48, 0.3) * r, c + Vector2(0.3, 0.65) * r, c + Vector2(0, 0.78) * r, c + Vector2(-0.3, 0.65) * r, c + Vector2(-0.48, 0.3) * r, c + Vector2(-0.45, -0.05) * r], col)
			ci.draw_circle(c + Vector2(-0.15, 0.25) * r, r * 0.12, Color(1, 1, 1, 0.45), true, -1.0, true)
		"banish":
			_arc(ci, c, r * 0.82, 0, TAU, w * 0.7, col, 36)
			_ln(ci, c + Vector2(0, -0.62) * r, c + Vector2(0, 0.62) * r, w, col)
			_ln(ci, c + Vector2(-0.4, -0.18) * r, c + Vector2(0.4, -0.18) * r, w, col)
		"flask_life", "flask_spirit", "flask":
			var liquid = Color(0.85, 0.12, 0.14) if name == "flask_life" else Color(0.3, 0.6, 1.0)
			ci.draw_circle(c + Vector2(0, 0.25) * r, r * 0.58, col, true, -1.0, true)
			ci.draw_rect(Rect2(c + Vector2(-0.2, -0.75) * r, Vector2(0.4, 0.6) * r), col)
			ci.draw_rect(Rect2(c + Vector2(-0.28, -0.9) * r, Vector2(0.56, 0.18) * r), col.darkened(0.3))
			ci.draw_circle(c + Vector2(0, 0.25) * r, r * 0.45, liquid, true, -1.0, true)
			ci.draw_rect(Rect2(c + Vector2(-0.42, -0.05) * r, Vector2(0.84, 0.2) * r), col)
			ci.draw_circle(c + Vector2(-0.18, 0.18) * r, r * 0.1, Color(1, 1, 1, 0.55), true, -1.0, true)
		"bag":
			ci.draw_circle(c + Vector2(0, 0.2) * r, r * 0.62, col, true, -1.0, true)
			_poly(ci, [c + Vector2(-0.3, -0.35) * r, c + Vector2(0.3, -0.35) * r, c + Vector2(0.45, -0.75) * r, c + Vector2(-0.45, -0.75) * r], col)
			_ln(ci, c + Vector2(-0.35, -0.38) * r, c + Vector2(0.35, -0.38) * r, w * 0.8, Color(0, 0, 0, 0.5))
		"tree":
			var nodes = [Vector2(0, 0.7), Vector2(0, 0.0), Vector2(-0.6, -0.55), Vector2(0.6, -0.55), Vector2(0, -0.75)]
			for pr in [[0, 1], [1, 2], [1, 3], [1, 4]]:
				_ln(ci, c + nodes[pr[0]] * r, c + nodes[pr[1]] * r, w * 0.6, Color(col, 0.75))
			for i in nodes.size():
				ci.draw_circle(c + nodes[i] * r, r * (0.2 if i == 1 else 0.15), col, true, -1.0, true)
		"skills", "rune":
			_poly(ci, [c + Vector2(0, -0.85) * r, c + Vector2(0.6, 0) * r, c + Vector2(0, 0.85) * r, c + Vector2(-0.6, 0) * r], col)
			_poly(ci, [c + Vector2(0, -0.4) * r, c + Vector2(0.28, 0) * r, c + Vector2(0, 0.4) * r, c + Vector2(-0.28, 0) * r], Color(0, 0, 0, 0.5))
		"codex":
			_poly(ci, [c + Vector2(-0.8, -0.6) * r, c + Vector2(0, -0.45) * r, c + Vector2(0, 0.7) * r, c + Vector2(-0.8, 0.55) * r], col)
			_poly(ci, [c + Vector2(0.8, -0.6) * r, c + Vector2(0, -0.45) * r, c + Vector2(0, 0.7) * r, c + Vector2(0.8, 0.55) * r], col.darkened(0.2))
			for y in [-0.2, 0.05, 0.3]:
				_ln(ci, c + Vector2(-0.6, y - 0.05) * r, c + Vector2(-0.18, y + 0.03) * r, w * 0.4, Color(0, 0, 0, 0.45))
		"pause":
			ci.draw_rect(Rect2(c + Vector2(-0.5, -0.6) * r, Vector2(0.32, 1.2) * r), col)
			ci.draw_rect(Rect2(c + Vector2(0.18, -0.6) * r, Vector2(0.32, 1.2) * r), col)
		"dodge":
			_arc(ci, c + Vector2(0.1, 0.15) * r, r * 0.6, PI * 0.95, PI * 2.2, w, col)
			var tip = c + Vector2(0.1, 0.15) * r + Vector2(cos(PI * 2.2), sin(PI * 2.2)) * r * 0.6
			_poly(ci, [tip + Vector2(0.32, -0.05) * r, tip + Vector2(-0.12, -0.35) * r, tip + Vector2(-0.1, 0.25) * r], col)
			for i in 3:
				_ln(ci, c + Vector2(-0.95, -0.35 + i * 0.3) * r, c + Vector2(-0.6, -0.35 + i * 0.3) * r, w * 0.55, Color(col, 0.6))
		"eye":
			ci.draw_set_transform(c, 0, Vector2(1, 0.55))
			ci.draw_circle(Vector2.ZERO, r * 0.9, col, true, -1.0, true)
			ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			ci.draw_circle(c, r * 0.38, Color(0.05, 0.02, 0.03), true, -1.0, true)
			ci.draw_circle(c, r * 0.16, col.lightened(0.3), true, -1.0, true)
		"coin":
			ci.draw_circle(c, r * 0.75, col, true, -1.0, true)
			ci.draw_arc(c, r * 0.52, 0, TAU, 24, Color(0, 0, 0, 0.35), w * 0.5, true)
		"skull":
			ci.draw_circle(c + Vector2(0, -0.15) * r, r * 0.62, col, true, -1.0, true)
			ci.draw_rect(Rect2(c + Vector2(-0.35, 0.25) * r, Vector2(0.7, 0.45) * r), col)
			ci.draw_circle(c + Vector2(-0.24, -0.12) * r, r * 0.17, Color(0, 0, 0, 0.8), true, -1.0, true)
			ci.draw_circle(c + Vector2(0.24, -0.12) * r, r * 0.17, Color(0, 0, 0, 0.8), true, -1.0, true)
		"helm":
			_arc(ci, c + Vector2(0, 0.15) * r, r * 0.62, PI, TAU, w * 2.4, col)
			ci.draw_rect(Rect2(c + Vector2(-0.75, 0.1) * r, Vector2(1.5, 0.22) * r), col)
			ci.draw_rect(Rect2(c + Vector2(-0.1, -0.05) * r, Vector2(0.2, 0.7) * r), col)
		"chest":
			_poly(ci, [c + Vector2(-0.75, -0.6) * r, c + Vector2(-0.25, -0.75) * r, c + Vector2(0, -0.5) * r, c + Vector2(0.25, -0.75) * r, c + Vector2(0.75, -0.6) * r, c + Vector2(0.55, -0.1) * r, c + Vector2(0.5, 0.8) * r, c + Vector2(-0.5, 0.8) * r, c + Vector2(-0.55, -0.1) * r], col)
			_ln(ci, c + Vector2(0, -0.4) * r, c + Vector2(0, 0.7) * r, w * 0.5, Color(0, 0, 0, 0.4))
		"hands":
			ci.draw_rect(Rect2(c + Vector2(-0.45, -0.2) * r, Vector2(0.8, 0.75) * r), col)
			for i in 4:
				_ln(ci, c + Vector2(-0.35 + i * 0.22, -0.2) * r, c + Vector2(-0.35 + i * 0.22, -0.7) * r, w * 1.1, col)
			_ln(ci, c + Vector2(0.35, 0.15) * r, c + Vector2(0.7, -0.2) * r, w * 1.1, col)
			ci.draw_rect(Rect2(c + Vector2(-0.5, 0.55) * r, Vector2(0.9, 0.25) * r), col.darkened(0.3))
		"feet":
			_poly(ci, [c + Vector2(-0.35, -0.8) * r, c + Vector2(0.15, -0.8) * r, c + Vector2(0.15, 0.2) * r, c + Vector2(0.8, 0.4) * r, c + Vector2(0.8, 0.75) * r, c + Vector2(-0.35, 0.75) * r], col)
		"amulet":
			_arc(ci, c + Vector2(0, -0.35) * r, r * 0.5, 0, PI, w * 0.6, col)
			_poly(ci, [c + Vector2(0, 0.05) * r, c + Vector2(0.35, 0.4) * r, c + Vector2(0, 0.85) * r, c + Vector2(-0.35, 0.4) * r], col)
		"ring":
			_arc(ci, c + Vector2(0, 0.15) * r, r * 0.5, 0, TAU, w * 1.1, col, 32)
			_poly(ci, [c + Vector2(0, -0.85) * r, c + Vector2(0.25, -0.5) * r, c + Vector2(0, -0.3) * r, c + Vector2(-0.25, -0.5) * r], col.lightened(0.3))
		"close":
			_ln(ci, c + Vector2(-0.5, -0.5) * r, c + Vector2(0.5, 0.5) * r, w, col)
			_ln(ci, c + Vector2(0.5, -0.5) * r, c + Vector2(-0.5, 0.5) * r, w, col)
		_:
			draw(ci, "rune", c, r, col)
