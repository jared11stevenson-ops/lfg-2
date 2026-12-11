class_name CreatureData
extends RefCounted
## One creature. Plain data plus (de)serialization; rules live in core/systems.

const STAT_KEYS: PackedStringArray = ["vig", "mig", "spd", "ref", "hide", "nerve", "dis"]

var id: String = ""
var species_id: String = ""
var given_name: String = ""
var age_weeks: int = 0
var lifespan_weeks: int = 0
var alive: bool = true
var stats: Dictionary[String, int] = {}
var mutation_ids: Array[String] = []
var scars: Array[Dictionary] = []      # {id, bout, week}
var kills: int = 0
var titles: Array[String] = []
var bonds: Dictionary[String, int] = {}    # creature_id -> strength
var grudges: Dictionary[String, int] = {}  # creature_id -> intensity
var enclosure_id: String = ""
var size_su: int = 2
var diet: String = "carnivore"
var quality: float = 1.0            # Potential multiplier 0.8..1.2
var ration_id: String = "ration.standard"
var hunger: float = 0.0
var temper: float = 0.0
var stress: float = 0.0
var fatigue: float = 0.0
var keeper_bond: int = 0
var lifespan_drain: float = 0.0     # weeks of lifespan lost to marrow exposure
var final_warned: bool = false
var wounds: int = 0
var last_growth: Dictionary[String, int] = {}   # stat -> week of last Growth serum
var wins: int = 0
var renown: int = 0      # "Final Weeks" banner has been shown


func stat(key: String) -> int:
	return stats.get(key, 0)


## Weeks left before death by age, after marrow drain and mutation lifespan modifiers.
func weeks_remaining(mutation_lifespan_pct: float = 0.0) -> float:
	var total: float = float(lifespan_weeks) * (1.0 + mutation_lifespan_pct / 100.0) - lifespan_drain
	return total - float(age_weeks)


func is_elder() -> bool:
	return lifespan_weeks > 0 and age_weeks * 4 >= lifespan_weeks * 3


func to_dict() -> Dictionary:
	return {
		"id": id, "species_id": species_id, "given_name": given_name,
		"age_weeks": age_weeks, "lifespan_weeks": lifespan_weeks, "alive": alive,
		"stats": stats.duplicate(), "mutation_ids": mutation_ids.duplicate(),
		"scars": scars.duplicate(true), "kills": kills, "titles": titles.duplicate(),
		"bonds": bonds.duplicate(), "grudges": grudges.duplicate(),
		"enclosure_id": enclosure_id, "size_su": size_su, "diet": diet, "quality": quality,
		"ration_id": ration_id, "hunger": hunger, "temper": temper, "stress": stress,
		"fatigue": fatigue, "keeper_bond": keeper_bond, "lifespan_drain": lifespan_drain,
		"final_warned": final_warned, "wounds": wounds, "last_growth": last_growth.duplicate(), "wins": wins, "renown": renown,
	}


static func from_dict(data: Dictionary) -> CreatureData:
	var c := CreatureData.new()
	c.id = str(data.get("id", ""))
	c.species_id = str(data.get("species_id", ""))
	c.given_name = str(data.get("given_name", ""))
	c.age_weeks = int(data.get("age_weeks", 0))
	c.lifespan_weeks = int(data.get("lifespan_weeks", 0))
	c.alive = bool(data.get("alive", true))
	var s: Dictionary = data.get("stats", {})
	for k: String in s:
		c.stats[k] = int(s[k])
	for m: Variant in data.get("mutation_ids", []):
		c.mutation_ids.append(str(m))
	for sc: Variant in data.get("scars", []):
		var scar: Dictionary = sc
		c.scars.append(JsonUtil.restore_ints(scar))
	c.kills = int(data.get("kills", 0))
	for t: Variant in data.get("titles", []):
		c.titles.append(str(t))
	var b: Dictionary = data.get("bonds", {})
	for k: String in b:
		c.bonds[k] = int(b[k])
	var g: Dictionary = data.get("grudges", {})
	for k: String in g:
		c.grudges[k] = int(g[k])
	c.enclosure_id = str(data.get("enclosure_id", ""))
	c.size_su = int(data.get("size_su", 2))
	c.diet = str(data.get("diet", "carnivore"))
	c.quality = float(data.get("quality", 1.0))
	c.ration_id = str(data.get("ration_id", "ration.standard"))
	c.hunger = float(data.get("hunger", 0.0))
	c.temper = float(data.get("temper", 0.0))
	c.stress = float(data.get("stress", 0.0))
	c.fatigue = float(data.get("fatigue", 0.0))
	c.keeper_bond = int(data.get("keeper_bond", 0))
	c.lifespan_drain = float(data.get("lifespan_drain", 0.0))
	c.final_warned = bool(data.get("final_warned", false))
	c.wounds = int(data.get("wounds", 0))
	var lg: Dictionary = data.get("last_growth", {})
	for k: String in lg:
		c.last_growth[k] = int(lg[k])
	c.wins = int(data.get("wins", 0))
	c.renown = int(data.get("renown", 0))
	return c
