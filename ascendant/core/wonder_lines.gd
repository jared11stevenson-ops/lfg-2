class_name WonderLines
extends RefCounted
## One sentence per wonder, added to the event when a people completes it.
const LINES := {
	"great_granary": "Its vaults will feed the realm through the worst winter anyone can imagine.",
	"lighthouse": "A fire at the water's edge: every traveller now knows where the harbour is.",
	"hall_of_echoes": "Every whisper in the hall comes back a little wiser than it went in.",
	"great_bulwark": "A wall so thick that the realm stops counting the days since the last raid.",
	"deep_archive": "Everything ever learned is shelved here, safe from fire and from forgetting.",
	"grand_exchange": "Every people's goods meet under one roof, and prices become a language.",
	"sky_loom": "Threads strung toward the clouds: cloth, rope and a road for the wind.",
	"engine_cathedral": "The great engine hums like a held breath, and the whole city keeps time to it.",
	"lens_observatory": "The very far and the very small become the same size: knowable.",
	"voice_grid": "Every voice in the realm now travels at the speed of the wire.",
	"cell_garden": "Rows of cells drink the light and hand it back as work.",
	"skyhook": "A line from the ground to the sky: the first step off the world is a staircase.",
	"mind_orrery": "A machine that models the world and, quietly, the mind that models it.",
}
static func line(id: String) -> String:
	return str(LINES.get(id, ""))
