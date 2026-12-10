class_name NemesisProse
extends RefCounted
## The chronicle's voice for feuds. Variant chosen from the rival's own numbers (nid, wins, rank), never from the simulation's random numbers.
const BORN := {
	"killed": ["A {sp} the {people} will come to call {name} brings down {victim}. It does not forget the taste.", "{name}, a {sp} with old blood on its muzzle, kills {victim} and lingers by the body, learning the scent of the line.", "The {sp} that killed {victim} is given a name by those who saw it: {name}."],
	"wounded": ["{name}, a {sp}, mauled {victim} and let them crawl away. It will want to finish what it began.", "A {sp} marks {victim} with its teeth and its smell. From now on it is {name}, and it is patient.", "{victim} escaped the jaws of a {sp}. The {sp} did not like that. They call it {name}."],
	"provoked": ["The {civ} will not forget the blow struck against them. Their champion {name} swears to answer it.", "{name}, champion of the {civ}, takes up the quarrel your line began.", "Among the {civ} a voice is raised against your blood: {name}, who has never lost a fight."],
	"war": ["War between the {civ} and your people brings a champion to the front: {name}.", "{name} of the {civ} has been sent to hunt the line that leads your people.", "The {civ} send {name}, their best, to end the war at its root: your blood."],
}
const VICTORY := ["{full} kills {victim} of generation {gen}. Its name grows.", "{victim} falls to {full}. The beasts of the land step aside for it now.", "Generation {gen} ends in the jaws of {full}. Somewhere an heir smells blood on the wind.", "{full} stands over {victim}. It is rank {rank} now, and it {learned}."]
const BEATEN := {
	"slay": ["Generation {gen} kills {name} at last. The feud is over, but its kin were watching.", "{name} dies under the line's teeth. The land is quieter for it.", "The {sp} called {name} is no more. Generation {gen} carries the story home."],
	"maim": ["Generation {gen} leaves {name} with {scar}. It limps away, hating.", "{name} escapes with {scar} and a grudge that will not heal.", "Maimed, {name} crawls into the dark. It will come back, and it will remember who did this."],
	"spare": ["Generation {gen} spares {name}. The {sp} stares a long moment and goes.", "Mercy: {name} is let go. Whether it remembers that kindly, no one can say.", "{name} is beaten and spared. The feud cools, a little."],
	"recruit": ["{name} bows its head to generation {gen}. The old enemy now walks with the line.", "Beaten and spared twice over, {name} swears itself to your blood.", "{name} joins the line. The {civ} will call it a traitor."],
	"fled": ["{name} breaks off, bleeding, and runs. It will return stronger, with {scar}.", "Hurt, {name} flees into the brush. Rank {rank} now: what does not kill it teaches it.", "{name} escapes again. They will start to call it {title}."],
}
const INHERIT := ["The heir of generation {gen} inherits a feud: {full} still hunts the line.", "Generation {gen} is born into a grudge. {full} has the family's scent.", "No one has to tell generation {gen} about {full}. The old scars in the den say enough."]
const INHERIT_NEW := ["The old line is gone, but {full} remembers the smell of your people. The blood feud passes on.", "A new line begins, and {full} is still out there, half-remembering."]

static func _pick(arr: Array, k: int) -> String:
	return str(arr[absi(k) % arr.size()])

static func _fill(t: String, n: Dictionary, extra: Dictionary = {}) -> String:
	var s := t.replace("{full}", Nemesis.full_name(n)).replace("{name}", str(n["name"])).replace("{sp}", str(n["sp_name"])).replace("{rank}", str(n["rank"]))
	s = s.replace("{civ}", str(n.get("civ_name", "")) if str(n.get("civ_name", "")) != "" else "clans").replace("{people}", "land").replace("{title}", str(n["title"]))
	var sc: Array = n["scars"]
	s = s.replace("{scar}", str(sc[sc.size() - 1]) if not sc.is_empty() else "a fresh scar")
	for k in extra: s = s.replace("{" + str(k) + "}", str(extra[k]))
	return s

static func born(n: Dictionary, cause: String) -> String:
	return _fill(_pick(BORN.get(cause, BORN["wounded"]), int(n["nid"])), n, {"victim": "one of your line"})

static func victory(n: Dictionary, victim: String, gen: int, learned: String) -> String:
	var t := _pick(VICTORY, int(n["wins"]) + int(n["nid"]))
	if learned != "": t = VICTORY[3]
	return _fill(t, n, {"victim": victim, "gen": gen, "learned": str(Nemesis.BEHAVIOUR_NAMES.get(learned, "waits"))})

static func beaten(n: Dictionary, choice: String, gen: int) -> String:
	return _fill(_pick(BEATEN.get(choice, BEATEN["slay"]), int(n["nid"]) + int(n["losses"])), n, {"gen": gen})

static func inherited(n: Dictionary, gen: int, new_line: bool) -> String:
	return _fill(_pick(INHERIT_NEW if new_line else INHERIT, int(n["nid"]) + gen), n, {"gen": gen})

static func rivalry(n: Dictionary, o: Dictionary) -> String:
	return "%s and %s both hunt your line, and each hates the name the other has made." % [n["name"], Nemesis.full_name(o)]

static func rival_dead(w: Dictionary, l: Dictionary) -> String:
	return "%s kills %s over the right to your blood. It inherits every grudge the dead one held." % [Nemesis.full_name(w), l["name"]]

## The death card's line when a rival killed you.
static func death_card(n: Dictionary) -> String:
	if int(n["wins"]) >= 2: return "%s again. It knows your line now; it will come for your heir." % Nemesis.full_name(n)
	return "%s will remember you, and it will come for your heir." % Nemesis.full_name(n)
