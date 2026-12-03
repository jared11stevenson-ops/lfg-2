class_name Codex
extends RefCounted
## The glossary page of the F1 help overlay (Tab flips between Controls and Glossary): the words the game uses, in one place.
const ENTRIES := [
	["Ages", "Primitive", "Animals living off the land with the first crafts."],
	["Ages", "Settled", "A people with homes, stores and a first shared way of life."],
	["Ages", "Engineered", "Canals, forges and organised work; wonders become possible."],
	["Ages", "Industrial", "Machines and cities; industry begins to foul the world."],
	["Ages", "Electric", "Power and signals; research speeds up for those who can wire a realm."],
	["Ages", "Orbital", "Rockets are possible: the race to the sky is on."],
	["Ages", "Ascendant", "A people that has passed beyond the world's story."],
	["Ambitions", "Trade and tribute", "Seeks wealth and allies; peaceful and slow to anger."],
	["Ambitions", "Conquest", "Seeks land and obedience by force; quick to raid."],
	["Ambitions", "Research", "Seeks knowledge first; strong in crafts, weak in numbers."],
	["Ambitions", "Vassal", "A people beaten in war that now pays for peace to its conqueror."],
	["Ambitions", "Tribute", "What a vassal pays its overlord; the vassal also learns more slowly."],
	["Ambitions", "Unrest", "Anger inside a people: hunger and debt raise it, and it can break a realm."],
	["Ambitions", "Wealth", "A people's treasury: works and rivalries cost it, and debt stalls research."],
	["Relations", "Friendly", "Warm toward you: trades, shares ideas, may swear an alliance."],
	["Relations", "Hostile", "Cold toward you: raids are likely when it feels strong."],
	["Relations", "Ally", "Sworn to defend you and to be defended."],
	["Relations", "Pact", "A trade pact: both of you earn more for a time."],
	["Relations", "Embargo", "Trade is cut off, and neither side forgets it."],
	["Speech", "Echo-chirps", "Sound made and read by hearing: bats and other echolocators."],
	["Speech", "Scent trails", "Chemical signals: ants, many insects and crawlers."],
	["Speech", "Ground tremors", "Vibration through soil or web: spiders, worms, moles."],
	["Speech", "Light pulses", "Glow signals in the dark: glow-worms, some jellies."],
	["Speech", "Song and call", "Voice: birds, frogs and others that sing."],
	["Speech", "Gesture and sight", "Posture, display and hands: those with good eyes and limbs."],
	["Customs", "Group", "Needs a people of some size: feasts, age-sets, shared hearths."],
	["Customs", "Hands", "Needs a body that can handle things: ledgers, oath-stones, tools."],
	["Customs", "Wings", "Needs flight: sky pilgrimages and sky watches."],
	["Customs", "Burrowing", "Needs a body that digs: deep hearths, nest guilds."],
	["Customs", "Smell, tremor, glow", "A strong sense of it: scent signatures, tremor drums, light vigils."],
	["Customs", "Water", "Needs an aquatic life: tide tables."],
	["Evolution", "Senses view", "The screen shows what your body senses: echo rings, scent, tremors (N toggles)."],
	["Evolution", "Route", "A long road that raises a body's limits (see an animal's People panel)."],
	["Evolution", "Gates", "Mind, hands, numbers, culture: all four must hold before a kind awakens."],
]
const CATEGORIES := ["Ages", "Ambitions", "Relations", "Speech", "Customs", "Evolution"]

static func in_category(cat: String) -> Array:
	return ENTRIES.filter(func(e): return e[0] == cat)
