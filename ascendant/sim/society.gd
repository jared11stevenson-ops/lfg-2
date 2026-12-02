class_name Society
extends RefCounted
## Each founding species lineage lives by its own society profile, taken from how its real-world equivalent lives
## (docs/STUDY_NOTES_SOCIETIES.md): who leads, how it grows, how it makes its living, how it fights, and what it invents.
## Profiles change the simulation's mechanics (see Civ), they are not cosmetic labels.
##
## governance  : none | queen | pair | elders | hierarchy | alpha | chorus | matriline
##               leaders are real only where the animals have them (ant workers decide by pheromone feedback, not by order)
## growth      : bud (colony splits and spreads fast) | hold (solitary territories, slow to spread) | family (kin groups)
##               colony (communal sites) | school | drift | water (tied to ponds) | herd (mobile) | dense (packed runways)
## war         : raid_absorb | cannibal | mobbing | tribute | territorial | avoid | withdraw | armoured | reciprocal
## bonus keys  : pop expand atk def wealth research trade food (multipliers; 1.0 = baseline)
## ladder      : six cultural innovations, one per era above Primitive: [name, stat, +amount]; each unlocks when the era is reached.
## fn          : functions this people tries to invent first (anatomy + habit)

const PROFILES := {
	"ant": {"title": "queen", "gov": "queen", "rules": false, "growth": "bud", "war": "raid_absorb", "bonus": {"pop": 1.6, "expand": 1.6, "atk": 1.2, "def": 0.9, "wealth": 1.0, "research": 0.8, "trade": 0.7, "food": 1.1},
		"fn": ["carry", "preserve", "contain", "dig", "sense"],
		"ladder": [["pheromone trail lanes", "trade", 0.3], ["fungus gardens", "food", 0.25], ["climate-engineered mounds", "pop", 0.25], ["living bridges and rafts", "expand", 0.3], ["supercolony logistics", "wealth", 0.3], ["swarm foundries", "research", 0.4]]},
	"weaver": {"title": "", "gov": "none", "rules": false, "growth": "hold", "war": "cannibal", "bonus": {"pop": 0.5, "expand": 0.6, "atk": 0.9, "def": 1.2, "wealth": 1.1, "research": 1.3, "trade": 0.6, "food": 1.0},
		"fn": ["bind", "trap", "sense", "carry", "float"],
		"ladder": [["orb lattice", "food", 0.25], ["knockdown snares", "atk", 0.3], ["silk looms", "wealth", 0.3], ["vibration grids", "def", 0.3], ["balloon dispersal", "expand", 0.5], ["silk-lattice minds", "research", 0.5]]},
	"glowworm": {"title": "", "gov": "none", "rules": false, "growth": "hold", "war": "cannibal", "bonus": {"pop": 0.6, "expand": 0.5, "atk": 0.7, "def": 1.0, "wealth": 1.2, "research": 0.9, "trade": 0.5, "food": 1.2},
		"fn": ["trap", "sense", "bind", "contain"],
		"ladder": [["snare lines", "food", 0.3], ["glow lures", "wealth", 0.3], ["poisoned mucus beads", "atk", 0.3], ["cavern constellations", "trade", 0.4], ["tended light farms", "pop", 0.3], ["bio-luminous networks", "research", 0.5]]},
	"rook": {"title": "elder flock", "gov": "elders", "rules": false, "growth": "colony", "war": "mobbing", "bonus": {"pop": 1.0, "expand": 1.0, "atk": 0.9, "def": 1.1, "wealth": 1.0, "research": 1.4, "trade": 1.2, "food": 1.0},
		"fn": ["pierce", "lever", "carry", "trap", "preserve"],
		"ladder": [["hooked stick tools", "research", 0.3], ["planned caches", "food", 0.3], ["communal rookeries", "pop", 0.3], ["tool schools", "research", 0.4], ["wire and metal tools", "atk", 0.3], ["aerial logistics", "trade", 0.5]]},
	"kestrel": {"title": "", "gov": "none", "rules": false, "growth": "hold", "war": "territorial", "bonus": {"pop": 0.5, "expand": 0.8, "atk": 1.3, "def": 1.0, "wealth": 0.9, "research": 1.0, "trade": 0.7, "food": 1.1},
		"fn": ["pierce", "sense", "armor"],
		"ladder": [["hover hunting posts", "food", 0.3], ["surplus caches", "wealth", 0.2], ["cliff eyries", "def", 0.3], ["thermal roads", "expand", 0.3], ["range mapping", "research", 0.4], ["strike wings", "atk", 0.4]]},
	"reedgnaw": {"title": "founding pair", "gov": "pair", "rules": true, "growth": "family", "war": "territorial", "bonus": {"pop": 1.1, "expand": 1.0, "atk": 0.9, "def": 1.1, "wealth": 1.3, "research": 1.0, "trade": 1.0, "food": 1.0},
		"fn": ["float", "contain", "irrigate", "cut", "carry", "roof"],
		"ladder": [["lodges", "pop", 0.2], ["dams and ponds", "food", 0.3], ["canal roads", "trade", 0.4], ["winter food rafts", "food", 0.3], ["pond cities", "pop", 0.3], ["hydro works", "research", 0.5]]},
	"mole": {"title": "", "gov": "none", "rules": false, "growth": "hold", "war": "territorial", "bonus": {"pop": 0.7, "expand": 0.7, "atk": 1.0, "def": 1.3, "wealth": 1.0, "research": 1.0, "trade": 0.5, "food": 1.2},
		"fn": ["dig", "preserve", "contain", "sense"],
		"ladder": [["tunnel networks", "trade", 0.2], ["live worm larders", "food", 0.4], ["deep chambers", "def", 0.3], ["venom stores", "atk", 0.3], ["gallery cities", "pop", 0.4], ["bore works", "research", 0.4]]},
	"vole": {"title": "", "gov": "none", "rules": false, "growth": "dense", "war": "territorial", "bonus": {"pop": 1.3, "expand": 1.0, "atk": 0.7, "def": 0.9, "wealth": 0.9, "research": 0.9, "trade": 1.0, "food": 1.0},
		"fn": ["dig", "bind", "carry", "preserve"],
		"ladder": [["runway networks", "trade", 0.3], ["grass nests", "pop", 0.2], ["burrow clusters", "def", 0.2], ["seed stores", "food", 0.3], ["scent-mark maps", "research", 0.3], ["packed warren cities", "pop", 0.4]]},
	"squirrel": {"title": "", "gov": "hierarchy", "rules": true, "growth": "family", "war": "territorial", "bonus": {"pop": 0.8, "expand": 1.0, "atk": 0.9, "def": 1.0, "wealth": 1.3, "research": 1.1, "trade": 1.1, "food": 1.1},
		"fn": ["carry", "preserve", "bind", "roof", "trap"],
		"ladder": [["twig dreys", "pop", 0.2], ["scatter caches", "wealth", 0.3], ["midden stores", "food", 0.3], ["canopy roads", "trade", 0.4], ["spatial memory ledgers", "research", 0.4], ["canopy cities", "pop", 0.4]]},
	"stoat": {"title": "alpha", "gov": "alpha", "rules": true, "growth": "hold", "war": "tribute", "bonus": {"pop": 0.6, "expand": 1.0, "atk": 1.5, "def": 1.0, "wealth": 0.8, "research": 0.9, "trade": 0.6, "food": 1.0},
		"fn": ["pierce", "cut", "trap", "armor"],
		"ladder": [["den seizure", "pop", 0.2], ["prey caches", "food", 0.3], ["pack hunts", "atk", 0.4], ["tribute raids", "wealth", 0.4], ["hunting grounds registry", "research", 0.3], ["war bands", "atk", 0.5]]},
	"hare": {"title": "", "gov": "none", "rules": false, "growth": "herd", "war": "avoid", "bonus": {"pop": 1.0, "expand": 1.4, "atk": 0.5, "def": 0.9, "wealth": 0.8, "research": 0.9, "trade": 1.1, "food": 1.0},
		"fn": ["sense", "carry", "float"],
		"ladder": [["shared forms", "def", 0.2], ["thumping alarm drums", "def", 0.3], ["herd migrations", "expand", 0.4], ["pasture rotation", "food", 0.3], ["signal relays", "trade", 0.4], ["swift couriers", "research", 0.3]]},
	"frog": {"title": "chorus", "gov": "chorus", "rules": false, "growth": "water", "war": "avoid", "bonus": {"pop": 1.1, "expand": 0.8, "atk": 0.5, "def": 1.0, "wealth": 0.9, "research": 1.0, "trade": 1.2, "food": 1.0},
		"fn": ["contain", "float", "preserve", "sense"],
		"ladder": [["chorus pools", "trade", 0.3], ["foam nurseries", "pop", 0.3], ["toxin stores", "def", 0.4], ["tadpole carriers", "expand", 0.3], ["call codes", "research", 0.4], ["engineered wetlands", "food", 0.4]]},
	"toad": {"title": "", "gov": "none", "rules": false, "growth": "water", "war": "avoid", "bonus": {"pop": 0.9, "expand": 0.7, "atk": 0.6, "def": 1.2, "wealth": 0.9, "research": 0.9, "trade": 0.9, "food": 1.0},
		"fn": ["dig", "contain", "armor"],
		"ladder": [["natal pond rites", "pop", 0.2], ["burrow refuges", "def", 0.3], ["kin-call roll", "trade", 0.3], ["poison glands", "def", 0.4], ["moist roads", "expand", 0.3], ["pond works", "food", 0.3]]},
	"skink": {"title": "", "gov": "none", "rules": false, "growth": "hold", "war": "territorial", "bonus": {"pop": 0.7, "expand": 0.8, "atk": 1.0, "def": 1.1, "wealth": 0.9, "research": 0.9, "trade": 0.6, "food": 1.0},
		"fn": ["dig", "armor", "contain"],
		"ladder": [["basking stones", "food", 0.2], ["guarded nests", "pop", 0.2], ["display grounds", "def", 0.3], ["burrow galleries", "def", 0.3], ["heat stores", "wealth", 0.3], ["sun-engines", "research", 0.4]]},
	"minnow": {"title": "", "gov": "none", "rules": false, "growth": "school", "war": "avoid", "bonus": {"pop": 1.3, "expand": 1.2, "atk": 0.3, "def": 1.2, "wealth": 0.8, "research": 0.8, "trade": 1.0, "food": 1.0},
		"fn": ["sense", "float", "contain"],
		"ladder": [["synchronised schools", "def", 0.4], ["shared lookout rotation", "def", 0.3], ["current-riding migration", "expand", 0.3], ["reed nurseries", "pop", 0.3], ["lateral-line networks", "research", 0.4], ["school cities", "pop", 0.4]]},
	"pike": {"title": "", "gov": "none", "rules": false, "growth": "hold", "war": "cannibal", "bonus": {"pop": 0.4, "expand": 0.7, "atk": 1.4, "def": 0.9, "wealth": 0.8, "research": 0.9, "trade": 0.5, "food": 1.0},
		"fn": ["pierce", "trap", "sense"],
		"ladder": [["ambush lies", "food", 0.3], ["territory marks", "def", 0.2], ["weed-bed hides", "pop", 0.2], ["driven hunts", "atk", 0.4], ["pool registries", "research", 0.3], ["deepwater strongholds", "def", 0.4]]},
	"moonjelly": {"title": "", "gov": "none", "rules": false, "growth": "drift", "war": "avoid", "bonus": {"pop": 1.2, "expand": 1.3, "atk": 0.5, "def": 0.8, "wealth": 0.8, "research": 0.7, "trade": 0.7, "food": 1.1},
		"fn": ["sense", "float", "trap"],
		"ladder": [["zooid colonies", "pop", 0.3], ["tentacle batteries", "atk", 0.4], ["light lures", "food", 0.3], ["current rafts", "expand", 0.4], ["colony division of labour", "wealth", 0.4], ["colonial minds", "research", 0.5]]},
	"mossnail": {"title": "", "gov": "none", "rules": false, "growth": "hold", "war": "withdraw", "bonus": {"pop": 0.8, "expand": 0.5, "atk": 0.2, "def": 1.8, "wealth": 1.0, "research": 0.8, "trade": 0.6, "food": 1.1},
		"fn": ["contain", "roof", "armor", "preserve"],
		"ladder": [["mucus trails", "trade", 0.3], ["sealed shells", "def", 0.4], ["lime-working", "pop", 0.3], ["moist terraces", "food", 0.3], ["shell vaults", "wealth", 0.4], ["calcium engineering", "research", 0.4]]},
	"abysscrab": {"title": "", "gov": "hierarchy", "rules": true, "growth": "hold", "war": "armoured", "bonus": {"pop": 0.8, "expand": 0.7, "atk": 1.1, "def": 1.4, "wealth": 1.1, "research": 1.0, "trade": 1.0, "food": 1.0},
		"fn": ["armor", "contain", "carry", "pound"],
		"ladder": [["shell and anemone kits", "def", 0.3], ["shell exchange chains", "trade", 0.3], ["decorated camouflage", "def", 0.3], ["bacteria farms on the setae", "food", 0.4], ["vent works", "wealth", 0.4], ["claw foundries", "research", 0.4]]},
	"nightbat": {"title": "matriline", "gov": "matriline", "rules": false, "growth": "colony", "war": "reciprocal", "bonus": {"pop": 1.1, "expand": 1.2, "atk": 0.8, "def": 0.9, "wealth": 1.0, "research": 1.2, "trade": 1.4, "food": 1.0},
		"fn": ["sense", "preserve", "carry", "roof"],
		"ladder": [["maternity roosts", "pop", 0.3], ["blood and fruit sharing ledgers", "trade", 0.4], ["echo maps", "research", 0.4], ["cave cities", "pop", 0.4], ["night markets", "wealth", 0.4], ["resonant networks", "research", 0.5]]},
	"seahorse": {"title": "pair", "gov": "pair", "rules": false, "growth": "hold", "war": "avoid", "bonus": {"pop": 0.7, "expand": 0.5, "atk": 0.3, "def": 1.3, "wealth": 0.9, "research": 1.0, "trade": 0.8, "food": 1.1},
		"fn": ["bind", "sense", "float", "contain"],
		"ladder": [["tail holdfast anchors", "def", 0.3], ["morning greeting dances", "trade", 0.4], ["brood-pouch nurseries", "pop", 0.4], ["camouflaged meadows", "def", 0.4], ["tide-borne dispersal", "expand", 0.5], ["tended seagrass farms", "food", 0.4]]},
	"oarfish": {"title": "", "gov": "none", "rules": false, "growth": "drift", "war": "avoid", "bonus": {"pop": 0.6, "expand": 1.4, "atk": 0.4, "def": 0.8, "wealth": 0.8, "research": 1.1, "trade": 0.6, "food": 1.1},
		"fn": ["sense", "float", "preserve"],
		"ladder": [["plankton drift lines", "food", 0.3], ["deep crest beacons", "trade", 0.4], ["ribbon-swim migrations", "expand", 0.4], ["abyssal oracles of the deep", "research", 0.4], ["bioluminescent fin signals", "trade", 0.4], ["pelagic wanderer courts", "pop", 0.3]]},
	"snapper": {"title": "", "gov": "none", "rules": false, "growth": "hold", "war": "territorial", "bonus": {"pop": 0.4, "expand": 0.5, "atk": 1.4, "def": 1.5, "wealth": 0.7, "research": 1.2, "trade": 0.4, "food": 1.2},
		"fn": ["trap", "pound", "armor", "bind"],
		"ladder": [["worm-tongue lures", "food", 0.4], ["mud-bank ambush lies", "def", 0.3], ["buried clutch grounds", "pop", 0.3], ["living-rock shells", "def", 0.5], ["river toll gates", "wealth", 0.5], ["century memory records", "research", 0.6]]},
	"porcupine": {"title": "", "gov": "none", "rules": false, "growth": "hold", "war": "withdraw", "bonus": {"pop": 0.5, "expand": 0.7, "atk": 0.4, "def": 1.6, "wealth": 0.9, "research": 1.0, "trade": 0.8, "food": 1.0},
		"fn": ["armor", "dig", "carry", "preserve"],
		"ladder": [["rock dens", "def", 0.3], ["quill barricades", "def", 0.5], ["bark and bud stores", "food", 0.3], ["salt lick routes", "trade", 0.5], ["winter den colonies", "pop", 0.4], ["quill-wrought works", "research", 0.5]]},
	"coconutcrab": {"title": "", "gov": "none", "rules": false, "growth": "hold", "war": "armoured", "bonus": {"pop": 0.6, "expand": 0.6, "atk": 1.3, "def": 1.3, "wealth": 1.0, "research": 1.1, "trade": 0.7, "food": 1.2},
		"fn": ["cut", "armor", "carry", "dig", "preserve"],
		"ladder": [["borrowed-shell homes", "def", 0.3], ["palm caches", "food", 0.3], ["claw-forged tools", "atk", 0.3], ["tide-line scavenging routes", "trade", 0.3], ["burrow vaults", "pop", 0.3], ["crushing works", "research", 0.4]]},
	"cockroach": {"title": "", "gov": "none", "rules": false, "growth": "colony", "war": "avoid", "bonus": {"pop": 1.4, "expand": 1.3, "atk": 0.5, "def": 1.1, "wealth": 0.9, "research": 0.9, "trade": 1.0, "food": 1.4},
		"fn": ["preserve", "dig", "carry", "sense", "contain"],
		"ladder": [["crevice harborages", "pop", 0.3], ["scrap-eating economy", "food", 0.4], ["quorum councils", "research", 0.3], ["pheromone road networks", "trade", 0.4], ["sealed larder walls", "def", 0.3], ["tolerant industry", "wealth", 0.4]]},
}

## A lineage keeps its founding archetype's profile even after it speciates (species["arch"]); unknown lineages fall back by body plan.
const BP_FALLBACK := {Genome.BP.QUAD: "vole", Genome.BP.AMPHIB: "frog", Genome.BP.ARACH: "weaver", Genome.BP.INSECT: "ant", Genome.BP.AVIAN: "rook",
	Genome.BP.REPTILE: "skink", Genome.BP.FISH: "minnow", Genome.BP.MEDUSA: "moonjelly", Genome.BP.MOLLUSC: "mossnail", Genome.BP.CRUST: "abysscrab",
	Genome.BP.BAT: "nightbat", Genome.BP.WORM: "glowworm", Genome.BP.SEAHORSE: "seahorse", Genome.BP.TURTLE: "snapper", Genome.BP.LANDCRAB: "coconutcrab"}

static func id_for(arch: String, bp: int) -> String:
	if PROFILES.has(arch): return arch
	return BP_FALLBACK.get(bp, "vole")

static func profile(civ: Dictionary) -> Dictionary:
	return PROFILES[civ.get("society", "vole")]

## Multiplier for a stat: the profile's base times cumulative ladder innovations up to the civ's era.
static func bonus(civ: Dictionary, key: String) -> float:
	var p: Dictionary = profile(civ)
	var v: float = p["bonus"].get(key, 1.0)
	var era: int = civ.get("era", 0)
	var lad: Array = p["ladder"]
	for i in mini(era, lad.size()):
		if lad[i][1] == key: v += float(lad[i][2])
	return v + Doctrine.bonus(civ, key) + Wonders.bonus(civ, key) + Memes.bonus(civ, key) + Planet.bonus(civ, key)

static func innovation_for_era(civ: Dictionary, era: int) -> String:
	var lad: Array = profile(civ)["ladder"]
	return lad[clampi(era - 1, 0, lad.size() - 1)][0]


## Ambition prior per lineage [economic, military, technological]: what a people is inclined to seek before its own traits and land weigh in.
const AMB := {
	"ant": [0.15, 0.35, 0.0], "weaver": [0.0, 0.0, 0.35], "glowworm": [0.2, 0.0, 0.1], "rook": [0.1, 0.0, 0.4], "kestrel": [0.0, 0.4, 0.1],
	"reedgnaw": [0.4, 0.0, 0.15], "mole": [0.0, 0.1, 0.3], "vole": [0.25, 0.0, 0.0], "squirrel": [0.35, 0.0, 0.1], "stoat": [0.0, 0.55, 0.0],
	"hare": [0.25, 0.0, 0.0], "frog": [0.25, 0.0, 0.1], "toad": [0.0, 0.1, 0.2], "skink": [0.0, 0.25, 0.1], "minnow": [0.3, 0.0, 0.0],
	"pike": [0.0, 0.4, 0.0], "moonjelly": [0.2, 0.0, 0.1], "mossnail": [0.0, 0.0, 0.35], "abysscrab": [0.1, 0.35, 0.05], "nightbat": [0.35, 0.0, 0.15], "seahorse": [0.2, 0.0, 0.1], "oarfish": [0.1, 0.0, 0.3], "snapper": [0.0, 0.3, 0.2], "porcupine": [0.0, 0.0, 0.2], "coconutcrab": [0.1, 0.3, 0.1], "cockroach": [0.3, 0.0, 0.15],
}
