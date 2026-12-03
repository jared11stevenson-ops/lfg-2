class_name FamineLines
extends RefCounted
## What hunger looks like for each kind, appended to the famine event.
const LINES := {
	"vole": "The seed stores in the runways are scraped bare.",
	"hare": "The warren grazes the same worn ground, and the young go thin.",
	"reedgnaw": "The pond's bark runs out and the lodge gnaws its own roof.",
	"mole": "The worms retreat below reach and the galleries go quiet.",
	"squirrel": "The caches are found empty, or not found at all.",
	"stoat": "The hunts come home with nothing, and the dens grow hard.",
	"frog": "The insects thin out and the evening chorus thins with them.",
	"toad": "Slow bodies, slow hunger: the toads sit and wait for what does not come.",
	"weaver": "The webs hang empty in the wind.",
	"ant": "The foragers return light, and the nest begins to cull its brood.",
	"rook": "The flock ranges further each day and loses its weakest on the way.",
	"kestrel": "The voles hide, the sky stays empty, and the hover-hunts fail.",
	"skink": "The insects are gone and the sun-stones stay cold.",
	"minnow": "The plankton bloom fails and the shoal drifts apart in search of it.",
	"pike": "The weed beds hold no small fish, and the pike turn on each other.",
	"moonjelly": "The drift brings nothing and the pale lights dim.",
	"mossnail": "The moss browns, and the slow herds begin the long walk to better ground.",
	"abysscrab": "No marine snow falls on the vent, and the claws turn on carcasses.",
	"nightbat": "The insects stay low and the colony roosts in a hungry silence.",
	"glowworm": "The cave-fly hatch fails and the lines hang unlit.",
	"seahorse": "The small shrimp thin out and the reed pairs fade.",
	"oarfish": "The krill rise somewhere else, and the long bodies follow.",
	"snapper": "No prey drifts by the lure, and the mud holds its breath.",
	"porcupine": "The bark is stripped as high as a quilled body can reach.",
	"coconutcrab": "The palms drop little, and the strand is picked clean.",
	"cockroach": "The crumbs run out, and the crowd turns on its own dead.",
}
static func line(arch: String) -> String:
	return str(LINES.get(arch, ""))
