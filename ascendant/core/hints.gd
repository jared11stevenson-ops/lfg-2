class_name Hints
extends RefCounted
## Teaching hints for the people layer (the creature-level hints live in PlayScene). Returns [key, text] for the single most useful unseen hint, or [].
## `done` maps hint key -> times shown/learned; pending doctrine offers are re-shown for every new offer (key includes the offer tick).
## A hint about world time, shown once after the player has moved for a while: civilisations take years, so offer the speed keys.
static func speed(acted: Dictionary, done: Dictionary, play_seconds: float) -> Array:
	if play_seconds > 90.0 and not acted.has("speed") and not done.has("speed"):
		return ["speed", "Civilisations take years to rise: press ] to speed up time\n[ slows it again"]
	return []

## Species tips: one line about how this kind plays, then what threatens it, then how its people rise, spaced through the first minutes.
static func species(arch: String, done: Dictionary, play_seconds: float) -> Array:
	for k in 3:
		var due: float = [20.0, 140.0, 280.0][k]
		var key: String = "tip_" + SpeciesTips.KEYS[k]
		if play_seconds > due and not done.has(key) and SpeciesTips.line(arch, k) != "": return [key, SpeciesTips.line(arch, k)]
	return []

static func people(sim: EcoSim, sp: int, acted: Dictionary, done: Dictionary) -> Array:
	var mine := Doctrine.players_civ(sim, sp)
	if mine.is_empty(): return []
	var off: Array = mine.get("offer", [])
	if not off.is_empty():
		var key := "doctrine_%d" % int(mine.get("offer_t", 0))
		if not done.has(key):
			var names: Array = off.map(func(i): return Doctrine.POOL[i]["name"])
			return [key, ("A new age: press 1, 2 or 3 to choose a doctrine (P for details)" if not Pad.connected() else "A new age: D-pad up for the people panel, then A / B / X to choose") + "\n" + " / ".join(names)]
	if not done.has("people") and not acted.has("people"):
		return ["people", "Your species has founded a people. Press P to see its age,\ndoctrines and the race for wonders"]
	if not done.has("diplomacy") and not acted.has("diplomacy") and not Diplomacy.contacts(sim, mine).is_empty():
		return ["diplomacy", "Another people lives nearby. Press V for diplomacy\ntrade pacts, alliances, embargoes, spies"]
	var goal: String = mine.get("wonder_goal", "")
	if goal != "" and not done.has("wonder_goal") and Wonders.CATALOG.has(goal):
		return ["wonder_goal", "Your people is raising %s\nRivals can claim it first: P shows the race" % Wonders.CATALOG[goal]["name"]]
	if int(mine["era"]) >= 5 and not done.has("orbit_goal"):
		return ["orbit_goal", "The sky is within reach: the HUD names what blocks orbit\nbe a leading power, keep order, fund the programme"]
	return []


## Captions for sound cues.
static func caption(kind: String) -> String:
	match kind:
		"era": return "[rising chime] Your people enter a new age"
		"offer": return "[two notes] A doctrine choice awaits"
		"wonder": return "[bells] A wonder is raised"
		"orbit": return "[soaring chord] A people reaches the sky"
		"deal": return "[warm chord] Agreement"
		"refused": return "[falling notes] Refused"
		"defeat": return "[low falling notes] Defeat"
		"danger": return "[low drone] A hunter is near"
	return ""

## Situational hints, in priority order: [key, text, condition]. State comes from the play scene (see PlayScene._hint_state). Each is shown at most once.
const SITUATIONS := [
	["sit_danger", "A hunter is near: Shift dodges, but cover and distance save you.", "danger"],
	["sit_lowhp", "Badly hurt: get away and rest. Food and time heal you.", "lowhp"],
	["sit_hungry", "Starving: hold E on plants or beside a carcass.", "hungry"],
	["sit_tired", "Out of stamina: stop running for a moment, it refills when you slow down.", "tired"],
	["sit_young", "You are still young and cannot mate yet: eat, grow and stay safe.", "young"],
	["sit_old", "You are growing old: find a mate (R) so your line carries on.", "old"],
	["sit_pack", "Your pack is full: craft something (C) or drop items in I.", "pack_full"],
	["sit_fx", "Tip: tap II, then Settings. The Full effects box turns on music, weather and the senses view.", "fx"],
	["sit_materials", "Materials in hand: press C to open the workbench and invent a tool.", "materials"],
	["sit_heir", "An heir carries your line: its body is a blend of its parents'.", "heir"],
	["sit_steer", "In the bloodline panel (B), Enter on a trait makes your young favour it.", "steer"],
	["sit_journal", "J opens your journal: the story of your line and the world so far.", "journal"],
	["sit_pause", "Esc pauses and saves; F1 lists every key.", "pause"],
	["sit_oracle", "O shows each people's odds of reaching orbit first, and what holds yours back.", "oracle"],
	["sit_norms", "Your people holds cultural norms: P lists them and what they breed; V then 8 swaps one with a neighbour.", "norms"],
	["sit_tongue", "A neighbour speaks a different tongue: V then 6 studies their speech so you can trade and share ideas.", "tongue"],
	["sit_planet", "The biosphere is straining: V then 7 signs a clean-works accord that halves your emissions.", "planet"],
	["sit_unrest", "Unrest is rising: doctrines, wonders and peace calm a people.", "unrest"],
	["sit_wealth", "The treasury is empty: pacts, gifts and the space programme all need wealth.", "poor"],
]

static func rule_holds(rule: String, s: Dictionary) -> bool:
	match rule:
		"danger": return float(s.get("danger", 0.0)) > 0.55
		"lowhp": return float(s.get("hp_frac", 1.0)) < 0.3
		"hungry": return float(s.get("fed", 1.0)) < 0.2
		"tired": return float(s.get("stamina", 1.0)) < 0.08
		"young": return not bool(s.get("adult", true)) and float(s.get("seconds", 0.0)) > 40.0
		"old": return bool(s.get("adult", true)) and float(s.get("age_frac", 0.0)) > 0.8
		"pack_full": return bool(s.get("pack_full", false))
		"fx": return bool(s.get("fx_tip", false)) and float(s.get("seconds", 0.0)) > 150.0
		"materials": return bool(s.get("materials", false)) and not bool(s.get("crafted", false))
		"heir": return int(s.get("generation", 1)) > 1
		"steer": return float(s.get("seconds", 0.0)) > 200.0 and bool(s.get("mated", false))
		"journal": return float(s.get("seconds", 0.0)) > 400.0
		"pause": return float(s.get("seconds", 0.0)) > 520.0
		"oracle": return bool(s.get("has_civ", false)) and int(s.get("era", 0)) >= 2
		"norms": return bool(s.get("has_civ", false)) and int(s.get("norms", 0)) > 0
		"tongue": return bool(s.get("has_civ", false)) and bool(s.get("foreign_contact", false))
		"planet": return bool(s.get("has_civ", false)) and float(s.get("planet_stress", 0.0)) > 0.2 and not bool(s.get("accord", false))
		"unrest": return bool(s.get("has_civ", false)) and float(s.get("unrest", 0.0)) > 1.0
		"poor": return bool(s.get("has_civ", false)) and int(s.get("era", 0)) >= 3 and float(s.get("wealth", 99.0)) < 10.0
	return false

static func situation(s: Dictionary, done: Dictionary) -> Array:
	for r in SITUATIONS:
		if not done.has(r[0]) and rule_holds(r[2], s): return [r[0], r[1]]
	return []
