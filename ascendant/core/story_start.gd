class_name StoryStart
extends RefCounted
## Instant start: the Young world (120 ticks of pre-history) of a few fixed seeds is baked into the game as a compressed checkpoint, so a first New World
## starts the moment the player taps Begin instead of after the generation screen. The baked world IS the world generation makes for that seed
## (tests/test_story.gd regenerates one and compares fingerprints; tools/story_bake.gd rebuilds them when the simulation changes).
## Nothing is read at boot: the file is opened only when the player starts a new world with a baked seed. Any failure falls back to normal generation.

static var enabled := true          # tools/instant_start_time.gd baked=0 switches it off to time the old path
const DIR := "res://assets/story/"
const SEEDS := [7, 4242, 31337]
const TICKS := 120

static func path_for(seed_: int) -> String: return DIR + "young_%d.ckpt" % seed_

static func has_baked(seed_: int, ticks: int) -> bool:
	return ticks == TICKS and seed_ in SEEDS and FileAccess.file_exists(path_for(seed_))

## The baked world for `seed_`, or null (not baked, unreadable, or not at the expected tick).
static func load_baked(seed_: int, ticks: int) -> EcoSim:
	if not enabled or "--no-baked" in OS.get_cmdline_user_args() or not has_baked(seed_, ticks): return null          # --no-baked: tools time the old path
	var f := FileAccess.open_compressed(path_for(seed_), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null: return null
	var d = f.get_var(false)
	f.close()
	if typeof(d) != TYPE_DICTIONARY: return null
	var s := EcoSim.new()
	s.load_dict(d)
	if s.tick != ticks or s.seed_ != seed_ or s.stepping: return null
	return s

static func bake(seed_: int, out_path: String) -> bool:
	var s := EcoSim.new(); s.generate(seed_)
	while s.tick < TICKS or s.stepping:
		if not s.stepping: s.step_begin()
		s.step_slice(50000)
	var f := FileAccess.open_compressed(out_path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null: return false
	f.store_var(s.save_dict(), false); f.close()
	return true

## A short fingerprint of a world (tick, deme count, total population, species count), to check a baked world against a freshly generated one.
static func fingerprint(s: EcoSim) -> String:
	var demes := 0; var pop := 0.0
	for r in s.pops.size():
		for d in s.pops[r]: demes += 1; pop += float(d["n"])
	return "t%d d%d p%.2f s%d c%d" % [s.tick, demes, pop, s.species.size(), s.civs.size()]

## First run on this device (no minute of play yet): the New World screen offers a baked seed, and the story runs in full.
static func first_run() -> bool: return Profile.life("run_seconds") < 60.0

static func pick_seed(rng: RandomNumberGenerator) -> int: return SEEDS[rng.randi() % SEEDS.size()]
