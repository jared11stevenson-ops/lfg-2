class_name Meta
extends RefCounted
## Legacy marks (earned by trials, achievements and finished lives) buy permanent perks. Perks are small and never required.
const PERKS := [
	{"id": "hide", "name": "Thick Hide", "desc": "+10% health", "cost": 25},
	{"id": "belly", "name": "Full Belly", "desc": "hunger bites 10% slower", "cost": 30},
	{"id": "fleet", "name": "Fleet Foot", "desc": "+5% speed", "cost": 35},
	{"id": "bold", "name": "Bold Strike", "desc": "+10% damage", "cost": 45},
	{"id": "breath", "name": "Deep Breath", "desc": "second wind restores 60% instead of 40%", "cost": 60},
]
static func owned(id: String) -> bool: return Profile.flag("perks", id)
static func buy(id: String) -> bool:
	for p in PERKS:
		if p["id"] == id and not owned(id) and Profile.spend(int(p["cost"])):
			Profile.set_flag("perks", id); return true
	return false
static func hp_mult() -> float: return 1.1 if owned("hide") else 1.0
static func hunger_mult() -> float: return 0.9 if owned("belly") else 1.0
static func speed_mult() -> float: return 1.05 if owned("fleet") else 1.0
static func damage_mult() -> float: return 1.1 if owned("bold") else 1.0
static func wind_heal() -> float: return 0.6 if owned("breath") else 0.4
