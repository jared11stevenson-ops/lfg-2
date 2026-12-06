class_name CreatureNode
extends Node2D
var ph: Dictionary = {}
var pose: Dictionary = {"rot": 0.0, "t": 0.0, "phase": 0.0, "spd": 0.0}
func setup(genome: PackedFloat32Array, bp: int, seed_: int = 1) -> CreatureNode:
	ph = Phenotype.build(genome, bp)
	ph["seed"] = seed_
	queue_redraw()
	return self
static var draw_us := 0          # measurement: total time spent in creature drawing and how many draws (tools/quality_bench.gd reads these)
static var draws := 0
func _draw() -> void:
	if ph.is_empty(): return
	var t0 := Time.get_ticks_usec()
	pose["rot"] = global_rotation
	Ink.lod = true
	CreatureArt.draw(self, ph, pose)
	Ink.lod = false
	draw_us += Time.get_ticks_usec() - t0; draws += 1
