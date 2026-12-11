class_name TetherSim
extends RefCounted
## Pure simulation of the Tether capture minigame (GDD 6.3). The UI feeds `holding` each step;
## tests feed bot policies. No scene, no engine RNG.

const DT: float = 0.1
const MAX_TIME: float = 30.0
const SAFE_ARC: float = 0.30          # fraction of the ring that is safe
const ASSIST_ARC_MULT: float = 1.5
const THRASH_SLOW_ASSIST: float = 0.7
const CALM_PER_SEC: float = 6.0       # calm gained per second inside the safe arc
const BREAK_AFTER: float = 4.0        # seconds outside the arc before the tether breaks
const NEEDLE_SPEED: float = 0.45      # ring-fraction per second at full hold/slack

var assist: bool = false
var needle: float = 0.5               # 0..1 position on the ring
var arc_center: float = 0.5
var calm: float = 0.0
var out_time: float = 0.0
var elapsed: float = 0.0
var soothes_left: int = 2
var _soothe_pause: float = 0.0
var _phase: float = 0.0
var _thrash_rate: float
var danger: int = 1
var broke: bool = false


func _init(rng: RngStream, danger_level: int, assist_mode: bool) -> void:
	assist = assist_mode
	danger = danger_level
	_phase = rng.next_float() * TAU
	_thrash_rate = (0.6 + 0.25 * float(danger_level) + rng.next_float() * 0.3) * (THRASH_SLOW_ASSIST if assist_mode else 1.0)
	needle = 0.5


func arc_half_width() -> float:
	return SAFE_ARC * 0.5 * (ASSIST_ARC_MULT if assist else 1.0)


func in_safe_arc() -> bool:
	return absf(needle - arc_center) <= arc_half_width()


func finished() -> bool:
	return broke or calm >= 100.0 or elapsed >= MAX_TIME


## Soothe pauses the thrash for 2 seconds. Returns false if none left.
func soothe() -> bool:
	if soothes_left <= 0:
		return false
	soothes_left -= 1
	_soothe_pause = 2.0
	return true


## Advance one step. `holding` tightens the tether (needle moves up), release gives slack (down).
func step(holding: bool) -> void:
	if finished():
		return
	elapsed += DT
	needle = clampf(needle + (NEEDLE_SPEED if holding else -NEEDLE_SPEED) * DT, 0.0, 1.0)
	if _soothe_pause > 0.0:
		_soothe_pause -= DT
	else:
		_phase += _thrash_rate * DT
	arc_center = 0.5 + 0.38 * sin(_phase) * minf(1.0, 0.5 + 0.1 * float(danger))
	if in_safe_arc():
		calm = minf(100.0, calm + CALM_PER_SEC * DT)
		out_time = maxf(0.0, out_time - DT * 0.5)
	else:
		out_time += DT
		if out_time >= BREAK_AFTER:
			broke = true


func score() -> int:
	return int(round(calm)) if not broke else int(round(calm * 0.5))


static func outcome_for(score_value: int) -> String:
	if score_value >= 70:
		return "clean"
	if score_value >= 40:
		return "rough"
	return "escape"
