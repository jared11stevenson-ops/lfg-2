class_name GradingLayer
extends Node
## Keeps the clock of the day and pushes the grade into the single view shader (Umwelt). No pass of its own: one screen copy per frame.
var play
var phase := 0.12
const DAY_SECONDS := 110.0
func _process(dt: float) -> void:
	phase = fmod(phase + dt / DAY_SECONDS, 1.0)
func apply(mat: ShaderMaterial, lite: bool) -> void:
	var st := 0.45 if Settings.reduce_motion else 1.0
	if Settings.high_contrast: st = 0.25
	if lite: st = minf(st, 0.5)
	var season := int(play.sim.tick) % 4 if play != null and play.sim != null else 0
	var p := Grading.params(phase, season, st)
	var t: Color = p["tint"]
	mat.set_shader_parameter("tint", Vector3(t.r, t.g, t.b))
	mat.set_shader_parameter("sat", p["sat"]); mat.set_shader_parameter("night", p["dark"]); mat.set_shader_parameter("vig", p["vig"])
	var hurt := 0.0
	if play != null and is_instance_valid(play.player) and not Settings.reduce_motion: hurt = clampf(play.player.hurt, 0.0, 1.0)
	mat.set_shader_parameter("hurt", hurt)
