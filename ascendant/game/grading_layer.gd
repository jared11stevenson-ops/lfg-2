class_name GradingLayer
extends CanvasLayer
## Applies Grading to the whole view, plus the red edge flash when the player is hurt.
var play
var mat: ShaderMaterial
var phase := 0.12
const DAY_SECONDS := 110.0
func _init() -> void:
	layer = 4
	var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new(); mat.shader = load("res://art/shaders/grading.gdshader"); r.material = mat
	add_child(r)
func _process(dt: float) -> void:
	phase = fmod(phase + dt / DAY_SECONDS, 1.0)
	var st := 0.45 if Settings.reduce_motion else 1.0
	if Settings.high_contrast: st = 0.25
	var season := int(play.sim.tick) % 4 if play != null and play.sim != null else 0
	var p := Grading.params(phase, season, st)
	var t: Color = p["tint"]
	mat.set_shader_parameter("tint", Vector3(t.r, t.g, t.b))
	mat.set_shader_parameter("sat", p["sat"]); mat.set_shader_parameter("dark", p["dark"]); mat.set_shader_parameter("vig", p["vig"])
	var hurt := 0.0
	if play != null and is_instance_valid(play.player) and not Settings.reduce_motion: hurt = clampf(play.player.hurt, 0.0, 1.0)
	mat.set_shader_parameter("hurt", hurt)
