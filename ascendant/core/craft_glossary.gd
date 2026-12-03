class_name CraftGlossary
extends RefCounted
## What each craft (invention function) is for, in a sentence a player can use. Shown on the craft screen (C) under the selected problem.
const LINES := {
	"cut": "Slice food, hide and fibre: the first tool of most peoples.",
	"pierce": "Spears and points for hunting and defence at a distance.",
	"pound": "Crack, crush and flatten: hammers for nuts, shells and metal.",
	"dig": "Open soil for dens, roots and wells: the first step to burrow cities.",
	"bind": "Rope, cord and fastenings that tie other tools together.",
	"contain": "Vessels that carry and store water, food and seed.",
	"carry": "Slings, baskets and packs that move loads in comfort.",
	"roof": "Shelter against rain, sun and cold: the base of every village.",
	"float": "Rafts and floats that cross water and carry loads on it.",
	"trap": "Snares and pits that catch prey while you are elsewhere.",
	"preserve": "Drying, salting and caching so food lasts through lean seasons.",
	"sense": "Tripwires, markers and watch posts that warn before danger arrives.",
	"armor": "Guards and plating that turn blows aside.",
	"lever": "A bar that multiplies strength: the root of every machine.",
	"irrigate": "Channels and sluices that bring water to fields and homes.",
	"wheel": "Rollers and axles that move heavy loads a long way.",
	"kiln": "Controlled fire for pots, bricks and the first metals.",
	"engine": "Turns heat or flowing water into steady work.",
	"loom": "Weaves fibre or silk into cloth, sails and nets.",
	"circuit": "Controlled currents that carry signals and power.",
	"lens": "Bent glass or crystal that sees the very far and the very small.",
	"cell": "A power cell stores energy for lights, tools and machines.",
	"launcher": "A vehicle strong enough to climb out of the sky into orbit.",
	"mind_core": "A machine thinking engine: the road to transcendence.",
}

static func what(fid: String) -> String:
	return str(LINES.get(fid, ""))

## "your body needs dexterity 24%+, strength 30%+"
static func needs(fid: String) -> String:
	var f: Dictionary = Invention.FUNCS.get(fid, {})
	var parts := []
	for k in f.get("need", {}): parts.append("%s %d%%+" % [Memes.word_of(str(k)), int(round(100.0 * float(f["need"][k])))])
	return "" if parts.is_empty() else "Your body needs " + ", ".join(parts)
