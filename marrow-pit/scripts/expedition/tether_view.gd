class_name TetherView
extends Control
## Touch front-end for TetherSim. Hold anywhere to tighten, release to give slack.
## Per-frame stepping is limited to the lifetime of the minigame (input needs a fixed tick).

signal finished(score: int)

var sim: TetherSim
var _holding: bool = false
var _accum: float = 0.0


func start(rng: RngStream, danger: int, assist: bool) -> void:
	sim = TetherSim.new(rng, danger, assist)
	custom_minimum_size = Vector2(0, 760)
	set_process(true)
	queue_redraw()


func _ready() -> void:
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		_holding = mb.pressed
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		_holding = st.pressed


func _process(delta: float) -> void:
	if sim == null:
		return
	_accum += delta
	while _accum >= TetherSim.DT and not sim.finished():
		_accum -= TetherSim.DT
		sim.step(_holding)
	queue_redraw()
	if sim.finished():
		set_process(false)
		finished.emit(sim.score())


func _draw() -> void:
	if sim == null:
		return
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.36
	draw_arc(center, radius, 0.0, TAU, 96, Color("#3a322c"), 28.0)
	# Safe arc, drawn across the top half-ring: ring-fraction 0..1 maps to PI..2PI.
	var a0: float = PI + (sim.arc_center - sim.arc_half_width()) * PI
	var a1: float = PI + (sim.arc_center + sim.arc_half_width()) * PI
	draw_arc(center, radius, a0, a1, 32, Color("#e8e0d0"), 28.0)
	var na: float = PI + sim.needle * PI
	draw_line(center + Vector2(cos(na), sin(na)) * (radius - 40.0), center + Vector2(cos(na), sin(na)) * (radius + 40.0), Color("#7a1c14") if not sim.in_safe_arc() else Color("#e8e0d0"), 10.0)
	draw_circle(center, radius * 0.35 + 6.0 * sin(sim.elapsed * 6.0), Color("#221c18"))
	draw_arc(center, radius * 0.5, -PI * 0.5, -PI * 0.5 + TAU * sim.calm / 100.0, 64, Color("#8a8178"), 12.0)
