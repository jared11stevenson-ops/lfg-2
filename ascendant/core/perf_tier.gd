class_name PerfTier
extends RefCounted
## Adaptive performance: watches the frame rate and asks for lighter settings when it stays low. Pure logic; the play scene applies the answer.
var acc := 0.0
var frames := 0
var low_seconds := 0.0
var fps := 60.0
var asked := false

## Feed every frame. Returns true when "go lighter" is recommended (once).
func sample(dt: float) -> bool:
	acc += dt; frames += 1
	if acc < 1.0: return false
	fps = float(frames) / acc; acc = 0.0; frames = 0
	low_seconds = low_seconds + 1.0 if fps < 24.0 else maxf(low_seconds - 1.0, 0.0)
	if low_seconds >= 8.0 and not asked:
		asked = true; return true
	return false

static func fps_cap() -> int: return 30 if Settings.battery_saver else 0
static func apply_cap() -> void: Engine.max_fps = fps_cap()
