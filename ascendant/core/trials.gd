class_name Trials
extends RefCounted
## Three goals per run, drawn from a pool by the world seed. Measured on the RUN counters. Each pays marks.
const POOL := [
	{"id": "t_kills", "text": "Win 5 fights", "stat": "kills", "goal": 5, "reward": 10},
	{"id": "t_combo", "text": "Chain 4 strikes", "stat": "max_combo", "goal": 4, "reward": 10},
	{"id": "t_perfect", "text": "2 perfect dodges", "stat": "perfects", "goal": 2, "reward": 12},
	{"id": "t_meals", "text": "Eat 6 meals", "stat": "meals", "goal": 6, "reward": 10},
	{"id": "t_dist", "text": "Travel 4,000 px", "stat": "distance", "goal": 4000, "reward": 10},
	{"id": "t_gather", "text": "Gather for 20 seconds", "stat": "gather_s", "goal": 20, "reward": 12},
	{"id": "t_live", "text": "Live 4 minutes", "stat": "run_seconds", "goal": 240, "reward": 15},
	{"id": "t_dealt", "text": "Deal 120 damage", "stat": "damage_dealt", "goal": 120, "reward": 10},
	{"id": "t_dex", "text": "Meet 3 new kinds of animal", "stat": "new_species", "goal": 3, "reward": 15},
	{"id": "t_event", "text": "Live through a world event", "stat": "events_seen", "goal": 1, "reward": 12},
]
static func pick(seed_: int) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_ * 7919 + 13
	var idx: Array = range(POOL.size())
	var out: Array = []
	while out.size() < 3 and not idx.is_empty():
		var k: int = rng.randi() % idx.size()
		out.append(POOL[idx[k]]); idx.remove_at(k)
	return out
static func progress(t: Dictionary, stats: RunStats) -> float: return clampf(stats.get_run(str(t["stat"])) / float(t["goal"]), 0.0, 1.0)
