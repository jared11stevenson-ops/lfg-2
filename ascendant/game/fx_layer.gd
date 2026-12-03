class_name FxLayer
extends Node2D
## Lightweight world-space effects: rings, puffs, floating numbers.
var rings: Array = []
var texts: Array = []
var sparks: Array = []
func burst(p: Vector2, c: Color, n: int, power: float) -> void:
	for i in n:
		var a := randf() * TAU
		sparks.append({"p": p, "v": Vector2.from_angle(a) * randf_range(0.4, 1.0) * power, "c": c, "t": 0.0, "s": randf_range(1.5, 3.5)})
	if sparks.size() > 240: sparks = sparks.slice(sparks.size() - 240)
func ring(p: Vector2, c: Color, r: float) -> void:
	rings.append({"p": p, "c": c, "r": r, "t": 0.0})
func text(p: Vector2, s: String, c: Color) -> void:
	var stack := 0
	for t in texts:
		if t["p"].distance_to(p) < 60.0: stack += 1
	texts.append({"p": p + Vector2(0, -22 * stack), "s": s, "c": c, "t": 0.0})
func _process(dt: float) -> void:
	for r in rings: r["t"] += dt * 2.2
	for t in texts: t["t"] += dt
	for k in sparks:
		k["t"] += dt * 2.6; k["p"] += k["v"] * dt; k["v"] *= 1.0 - minf(dt * 5.0, 0.9)
	sparks = sparks.filter(func(k): return k["t"] < 1.0)
	rings = rings.filter(func(r): return r["t"] < 1.0)
	texts = texts.filter(func(t): return t["t"] < 1.2)
	queue_redraw()
func _draw() -> void:
	for r in rings:
		var c: Color = r["c"]; c.a *= 1.0 - r["t"]
		draw_arc(r["p"], r["r"] * r["t"], 0, TAU, 32, c, 3.0, true)
	for k in sparks:
		var kc: Color = k["c"]; kc.a *= 1.0 - k["t"]
		draw_circle(k["p"], k["s"] * (1.0 - 0.5 * k["t"]), kc)
	var f := ThemeDB.fallback_font
	for t in texts:
		var c: Color = t["c"]; c.a = 1.0 - t["t"] / 1.2
		draw_string(f, t["p"] + Vector2(-20, -30 - 40 * t["t"]), t["s"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, c)
