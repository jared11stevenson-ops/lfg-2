class_name Grading
extends RefCounted
## Time-of-day and season colour grade. phase: 0 sunrise, 0.25 noon, 0.5 sunset, 0.75 midnight. season: 0 Thaw, 1 Bloom, 2 Harvest, 3 Frost.
const SEASON_TINT := [Color(0.98, 1.02, 1.0), Color(1.02, 1.03, 0.97), Color(1.07, 1.0, 0.88), Color(0.92, 0.99, 1.08)]
const SEASON_SAT := [1.0, 1.15, 1.05, 0.7]
static func solar(phase: float) -> float: return sin(phase * TAU)
static func daylight(phase: float) -> float: return smoothstep(-0.15, 0.35, solar(phase))
static func night(phase: float) -> float: return 1.0 - daylight(phase)
## Returns {"tint": Color, "sat": float, "dark": float, "vig": float}
static func params(phase: float, season: int, strength: float = 1.0) -> Dictionary:
	var s := solar(phase)
	var golden := exp(-pow(s / 0.22, 2.0)) * (0.0 if absf(s) > 0.5 else 1.0)         # warm glow near sunrise and sunset
	var tint: Color = SEASON_TINT[season % 4]
	var warm := Color(1.14, 0.95, 0.78)
	var out := Color(tint.r * lerpf(1.0, warm.r, golden * 0.8), tint.g * lerpf(1.0, warm.g, golden * 0.8), tint.b * lerpf(1.0, warm.b, golden * 0.8))
	var dark := night(phase) * 0.55
	var res := {"tint": Color(lerpf(1.0, out.r, strength), lerpf(1.0, out.g, strength), lerpf(1.0, out.b, strength)), "sat": lerpf(1.0, float(SEASON_SAT[season % 4]) * lerpf(1.0, 0.8, night(phase)), strength), "dark": dark * strength, "vig": 0.18 + 0.2 * night(phase)}
	return res
static func phase_name(phase: float) -> String:
	var s := solar(phase)
	if s > 0.6: return "Midday"
	if s > 0.0: return "Morning" if fmod(phase, 1.0) < 0.25 else "Afternoon"
	if s > -0.25: return "Dusk" if fmod(phase, 1.0) < 0.6 else "Dawn"
	return "Night"
