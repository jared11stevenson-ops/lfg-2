class_name Data
## All tuning lives here: species, gear, regions, rivals.

const SLOTS := ["weapon", "helm", "plate", "greaves", "crown", "dorsal", "tail"]
const SLOT_NAMES := {"weapon": "Weapon", "helm": "Helm", "plate": "Plate", "greaves": "Greaves", "crown": "Crown graft", "dorsal": "Back graft", "tail": "Tail graft"}
const RARITY := ["Worn", "Tempered", "Royal", "Mythic"]
const RARITY_COLOR := [Color("a89f8e"), Color("6fb7c9"), Color("e0a63a"), Color("e8573f")]
const MAX_LEVEL := 30

# might / guard / swift: base stats. wind/rec: attack speed multipliers. film_*: iridescence.
const SPECIES := {
	"goliarch": {"name": "Goliarch", "kind": "Rhino beetle", "role": "Vanguard", "hp": 112, "might": 10.6, "guard": 10, "swift": 8, "stam": 100, "scale": 1.08,
		"trait": "Unmoved", "trait_text": "Heavy attacks cannot be interrupted.", "art": "Continent Breaker", "art_text": "Three charging slams that shake the whole ring.", "glow": Color("ffb23c"), "film_a": Color("c9571f"), "film_b": Color("7a2bbd"), "gs": 1.10, "waves": 0},
	"manthrax": {"name": "Manthrax", "kind": "Orchid mantis", "role": "Assassin", "hp": 117, "might": 13, "guard": 8, "swift": 12, "stam": 112, "scale": 1.04,
		"trait": "Deflect", "trait_text": "Dodging into a strike turns it aside and opens a bleeding wound.", "art": "Thousand Petals", "art_text": "Vanishes, reappears behind the foe and cuts eleven times.", "glow": Color("ff4f7a"), "film_a": Color("8fe07a"), "film_b": Color("ff9ab8"), "gs": .84, "waves": 1},
	"stagmaw": {"name": "Stagmaw", "kind": "Stag beetle", "role": "Heavy", "hp": 145, "might": 12.5, "guard": 12, "swift": 8.5, "stam": 98, "scale": 1.06,
		"trait": "Crushing Jaws", "trait_text": "Guard breaks bite for damage and stun for longer.", "art": "Gallows Lift", "art_text": "Bites, lifts the foe overhead and drives it down. Whiff and you stand exposed.", "glow": Color("58e0ff"), "film_a": Color("2fd0d8"), "film_b": Color("5a4bff"), "gs": 1.06, "waves": 0},
	"vespyr": {"name": "Vespyr", "kind": "Royal hornet", "role": "Assassin", "hp": 103, "might": 11.0, "guard": 9, "swift": 13, "stam": 116, "scale": 1.0,
		"trait": "Venom", "trait_text": "Clean light hits poison. Light attacks start sooner.", "art": "Queen's Decree", "art_text": "Takes to the air and rains venom from out of reach.", "glow": Color("ffc21a"), "film_a": Color("ffcf4a"), "film_b": Color("ff5a1f"), "gs": .92, "waves": 1},
	"skorvane": {"name": "Skorvane", "kind": "Emperor scorpion", "role": "Hybrid", "hp": 136, "might": 14.1, "guard": 11, "swift": 8, "stam": 100, "scale": 1.02,
		"trait": "Overhead Sting", "trait_text": "The heavy that ends a chain cannot be blocked, only parried or dodged.", "art": "Noon Execution", "art_text": "Two sweeps, then an overhead sting no guard can stop.", "glow": Color("7dff5a"), "film_a": Color("ffc86a"), "film_b": Color("6aff9a"), "gs": 1.03, "waves": 0},
	"formaul": {"name": "Formaul", "kind": "Bullet ant", "role": "Vanguard", "hp": 126, "might": 13.2, "guard": 10, "swift": 10, "stam": 108, "scale": .98,
		"trait": "Legion", "trait_text": "Your swarm hits harder, and swarm kills give double Frenzy.", "art": "March of the Red Line", "art_text": "Your fallen swarm returns and fights in a rage.", "glow": Color("ff5a2a"), "film_a": Color("ff6a3a"), "film_b": Color("ffb03a"), "gs": .96, "waves": 2},
	"lunath": {"name": "Lunath", "kind": "Moon moth", "role": "Hybrid", "hp": 119, "might": 12.4, "guard": 10, "swift": 11, "stam": 122, "scale": 1.0,
		"trait": "Moonveil", "trait_text": "Longer untouchable dodges that cost half the stamina.", "art": "Eclipse Waltz", "art_text": "A circling dance that heals you and drains the foe.", "glow": Color("8be9ff"), "film_a": Color("b8a8ff"), "film_b": Color("8bf0ff"), "gs": .90, "waves": 1},
	"bastillid": {"name": "Bastillid", "kind": "Armoured isopod", "role": "Heavy", "hp": 149, "might": 11, "guard": 13.5, "swift": 6, "stam": 96, "scale": 1.06,
		"trait": "Bastion", "trait_text": "Blocks take no chip damage and drain the attacker's stamina.", "art": "Closing of the Wall", "art_text": "A seven second shell: half damage in, half of that sent back.", "glow": Color("b48cff"), "film_a": Color("8fb8c9"), "film_b": Color("b48cff"), "gs": 1.14, "waves": 0},
	"threnody": {"name": "Threnody", "kind": "Orb weaver", "role": "Assassin", "hp": 133, "might": 15.7, "guard": 10, "swift": 11.5, "stam": 114, "scale": 1.02,
		"trait": "Snare", "trait_text": "Clean heavy hits web the foe and halve its footwork.", "art": "Silk Gallows", "art_text": "Reels the foe in from across the ring, then bites until the thread snaps.", "glow": Color("ff2540"), "film_a": Color("6a3aa0"), "film_b": Color("ff4f6a"), "gs": .90, "waves": 1},
	"cicadon": {"name": "Cicadon", "kind": "Periodical cicada", "role": "Hybrid", "hp": 117, "might": 10.3, "guard": 10, "swift": 9, "stam": 104, "scale": 1.03,
		"trait": "Din", "trait_text": "Every block and parry shakes Frenzy out of the attacker.", "art": "Seventeen Summers", "art_text": "Four walls of sound, each wider than the last. They empty the foe's Frenzy.", "glow": Color("ff4fd8"), "film_a": Color("4fe08a"), "film_b": Color("ffd24a"), "gs": 1.05, "waves": 0},
	"akridon": {"name": "Akridon", "kind": "Desert locust", "role": "Vanguard", "hp": 130, "might": 16.2, "guard": 9.5, "swift": 11, "stam": 110, "scale": 1.02,
		"trait": "Spring Heel", "trait_text": "Heavy attacks leap. They land from well outside normal reach.", "art": "Three Landings", "art_text": "Jumps clear of the ring and comes down on the foe three times.", "glow": Color("e6ff5a"), "film_a": Color("ffd24a"), "film_b": Color("8fd06a"), "gs": .96, "waves": 0},
	"scarabast": {"name": "Scarabast", "kind": "Sacred scarab", "role": "Heavy", "hp": 152, "might": 15.1, "guard": 12, "swift": 7.5, "stam": 104, "scale": 1.07,
		"trait": "Momentum", "trait_text": "Keep moving to gather weight. The next heavy hits up to a third harder.", "art": "Burden of the Sun", "art_text": "Rolls a burning ball through the foe three times. It grows with each pass.", "glow": Color("5affc8"), "film_a": Color("ffcf5a"), "film_b": Color("2fd0a0"), "gs": 1.10, "waves": 0},
	"phasmora": {"name": "Phasmora", "kind": "Stick insect", "role": "Hybrid", "hp": 140, "might": 18.3, "guard": 9.5, "swift": 9.5, "stam": 106, "scale": 1.06,
		"trait": "Deadwood", "trait_text": "Stand still to vanish from the swarm. The next blow hits far harder.", "art": "Burial Grove", "art_text": "Roots break the sand under the foe, however far away it stands.", "glow": Color("d8ff8a"), "film_a": Color("9ab05a"), "film_b": Color("c98a4a"), "gs": .86, "waves": 0},
	"scolopex": {"name": "Scolopex", "kind": "Giant centipede", "role": "Vanguard", "hp": 127, "might": 12.4, "guard": 9.5, "swift": 11, "stam": 116, "scale": 1.02,
		"trait": "Hundred Legs", "trait_text": "Each blow in a chain is quicker than the last, and chains run to four.", "art": "The Long Embrace", "art_text": "Coils round the foe and squeezes the breath out of it. Miss and it stands exposed.", "glow": Color("ff7a2a"), "film_a": Color("ff8a3a"), "film_b": Color("2fb0c8"), "gs": .96, "waves": 0},
	"lampyra": {"name": "Lampyra", "kind": "Firefly", "role": "Hybrid", "hp": 129, "might": 14.4, "guard": 10.5, "swift": 10, "stam": 110, "scale": 1.0,
		"trait": "Afterglow", "trait_text": "Blocks and parries dazzle the attacker, whose blows land a quarter softer.", "art": "Midnight Lantern", "art_text": "A flash that dazzles the foe for seven seconds, then three burning rings.", "glow": Color("d6ff3a"), "film_a": Color("ff7a5c"), "film_b": Color("d6ff3a"), "gs": .94, "waves": 1},
	"odonax": {"name": "Odonax", "kind": "Emperor dragonfly", "role": "Assassin", "hp": 112, "might": 13.4, "guard": 8.5, "swift": 13, "stam": 118, "scale": 1.0,
		"trait": "Slipstream", "trait_text": "A clean dodge readies a counter that lands almost at once.", "art": "Five Crossings", "art_text": "Cuts straight through the foe five times, turning on a wingtip.", "glow": Color("4aa8ff"), "film_a": Color("5ac8ff"), "film_b": Color("8a5aff"), "gs": .86, "waves": 1},
}

# dmg/speed are multipliers, reach in metres. style picks the swing set. two: also shown in the off hand.
const GEAR := {
	"claws": {"slot": "weapon", "name": "Bare Claws", "dmg": .92, "speed": 1.06, "reach": 2.0, "text": "What it was born with."},
	"mandible_greatblade": {"slot": "weapon", "name": "Mandible Greatblade", "dmg": 1.18, "speed": .97, "reach": 2.7, "tier": 1, "text": "Sawn from a champion's jaw. Wide, slow, final."},
	"stinger_pike": {"slot": "weapon", "name": "Stinger Pike", "dmg": 1.04, "speed": 1.0, "reach": 3.15, "tier": 0, "text": "Longest reach in the pit."},
	"geode_maul": {"slot": "weapon", "name": "Geode Maul", "dmg": 1.29, "speed": .93, "reach": 2.4, "chip": .12, "tier": 2, "text": "Heavy blows bleed through a guard."},
	"thorn_axe": {"slot": "weapon", "name": "Thorn Axe", "dmg": 1.17, "speed": .985, "reach": 2.35, "tier": 0, "text": "Reliable, ugly, loved by crowds."},
	"wing_katana": {"slot": "weapon", "name": "Wingblade", "dmg": 1.0, "speed": 1.08, "reach": 2.5, "tier": 1, "text": "Ground from a queen's flight wing."},
	"reaper_sickle": {"slot": "weapon", "name": "Reaper Sickles", "dmg": .93, "speed": 1.12, "reach": 2.15, "two": true, "leech": .05, "tier": 2, "text": "A pair. Clean hits heal the bearer."},
	"censer_mace": {"slot": "weapon", "name": "Censer Mace", "dmg": 1.05, "speed": .97, "reach": 2.2, "frenzy": .18, "tier": 1, "text": "Its smoke stokes Frenzy."},
	"tide_trident": {"slot": "weapon", "name": "Tide Trident", "dmg": 1.09, "speed": .97, "reach": 2.9, "tier": 2, "text": "Three points, three arguments."},
	# relics: never found at random. Each is cut from one titan.
	"stump_ram": {"slot": "weapon", "name": "Stump Ram", "dmg": 1.36, "speed": .94, "reach": 2.5, "chip": .14, "relic": true, "text": "Grumhold's knee, still growing."},
	"jaw_glaive": {"slot": "weapon", "name": "Jaw Glaive", "dmg": 1.12, "speed": 1.0, "reach": 3.2, "leech": .03, "relic": true, "text": "One tine of Ossivor. It has not finished eating."},
	"night_lash": {"slot": "weapon", "name": "Night Lash", "dmg": 1.02, "speed": 1.09, "reach": 3.0, "frenzy": .10, "relic": true, "text": "Noctivane's whip. Lit from inside, and it still twitches."},
	"queens_scythe": {"slot": "weapon", "name": "Queen's Scythe", "dmg": 1.19, "speed": 1.03, "reach": 2.8, "frenzy": .16, "relic": true, "text": "It opened the Emperor's door for a thousand years."},
	"bark_helm": {"slot": "helm", "name": "Ironbark Helm", "hp": 6, "guard": 1, "tier": 0, "text": "Living wood that remembers axes."},
	"bark_plate": {"slot": "plate", "name": "Ironbark Plate", "hp": 12, "guard": 1, "tier": 0, "text": "Thorned at the shoulder."},
	"bark_greave": {"slot": "greaves", "name": "Ironbark Greaves", "hp": 5, "stam": 6, "tier": 0, "text": "Light enough to run in."},
	"bronze_helm": {"slot": "helm", "name": "Arena Galea", "guard": 2, "stam": 5, "tier": 1, "text": "The crest is for the crowd."},
	"bronze_plate": {"slot": "plate", "name": "Arena Cuirass", "hp": 8, "guard": 3, "tier": 1, "text": "Struck bronze over chitin."},
	"bronze_greave": {"slot": "greaves", "name": "Arena Greaves", "guard": 2, "swift": 1, "tier": 1, "text": "Dented by better fighters."},
	"amber_helm": {"slot": "helm", "name": "Amber Diadem", "might": 1, "frenzy": .12, "tier": 2, "text": "Something old is asleep in it."},
	"amber_plate": {"slot": "plate", "name": "Amber Aegis", "hp": 14, "guard": 2, "frenzy": .10, "tier": 2, "text": "Warm to the touch."},
	"amber_greave": {"slot": "greaves", "name": "Amber Sabatons", "swift": 1, "might": 1, "tier": 2, "text": "Leaves sparks on the sand."},
	"titan_horn": {"slot": "crown", "name": "Titan Horn", "might": 2, "tier": 0, "text": "Grafted, then fed for a season."},
	"antler_crown": {"slot": "crown", "name": "Antler Crown", "might": 1, "guard": 1, "stam": 6, "tier": 1, "text": "Grows a tine for every win."},
	"thorn_ridge": {"slot": "dorsal", "name": "Thorn Ridge", "guard": 2, "thorns": 3, "tier": 0, "text": "Light attacks that land on it cost blood."},
	"geode_back": {"slot": "dorsal", "name": "Geode Back", "hp": 18, "swift": -1, "tier": 2, "text": "Crystal where softer things were."},
	"scythe_tail": {"slot": "tail", "name": "Scythe Tail", "might": 1, "sweep": .5, "tier": 1, "text": "Sweeps clear a wider circle."},
	"ember_gland": {"slot": "tail", "name": "Ember Gland", "frenzy": .30, "tier": 1, "text": "Burns fear as fuel."},
}

## Etchings: a trait cut into anything Tempered or better. Weapons and shells draw from different lists.
const ETCH := {
	"keen": {"name": "Keen", "on": "weapon", "text": "damage +7%"}, "light": {"name": "Light", "on": "weapon", "text": "speed +4%"}, "long": {"name": "Long", "on": "weapon", "text": "reach +0.2 m"},
	"thirsty": {"name": "Thirsty", "on": "weapon", "text": "hits heal"}, "brutal": {"name": "Brutal", "on": "weapon", "text": "bleeds through blocks"},
	"stout": {"name": "Stout", "on": "shell", "text": "vitality +9"}, "braced": {"name": "Braced", "on": "shell", "text": "guard +1.5"}, "tireless": {"name": "Tireless", "on": "shell", "text": "stamina +16"},
	"furious": {"name": "Furious", "on": "shell", "text": "Frenzy gain +8%"}, "barbed": {"name": "Barbed", "on": "shell", "text": "thorns +1.5"}, "nimble": {"name": "Nimble", "on": "shell", "text": "swift +0.8"},
}
static func etch_pool(key: String) -> Array: var on := "weapon" if GEAR[key].slot == "weapon" else "shell"; return ETCH.keys().filter(func(k): return ETCH[k].on == on)
const SETS := {
	"bark": {"name": "Ironbark", "text": "Full set: vitality +8%, stamina +10"}, "bronze": {"name": "Arena", "text": "Full set: guard +12%, might +1"}, "amber": {"name": "Amber", "text": "Full set: Frenzy gain +25%, swift +1"},
}
static func set_of(worn: Dictionary) -> String:   # helm, plate and greaves from one maker
	var k := ""
	for s in ["helm", "plate", "greaves"]:
		var it: Variant = worn.get(s); if not it: return ""
		var m: String = str(it.key).split("_")[0]; if not SETS.has(m) or (k != "" and m != k): return ""
		k = m
	return k

## The Long Night: boons last until dawn or death. Each can be taken more than once.
const BOONS := {
	"mend": {"name": "Resin Salve", "text": "Heal 45% now."},
	"fang": {"name": "Whetted", "text": "Damage +10% tonight."},
	"wall": {"name": "Hardened", "text": "Guard +14% tonight."},
	"heart": {"name": "Swollen Heart", "text": "Vitality +12% tonight."},
	"coal": {"name": "Banked Coals", "text": "Frenzy gain +20% tonight, and it starts half full next bout."},
	"tick": {"name": "Tick's Gift", "text": "Hits heal a little tonight."},
	"wind": {"name": "Second Wind", "text": "Stamina +18 and swift +1 tonight."},
}

## Daily bounties: three a day, drawn from here. k: what is counted. n: goal range. pay: amber.
const BOUNTIES := [
	{"k": "wins", "n": [2, 3], "t": "Win %d bouts", "pay": 90}, {"k": "parry", "n": [6, 12], "t": "Parry %d blows", "pay": 70}, {"k": "ko", "n": [40, 80], "t": "Cut down %d of the swarm", "pay": 60},
	{"k": "captain", "n": [2, 3], "t": "Kill %d swarm captains", "pay": 80}, {"k": "broken", "n": [4, 8], "t": "Break %d guards", "pay": 70}, {"k": "evade", "n": [5, 10], "t": "Dodge %d blows", "pay": 60},
	{"k": "frenzy", "n": [3, 5], "t": "Unleash Frenzy %d times", "pay": 60}, {"k": "link", "n": [2, 4], "t": "Link %d wild bugs", "pay": 80}, {"k": "gold", "n": [1, 2], "t": "Make %d gold links", "pay": 90},
	{"k": "point", "n": [2, 4], "t": "Train %d points in the habitats", "pay": 70}, {"k": "session", "n": [1, 2], "t": "Hold %d habitat sessions", "pay": 60},
	{"k": "leg", "n": [4, 8], "t": "Break %d titan legs", "pay": 110},
	{"k": "watch", "n": [2, 4], "t": "Survive %d watches of the Long Night", "pay": 110},
]

## Feats: once each, paid in amber. k is a tally, or a name Game.feat_count works out.
const FEATS := [
	{"id": "hatch", "name": "Small Beginnings", "t": "Hatch an egg", "k": "hatch", "n": 1, "pay": 80}, {"id": "brood", "name": "House of Many", "t": "Hatch 8 eggs", "k": "hatch", "n": 8, "pay": 300}, {"id": "mate", "name": "Good Company", "t": "Call a partner in 40 times", "k": "call", "n": 40, "pay": 200},
	{"id": "blood", "name": "First Blood", "t": "Win a bout", "k": "wins", "n": 1, "pay": 40}, {"id": "fifty", "name": "Fixture of the Pit", "t": "Win 50 bouts", "k": "wins", "n": 50, "pay": 400},
	{"id": "parry", "name": "Answer in Kind", "t": "Parry 50 blows", "k": "parry", "n": 50, "pay": 150}, {"id": "ko", "name": "Broom", "t": "Cut down 500 of the swarm", "k": "ko", "n": 500, "pay": 150},
	{"id": "captain", "name": "Officer Class", "t": "Kill 15 swarm captains", "k": "captain", "n": 15, "pay": 180}, {"id": "gold", "name": "Perfect Pitch", "t": "Make 8 gold links", "k": "gold", "n": 8, "pay": 200},
	{"id": "home", "name": "Nobody Left Behind", "t": "Win back a taken bug", "k": "home", "n": 1, "pay": 120}, {"id": "spare", "name": "Soft Shell", "t": "Spare 5 beaten bugs", "k": "spare", "n": 5, "pay": 150},
	{"id": "molt", "name": "Unrecognisable", "t": "Give one bug three molts", "k": "molts3", "n": 1, "pay": 150}, {"id": "set", "name": "Dressed for It", "t": "Wear a full armour set", "k": "set", "n": 1, "pay": 100},
	{"id": "streak", "name": "Unbroken", "t": "Win 10 bouts in a row", "k": "streak", "n": 10, "pay": 250}, {"id": "night5", "name": "Small Hours", "t": "Survive 5 watches in one night", "k": "night", "n": 5, "pay": 200},
	{"id": "night8", "name": "Before Dawn", "t": "Survive 8 watches in one night", "k": "night", "n": 8, "pay": 500}, {"id": "all", "name": "Entomologist", "t": "Link every species", "k": "species", "n": 16, "pay": 400},
	{"id": "eight", "name": "Full House", "t": "House 8 bugs in your habitats", "k": "housed", "n": 8, "pay": 200}, {"id": "peak", "name": "In Its Prime", "t": "Train one bug as far as it will go", "k": "prime", "n": 1, "pay": 300}, {"id": "spar", "name": "House Rules", "t": "Hold 20 habitat sessions", "k": "session", "n": 20, "pay": 200},
	{"id": "morph", "name": "One in Sixteen", "t": "Link a rare morph", "k": "morph", "n": 1, "pay": 200}, {"id": "works", "name": "Built to Last", "t": "Finish one of the den works", "k": "works3", "n": 1, "pay": 300}, {"id": "gate", "name": "A Name on the Gate", "t": "Beat the Carapace Emperor", "k": "emperor", "n": 1, "pay": 500},
	{"id": "titan", "name": "Giant Killer", "t": "Bring down a titan", "k": "titan", "n": 1, "pay": 200}, {"id": "titan4", "name": "Nothing Left Below", "t": "Bring down all four titans", "k": "titans", "n": 4, "pay": 600}, {"id": "legs", "name": "Lumberjack", "t": "Break 40 titan legs", "k": "leg", "n": 40, "pay": 250},
]

## Molts: at each of these levels a bug sheds its shell and grows one of two changes, for good.
const MOLT_AT := [5, 10, 15, 20, 25]
const MOLTS := {
	"thick_shell": {"name": "Thick Shell", "text": "Vitality +12%.", "tint": Color("d9b27a")},
	"razor_edge": {"name": "Razor Edge", "text": "Damage +7%.", "tint": Color("ff7a5a")},
	"long_limbs": {"name": "Long Limbs", "text": "Reach +0.3 m.", "tint": Color("8fd0ff")},
	"second_heart": {"name": "Second Heart", "text": "Once a bout, a killing blow leaves it standing with a tenth of its vitality.", "tint": Color("ff4f7a")},
	"hot_blood": {"name": "Hot Blood", "text": "Starts every bout with Frenzy 30% full.", "tint": Color("ff8a2a")},
	"iron_gut": {"name": "Iron Gut", "text": "Venom and bleeding do nothing.", "tint": Color("9ad06a")},
	"quick_eyes": {"name": "Quick Eyes", "text": "The parry window is a third longer.", "tint": Color("fff0b8")},
	"deep_lungs": {"name": "Deep Lungs", "text": "Stamina returns 45% faster.", "tint": Color("8be9ff")},
	"brood_call": {"name": "Brood Call", "text": "30 more swarm in reserve, and your captain comes sooner.", "tint": Color("ffb03a")},
	"drinker": {"name": "Drinker", "text": "Clean hits heal a little.", "tint": Color("c04fff")},
}
static func molts_due(b: Dictionary) -> int: return MOLT_AT.filter(func(l): return b.level >= l).size() - b.get("molts", []).size()
static func molt_choice(b: Dictionary) -> Array:   # two options, fixed per bug and step, so reopening the screen cannot reroll them
	var have: Array = b.get("molts", []); var pool := MOLTS.keys().filter(func(k): return k not in have); var r := RandomNumberGenerator.new(); r.seed = hash("%s%s%d" % [b.get("name", ""), b.species, have.size()]) + int(b.get("id", 0)) * 7919; var a: String = pool[r.randi() % pool.size()]; pool.erase(a); return [a, pool[r.randi() % pool.size()]]
static func grow(b: Dictionary) -> Dictionary:   # rivals and wild bugs have already chosen
	while molts_due(b) > 0: b.molts = b.get("molts", []) + [molt_choice(b)[0]]
	return b

## Morphs: about one wild bug in sixteen. A colour nobody can buy, and a twentieth more of everything.
const MORPHS := {
	"gilded": {"name": "Gilded", "col": Color("ffc23a"), "mix": .82, "glow": Color("fff0a0")},
	"cinder": {"name": "Cinderborn", "col": Color("8a2a18"), "mix": .85, "glow": Color("ff5a1a")},
	"rime": {"name": "Rimeshell", "col": Color("8fd8ff"), "mix": .85, "glow": Color("d8f6ff")},
	"pale": {"name": "Palebone", "col": Color("f2ead8"), "mix": .88, "glow": Color("ff6a8a")},
	"void": {"name": "Nightglass", "col": Color("3a2a66"), "mix": .92, "glow": Color("b06aff")},
}
## Den works: what amber is for once your bugs are fed. Three levels each, kept for good.
const WORK_COST := [250, 700, 1800]
const WORKS := {
	"nursery": {"name": "Nursery", "text": "Bugs you catch arrive %s stronger.", "by": ["one level", "two levels", "three levels"], "none": "Bugs you catch arrive a level stronger."},
	"larder": {"name": "Larder", "text": "%s bait on every hunt.", "by": ["One more", "Two more", "Three more"], "none": "One more bait on every hunt."},
	"forge": {"name": "Forge", "text": "Tempering and etching cost %s less.", "by": ["10%", "20%", "30%"], "none": "Tempering and etching cost 10% less."},
	"drums": {"name": "War Drums", "text": "Your bug walks into every bout with Frenzy at %s.", "by": ["5%", "10%", "15%"], "none": "Your bug walks into every bout with Frenzy at 5%."},
	"infirmary": {"name": "Infirmary", "text": "Between watches of the Long Night, %s more vitality comes back.", "by": ["4%", "8%", "12%"], "none": "Between watches of the Long Night, 4% more vitality comes back."},
	"trophies": {"name": "Trophy Wall", "text": "Purses from the pit are %s bigger.", "by": ["8%", "16%", "24%"], "none": "Purses from the pit are 8% bigger."},
}
## Habitats: one per region. Residents train a point at a time; a day passes with every bout, hunt and watch, never by the clock.
const TRAIN := {
	"hp": {"name": "Vitality", "per": 4.5, "verb": "Eating well"}, "might": {"name": "Might", "per": .50, "verb": "Shoving stumps"}, "guard": {"name": "Guard", "per": .60, "verb": "Taking knocks"},
	"swift": {"name": "Swift", "per": .45, "verb": "Running rings"}, "stam": {"name": "Stamina", "per": 4.5, "verb": "Going the distance"},
}
const TRAIN_EACH := 5; const TRAIN_ALL := 12   # most points in one stat, and in one bug
const HABITATS := [
	{"name": "Rotwood Hollow", "station": "Ramming Post", "stat": "might", "text": "A sunlit clearing under a fallen giant."},
	{"name": "Dune Burrow", "station": "Bone Gauntlet", "stat": "guard", "text": "Warm sand and shade between old ribs."},
	{"name": "Lantern Pool", "station": "Healing Spring", "stat": "hp", "text": "Still water, soft light, nobody shouting."},
	{"name": "Resin Terrace", "station": "Wind Rings", "stat": "swift", "text": "High, bright and always a little windy."},
]
const HAB_COST := [200, 600, 1500]; const HAB_ROOM := 3   # residents before upgrades; each level adds one
const REGIONS := [
	{"key": "rotwood", "name": "Rotwood", "arena": "The Rotwood Pit", "blurb": "Fallen trees, wet light. Every keeper starts here.",
		"wild": {"goliarch": 3, "formaul": 4, "manthrax": 2, "phasmora": 3, "bastillid": 1}, "levels": [1, 4],
		"sun": Color("ffd9a0"), "sun_e": 2.0, "sun_rot": Vector3(-38, 48, 0), "sky_top": Color("4a6f7c"), "sky_hor": Color("d8c49a"), "fog": Color("8a9a86"), "fog_d": .007, "ground_a": Color("453628"), "ground_b": Color("8a7450"), "stone": Color("b5b0a2"), "flora": Color("9fc05a"), "ember": Color("ffb23c"), "amb": .75},
	{"key": "ossuary", "name": "Ossuary Sands", "arena": "The Bone Circus", "blurb": "Something enormous died here. The arena is built inside it.",
		"wild": {"akridon": 4, "scarabast": 3, "skorvane": 3, "stagmaw": 3, "bastillid": 1}, "levels": [4, 8],
		"sun": Color("ffe6bf"), "sun_e": 1.4, "sun_rot": Vector3(-46, -38, 0), "sky_top": Color("4f7898"), "sky_hor": Color("e0b880"), "fog": Color("c9a26e"), "fog_d": .006, "ground_a": Color("7a5632"), "ground_b": Color("b48a56"), "stone": Color("cdb58a"), "flora": Color("b0a05a"), "ember": Color("ff7a2a"), "amb": .6},
	{"key": "gloamcap", "name": "Gloamcap Deep", "arena": "The Lantern Well", "blurb": "No sun. The mushrooms do their best.",
		"wild": {"lunath": 3, "scolopex": 3, "lampyra": 3, "threnody": 3, "vespyr": 2, "manthrax": 1}, "levels": [8, 12],
		"sun": Color("a9c0ee"), "sun_e": 2.0, "sun_rot": Vector3(-60, 20, 0), "sky_top": Color("0d1230"), "sky_hor": Color("2c5a78"), "fog": Color("1f4a66"), "fog_d": .020, "ground_a": Color("2e3a44"), "ground_b": Color("5d7670"), "stone": Color("7a8fb0"), "flora": Color("6a8fd0"), "ember": Color("4ff0ff"), "amb": 1.0},
	{"key": "amber", "name": "Amber Throne", "arena": "The Colosseum of Resin", "blurb": "Win here and they carve your bug's name into the gate.",
		"wild": {"odonax": 4, "cicadon": 4, "vespyr": 2, "scarabast": 1, "scolopex": 1, "goliarch": 1}, "levels": [12, 16],
		"sun": Color("ffd2a0"), "sun_e": 2.0, "sun_rot": Vector3(-30, 62, 0), "sky_top": Color("232a5c"), "sky_hor": Color("d98a72"), "fog": Color("7a6284"), "fog_d": .009, "ground_a": Color("41323c"), "ground_b": Color("8f7a72"), "stone": Color("dcd0c4"), "flora": Color("d0902f"), "ember": Color("ffa02e"), "amb": .95},
]

# fate: what this keeper does with your bug if it falls. claim = taken, kill = gone, coin = either.
const RIVALS := [
	{"id": "moss", "habit": "patient", "region": 0, "name": "Old Moss", "title": "Gate Warden", "species": "phasmora", "level": 2, "skill": .10, "fate": "claim", "gear": {}, "line": "First time? Mind the stick. It bites."},
	{"id": "pell", "habit": "overhead", "region": 0, "name": "Pell Thistle", "title": "Net Thief", "species": "odonax", "level": 2, "skill": .08, "fate": "claim", "gear": {"weapon": "thorn_axe"}, "line": "I don't kill them. I just keep them."},
	{"id": "brakka", "habit": "rusher", "region": 0, "name": "Brakka", "title": "The Pruner", "species": "manthrax", "level": 4, "skill": .30, "fate": "kill", "gear": {"weapon": "reaper_sickle", "helm": "bark_helm"}, "line": "Weak stock gets cut back."},
	{"id": "root", "habit": "wall", "region": 0, "name": "Mother Root", "title": "Champion of Rotwood", "species": "bastillid", "level": 5, "skill": 0.4, "fate": "coin", "gear": {"weapon": "geode_maul", "helm": "bark_helm", "plate": "bark_plate", "greaves": "bark_greave"}, "line": "The pit was a stump once. I remember it."},
	{"id": "saff", "habit": "darter", "region": 1, "name": "Saff the Dry", "title": "Dune Runner", "species": "akridon", "level": 7, "skill": .42, "fate": "kill", "gear": {"weapon": "stinger_pike"}, "line": "Sand drinks quickly."},
	{"id": "twins", "habit": "grabber", "region": 1, "name": "Ode & Ade", "title": "The Coin Twins", "species": "scolopex", "level": 8, "skill": .50, "fate": "coin", "gear": {"weapon": "mandible_greatblade", "crown": "titan_horn"}, "line": "Heads we keep it. Tails, well."},
	{"id": "marrow", "habit": "wall", "region": 1, "name": "Marrow", "title": "Bone Tailor", "species": "scarabast", "level": 9, "skill": .56, "fate": "claim", "gear": {"weapon": "censer_mace", "plate": "bronze_plate", "dorsal": "thorn_ridge"}, "line": "Your bug would look lovely in my collection."},
	{"id": "khepra", "habit": "feinter", "region": 1, "name": "Khepra Voss", "title": "Champion of the Bone Circus", "species": "skorvane", "level": 11, "skill": .64, "fate": "kill", "gear": {"weapon": "tide_trident", "helm": "bronze_helm", "plate": "bronze_plate", "greaves": "bronze_greave"}, "line": "I have never needed a second bout."},
	{"id": "wick", "habit": "darter", "region": 2, "name": "Wick", "title": "Lamplighter", "species": "lampyra", "level": 12, "skill": .62, "fate": "claim", "gear": {"weapon": "wing_katana"}, "line": "Mind your step. And your wings."},
	{"id": "hush", "habit": "grabber", "region": 2, "name": "Hush", "title": "The Unheard", "species": "threnody", "level": 13, "skill": .70, "fate": "kill", "gear": {"weapon": "reaper_sickle", "helm": "bronze_helm", "tail": "scythe_tail"}, "line": "..."},
	{"id": "ulm", "habit": "reaper", "region": 2, "name": "Doctor Ulm", "title": "Graft Surgeon", "species": "vespyr", "level": 14, "skill": .74, "fate": "claim", "gear": {"weapon": "stinger_pike", "crown": "antler_crown", "dorsal": "geode_back", "tail": "ember_gland"}, "line": "Interesting specimen. I'll take it from here."},
	{"id": "nyx", "habit": "feinter", "region": 2, "name": "Nyx Gloam", "title": "Champion of the Lantern Well", "species": "lunath", "level": 15, "skill": 0.76, "fate": "coin", "gear": {"weapon": "wing_katana", "helm": "amber_helm", "plate": "bronze_plate", "greaves": "bronze_greave", "tail": "ember_gland"}, "line": "It is always night for one of us."},
	{"id": "aurel", "habit": "hammer", "region": 3, "name": "Aurel", "title": "Resin Prince", "species": "stagmaw", "level": 16, "skill": 0.76, "fate": "claim", "gear": {"weapon": "mandible_greatblade", "plate": "amber_plate"}, "line": "Kneel it nicely and I'll feed it well."},
	{"id": "tamsin", "habit": "reaper", "region": 3, "name": "Tamsin Red", "title": "The Red Line", "species": "formaul", "level": 17, "skill": 0.82, "fate": "kill", "gear": {"weapon": "tide_trident", "helm": "bronze_helm", "plate": "bronze_plate", "tail": "scythe_tail"}, "line": "My ants outnumber your excuses."},
	{"id": "vow", "habit": "mirror", "region": 3, "name": "Sister Vow", "title": "Queen's Voice", "species": "cicadon", "level": 18, "skill": 0.84, "fate": "coin", "gear": {"weapon": "wing_katana", "helm": "amber_helm", "greaves": "amber_greave", "crown": "antler_crown"}, "line": "She has already decided."},
	{"id": "emperor", "habit": "hammer", "region": 3, "name": "The Carapace Emperor", "title": "Undefeated", "species": "goliarch", "level": 17, "skill": .78, "fate": "kill", "gear": {"weapon": "geode_maul", "helm": "amber_helm", "plate": "amber_plate", "greaves": "amber_greave", "dorsal": "geode_back"}, "line": "Every name on that gate is mine."},
]
## Habits: what a keeper always does, and what beats it. Numbers feed AiBrain.
const HABITS := {
	"patient": {"name": "Patient", "tell": "Waits a long time between blows.", "beat": "Press him.", "pace": 1.35},
	"overhead": {"name": "Overhead", "tell": "Most blows come from above.", "beat": "Hold your guard high.", "side": 0},
	"rusher": {"name": "Rusher", "tell": "Attacks without rest and tires herself out.", "beat": "Block, then hit back when she is spent.", "pace": .55, "block": -.10},
	"wall": {"name": "Wall", "tell": "Blocks nearly everything.", "beat": "Break the guard up close.", "block": .16, "pace": 1.2},
	"darter": {"name": "Darter", "tell": "Steps out of blows instead of blocking.", "beat": "Feint, or strike as the step ends.", "dodge": .34},
	"grabber": {"name": "Grabber", "tell": "Goes for your guard again and again.", "beat": "Tap BREAK the moment you are held.", "grab": .24},
	"feinter": {"name": "Feinter", "tell": "Half of the heavy blows are lies.", "beat": "Wait for the arc to turn white.", "feint": .30, "heavy": .10},
	"reaper": {"name": "Reaper", "tell": "Farms the swarm for Frenzy.", "beat": "Hit from behind while the swarm holds the eye.", "swarm": .28},
	"hammer": {"name": "Hammer", "tell": "Nearly every blow is heavy.", "beat": "Slow and loud. Parry them.", "heavy": .26},
	"mirror": {"name": "Mirror", "tell": "Lives for the parry.", "beat": "Light blows and guard breaks. Keep heavies for openings.", "parry": 1.7, "pace": 1.25},
}
## What a champion turns into at half vitality.
const SECOND_WIND := {
	"root": {"call": "The pit answers her", "text": "At half vitality the roots rise under your feet, again and again."},
	"khepra": {"call": "Khepra stops playing", "text": "At half vitality she speeds up and her heavy blows open wounds."},
	"nyx": {"call": "The lanterns go out", "text": "At half vitality she dodges through the dark and comes out beside you."},
	"emperor": {"call": "The Emperor stands", "text": "At half vitality light blows no longer stop him."},
}
const FATE_TEXT := {"claim": "takes your bug", "kill": "kills your bug", "coin": "flips a coin: taken or killed"}
const BUG_NAMES := ["Ash", "Bramble", "Cinder", "Dusk", "Ember", "Fen", "Gorse", "Husk", "Ivory", "Jet", "Knot", "Loam", "Mire", "Nettle", "Onyx", "Pike", "Quill", "Rust", "Sorrel", "Tarn", "Umber", "Vex", "Wren", "Yarrow", "Zeal", "Bodkin", "Cask", "Flint", "Grit", "Tallow", "Bracken", "Copper", "Dregs", "Fathom", "Hollow", "Inkwell", "Kestrel", "Marl", "Nimbus", "Ochre", "Peat", "Rook", "Sable", "Thimble", "Vesper", "Wick"]

static func rival(id: String) -> Dictionary:
	for r in RIVALS: if r.id == id: return r
	return {}

const CIRCUIT_NAMES := ["First Circuit", "Second Circuit", "Third Circuit"]
## Combat-ready numbers for a bug: species + level + link quality + everything it wears.
## Broods: two residents, one egg. The young one is one parent's kind and carries a gift from the other's blood.
const EGG_DAYS := 5; const EGG_COST := 60; const EGG_LEVEL := 4
const GIFT := {"goliarch": "might", "vespyr": "swift", "bastillid": "guard", "manthrax": "might", "skorvane": "hp", "stagmaw": "might", "formaul": "stam", "lunath": "stam", "threnody": "swift", "cicadon": "hp", "akridon": "swift", "scarabast": "guard", "phasmora": "hp", "scolopex": "stam", "lampyra": "guard", "odonax": "swift"}
const GIFT_BY := {"hp": 1.05, "might": 1.05, "guard": 1.06, "swift": 1.08, "stam": 1.10}
static func blood_text(b: Dictionary) -> String: return "" if not b.has("blood") else "%s blood: %d%% more %s" % [SPECIES[b.blood].name, roundi((GIFT_BY[GIFT[b.blood]] - 1.0) * 100), TRAIN[GIFT[b.blood]].name.to_lower()]
## What a species does when its keeper's other bug calls it in.
const MATES := {"goliarch": "strike", "stagmaw": "strike", "scarabast": "strike", "akridon": "strike", "odonax": "strike", "vespyr": "strike", "manthrax": "strike", "threnody": "snare", "scolopex": "snare", "phasmora": "snare", "skorvane": "snare", "bastillid": "shield", "lampyra": "shield", "cicadon": "shield", "lunath": "mend", "formaul": "mend"}
const MATE_TEXT := {"strike": ["Striker", "Leaps onto the foe and stuns it. A guard will not stop it."], "snare": ["Snarer", "Leaps onto the foe, slows it and drains its stamina."], "shield": ["Shield", "Breaks you out of a beating, shoves the foe off and halves damage for a while."], "mend": ["Mender", "Restores vitality and all stamina, and clears venom, bleeding and webs."]}
static func mate(bug: Dictionary) -> Dictionary: return {} if bug.is_empty() else {"species": bug.species, "role": MATES[bug.species], "might": stats(bug).might}
static func stats(bug: Dictionary) -> Dictionary:
	var sp: Dictionary = SPECIES[bug.species]; var lv: int = bug.level - 1; var iv: float = 1.0 + .04 * float(bug.get("grade", 0)) + (.05 if MORPHS.has(bug.get("morph", "")) else 0.0)
	var s := {"hp": sp.hp * iv + lv * 4.0, "might": sp.might * iv + lv * .32, "guard": sp.guard * iv + lv * .30, "swift": sp.swift * iv + lv * .08, "stam": sp.stam + lv * .8,
		"dmg": 1.0, "speed": 1.0, "reach": 2.0, "chip": 0.0, "leech": 0.0, "frenzy": 0.0, "thorns": 0.0, "sweep": 0.0, "species": bug.species, "molts": bug.get("molts", [])}
	var worn: Dictionary = bug.get("gear", {})
	for k in bug.get("trained", {}): if TRAIN.has(k): s[k] += TRAIN[k].per * int(bug.trained[k])
	if bug.has("blood"): var gf: String = GIFT[bug.blood]; s[gf] *= GIFT_BY[gf]
	for slot in SLOTS:
		var it: Variant = worn.get(slot); var key: String = it.key if it else ("claws" if slot == "weapon" else "")
		if key == "": continue
		var g: Dictionary = GEAR[key]; var k: float = 1.0 + .22 * float(it.rarity if it else 0)
		for f in ["hp", "might", "guard", "swift", "stam", "chip", "leech", "frenzy", "thorns", "sweep"]:
			if g.has(f): s[f] += float(g[f]) * (k if g[f] > 0 else 1.0)
		if slot == "weapon": s.dmg = g.dmg * (1.0 + .05 * float(it.rarity if it else 0)); s.speed = g.speed; s.reach = g.reach
	for slot in SLOTS:
		var it: Variant = worn.get(slot); if not it: continue
		match it.get("etch", ""):
			"keen": s.dmg *= 1.07
			"light": s.speed *= 1.04
			"long": s.reach += .2
			"thirsty": s.leech += .02
			"brutal": s.chip += .06
			"stout": s.hp += 9
			"braced": s.guard += 1.5
			"tireless": s.stam += 16
			"furious": s.frenzy += .08
			"barbed": s.thorns += 1.5
			"nimble": s.swift += .8
	match set_of(worn):
		"bark": s.hp *= 1.08; s.stam += 10
		"bronze": s.guard *= 1.12; s.might += 1
		"amber": s.frenzy += .25; s.swift += 1
	for k in bug.get("boons", []):
		match k:
			"fang": s.dmg *= 1.10
			"wall": s.guard *= 1.14
			"heart": s.hp *= 1.12
			"coal": s.frenzy += .20
			"tick": s.leech += .03
			"wind": s.stam += 18; s.swift += 1
	for m in s.molts:
		match m:
			"thick_shell": s.hp *= 1.12
			"razor_edge": s.dmg *= 1.07
			"long_limbs": s.reach += .3
			"drinker": s.leech += .025
	return s

static func power(bug: Dictionary) -> int:
	var s := stats(bug); return int(round(s.hp * .5 + s.might * 6.0 * s.dmg * lerpf(1.0, s.speed, .6) + s.guard * 4.0 + s.swift * 3.0 + s.stam * .15 + (s.reach - 2.0) * 12.0 + s.frenzy * 30.0 + s.molts.size() * 6.0))
