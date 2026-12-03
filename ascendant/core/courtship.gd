class_name Courtship
extends RefCounted
## How each kind courts: one line shown on the mate prompt, so the choice of mate feels like the kind you are.
const LINES := {
	"vole": "A nervous trill at the runway mouth, and a gift of seed heads.",
	"hare": "A boxing dance under the moon, until one of you gives ground.",
	"reedgnaw": "A shared stick pushed into the dam: a promise to keep it up together.",
	"mole": "A tunnel dug toward the other's gallery, and a patient wait at the join.",
	"squirrel": "A chase through the branches ending at a cache shown, never given.",
	"stoat": "A wild tumbling dance that looks like a fight and is not.",
	"frog": "A call pitched to be heard over the whole chorus, answered once.",
	"toad": "A deep, slow trill from the same warm stone every night.",
	"weaver": "A plucked thread on the other's web, and a careful wait to be answered.",
	"ant": "A short flight out of the nest on a warm day, and a long life after.",
	"rook": "A bowed head, a bright find offered, and a lifelong pair-bond begun.",
	"kestrel": "A hovering display over the nest hole, and a mouse held out.",
	"skink": "A flicked tail and a slow circling on a sun-warmed rock.",
	"minnow": "A shimmering turn at the edge of the shoal, held until followed.",
	"pike": "A cautious approach by a hunter that, tonight, is not hunting.",
	"moonjelly": "Two pale lights drifting together until the pulses match.",
	"mossnail": "A slow trail laid beside the other's, and a patient touch of horns.",
	"abysscrab": "A claw-wave in the vent-glow, and a guarded gift of food.",
	"nightbat": "A chorus of clicks at the roost, each pitched to one listener.",
	"glowworm": "A thread of light dimmed and brightened in a pattern only one will read.",
	"seahorse": "A morning dance, tails linked, colours shifting in step.",
	"oarfish": "A long silver ribbon laid alongside another in the deep.",
	"snapper": "A lure left lying still beside the other's, shared and not snapped.",
	"porcupine": "A careful, quill-lowered approach, and a great deal of grunting.",
	"coconutcrab": "A shell-tapping duet at the tideline, and a borrowed home offered.",
	"cockroach": "A scent trail laid in the dark, followed by a flutter of antennae.",
}
static func line(arch: String) -> String:
	return str(LINES.get(arch, ""))
