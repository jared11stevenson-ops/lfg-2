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
