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

static func fps_cap() -> int: return 30 if (Settings.battery_saver or Quality.tier >= 1) else 0
static func apply_cap() -> void: Engine.max_fps = fps_cap()
