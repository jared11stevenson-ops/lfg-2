extends Node
## Loads every JSON content file. All gameplay content is data; systems only interpret it.

var classes = {}
var class_order: Array = []
var skills := {}
var verses := {}
var items := {}      # items.json root
var creatures := {}
var bosses := {}
var biomes := {}
var survivors := {}
var buildings := {}
var codex := {}
var codex_order: Array = []
var mods := {}
var passives := {}

const DMG_TYPES := ["phys", "fire", "light", "holy", "void"]
const DMG_COLORS := {"phys": "#e0e0e0", "fire": "#ff8030", "light": "#9ad0ff", "holy": "#fff0a0", "void": "#c070ff"}
const SLOTS := ["weapon", "offhand", "head", "chest", "hands", "feet", "amulet", "ring1", "ring2"]
const SLOT_NAMES := {"weapon": "Weapon", "offhand": "Off-hand", "head": "Head", "chest": "Chest", "hands": "Hands", "feet": "Feet", "amulet": "Amulet", "ring1": "Ring", "ring2": "Ring"}

func _ready() -> void:
	var arr = _load("classes")
	for c in arr:
		classes[c.id] = c
		class_order.append(c.id)
	skills = _load("skills")
	verses = _load("verses")
	items = _load("items")
	creatures = _load("creatures")
	bosses = _load("bosses")
	biomes = _load("biomes")
	survivors = _load("survivors")
	buildings = _load("buildings")
	mods = _load("modifiers")
	passives = _load("passives")
	for e in _load("codex"):
		codex[e.id] = e
		codex_order.append(e.id)

func _load(name: String):
	var path = "res://data/%s.json" % name
	var f = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing data file " + path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed == null:
		push_error("Bad JSON in " + path)
		return {}
	return parsed

static func col(hex: String) -> Color:
	return Color.html(hex)

static func hp_scale(lvl: int) -> float:
	var l = float(lvl - 1)
	return 1.0 + 0.2 * l + 0.006 * l * l

static func dmg_scale(lvl: int) -> float:
	return 1.0 + 0.11 * float(lvl - 1)

static func xp_for_level(l: int) -> int:
	return int(35.0 * pow(float(l), 1.7))

func area_level(tier: int, cycle: int = 0) -> int:
	return 1 + (tier - 1) * 4 + cycle * 12
