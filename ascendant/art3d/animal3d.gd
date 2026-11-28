class_name Animal3D
extends Node3D
## A renderable 3D animal: mesh + painterly shader + ink outline. Built from genome/phenotype only.
static var _shader: Shader
static var _ink_shader: Shader
var ph: Dictionary = {}
var model_height := 0.5
var mesh_inst: MeshInstance3D
var info: Dictionary = {}

func setup(genome: PackedFloat32Array, bp: int, seed_: int = 1) -> Animal3D:
	ph = Phenotype.build(genome, bp)
	ph["seed"] = seed_
	return rebuild()

func rebuild() -> Animal3D:
	if mesh_inst: mesh_inst.queue_free()
	var res: Dictionary
	match ph["bp"]:
		Genome.BP.QUAD, Genome.BP.REPTILE: res = Quad3D.build(ph)
		_: res = Quad3D.build(ph)      # other plans are not built yet: NOT approved for use
	info = res
	model_height = res["height"]
	if _shader == null:
		_shader = load("res://art3d/shaders/painterly.gdshader")
		_ink_shader = load("res://art3d/shaders/ink_outline.gdshader")
	var mat := ShaderMaterial.new(); mat.shader = _shader
	var ink := ShaderMaterial.new(); ink.shader = _ink_shader
	ink.set_shader_parameter("ink", res["ink"]); ink.set_shader_parameter("width", 0.007)
	mat.next_pass = ink
	mesh_inst = MeshInstance3D.new()
	mesh_inst.mesh = res["mesh"]
	mesh_inst.material_override = mat
	add_child(mesh_inst)
	return self
