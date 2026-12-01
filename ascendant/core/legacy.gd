class_name Legacy
extends RefCounted
## The game layer over the simulation: what the player is trying to do (objectives), when a run has been won or lost, and the legacy score.

## Objectives for the player's species, as [{text, done}]; the HUD shows the first few unfinished ones.
static func objectives(sim: EcoSim, sp: int, generation: int) -> Array:
	var best_era := -1; var wonders := 0; var inv := 0; var orbit := false; var colonies := 0; var trans := false; var founded := false
	for c in sim.civs:
		if c["sp"] != sp: continue
		founded = true
		if c["collapsed"] < 0: best_era = maxi(best_era, int(c["era"]))
		wonders += (c.get("wonders", []) as Array).size()
		inv = maxi(inv, (c["know"] as Dictionary).size())
		if c.get("orbit_t", -1) >= 0: orbit = true
		colonies = maxi(colonies, int(c.get("colonies", 0)))
		if c.get("transcended_t", -1) >= 0: trans = true
	var o: Array = []
	o.append({"text": "Awaken your people (found a culture)", "done": founded})
	for e in [1, 2, 3, 4, 5]:
		o.append({"text": "Lead your people to the %s age" % Civ.ERA_NAMES[e], "done": best_era >= e})
	o.append({"text": "Raise a wonder", "done": wonders > 0})
	o.append({"text": "Raise three wonders", "done": wonders >= 3})
	o.append({"text": "Invent ten crafts", "done": inv >= 10})
	o.append({"text": "Reach orbit", "done": orbit})
	o.append({"text": "Settle three colonies in the sky", "done": colonies >= 3})
	o.append({"text": "Transcend", "done": trans})
	o.append({"text": "Raise a bloodline of five generations", "done": generation >= 5})
	return o

static func score(sim: EcoSim, sp: int, generation: int) -> Dictionary:
	var parts := {}
	var era := 0; var wonders := 0; var inv := 0; var orbit := 0; var cols := 0; var trans := 0; var alive := 0
	for c in sim.civs:
		if c["sp"] != sp: continue
		era = maxi(era, int(c["era"]))
		wonders += (c.get("wonders", []) as Array).size()
		inv = maxi(inv, (c["know"] as Dictionary).size())
		if c.get("orbit_t", -1) >= 0: orbit = 1
		cols = maxi(cols, int(c.get("colonies", 0)))
		if c.get("transcended_t", -1) >= 0: trans = 1
		if c["collapsed"] < 0: alive += 1
	parts["Ages climbed"] = 50 * era
	parts["Wonders raised"] = 80 * wonders
	parts["Crafts invented"] = 12 * inv
	parts["Reached orbit"] = 400 * orbit
	parts["Sky colonies"] = 120 * cols
	parts["Transcended"] = 800 * trans
	parts["Living cultures"] = 15 * mini(alive, 6)
	parts["Bloodline generations"] = 25 * maxi(generation - 1, 0)
	if sim.space_first >= 0 and sim.civs[sim.space_first]["sp"] == sp: parts["First to orbit"] = 300
	if sim.hegemon >= 0 and sim.civs[sim.hegemon]["sp"] == sp: parts["World ruler"] = 250
	var total := 0
	for k in parts: total += int(parts[k])
	return {"total": total, "parts": parts}

## One-shot run events for the player's species. Returns {id, victory, title, text} or {} if nothing new; `seen` remembers what was already announced.
static func check_end(sim: EcoSim, sp: int, seen: Dictionary) -> Dictionary:
	for c in sim.civs:
		if c["sp"] == sp and c.get("transcended_t", -1) >= 0 and not seen.has("transcend"):
			seen["transcend"] = true
			return {"id": "transcend", "victory": true, "title": "TRANSCENDENCE", "text": "%s have passed beyond the world's story. No people has gone further." % c["name"]}
	if sim.space_first >= 0 and not seen.has("orbit"):
		var f: Dictionary = sim.civs[sim.space_first]
		seen["orbit"] = true
		if f["sp"] == sp:
			return {"id": "orbit", "victory": true, "title": "FIRST TO THE STARS", "text": "%s are the first of all peoples to reach orbit." % f["name"]}
		return {"id": "orbit_rival", "victory": false, "title": "A RIVAL REACHES THE SKY", "text": "%s have reached orbit first. The race is not over: you can still settle the sky and transcend." % f["name"]}
	if sim.species[sp]["extinct"] >= 0 and not seen.has("extinct"):
		seen["extinct"] = true
		return {"id": "extinct", "victory": false, "title": "THE LINE ENDS", "text": "Your species is gone from the world. What you built remains in ruins."}
	return {}


## The first ten minutes: a short chain of things to try, ticked off as the player does them (PlayScene.acted).
const FIRST_STEPS := [
	["move", "Move with WASD, aim with the mouse"],
	["graze", "Hold E to graze, or to eat a carcass"],
	["strike", "Strike with the left mouse button"],
	["ability", "Use your body's special move with Q"],
	["gather", "Hold G to gather materials from the land"],
	["craft", "Press C to invent from what you gathered"],
	["mate", "Find a mate and press R (heirs carry on)"],
	["people", "Press P to see your people and wonders"],
]

static func first_steps(acted: Dictionary) -> Array:
	var out: Array = []
	for st in FIRST_STEPS: out.append({"id": st[0], "text": st[1], "done": acted.has(st[0])})
	return out
