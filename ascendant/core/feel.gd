class_name Feel
extends RefCounted
## Combat feel state for the player: combo chain, hit-stop, perfect dodge, second wind, hurt vignette, low-HP heartbeat. Pure logic plus a few hooks the critter calls.
const COMBO_WINDOW := 2.2
const COMBO_STEP := 0.08
const COMBO_CAP := 5
var combo := 0
var combo_t := 0.0
var hitstop_until_ms := 0
var hurt_flash := 0.0
var hurt_dir := 0.0
var beat_t := 0.0
var beat_pulse := 0.0
var wind_used := false
var perfect_ms := -10000
var toasts: Toasts
var stats: RunStats

func _init(t: Toasts = null, s: RunStats = null) -> void:
	toasts = t if t != null else Toasts.new(); stats = s if s != null else RunStats.new()
	stats.persist = stats.persist

func new_life() -> void:
	combo = 0; combo_t = 0.0; wind_used = false; hurt_flash = 0.0

## Damage multiplier for the next strike: hit 1 is x1.0, then +8% per chained hit, capped at +40%.
func combo_mult() -> float: return (1.0 + COMBO_STEP * float(mini(maxi(combo - 1, 0), COMBO_CAP))) * Meta.damage_mult()

func register_hit() -> void:
	combo += 1; combo_t = COMBO_WINDOW
	stats.peak("max_combo", float(combo))
	if combo == 5 or combo == 10: toasts.add("Combo x%d" % combo, "gold", 1.6)

func request_hitstop(sec: float) -> void:
	if Settings.reduce_motion: return
	hitstop_until_ms = Time.get_ticks_msec() + int(sec * 1000.0)

func time_scale() -> float:
	return 0.06 if Time.get_ticks_msec() < hitstop_until_ms else 1.0

static func hitstop_for(dmg: float) -> float:
	return 0.0 if dmg < 1.5 else clampf(0.03 + dmg * 0.012, 0.03, 0.09)

func on_player_hit_dealt(dmg: float) -> void:
	stats.add("damage_dealt", dmg); request_hitstop(hitstop_for(dmg))

func on_player_hurt(dmg: float, hp_max: float, attacker_angle: float) -> void:
	combo = 0; combo_t = 0.0
	stats.add("damage_taken", dmg)
	hurt_flash = clampf(0.35 + dmg / maxf(hp_max, 1.0) * 3.0, 0.35, 1.0); hurt_dir = attacker_angle
	request_hitstop(hitstop_for(dmg))

## A hit arrived during the first 0.2 s of a dodge. Returns true once per dodge.
func on_perfect_dodge(p: Critter) -> bool:
	var now := Time.get_ticks_msec()
	if now - perfect_ms < 600: return false
	perfect_ms = now
	p.stamina = minf(p.stamina + 0.25, 1.0); p.buff_t = maxf(p.buff_t, 3.0)
	stats.add("perfects"); toasts.add("Perfect dodge! next strike hits double", "good", 1.8)
	request_hitstop(0.05)
	return true

## One lethal hit per life is survived (not on Harsh).
func try_second_wind(p: Critter) -> bool:
	if wind_used or not Difficulty.second_wind_allowed(): return false
	wind_used = true
	p.hp = p.hp_max * Meta.wind_heal(); p.dodge_t = 1.0; p.stun = 0.0
	stats.add("second_winds"); toasts.add("Second wind!", "gold", 2.4)
	request_hitstop(0.09)
	return true

func low_hp_amount(hp_frac: float) -> float: return clampf((0.3 - hp_frac) / 0.3, 0.0, 1.0)

## Per frame. Returns true on the frame a heartbeat lands (the caller plays the sound).
func update(dt: float, hp_frac: float) -> bool:
	combo_t -= dt
	if combo_t <= 0.0: combo = 0
	hurt_flash = maxf(hurt_flash - dt * 1.6, 0.0)
	beat_pulse = maxf(beat_pulse - dt * 2.5, 0.0)
	var low := low_hp_amount(hp_frac)
	if low <= 0.0: beat_t = 0.0; return false
	beat_t -= dt
	if beat_t <= 0.0:
		beat_t = 0.9 - 0.4 * low; beat_pulse = 1.0
		return true
	return false
