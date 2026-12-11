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
var pens: Array[PenData] = []
var vein_pressure: float = 30.0
var actions_left: int = 5
var pending_breaches: Array[String] = []   # pen ids awaiting a player response
var bones: int = 0
var marrow_vials: int = 0
var trophies: Array[Dictionary] = []        # {creature_name, species_id, kind}
var hall_of_bones: Array[Dictionary] = []   # {name, species_id, epitaph, week, cause}
var pending_ceremonies: Array[Dictionary] = []   # {creature_id, name, species_id, bones, cause}
var gentle: bool = false          # Gentle mode: softer debt pressure and claims (permadeath unchanged)
var tournament_round: int = 0     # 0 not started, 1..3 in progress, 4 finished
var tournament_wins: int = 0
var season_over: bool = false
var ending: String = ""
var bouts_fought: int = 0
var shortfall: int = 0                      # carried unpaid installment
var missed_tallies: int = 0
var claim_armed: bool = false               # Notice 2 issued: claim triggers next Tally
var paid_this_tally: int = 0
var hands: Array[Dictionary] = []   # {id, name, nerve, status: ready|hurt|lost, hurt_until_week}
const ACTIONS_PER_WEEK: int = 5


func new_id(prefix: String) -> String:
	var out: String = "%s_%d" % [prefix, next_id]
	next_id += 1
	return out


func find_pen(pen_id: String) -> PenData:
	for p: PenData in pens:
		if p.id == pen_id:
			return p
	return null


func pen_of(creature_id: String) -> PenData:
	for p: PenData in pens:
		if p.resident_ids.has(creature_id):
			return p
	return null


func find_creature(creature_id: String) -> CreatureData:
	for c: CreatureData in creatures:
		if c.id == creature_id:
			return c
	return null


func to_dict() -> Dictionary:
	var list: Array[Dictionary] = []
	for c: CreatureData in creatures:
		list.append(c.to_dict())
	var pen_list: Array[Dictionary] = []
	for p: PenData in pens:
		pen_list.append(p.to_dict())
	return {
		"week": week, "debt": debt, "marks": marks, "favor": favor,
		"next_id": next_id, "creatures": list, "rng": rng.to_dict(),
		"pens": pen_list, "vein_pressure": vein_pressure, "actions_left": actions_left,
		"pending_breaches": pending_breaches.duplicate(),
		"bones": bones, "marrow_vials": marrow_vials, "hands": hands.duplicate(true),
		"trophies": trophies.duplicate(true), "hall_of_bones": hall_of_bones.duplicate(true),
		"shortfall": shortfall, "missed_tallies": missed_tallies, "claim_armed": claim_armed,
		"paid_this_tally": paid_this_tally,
		"pending_ceremonies": pending_ceremonies.duplicate(true), "gentle": gentle, "tournament_round": tournament_round, "tournament_wins": tournament_wins, "season_over": season_over, "ending": ending, "bouts_fought": bouts_fought,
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
	for entry: Variant in data.get("pens", []):
		var pd: Dictionary = entry
		s.pens.append(PenData.from_dict(pd))
	s.vein_pressure = float(data.get("vein_pressure", 30.0))
	s.actions_left = int(data.get("actions_left", 5))
	for b: Variant in data.get("pending_breaches", []):
		s.pending_breaches.append(str(b))
	for t: Variant in data.get("trophies", []):
		var td: Dictionary = t
		s.trophies.append(JsonUtil.restore_ints(td))
	for hb: Variant in data.get("hall_of_bones", []):
		var hd2: Dictionary = hb
		s.hall_of_bones.append(JsonUtil.restore_ints(hd2))
	for pc: Variant in data.get("pending_ceremonies", []):
		var pcd: Dictionary = pc
		s.pending_ceremonies.append(JsonUtil.restore_ints(pcd))
	s.gentle = bool(data.get("gentle", false))
	s.tournament_round = int(data.get("tournament_round", 0))
	s.tournament_wins = int(data.get("tournament_wins", 0))
	s.season_over = bool(data.get("season_over", false))
	s.ending = str(data.get("ending", ""))
	s.bouts_fought = int(data.get("bouts_fought", 0))
	s.shortfall = int(data.get("shortfall", 0))
	s.missed_tallies = int(data.get("missed_tallies", 0))
	s.claim_armed = bool(data.get("claim_armed", false))
	s.paid_this_tally = int(data.get("paid_this_tally", 0))
	s.bones = int(data.get("bones", 0))
	s.marrow_vials = int(data.get("marrow_vials", 0))
	for h: Variant in data.get("hands", []):
		var hd: Dictionary = h
		s.hands.append(JsonUtil.restore_ints(hd))
	var r: Dictionary = data.get("rng", {})
	if not r.is_empty():
		s.rng.from_dict(r)
	return s
