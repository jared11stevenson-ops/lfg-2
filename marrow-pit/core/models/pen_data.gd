class_name PenData
extends RefCounted
## One pen in the kennel grid. Pens sit in a 2-wide grid; adjacency is derived from index.

const GRID_COLS: int = 2
const MAX_HABITAT_MUTATIONS: int = 3

var id: String = ""
var index: int = 0
var habitat_id: String = ""
var size_su: int = 4
var wet: bool = false
var marrow: float = 30.0
var valve: float = 0.0
var rot: float = 0.0
var resident_ids: Array[String] = []
var upgrades: Array[String] = []
var habitat_mutations: Array[String] = []
var imprint: Dictionary[String, float] = {}   # mutation category -> 0..100
var signs: bool = false         # breach signs shown; breach fires next week unless reinforced
var reinforced: bool = false


func is_adjacent(other: PenData) -> bool:
	var ax: int = index % GRID_COLS
	var ay: int = index / GRID_COLS
	var bx: int = other.index % GRID_COLS
	var by: int = other.index / GRID_COLS
	return absi(ax - bx) + absi(ay - by) == 1


func to_dict() -> Dictionary:
	return {
		"id": id, "index": index, "habitat_id": habitat_id, "size_su": size_su, "wet": wet,
		"marrow": marrow, "valve": valve, "rot": rot, "resident_ids": resident_ids.duplicate(),
		"upgrades": upgrades.duplicate(), "habitat_mutations": habitat_mutations.duplicate(),
		"imprint": imprint.duplicate(), "signs": signs, "reinforced": reinforced,
	}


static func from_dict(d: Dictionary) -> PenData:
	var p := PenData.new()
	p.id = str(d.get("id", ""))
	p.index = int(d.get("index", 0))
	p.habitat_id = str(d.get("habitat_id", ""))
	p.size_su = int(d.get("size_su", 4))
	p.wet = bool(d.get("wet", false))
	p.marrow = float(d.get("marrow", 30.0))
	p.valve = float(d.get("valve", 0.0))
	p.rot = float(d.get("rot", 0.0))
	for r: Variant in d.get("resident_ids", []):
		p.resident_ids.append(str(r))
	for u: Variant in d.get("upgrades", []):
		p.upgrades.append(str(u))
	for h: Variant in d.get("habitat_mutations", []):
		p.habitat_mutations.append(str(h))
	var im: Dictionary = d.get("imprint", {})
	for k: String in im:
		p.imprint[k] = float(im[k])
	p.signs = bool(d.get("signs", false))
	p.reinforced = bool(d.get("reinforced", false))
	return p
