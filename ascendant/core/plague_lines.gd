class_name PlagueLines
extends RefCounted
## What a plague looks like to each kind, appended to the plague event.
const LINES := {
	"vole": "Fever runs along the runways faster than any vole can.",
	"hare": "The warren coughs, and the sentinels cannot keep the sick from the sound.",
	"reedgnaw": "The lodge fills with the sick, and the dam goes unmended.",
	"mole": "The galleries carry it from burrow to burrow in the dark.",
	"squirrel": "It travels branch to branch, and every shared cache spreads it.",
	"stoat": "Litters sicken in the dens and the hunters limp home to them.",
	"frog": "A silent, spreading rot in the pond, and the chorus goes ragged.",
	"toad": "Skin sores spread through the damp stones where they sit together.",
	"weaver": "Webs sag with sickened bodies, and the silk turns grey.",
	"ant": "The nest's own closeness feeds it, and the workers cannot stop carrying it.",
	"rook": "The roost coughs through the night, and the flock thins by morning.",
	"kestrel": "Even the lone hunters weaken, and the thermals carry fewer wings.",
	"skink": "Scaled bodies lie sluggish on the stones, too cold to flee it.",
	"minnow": "The shoal turns as one, and the sickness turns with it.",
	"pike": "The weed beds hold only slow, pale hunters.",
	"moonjelly": "The lights in the drift flicker and go out in clusters.",
	"mossnail": "Slime trails carry it from shell to shell, slowly, certainly.",
	"abysscrab": "Down in the vent-warmth it spreads where the claws crowd for food.",
	"nightbat": "The roost is too close to hide in, and the clicks fall quiet.",
	"glowworm": "Lines of light go dark one after another across the roof.",
	"seahorse": "The pairs fade together, tails still linked.",
	"oarfish": "Silver bodies rise sick and drift into the shallows.",
	"snapper": "Even the lure-fish sicken, and the mud flats grow still.",
	"porcupine": "Quills offer no defence against what comes in on the breath.",
	"coconutcrab": "It leaps from shell to shell at the shared carcass, and the strand is littered.",
	"cockroach": "It runs through the walls as fast as the crowd can run.",
}
static func line(arch: String) -> String:
	return str(LINES.get(arch, ""))
static func text(arch: String, tick: int, name: String) -> String:
	return (FlavorText.disaster("plague", tick, name) + ". " + line(arch)).strip_edges()
