class_name CombatFighter
extends RefCounted
## Runtime state of one creature inside a bout. Built from CreatureData; never written back to it.

var id: String = ""
var side: String = "a"
var data: CreatureData = null
var hp: int = 0
var hp_max: int = 1
var vig: int = 0
var mig: int = 0
var spd: float = 0.0
var ref: float = 0.0
var hide: int = 0
var nerve: int = 0
var dis: int = 0
var size_class: int = 0
var base_attack: float = 0.0
var temper: float = 0.0
var stress: float = 0.0
var fatigue: float = 0.0
var bond: int = 0
var meter: float = 0.0
var downed: bool = false
var yielded: bool = false
var order: String = ""
var opening_order: String = ""
var triggers: Array[Dictionary] = []
var fired: Array[bool] = []
var auto_obey: bool = false
var bait_ready: bool = false
var took_crit: bool = false
var bleed_stacks: int = 0
var bleed_ticks: int = 0
var cripple: int = 0
var pinned: int = 0
var hauled: int = 0
var no_flinch: int = 0
var goad_actions: int = 0
var goad_dmg: float = 0.0
var steady_actions: int = 0
var fury_actions: int = 0
var fury_ignore: int = 0
var fury_used: bool = false
var first_hit_blocked: bool = false
var first_attack_dodged: bool = false
var second_heart: bool = false
var opening_strike: bool = false
var sig_hits: Array[Dictionary] = []
var memories: Array[Dictionary] = []   # {type, subject, intensity}
var bond_delta: int = 0


func hp_frac() -> float:
	return float(hp) / float(maxi(hp_max, 1))


func is_active() -> bool:
	return not downed and hauled <= 0
