extends "res://tests/test_case.gd"
## Instant start (core/story_start.gd): the baked Young worlds load, and each one IS the world generation makes for its seed
## (if this fails after a simulation change, rebuild them: tools/gslot.sh $GODOT --headless --path . -s res://tools/story_bake.gd).

func _generated(sd: int) -> EcoSim:
	var s := EcoSim.new(); s.generate(sd)
	while s.tick < StoryStart.TICKS or s.stepping:          # sliced, the way the loading screen makes it
		if not s.stepping: s.step_begin()
		s.step_slice(8000)
	return s

func test_every_baked_world_loads_at_the_young_tick() -> void:
	for sd in StoryStart.SEEDS:
		check(StoryStart.has_baked(sd, StoryStart.TICKS), "seed %d is baked" % sd)
		var s := StoryStart.load_baked(sd, StoryStart.TICKS)
		check(s != null and s.tick == StoryStart.TICKS and s.seed_ == sd, "seed %d loads at tick %d" % [sd, StoryStart.TICKS])

func test_baked_world_is_the_generated_world() -> void:
	var sd: int = StoryStart.SEEDS[0]
	var baked := StoryStart.load_baked(sd, StoryStart.TICKS)
	var gen := _generated(sd)
	check(baked != null, "baked world loads")
	if baked == null: return
	check(StoryStart.fingerprint(baked) == StoryStart.fingerprint(gen), "fingerprint matches generation: %s vs %s" % [StoryStart.fingerprint(baked), StoryStart.fingerprint(gen)])
	check(var_to_bytes(baked.save_dict()) == var_to_bytes(gen.save_dict()), "the whole saved world (rng state included) matches generation")
	baked.step(); gen.step()
	check(StoryStart.fingerprint(baked) == StoryStart.fingerprint(gen), "and the two worlds stay the same one tick on")

func test_only_young_worlds_of_baked_seeds_skip_generation() -> void:
	check(not StoryStart.has_baked(StoryStart.SEEDS[0], 320), "a Mature world is generated")
	check(not StoryStart.has_baked(123457, StoryStart.TICKS), "a typed or random seed is generated")
	StoryStart.enabled = false
	check(StoryStart.load_baked(StoryStart.SEEDS[0], StoryStart.TICKS) == null, "the switch turns baking off")
	StoryStart.enabled = true

func test_title_preselects_a_baked_seed_only_for_the_quick_world() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for i in 10: check(StoryStart.pick_seed(rng) in StoryStart.SEEDS, "picked seed is baked")
	check(TitleScreen.default_depth(true) == 0, "a phone preselects the Young world (the baked one)")

func test_narrator_fills_every_token() -> void:
	var n := Narrator.new(2)
	var line := n.say("start", {"name": "Tib", "kind": "vole"})
	check(line != "" and not "{" in line, "start line filled: " + line)
	check(n.say("meal", {}) == "", "the narrator keeps quiet for a few seconds after speaking")
	check(n.say("death", {"name": "Tib"}, true) != "", "but a big moment always gets its line")
