class_name RunStats
extends RefCounted
## Counters for the current run; every count is also added to the lifetime profile (achievements read those).
var run: Dictionary = {}
var persist := true

func add(k: String, n: float = 1.0) -> void:
	run[k] = float(run.get(k, 0.0)) + n
	if persist: Profile.add_life(k, n)

func peak(k: String, v: float) -> void:
	if v > float(run.get(k, 0.0)): run[k] = v
	if persist: Profile.max_life(k, v)

func get_run(k: String) -> float: return float(run.get(k, 0.0))

## Lines for the death card's life summary.
func summary_lines() -> Array:
	var out: Array = []
	var secs := int(get_run("run_seconds"))
	out.append("Lived %d:%02d  ·  %d kills  ·  best combo %d" % [secs / 60, secs % 60, int(get_run("kills")), int(get_run("max_combo"))])
	out.append("Dealt %d  ·  took %d  ·  %d perfect dodges  ·  %d meals" % [int(get_run("damage_dealt")), int(get_run("damage_taken")), int(get_run("perfects")), int(get_run("meals"))])
	return out
