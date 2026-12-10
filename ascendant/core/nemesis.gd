class_name Nemesis
extends RefCounted
## The Nemesis system (prototype): named individual rivals that REMEMBER the bloodline and each other.
##
## ENTRY POINTS for the life loop (game/nemesis_layer.gd, reached as play.nemesis):
##   play.nemesis.on_player_death(cause: String, killer: Critter, run_info := {name, sp_name, gen}) -> Dictionary
##       a life ended; if another species' animal killed it, that animal becomes/stays a named nemesis (rank+1, title, behaviour, feud on the line).
##       Returns {nid, name, title, full, sp_name, rank, line, prose} for the death card, or {}. play._on_died already calls it for the normal game.
##   play.nemesis.on_heir_spawn(heir: Critter, new_line := false) -> Array
##       the heir takes up the line: feuds pass on, hunters spawn near where the heir woke within the first minute. play.resolve_death already calls it.
##   play.nemesis.reg.to_dict() / play.nemesis.adopt(dict): save and resume (core/save_game.gd does it).
## Pure data + rules, no nodes: game/nemesis_layer.gd binds these records to living Critters and draws them.
## A rival record is a Dictionary (saveable as-is):
##   {nid, name, title, sp, sp_name, arch, kind ("apex" | "champion" | "rook"), civ_id, rank 1..MAX_RANK, scars [], wins, losses, escapes,
##    grudge 0..1, behaviours [], victims [{gen, name, line}], feud_line, state ("lurking" | "hunting" | "engaged" | "fled" | "dead" | "spared" | "recruited" | "maimed"),
##    hunt_t (seconds until it reaches the heir), rivals [nid], born_tick, last_tick, critter_id}
const MAX_RANK := 5
const MAX_ACTIVE := 3                 # living, hostile rivals at once
const WOUND_PROMOTE := 0.45           # a predator that took this share of your health and lived is remembered
const BEHAVIOURS := ["hunts_heirs", "ambush", "calls_kin", "bluff", "flees_returns"]
const BEHAVIOUR_NAMES := {"hunts_heirs": "hunts your heirs", "ambush": "waits at your nest", "calls_kin": "calls its kin", "bluff": "feints before it strikes", "flees_returns": "flees when hurt, returns stronger"}
const SCARS := ["a torn ear", "a blind eye", "a broken fang", "a split lip", "a burnt flank", "a crooked leg", "a notched tail", "a bald scar across the back"]
const PRE := ["Ash", "Grim", "Rot", "Thorn", "Gore", "Black", "Scar", "Hollow", "Red", "Night", "Bone", "Murk", "Sorrow", "Cinder", "Gall"]
const SUF := ["maw", "fang", "claw", "tooth", "gut", "hide", "eye", "wing", "tail", "jaw", "spine", "hook"]

var rivals: Array = []          # every record ever made (dead ones stay: the chronicle and heirs remember them)
var next_nid := 1
var lines: Array = []             # [{tick, text}] prose lines not yet handed to the journal
var created := 0                # counters for the reports
var by_kind := {}

static func make_name(seed_: int) -> String:
	return str(PRE[seed_ % PRE.size()]) + str(SUF[(seed_ * 7 + 3) % SUF.size()])

static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) if s != "" else s

## The epithet earned from what it has done. Pure: depends only on the record.
static func title_for(n: Dictionary) -> String:
	var v: Array = n["victims"]
	var w: int = int(n["wins"])
	if int(n["escapes"]) >= 2: return "the Unkillable"
	if v.size() >= 3: return "Who Took %d Generations" % v.size()
	if w >= 2 and not v.is_empty(): return "Bane of the Line of %s" % str(v[0]["name"])
	if w >= 1 and not v.is_empty(): return "the %s-Breaker" % _cap(str(v[v.size() - 1]["sp"]).split(" ")[-1])
	if (n["scars"] as Array).size() >= 2: return "the Twice-Scarred"
	if (n["scars"] as Array).size() == 1: return "the Scarred"
	if str(n["kind"]) == "champion": return "Champion of the %s" % str(n.get("civ_name", "Clans"))
	return "the Watcher"

static func full_name(n: Dictionary) -> String:
	return "%s %s" % [n["name"], n["title"]]

## Bonus multipliers a rank gives its body (health, bite). Rank 1 is a strong ordinary animal.
static func body_mult(rank: int) -> Dictionary:
	return {"hp": 1.0 + 0.3 * float(rank), "bite": 1.0 + 0.15 * float(rank), "speed": 1.0 + 0.04 * float(rank)}

func active() -> Array:
	return rivals.filter(func(n): return str(n["state"]) in ["lurking", "hunting", "engaged", "fled", "maimed"])

func get_n(nid: int) -> Dictionary:
	for n in rivals: if int(n["nid"]) == nid: return n
	return {}

func by_critter(cid: int) -> Dictionary:
	for n in rivals:
		if int(n["critter_id"]) == cid and str(n["state"]) in ["lurking", "hunting", "engaged", "fled", "maimed", "recruited"]: return n
	return {}

func say(tick: int, text: String) -> void:
	lines.append({"tick": tick, "text": text})

## Should this animal be raised to a nemesis? `cause` is "killed" (it killed the player), "wounded" (it took WOUND_PROMOTE of the player's health and the player
## escaped), "provoked" (a people's member the player struck), "war" (a war against the player's people).
func can_promote(cid: int, cause: String) -> bool:
	if not by_critter(cid).is_empty(): return false
	if cause == "killed": return true                       # anything that kills you is always remembered (it replaces the weakest rival when full)
	return active().size() < MAX_ACTIVE

## Make a new rival. info: {critter_id, sp, sp_name, arch, civ_id, civ_name, seed, is_rook}. Returns the record.
func promote(info: Dictionary, cause: String, tick: int, line_id: int) -> Dictionary:
	if cause == "killed" and active().size() >= MAX_ACTIVE:
		var weakest: Dictionary = {}
		for o in active(): if weakest.is_empty() or int(o["rank"]) < int(weakest["rank"]): weakest = o
		weakest["state"] = "forgotten"
	var kind := "champion" if int(info.get("civ_id", -1)) >= 0 else ("rook" if bool(info.get("is_rook", false)) else "apex")
	var tongue_name := Naming.personal(str(info.get("tongue", "")), int(info.get("seed", 0))) if str(info.get("tongue", "")) != "" else ""
	var n := {"nid": next_nid, "name": tongue_name if tongue_name != "" else make_name(int(info.get("seed", next_nid * 13)) + next_nid), "title": "", "sp": int(info.get("sp", -1)), "sp_name": str(info.get("sp_name", "beast")),
		"arch": str(info.get("arch", "")), "kind": kind, "civ_id": int(info.get("civ_id", -1)), "civ_name": str(info.get("civ_name", "")), "rank": 1, "scars": [], "wins": 0, "losses": 0,
		"escapes": 0, "grudge": 0.35, "behaviours": ["hunts_heirs"], "victims": [], "feud_line": line_id, "state": "lurking", "hunt_t": 0.0, "rivals": [], "born_tick": tick,
		"last_tick": tick, "critter_id": int(info.get("critter_id", -1)), "cause": cause, "home": info.get("home", Vector2.ZERO)}
	next_nid += 1
	for o in active():
		(o["rivals"] as Array).append(int(n["nid"])); (n["rivals"] as Array).append(int(o["nid"]))
	n["title"] = title_for(n)
	rivals.append(n)
	created += 1; by_kind[kind] = int(by_kind.get(kind, 0)) + 1
	say(tick, NemesisProse.born(n, cause))
	for rid in n["rivals"]:
		var o := get_n(int(rid))
		if not o.is_empty(): say(tick, NemesisProse.rivalry(n, o)); break
	return n

## It beat the player (killed them). Rank, scar-free victory, title, a new behaviour, more grudge. `rng_pick` picks the new behaviour (deterministic for tests).
func on_beat_player(n: Dictionary, victim_name: String, victim_sp: String, gen: int, tick: int, rng_pick: int = 0) -> void:
	n["wins"] = int(n["wins"]) + 1
	n["rank"] = mini(int(n["rank"]) + 1, MAX_RANK)
	(n["victims"] as Array).append({"gen": gen, "name": victim_name, "sp": victim_sp, "line": int(n["feud_line"])})
	n["grudge"] = minf(float(n["grudge"]) + 0.25, 1.0)
	var free: Array = BEHAVIOURS.filter(func(b): return not (b in (n["behaviours"] as Array)))
	var learned := ""
	if not free.is_empty():
		learned = str(free[rng_pick % free.size()]); (n["behaviours"] as Array).append(learned)
	n["title"] = title_for(n)
	n["state"] = "lurking"; n["last_tick"] = tick
	say(tick, NemesisProse.victory(n, victim_name, gen, learned))

## The player beat it in a fight. choice: "slay" | "maim" | "spare" | "recruit" | "fled" (it ran before the end).
func on_player_beats(n: Dictionary, choice: String, gen: int, tick: int, scar_pick: int = 0) -> void:
	n["losses"] = int(n["losses"]) + 1; n["last_tick"] = tick
	match choice:
		"slay":
			n["state"] = "dead"
		"maim":
			(n["scars"] as Array).append(str(SCARS[scar_pick % SCARS.size()]))
			n["rank"] = maxi(int(n["rank"]) - 1, 1); n["grudge"] = minf(float(n["grudge"]) + 0.3, 1.0); n["state"] = "maimed"; n["hunt_t"] = 90.0
		"spare":
			n["grudge"] = maxf(float(n["grudge"]) - 0.4, 0.0)
			n["state"] = "spared" if float(n["grudge"]) <= 0.05 else "lurking"
			n["hunt_t"] = 120.0
		"recruit":
			n["grudge"] = 0.0; n["state"] = "recruited"
		"fled":
			n["escapes"] = int(n["escapes"]) + 1
			(n["scars"] as Array).append(str(SCARS[scar_pick % SCARS.size()]))
			n["rank"] = mini(int(n["rank"]) + 1, MAX_RANK); n["grudge"] = minf(float(n["grudge"]) + 0.15, 1.0)
			n["state"] = "fled"; n["hunt_t"] = 60.0
	n["title"] = title_for(n)
	say(tick, NemesisProse.beaten(n, choice, gen))

## Can it be recruited? Only a people's champion or a social, sapient kind can be talked into the line's service, and only once its grudge is low.
static func recruitable(n: Dictionary) -> bool:
	return (str(n["kind"]) == "champion" or str(n["kind"]) == "rook") and float(n["grudge"]) <= 0.6

## The heir takes up the line: every feud against the line passes on. The rivals that "hunt heirs" set out for the new body; the others lurk.
## new_line: the bloodline ended and a new one began in the same people: ancestral feuds carry on at half grudge ("the blood remembers").
func on_heir(line_id: int, gen: int, tick: int, new_line: bool = false) -> Array:
	var hunters: Array = []
	for n in active():
		if new_line:
			n["grudge"] = float(n["grudge"]) * 0.5; n["feud_line"] = line_id
		if int(n["feud_line"]) != line_id: continue
		if "hunts_heirs" in (n["behaviours"] as Array) and float(n["grudge"]) >= 0.3:
			n["state"] = "hunting"; n["hunt_t"] = maxf(10.0, 45.0 - 6.0 * float(n["rank"]))
			hunters.append(n)
		say(tick, NemesisProse.inherited(n, gen, new_line))
	return hunters

## How tense is this feud right now (0..1): the grudge, how close it is, and whether it is on the hunt.
static func tension(n: Dictionary, dist: float) -> float:
	var near := clampf(1.0 - dist / 900.0, 0.0, 1.0) if dist >= 0.0 else 0.0
	var hunt := 0.25 if str(n["state"]) == "hunting" else 0.0
	return clampf(0.45 * float(n["grudge"]) + 0.4 * near + hunt, 0.0, 1.0)

## Two rivals of the line met: the one that wins the fight inherits the other's grudge and fame.
func on_rival_kills_rival(winner: Dictionary, loser: Dictionary, tick: int) -> void:
	loser["state"] = "dead"
	winner["rank"] = mini(int(winner["rank"]) + 1, MAX_RANK)
	winner["grudge"] = maxf(float(winner["grudge"]), float(loser["grudge"]))
	for v in loser["victims"]: (winner["victims"] as Array).append(v)
	winner["title"] = title_for(winner)
	say(tick, NemesisProse.rival_dead(winner, loser))

func to_dict() -> Dictionary:
	return {"rivals": rivals.duplicate(true), "next_nid": next_nid, "created": created, "by_kind": by_kind.duplicate()}

static func from_dict(d: Dictionary) -> Nemesis:
	var m := Nemesis.new()
	m.rivals = (d.get("rivals", []) as Array).duplicate(true); m.next_nid = int(d.get("next_nid", 1)); m.created = int(d.get("created", 0)); m.by_kind = (d.get("by_kind", {}) as Dictionary).duplicate()
	return m
