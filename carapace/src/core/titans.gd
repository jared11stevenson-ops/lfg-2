class_name Titans
## The four colossal bugs, one asleep under each region. Feet are (left, forward) in body units, L1 R1 L2 R2 L3 R3.
const LIST := [
	{"key": "grumhold", "name": "Grumhold", "title": "The Stump That Walks", "scale": 3.5, "level": 7, "skill": .30, "sig": "charge", "hp": 1.0, "blow": 1.0, "head": 8.3, "slam": 5.2, "toes": [Vector2(1.14, 1.05), Vector2(1.38, -.18), Vector2(1.16, -1.48)], "col": Color("ffb23c"), "relic": "stump_ram",
		"line": "The pit was cut into its back. It has only now noticed.", "tell": "Lowers its head and charges in a straight line.", "beat": "Step aside. It hits the wall and stuns itself."},
	{"key": "ossivor", "name": "Ossivor", "title": "What the Bones Are For", "scale": 3.3, "level": 13, "skill": .48, "sig": "burrow", "hp": 1.0, "blow": .85, "head": 8.2, "slam": 5.2, "toes": [Vector2(1.24, 1.06), Vector2(1.58, -.04), Vector2(1.40, -1.24)], "col": Color("ff6a2a"), "relic": "jaw_glaive",
		"line": "Every rib in the Bone Circus was picked clean by the same pair of jaws.", "tell": "Sinks into the sand and comes up under you.", "beat": "Keep moving until the ring stops following, then leave it."},
	{"key": "noctivane", "name": "Noctivane", "title": "The Dark Between Lanterns", "scale": 3.0, "level": 17, "skill": .60, "sig": "whips", "hp": 1.0, "blow": 1.05, "head": 8.0, "slam": 5.4, "toes": [Vector2(1.60, .70), Vector2(1.84, -.42), Vector2(1.52, -1.38)], "col": Color("48f0ff"), "relic": "night_lash",
		"line": "The lanterns were never for you. They were to keep it asleep.", "tell": "Puts the lights out and sweeps the whole pit with its whips.", "beat": "The whips pass over anyone close to its body. Run in."},
	{"key": "imperatrix", "name": "Imperatrix", "title": "The Throne Itself", "scale": 3.4, "level": 20, "skill": .70, "sig": "brood", "hp": 1.05, "blow": 1.10, "head": 8.0, "slam": 5.2, "toes": [Vector2(1.24, .90), Vector2(1.50, -.14), Vector2(1.30, -1.28)], "col": Color("ffa02e"), "relic": "queens_scythe",
		"line": "The Emperor was only ever her doorman.", "tell": "Calls her brood and floods the floor with resin.", "beat": "Cut the brood down for Frenzy, and fight where the floor is clean."},
]
## The light each one sleeps in, laid over its region's own.
const LAIR := [
	{"sun": Color("ffb070"), "sun_e": 2.0, "sun_rot": Vector3(-46, 30, 0), "sky_top": Color("26343a"), "sky_hor": Color("8a6a48"), "fog": Color("5a5a44"), "fog_d": .014, "amb": 1.25},
	{"sun": Color("ffc890"), "sun_e": 1.6, "sun_rot": Vector3(-20, -46, 0), "sky_top": Color("5a3a34"), "sky_hor": Color("d08a50"), "fog": Color("b07a4a"), "fog_d": .016, "amb": .62},
	{"sun": Color("8fb0ff"), "sun_e": 1.7, "sun_rot": Vector3(-64, 20, 0), "sky_top": Color("060a1c"), "sky_hor": Color("1c3a5a"), "fog": Color("163650"), "fog_d": .022, "amb": .95},
	{"sun": Color("ff9a5a"), "sun_e": 1.8, "sun_rot": Vector3(-26, 60, 0), "sky_top": Color("2a1426"), "sky_hor": Color("c8602f"), "fog": Color("6a3a34"), "fog_d": .013, "amb": .85},
]
const DROP := [.50, .20, .62, .40]   # how far each belly is from the floor, in body units
const LEG := ["Left foreleg", "Right foreleg", "Left middle leg", "Right middle leg", "Left hind leg", "Right hind leg"]
const REST := 8       # days before a beaten titan stirs again
const TEAM := 3
static func at(i: int) -> Dictionary: return LIST[i]
static func level(i: int, circuit := 0) -> int: return mini(Data.MAX_LEVEL + 2, int(LIST[i].level) + 10 * circuit)
## Fighting numbers, in the same terms as any bug's so the same rules read them.
static func stats(i: int, circuit := 0) -> Dictionary:
	var T: Dictionary = LIST[i]; var lv := level(i, circuit); var s := Data.stats({"species": "goliarch", "level": lv, "grade": 1, "gear": {}})
	s.species = "titan"; s.hp *= 5.0 * T.hp * (1.0 + .08 * circuit); s.dmg = 6.2 * T.blow * (1.0 + .20 * circuit); s.stam = 9999.0; s.reach = 9.0; s.speed = 1.0; s.chip = .05; s.level = lv; return s
