class_name Achievements
extends RefCounted
## 24 achievements over lifetime counters in the Profile. Each unlock pays 15 legacy marks.
const DEFS := [
	{"id": "first_blood", "name": "First Blood", "desc": "Win a fight", "stat": "kills", "goal": 1},
	{"id": "hunter", "name": "Hunter", "desc": "10 kills", "stat": "kills", "goal": 10},
	{"id": "apex", "name": "Apex", "desc": "50 kills across your lives", "stat": "kills", "goal": 50},
	{"id": "combo5", "name": "On a Roll", "desc": "Chain 5 strikes", "stat": "max_combo", "goal": 5},
	{"id": "combo10", "name": "Unbroken", "desc": "Chain 10 strikes", "stat": "max_combo", "goal": 10},
	{"id": "perfect3", "name": "Light Feet", "desc": "3 perfect dodges", "stat": "perfects", "goal": 3},
	{"id": "perfect25", "name": "Untouchable", "desc": "25 perfect dodges", "stat": "perfects", "goal": 25},
	{"id": "wind", "name": "Not Yet", "desc": "Survive a lethal blow", "stat": "second_winds", "goal": 1},
	{"id": "hurt", "name": "Thick Skinned", "desc": "Take 200 damage in total", "stat": "damage_taken", "goal": 200},
	{"id": "dealer", "name": "Heavy Hitter", "desc": "Deal 500 damage in total", "stat": "damage_dealt", "goal": 500},
	{"id": "meals", "name": "Well Fed", "desc": "20 meals", "stat": "meals", "goal": 20},
	{"id": "wander", "name": "Wanderer", "desc": "Travel 20,000 px", "stat": "distance", "goal": 20000},
	{"id": "gatherer", "name": "Gatherer", "desc": "60 seconds gathering", "stat": "gather_s", "goal": 60},
	{"id": "maker", "name": "Maker", "desc": "Open the workbench", "stat": "crafts", "goal": 1},
	{"id": "match", "name": "Match", "desc": "Pair with a mate", "stat": "mates", "goal": 1},
	{"id": "ruins", "name": "Ruin Diver", "desc": "Search a ruin", "stat": "ruins", "goal": 1},
	{"id": "neighbour", "name": "Neighbour", "desc": "Meet a people", "stat": "civ_contacts", "goal": 1},
	{"id": "dex10", "name": "Naturalist", "desc": "Meet 10 kinds of animal", "stat": "species_seen", "goal": 10},
	{"id": "dex25", "name": "Field Guide", "desc": "Meet 25 kinds of animal", "stat": "species_seen", "goal": 25},
	{"id": "gen3", "name": "Dynasty", "desc": "Reach generation 3", "stat": "generations", "goal": 3},
	{"id": "age", "name": "Greybeard", "desc": "Live 10 minutes in one run", "stat": "run_seconds", "goal": 600},
	{"id": "weather", "name": "Weathered", "desc": "Live through 3 world events", "stat": "events_seen", "goal": 3},
	{"id": "trials3", "name": "Trialist", "desc": "Finish 3 trials", "stat": "trials_done", "goal": 3},
	{"id": "snap", "name": "Photographer", "desc": "Take a photo", "stat": "photos", "goal": 1},
]
static func progress(d: Dictionary) -> float: return clampf(Profile.life(str(d["stat"])) / float(d["goal"]), 0.0, 1.0)
static func unlocked(id: String) -> bool: return Profile.flag("ach", id)
static func unlocked_count() -> int: return Profile.count_flags("ach")
## Unlock everything now earned; returns the newly unlocked definitions (and pays their marks).
static func evaluate() -> Array:
	var out: Array = []
	for d in DEFS:
		if not unlocked(str(d["id"])) and progress(d) >= 1.0:
			Profile.set_flag("ach", str(d["id"])); Profile.add_marks(15); out.append(d)
	return out
