class_name Quality
extends RefCounted
## How much drawing and simulation work the game does per frame. 0 full, 1 lighter, 2 lightest.
## PerfTier raises it when the frame rate stays low (once per level, for the rest of the app's life); the numbers below are what each level changes.
## Creature art is the cost: about 1.5 ms of GDScript per animal per draw, so the levers are how often it is redrawn and how many vertices it has.
static var tier := 0
const NEAR_DIST2 := [160000.0, 67600.0, 32400.0]    # squared distance from the screen centre within which an animal counts as "near": 400 / 260 / 180 px
const NEAR_IV := [0.0, 0.0, 0.033]            # seconds between art redraws of a near animal (0 = every frame); the player and animals fighting always redraw every frame
const FAR_IV := [0.033, 0.066, 0.1]           # ... of a far one: 30 / 15 / 10 Hz (its position still updates every frame)
const IDLE_IV := [0.05, 0.1, 0.15]            # ... of any animal standing still: 20 / 10 / 7 Hz
const ROWS_CAP := [9, 4, 3]                   # body-strip subdivisions across the body (the art asks for 3-5)
const PER_CAP := [9, 3, 2]                    # spline samples per control point (the art asks for 2-5)
const SEG_SCALE := [1.0, 0.75, 0.6]           # fewer segments in every dome
const RINGS := [3, 3, 2]                      # rings per dome
const LAYER_SLOW := [1.0, 1.6, 2.5]           # plants and structures redraw this many times less often
const SIM_SHARE := [1.0, 0.7, 0.5]            # share of the per-frame world-simulation time slice
const NAMES := ["full", "lighter", "lightest"]

static func set_tier(t: int) -> void:
	tier = clampi(t, 0, 2)
	PerfTier.apply_cap()

static func near_dist2() -> float: return NEAR_DIST2[tier]
static func near_iv() -> float: return NEAR_IV[tier]
static func far_iv() -> float: return FAR_IV[tier]
static func idle_iv() -> float: return IDLE_IV[tier]
static func rows_cap() -> int: return ROWS_CAP[tier]
static func per_cap() -> int: return PER_CAP[tier]
static func seg_scale() -> float: return SEG_SCALE[tier]
static func rings() -> int: return RINGS[tier]
static func layer_slow() -> float: return LAYER_SLOW[tier]
static func sim_share() -> float: return SIM_SHARE[tier]
static func label() -> String: return NAMES[tier]
