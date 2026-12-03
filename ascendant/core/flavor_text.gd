class_name FlavorText
extends RefCounted
## Wording variety for recurring events, so a long run does not repeat itself. Variant 0 is the original wording; the others are chosen by the tick
## (never by the simulation's random numbers, so worlds play out exactly as before).
const DISASTERS := {
	"plague_end": ["The plague among the {sp} burns out", "The sickness leaves the {sp} as quietly as it came", "The {sp} bury their last dead of the plague", "The plague among the {sp} runs out of hosts"],
	"drought": ["A great drought parches the lands", "The rains fail and the ground cracks", "A dry year becomes a dry decade", "Rivers shrink to threads under a hard sun"],
	"flood": ["Floods drown the lowlands", "The rivers burst their banks and take the low ground", "Brown water covers the valleys", "A wall of water scours the plains"],
	"cold": ["A long cold snap grips the world", "Frost comes early and stays late", "The streams freeze to the bed", "A pale winter will not end"],
	"heat": ["A heat wave bakes the world", "The air shimmers and the ground burns the feet", "Days of killing heat settle over the land", "Shade becomes the only wealth"],
	"volcano": ["Volcanic ash dims the sun: a winter without summers", "A far mountain breaks open and the sky goes grey", "Ash drifts down like dirty snow", "The sun is a red coin behind the smoke"],
	"plague": ["A plague sweeps through the {sp}", "A wasting sickness spreads among the {sp}", "The {sp} fall to a fever that does not spare the strong", "Crowded and close, the {sp} pass a plague from den to den"],
	"impact": ["A great star falls: fire, ash and a long dark", "A burning stone tears the sky and the ground answers", "The sky flashes white and the horizon rises in fire", "Something enormous strikes the world and the dark that follows is long"],
	"famine": ["Famine grips {sp}", "Stores run empty and {sp} go hungry", "A hard year leaves {sp} with too little", "The granaries of {sp} are bare"],
	"extinction": ["{sp} are extinct", "The last of {sp} is gone", "No one will see {sp} again", "{sp} have vanished from the world"],
}
const DEATH_OLD := ["old age", "the slow end of a long life", "age caught up at last", "a quiet death in the den"]
const DEATH_KILLED := ["killed by a {k}", "torn down by a {k}", "lost a fight with a {k}", "taken by a {k}"]
## leader succession, by form of government
const SUCCESSION := {"queen": "takes the founding chamber after", "pair": "is paired into the lodge after", "elders": "is raised by the council after", "hierarchy": "rises through the ranks after",
	"alpha": "wins the challenge against", "chorus": "leads the evening chorus after", "matriline": "inherits the roost from"}

static func disaster(kind: String, tick: int, name: String = "") -> String:
	var v: Array = DISASTERS.get(kind, [])
	if v.is_empty(): return ""
	return str(v[(tick / 7) % v.size()]).replace("{sp}", name)

static func death(old_age: bool, killer: String, generation: int) -> String:
	if old_age: return str(DEATH_OLD[maxi(generation - 1, 0) % DEATH_OLD.size()])
	return str(DEATH_KILLED[maxi(generation - 1, 0) % DEATH_KILLED.size()]).replace("{k}", killer)

static func succession(gov: String) -> String:
	return str(SUCCESSION.get(gov, "succeeds"))

## The death card's full sentence (the chronicle uses the shorter clause from death())
const SENTENCE_OLD := ["You died of old age.", "You died at the slow end of a long life.", "Age caught up with you at last.", "You died quietly in the den, full of years."]
const SENTENCE_KILLED := ["You were killed by a {k}.", "You were torn down by a {k}.", "You lost a fight with a {k}.", "You were taken by a {k}."]
static func death_sentence(old_age: bool, killer: String, generation: int) -> String:
	var i := maxi(generation - 1, 0)
	if old_age: return str(SENTENCE_OLD[i % SENTENCE_OLD.size()])
	return str(SENTENCE_KILLED[i % SENTENCE_KILLED.size()]).replace("{k}", killer)
