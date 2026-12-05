class_name TouchTutorial
extends RefCounted
## Which on-screen control to spotlight next, from the first steps still undone. "" when finished or after 10 minutes.
const MAP := {"move": "stick", "strike": "strike", "graze": "graze", "ability": "ability", "gather": "gather", "craft": "craft", "mate": "mate", "people": "people"}
static func target(acted: Dictionary, play_seconds: float) -> String:
	if play_seconds > 600.0 or not Settings.hints: return ""
	for st in Legacy.first_steps(acted):
		if not st["done"]: return str(MAP.get(st["id"], ""))
	return ""
