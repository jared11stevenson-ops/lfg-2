class_name Atmosphere
extends Node2D
## Drifting life in the air that follows the camera: pollen by day in spring and summer, fireflies at night, leaves in harvest, snow in frost.
const N := 90
var play
var cam: Camera2D
var motes: Array = []
var mode := "none"
var alpha := 0.0
var t := 0.0
static func mode_for(season: int, phase: float) -> String:
	if season % 4 == 3: return "snow"
	if season % 4 == 2 and Grading.daylight(phase) > 0.5: return "leaves"
	if Grading.night(phase) > 0.45: return "fireflies"
	return "pollen"
func _init() -> void:
	z_index = 60
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	for i in N: motes.append({"u": rng.randf(), "v": rng.randf(), "s": rng.randf_range(0.5, 1.4), "p": rng.randf() * TAU, "k": rng.randf()})
func _process(dt: float) -> void:
	visible = not Settings.safe_mode
	if Settings.safe_mode: return
	t += dt
	if play == null or cam == null: return
	var want := mode_for(int(play.sim.tick) % 4, play.grading.phase if play.grading else 0.2)
	if Settings.reduce_motion: want = "none"
	if want != mode:
		alpha -= dt * 1.5
		if alpha <= 0.0: mode = want; alpha = 0.0
	else: alpha = minf(alpha + dt * 1.2, 1.0)
	for m in motes:
		match mode:
			"snow": m["v"] += dt * 0.07 * m["s"]; m["u"] += sin(t * 0.8 + m["p"]) * dt * 0.02
			"leaves": m["v"] += dt * 0.05 * m["s"]; m["u"] += (0.03 + 0.03 * sin(t * 1.3 + m["p"])) * dt
			"fireflies": m["u"] += cos(t * 0.5 + m["p"]) * dt * 0.02; m["v"] += sin(t * 0.7 + m["p"] * 2.0) * dt * 0.02
			_: m["u"] += 0.012 * dt * m["s"]; m["v"] += sin(t * 0.6 + m["p"]) * dt * 0.008
		m["u"] = fposmod(m["u"], 1.0); m["v"] = fposmod(m["v"], 1.0)
	queue_redraw()
func _draw() -> void:
	if cam == null or alpha <= 0.01 or not is_inside_tree(): return
	var vs := get_viewport_rect().size / cam.zoom
	var c0 := cam.get_screen_center_position() - vs * 0.5
	var n_show := N if mode != "fireflies" else int(N * 0.55)
	for i in n_show:
		var m: Dictionary = motes[i]
		var p := c0 + Vector2(m["u"] * vs.x, m["v"] * vs.y)
		var z := 1.0 / cam.zoom.x
		match mode:
			"snow": draw_circle(p, 2.2 * z * m["s"], Color(1, 1, 1, 0.8 * alpha))
			"leaves":
				var col := Color(0.85, 0.45, 0.12, 0.85 * alpha) if m["k"] < 0.6 else Color(0.62, 0.3, 0.1, 0.85 * alpha)
				draw_set_transform(p, t * 0.9 + m["p"], Vector2(1.0, 0.55)); draw_circle(Vector2.ZERO, 4.0 * z * m["s"], col); draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"fireflies":
				var pulse := 0.5 + 0.5 * sin(t * 2.2 + m["p"] * 3.0)
				draw_circle(p, 9.0 * z, Color(0.8, 1.0, 0.35, 0.12 * pulse * alpha)); draw_circle(p, 3.0 * z, Color(0.95, 1.0, 0.6, (0.4 + 0.6 * pulse) * alpha))
			_: draw_circle(p, 1.7 * z * m["s"], Color(1.0, 0.96, 0.8, 0.55 * alpha))
