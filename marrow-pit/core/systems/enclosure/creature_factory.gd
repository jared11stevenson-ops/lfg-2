class_name CreatureFactory
extends RefCounted
## Builds new creatures from species content. Uses explicit RNG streams only.

static func create(reg: ContentRegistry, state: CampaignState, species_id: String, rng: RngStream) -> CreatureData:
	var sp: Dictionary = reg.get_entry("creature", species_id)
	if sp.is_empty():
		return null
	var c := CreatureData.new()
	c.id = state.new_id("c")
	c.species_id = species_id
	c.size_su = int(sp["size_su"])
	c.diet = str(sp["diet"])
	c.quality = snappedf(0.8 + rng.next_float() * 0.4, 0.01)
	var base: Dictionary = sp["base_stats"]
	for k: String in CreatureData.STAT_KEYS:
		c.stats[k] = maxi(0, int(base.get(k, 0)) + rng.range_int(-3, 3))
	c.lifespan_weeks = int(round(float(sp["lifespan_weeks"]) * (0.85 + rng.next_float() * 0.3)))
	return c
