class_name Naming
extends RefCounted
## Each kind of people names itself in its own idiom (tunnels and larders for moles, trails and mounds for ants, song and roost for birds).
## society id -> [prefixes, suffixes]. Names are "<prefix> <suffix>"; unknown societies fall back to the generic lists.
const SETS := {
	"ant": [["Formic", "Trail", "Amber", "Quarry", "Anvil", "Granite", "Scent", "Mandible"], ["Colony", "Hive", "Mound", "Throng", "Lanes", "Vault"]],
	"weaver": [["Dew", "Orb", "Thread", "Gossamer", "Warp", "Vesper", "Lattice", "Silken"], ["Web", "Loom", "Span", "Net", "Sheet", "Tangle"]],
	"glowworm": [["Lantern", "Pale", "Deepglow", "Cinder", "Moonlit", "Glimmer", "Hollow", "Ember"], ["Ceiling", "Grotto", "Strand", "Cavern", "Constellation", "Thread"]],
	"rook": [["Corvé", "Ash", "Caw", "Cairn", "Slate", "Parliament", "Spire", "Thorn"], ["Roost", "Court", "Rookery", "Commons", "Perch", "Flight"]],
	"kestrel": [["Sun", "High", "Stoop", "Cliff", "Hover", "Gale", "Talon", "Aerie"], ["Eyrie", "Watch", "Reach", "Crest", "Stoop", "Ledge"]],
	"reedgnaw": [["Reed", "Dam", "Lodge", "Pond", "Silt", "Willow", "Brack", "Marsh"], ["Works", "Holt", "Weir", "Haven", "Mere", "Wharf"]],
	"mole": [["Velvet", "Deep", "Loam", "Root", "Seam", "Burrow", "Dusk", "Gallery"], ["Delve", "Warren", "Hollow", "Galleries", "Run", "Vault"]],
	"vole": [["Meadow", "Tussock", "Runway", "Sedge", "Clover", "Hay", "Furrow", "Burr"], ["Runs", "Nest", "Warren", "Stack", "Bank", "Tunnels"]],
	"squirrel": [["Canopy", "Acorn", "Bough", "Drey", "Larder", "Mast", "Leaf", "Spiral"], ["Boughs", "Cache", "Drey", "Crown", "Hoard", "Walk"]],
	"stoat": [["Ember", "Hunt", "Sleek", "Kit", "Ermine", "Snow", "Bramble", "Fang"], ["Pack", "Den", "Chase", "Claim", "Range", "Band"]],
	"hare": [["Dune", "Form", "Thump", "Gorse", "Windward", "Sprint", "Heath", "Moor"], ["Run", "Drove", "Bound", "Flats", "Sward", "Watch"]],
	"frog": [["Marsh", "Chorus", "Spawn", "Lily", "Peat", "Dusk", "Bog", "Rain"], ["Chorus", "Pool", "Fen", "Croak", "Shallows", "Choir"]],
	"toad": [["Ash", "Warty", "Cellar", "Cairn", "Toadstone", "Burrowed", "Mire", "Hush"], ["Pond", "Stone", "Hollow", "Roll", "Wallow", "Seat"]],
	"skink": [["Salt", "Sun", "Basking", "Scale", "Dune", "Glint", "Kiln", "Flint"], ["Stones", "Terrace", "Rock", "Shelf", "Cairn", "Flats"]],
	"minnow": [["Glass", "Shoal", "Silver", "Riffle", "Current", "Fleet", "Brook", "Gleam"], ["Turn", "School", "Run", "Shallows", "Glide", "Veil"]],
	"pike": [["Moss", "Still", "Reed", "Ambush", "Slate", "Jaw", "Deepwater", "Lurk"], ["Reach", "Hold", "Strike", "Weedbed", "Water", "Lair"]],
	"moonjelly": [["Moon", "Bloom", "Drift", "Pale", "Tide", "Veil", "Halo", "Lumen"], ["Bell", "Drift", "Bloom", "Tide", "Swarm", "Lantern"]],
	"mossnail": [["Moss", "Slow", "Spiral", "Whorl", "Dew", "Lichen", "Stone", "Mucus"], ["Shell", "Trail", "Citadel", "Whorl", "Hearth", "Wall"]],
	"abysscrab": [["Vent", "Abyss", "Brine", "Black", "Trench", "Anvil", "Cold", "Basalt"], ["Forge", "Claw", "Floor", "Hold", "Gates", "Deep"]],
	"nightbat": [["Dusk", "Echo", "Cave", "Vesper", "Hanging", "Sonar", "Umber", "Nocturne"], ["Roost", "Atlas", "Hollow", "Chorus", "Gallery", "Hang"]],
	"seahorse": [["Reed", "Anchor", "Coil", "Tendril", "Kelp", "Bonded", "Slowtide", "Coral"], ["Meadow", "Garden", "Pair", "Grove", "Hold", "Anchorage"]],
	"oarfish": [["Ribbon", "Long", "Silvered", "Midwater", "Fathom", "Banner", "Oar", "Surge"], ["Reach", "Deep", "Sweep", "Mile", "Current", "Run"]],
	"snapper": [["Dragon", "Patient", "Mud", "Lure", "Bog", "Ancient", "Basking", "Silt"], ["Pool", "Lure", "Snap", "Bank", "Slough", "Reach"]],
	"porcupine": [["Quill", "Bark", "Thorn", "Bristle", "Winter", "Salt", "Pine", "Burr"], ["Wall", "Den", "Barricade", "Stand", "Grove", "Hedge"]],
	"coconutcrab": [["Palm", "Coconut", "Tideline", "Shell", "Husk", "Surf", "Atoll", "Pincer"], ["Cache", "Vault", "Grove", "Shore", "Shell-Home", "Strand"]],
	"cockroach": [["Hearth", "Crevice", "Quorum", "Pantry", "Skitter", "Larder", "Cellar", "Hardy"], ["Harbour", "Walls", "Nook", "Council", "Seam", "Crowd"]],
}
const GENERIC := [["Vess", "Orrin", "Thale", "Murr", "Quill", "Anse", "Dorn", "Ilke", "Sable", "Wren", "Nim", "Kell", "Brae"], ["Hold", "Reach", "Commons", "Delve", "Weave", "Court", "Hollow", "Span", "Chorus", "Burrow"]]

static func pick(society: String, rng: RandomNumberGenerator, used: Dictionary) -> String:
	var set: Array = SETS.get(society, GENERIC)
	var nm := ""
	for k in 30:
		nm = "%s %s" % [(set[0] as Array)[rng.randi() % (set[0] as Array).size()], (set[1] as Array)[rng.randi() % (set[1] as Array).size()]]
		if not used.has(nm): return nm
	return ""


## Personal names for individual animals, in each kind's own sound: [word starts, word endings]. Picked by the animal's id (deterministic).
const PERSONAL := {
	"ant": [["Tik", "Zzu", "Mand", "Pher", "Orr", "Quar"], ["a", "ix", "et", "on"]], "weaver": [["Sil", "Wev", "Thr", "Gos", "Orb", "Dew"], ["a", "ien", "ka", "elle"]],
	"glowworm": [["Lum", "Glo", "Embe", "Cin", "Pal", "Shi"], ["ra", "wen", "ith", "a"]], "rook": [["Caw", "Cor", "Ash", "Ruk", "Thor", "Slat"], ["ric", "ina", "an", "us"]],
	"kestrel": [["Kes", "Tal", "Sky", "Gal", "Hov", "Stoo"], ["ra", "en", "iel", "or"]], "reedgnaw": [["Reed", "Dam", "Wil", "Brac", "Mer", "Silt"], ["by", "ow", "ley", "ton"]],
	"mole": [["Dig", "Lo", "Vel", "Dus", "Bur", "Gal"], ["wick", "ra", "mund", "den"]], "vole": [["Tuss", "Clo", "Sed", "Bur", "Fur", "Hay"], ["ie", "y", "kin", "let"]],
	"squirrel": [["Acor", "Bou", "Dre", "Mas", "Spi", "Lea"], ["ie", "ra", "ton", "by"]], "stoat": [["Ermi", "Fang", "Kit", "Snow", "Hun", "Bram"], ["ne", "ra", "ar", "ix"]],
	"hare": [["Thum", "Gor", "Dun", "Heath", "Spri", "Win"], ["a", "by", "fax", "ra"]], "frog": [["Croa", "Lil", "Mar", "Rai", "Pea", "Bog"], ["ette", "ia", "ak", "by"]],
	"toad": [["Wart", "Mir", "Cel", "Cai", "Hus", "Ash"], ["ton", "ba", "mund", "le"]], "skink": [["Glin", "Sol", "Dun", "Fli", "Kil", "Bas"], ["ta", "ik", "ess", "ar"]],
	"minnow": [["Gle", "Sil", "Rif", "Cur", "Flee", "Bro"], ["am", "ine", "ow", "et"]], "pike": [["Jaw", "Lur", "Ree", "Sla", "Dee", "Mos"], ["k", "ra", "ek", "ard"]],
	"moonjelly": [["Lun", "Blo", "Dri", "Hal", "Ti", "Vei"], ["a", "elle", "ora", "is"]], "mossnail": [["Whor", "Lic", "Slo", "Dew", "Spi", "Mu"], ["l", "wen", "ra", "ish"]],
	"abysscrab": [["Vent", "Bri", "Tren", "Bas", "Anv", "Col"], ["ak", "gor", "ra", "ik"]], "nightbat": [["Ech", "Nox", "Ves", "Umb", "Son", "Hang"], ["a", "ro", "is", "ar"]],
	"seahorse": [["Kel", "Coi", "Ten", "Anc", "Slo", "Cor"], ["ia", "ette", "ora", "wyn"]], "oarfish": [["Rib", "Fath", "Sur", "Ban", "Mid", "Oa"], ["ra", "bel", "ia", "en"]],
	"snapper": [["Mud", "Snap", "Bog", "Lur", "Anc", "Sil"], ["gar", "ko", "ra", "dun"]], "porcupine": [["Qui", "Thor", "Bar", "Bri", "Pin", "Bur"], ["ra", "by", "ton", "let"]],
	"coconutcrab": [["Pal", "Coc", "Hus", "Surf", "Ato", "Pin"], ["a", "ko", "ro", "ina"]], "cockroach": [["Skit", "Qua", "Pan", "Cre", "Har", "Lar"], ["ter", "ny", "by", "ix"]],
}

static func personal(society: String, id: int) -> String:
	var set: Array = PERSONAL.get(society, [])
	if set.is_empty(): return ""
	var a: Array = set[0]; var b: Array = set[1]
	return str(a[id % a.size()]) + str(b[(id * 5 + 1) % b.size()])
