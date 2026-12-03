class_name Impact
extends RefCounted
## Combat feel: how hard a hit shakes the camera and how many sparks it throws. Pure functions so the feel can be tested and tuned.
const MAX_SHAKE := 14.0
## dmg is damage dealt; hp_max the victim's health; player_involved whether the player hit or was hit.
static func shake(dmg: float, hp_max: float, player_hit: bool, player_involved: bool) -> float:
	if not player_involved: return 0.0
	var frac := clampf(dmg / maxf(hp_max, 1.0), 0.0, 1.0)
	return clampf((2.0 + 16.0 * frac) * (1.5 if player_hit else 1.0), 0.0, MAX_SHAKE)
static func sparks(dmg: float) -> int:
	return clampi(int(3.0 + dmg * 1.5), 3, 16)
static func decay(shake_now: float, dt: float) -> float:
	return maxf(shake_now - dt * (6.0 + shake_now * 3.0), 0.0)
