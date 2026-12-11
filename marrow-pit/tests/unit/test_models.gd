extends TestCase

func test_creature_roundtrip() -> void:
	var c := CreatureData.new()
	c.id = "c_1"
	c.species_id = "creature.ash_hound"
	c.stats = {"might": 5}
	c.titles = ["Pit-Born"]
	c.grudges = {"c_2": 3}
	c.kills = 2
	var back: CreatureData = CreatureData.from_dict(c.to_dict())
	assert_eq(JSON.stringify(back.to_dict()), JSON.stringify(c.to_dict()))

func test_creature_elder_threshold() -> void:
	var c := CreatureData.new()
	c.lifespan_weeks = 40
	c.age_weeks = 29
	assert_true(not c.is_elder())
	c.age_weeks = 30
	assert_true(c.is_elder())

func test_campaign_ids_unique_and_findable() -> void:
	var s := CampaignState.new()
	var a: String = s.new_id("c")
	var b: String = s.new_id("c")
	assert_ne(a, b)
	var c := CreatureData.new()
	c.id = a
	s.creatures.append(c)
	assert_true(s.find_creature(a) != null)
	assert_true(s.find_creature("nope") == null)

func test_settings_clamp_and_roundtrip() -> void:
	var m := SettingsModel.new()
	m.set_text_scale(5.0)
	assert_eq(m.text_scale, 2.0)
	m.reduce_motion = true
	var m2 := SettingsModel.new()
	m2.from_dict(m.to_dict())
	assert_true(m2.reduce_motion)
	assert_eq(m2.text_scale, 2.0)
