class_name CreatureData
extends RefCounted
## One creature. Plain data plus (de)serialization; rules live in core/systems.

const STAT_KEYS: PackedStringArray = ["might", "guile", "vigor", "nerve", "swiftness", "bulk"]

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


func stat(key: String) -> int:
	return stats.get(key, 0)


func is_elder() -> bool:
	return lifespan_weeks > 0 and age_weeks * 4 >= lifespan_weeks * 3


func to_dict() -> Dictionary:
	return {
		"id": id, "species_id": species_id, "given_name": given_name,
		"age_weeks": age_weeks, "lifespan_weeks": lifespan_weeks, "alive": alive,
		"stats": stats.duplicate(), "mutation_ids": mutation_ids.duplicate(),
		"scars": scars.duplicate(true), "kills": kills, "titles": titles.duplicate(),
		"bonds": bonds.duplicate(), "grudges": grudges.duplicate(),
		"enclosure_id": enclosure_id,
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
	return c
