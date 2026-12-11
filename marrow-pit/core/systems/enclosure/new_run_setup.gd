class_name NewRunSetup
extends RefCounted
## Starting kennel: three pens and a small tutorial roster.

static func apply(state: CampaignState, reg: ContentRegistry) -> void:
	var pens: Array[Dictionary] = SaveCodec._migrate_1_to_2({})["pens"]
	for d: Dictionary in pens:
		state.pens.append(PenData.from_dict(d))
	state.hands = SaveCodec.default_hands()
	state.debt = 4500
	state.marks = 300
	var rng: RngStream = state.rng.stream("expedition")
	for species_id: String in ["creature.ash_hound", "creature.ash_hound", "creature.gutter_boar"]:
		var c: CreatureData = CreatureFactory.create(reg, state, species_id, rng)
		if c == null:
			continue
		c.age_weeks = int(float(c.lifespan_weeks) * 0.3)   # starters begin in their prime
		state.creatures.append(c)
		for pen: PenData in state.pens:
			var su: int = 0
			for rid: String in pen.resident_ids:
				su += state.find_creature(rid).size_su
			if su + c.size_su <= pen.size_su:
				pen.resident_ids.append(c.id)
				c.enclosure_id = pen.id
				break
