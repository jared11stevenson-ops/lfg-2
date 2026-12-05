class_name Bestiary
extends RefCounted
## Every kind of animal you have met, across all runs. Entries record the year of the first meeting.
static func note(arch_id: String, year: int) -> bool:
	if arch_id == "" or Profile.flag("seen", arch_id): return false
	Profile.set_flag("seen", arch_id); Profile.set_val("seen_year", arch_id, year); return true
static func seen_count() -> int: return Profile.count_flags("seen")
static func total() -> int: return Archetypes.LIST.size()
static func entries() -> Array:
	var out: Array = []
	for a in Archetypes.LIST:
		var seen := Profile.flag("seen", str(a["id"]))
		var g: Dictionary = a["g"]
		var diet := "hunter" if float(g.get("carniv", 0.0)) > 0.5 else ("grazer" if float(g.get("carniv", 0.0)) < 0.2 else "forager")
		out.append({"id": a["id"], "name": str(a["name"]) if seen else "???", "seen": seen, "diet": diet if seen else "", "year": int(Profile.get_val("seen_year", str(a["id"]), 0))})
	return out
