class_name CampaignState
extends RefCounted
## Root of the saveable world. Every later milestone adds fields via a migration.

const CAMPAIGN_WEEKS: int = 12

var week: int = 1
var debt: int = 0
var marks: int = 0
var favor: int = 0
var creatures: Array[CreatureData] = []
var rng: RngSet = RngSet.new(1)
var next_id: int = 1


func new_id(prefix: String) -> String:
	var out: String = "%s_%d" % [prefix, next_id]
	next_id += 1
	return out


func find_creature(creature_id: String) -> CreatureData:
	for c: CreatureData in creatures:
		if c.id == creature_id:
			return c
	return null


func to_dict() -> Dictionary:
	var list: Array[Dictionary] = []
	for c: CreatureData in creatures:
		list.append(c.to_dict())
	return {
		"week": week, "debt": debt, "marks": marks, "favor": favor,
		"next_id": next_id, "creatures": list, "rng": rng.to_dict(),
	}


static func from_dict(data: Dictionary) -> CampaignState:
	var s := CampaignState.new()
	s.week = int(data.get("week", 1))
	s.debt = int(data.get("debt", 0))
	s.marks = int(data.get("marks", 0))
	s.favor = int(data.get("favor", 0))
	s.next_id = int(data.get("next_id", 1))
	for entry: Variant in data.get("creatures", []):
		var d: Dictionary = entry
		s.creatures.append(CreatureData.from_dict(d))
	var r: Dictionary = data.get("rng", {})
	if not r.is_empty():
		s.rng.from_dict(r)
	return s
