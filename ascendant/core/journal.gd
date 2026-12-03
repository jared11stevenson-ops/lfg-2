class_name Journal
extends RefCounted
## The player's journal: the story so far, from the player's own people and from the wider world.
const MINE_TYPES := ["civ", "era", "wonder", "doctrine", "space", "crisis", "tech", "alliance", "vendor", "conquest", "collapse", "famine", "war", "schism", "trade", "invention", "domestication", "theft", "dawn", "meme", "contact", "innovation"]
const WORLD_TYPES := ["space", "hegemony", "wonder", "extinction", "speciation", "innovation"]
const CAP := 500

## Which scope (if any) an event belongs to: "me" for the player's species, "world" for the big happenings anywhere, "" to skip.
static func scope_of(e: Dictionary, player_sp: int) -> String:
	var t: String = str(e.get("type", ""))
	if int(e.get("sp", -1)) == player_sp and t in MINE_TYPES: return "me"
	if t in ["space", "hegemony", "wonder", "extinction"]: return "world"
	return ""

## A one-line phrasing for the player's own life events.
static func life(kind: String, gen: int, how: String = "") -> String:
	match kind:
		"died": return "Generation %d died (%s)." % [gen, how]
		"heir": return "Generation %d takes up the line." % gen
		"new_line": return "A new bloodline begins."
	return ""

static func visible(entries: Array, scope: String) -> Array:
	var out: Array = []
	for e in entries:
		if scope == "all" or e["scope"] == scope or (scope == "me" and e["scope"] == "life"): out.append(e)
	return out
