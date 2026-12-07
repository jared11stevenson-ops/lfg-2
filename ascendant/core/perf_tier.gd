class_name PerfTier
extends RefCounted
## Adaptive performance: watches the frame rate and asks for lighter settings when it stays low. Pure logic; the play scene applies the answer.
var acc := 0.0
var frames := 0
var low_seconds := 0.0
var fps := 60.0
var asked := false
var low_mid := 0.0                    # seconds below 40 fps
var locked := false                   # tools that measure a fixed tier switch the automatic changes off

## Feed every frame. Returns the new Quality tier (1 or 2) in the frame it is raised, else 0.
## Tier 1 (lighter drawing, 30 fps cap): below 40 fps for 8 s. Tier 2 (lightest; the caller also switches the screen effects off): below 24 fps for 8 s.
func sample(dt: float) -> int:
	if locked: return 0
	acc += dt; frames += 1
	if acc < 1.0: return 0
	fps = float(frames) / acc; acc = 0.0; frames = 0
	low_seconds = low_seconds + 1.0 if fps < 24.0 else maxf(low_seconds - 1.0, 0.0)
	low_mid = low_mid + 1.0 if fps < 40.0 else maxf(low_mid - 1.0, 0.0)
	if low_seconds >= 8.0 and not asked:
		asked = true; Quality.set_tier(2); return 2
	if low_mid >= 8.0 and Quality.tier < 1:
		Quality.set_tier(1); low_mid = 0.0; return 1
	return 0

## The frame cap for a display refreshing at `hz`. Battery saver and the lighter tiers: 30. A phone or tablet whose screen refreshes at 100 Hz or more (90 Hz screens are left alone: half of 90 would be choppy)
## is held to half of that, 60 for a 120 Hz screen: the art does not need more, and an uncapped game on such a screen runs hot and paces unevenly whenever it cannot reach the full rate. Unknown refresh (hz <= 0): no cap.
static func cap_for(hz: float, saver: bool, tier: int, mobile: bool) -> int:
	if saver or tier >= 1: return 30
	if mobile and hz >= 100.0: return int(round(hz * 0.5))
	return 0

static var _hz := -2.0
## The screen's refresh rate, asked once and only when a cap decision needs it (never during boot: apply_cap runs when a run begins or the tier changes).
static func display_hz() -> float:
	if _hz < -1.0: _hz = DisplayServer.screen_get_refresh_rate()
	return _hz

static func fps_cap() -> int:
	var mobile := OS.has_feature("mobile")
	return cap_for(display_hz() if (mobile and not Settings.battery_saver and Quality.tier < 1) else 0.0, Settings.battery_saver, Quality.tier, mobile)
static func apply_cap() -> void: Engine.max_fps = fps_cap()

# ------------------------------------------------------------------ remembering the tier between runs
## Without this every launch of a slow phone starts at full drawing and stutters for 8 s, then again for 8 s at the lighter tier, before the tier settles. Now a run that had to go lighter
## makes the next run start there; after GOOD_TO_RECOVER sessions of GOOD_SESSION_S seconds that held their tier, the next run tries one tier better (and goes back down at once if it was wrong).
const GOOD_TO_RECOVER := 3
const GOOD_SESSION_S := 120.0
## The tier a run starts at: never lower than what is already in force (tests and tools set tiers by hand).
static func start_tier(saved: int, current: int) -> int:
	return maxi(clampi(saved, 0, 2), clampi(current, 0, 2))
## The frame-rate guard raised the tier to `t` during a run: remember it and restart the count of good sessions.
static func note_raised(t: int) -> void:
	Settings.perf_start = maxi(Settings.perf_start, clampi(t, 0, 2)); Settings.perf_good = 0
## A run lasted GOOD_SESSION_S seconds without being raised. True when this lowered the saved tier (so the caller saves).
static func note_good_session() -> bool:
	if Settings.perf_start <= 0:
		var changed := Settings.perf_good != 0
		Settings.perf_good = 0
		return changed
	Settings.perf_good += 1
	if Settings.perf_good >= GOOD_TO_RECOVER:
		Settings.perf_start -= 1; Settings.perf_good = 0
	return true
