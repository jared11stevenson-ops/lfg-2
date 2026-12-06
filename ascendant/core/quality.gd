class_name Quality
extends RefCounted
## How much drawing and simulation work the game does per frame. 0 full, 1 lighter, 2 lightest.
## PerfTier raises it when the frame rate stays low (once per level, for the rest of the app's life); the numbers below are what each level changes.
static var tier := 0
const FAR_STRIDE := [3, 2, 3]                 # animals beyond the "near" distance redraw their art every Nth frame (their position still updates every frame)
const NEAR_DIST2 := [360000.0, 90000.0, 40000.0]     # squared distance within which an animal redraws every frame: 600 / 300 / 200 px from the screen centre
const LAYER_SLOW := [1.0, 1.6, 2.5]           # plants and structures redraw this many times less often
const SIM_SHARE := [1.0, 0.7, 0.5]            # share of the per-frame world-simulation time slice
const NAMES := ["full", "lighter", "lightest"]

static func set_tier(t: int) -> void:
	tier = clampi(t, 0, 2)
	PerfTier.apply_cap()

static func far_stride() -> int: return FAR_STRIDE[tier]
static func near_dist2() -> float: return NEAR_DIST2[tier]
static func layer_slow() -> float: return LAYER_SLOW[tier]
static func sim_share() -> float: return SIM_SHARE[tier]
static func label() -> String: return NAMES[tier]
