class_name Epitaphs
extends RefCounted
## One line per kind, shown on the death card under the cause of death.
const LINES := {
	"vole": "The grass closes over another small life, and the runways stay busy.",
	"hare": "The watch posts of the warren fall quiet, then another sentinel takes the ridge.",
	"reedgnaw": "The dam holds. The pond does not need you to be there to stay.",
	"mole": "Down in the dark the gallery you dug goes on, and someone else will use it.",
	"squirrel": "Somewhere a cache you forgot will sprout into a tree.",
	"stoat": "The hunt goes on in other bodies; your kits already know the trail.",
	"frog": "Tonight the chorus is one voice short and no one but you will notice.",
	"toad": "The pond remembers its own, and the stone by the burrow stays warm a little longer.",
	"weaver": "The web you spun still trembles with the last of the morning wind.",
	"ant": "A single worker falls; the colony closes over the gap and marches on.",
	"rook": "The flock mourns loudly, and every young rook learns the lesson you taught.",
	"kestrel": "Your long gaze goes dark; the thermal that held you still rises.",
	"skink": "The sun still warms your stone, and another skink takes it.",
	"porcupine": "A tree gnawed bare, a den of quills: you leave a wall behind.",
	"minnow": "The school turns without you, thousands of bodies as one, and does not notice the gap.",
	"pike": "The weed bed lies still where you waited, and something small drifts by, unaware.",
	"moonjelly": "You come apart in the tide as softly as you came, one more pale light on the water.",
	"mossnail": "Your shell stays where you left it, a slow citadel that will outlast the moss.",
	"abysscrab": "The vent glows on in the dark, and your claws, loosened, drop to the floor.",
	"nightbat": "A faint echo goes out of the cave for the last time, and the roost listens.",
	"seahorse": "Your tail loosens from the reed, and the pair you kept returns alone.",
	"oarfish": "A silver ribbon drifts down and out of sight, and the current closes behind it.",
	"snapper": "The mud keeps its shape where you lay, and the lure lies still.",
	"coconutcrab": "An old shell, a thick claw and a palm you climbed: you leave a home for the next to borrow.",
	"cockroach": "A tiny body in a crack, and the whole crowd carries on as if nothing had changed.",
	"glowworm": "One small light goes out in the cave roof, and the constellation holds.",
}
static func line(arch: String) -> String:
	return str(LINES.get(arch, ""))
