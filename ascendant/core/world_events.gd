class_name WorldEvents
extends RefCounted
## Short weather-like events that change how the day plays. One at a time; a quiet gap between them.
const DEFS := {
	"storm": {"name": "A storm rolls in", "len": 40.0, "speed": 0.85, "hunger": 1.1, "dark": 0.18, "kind": "warn"},
	"bloom": {"name": "The land blooms", "len": 50.0, "speed": 1.0, "hunger": 0.75, "dark": 0.0, "kind": "good"},
	"eclipse": {"name": "The sun goes dark", "len": 30.0, "speed": 1.0, "hunger": 1.0, "dark": 0.55, "kind": "warn"},
	"heat": {"name": "A heatwave settles", "len": 45.0, "speed": 0.95, "hunger": 1.25, "dark": 0.0, "kind": "warn"},
}
var current := ""
var t_left := 0.0
var next_in := 75.0
var seen := 0

func pick(rng: RandomNumberGenerator) -> String:
	var ids: Array = DEFS.keys()
	return ids[rng.randi() % ids.size()]

## Returns the id of an event that just started, else "".
func update(dt: float, rng: RandomNumberGenerator) -> String:
	if current != "":
		t_left -= dt
		if t_left <= 0.0: current = ""; seen += 1; next_in = rng.randf_range(90.0, 180.0)
		return ""
	next_in -= dt
	if next_in <= 0.0:
		current = pick(rng); t_left = float(DEFS[current]["len"])
		return current
	return ""

func speed_mult() -> float: return float(DEFS[current]["speed"]) if current != "" else 1.0
func hunger_mult() -> float: return float(DEFS[current]["hunger"]) if current != "" else 1.0
func darkness() -> float:
	if current == "": return 0.0
	var d := float(DEFS[current]["dark"]); var len_ := float(DEFS[current]["len"])
	var edge := minf(t_left, len_ - t_left)
	return d * clampf(edge / 4.0, 0.0, 1.0)         # fades in and out
