class_name ContextAction
extends RefCounted
## One adaptive button: the most useful thing to do right here. Returns {id, label} (id is a PlayScene.do_action id) or {}.
static func pick(play: PlayScene) -> Dictionary:
	var p: Critter = play.player
	if not is_instance_valid(p) or play.backdrop or not play.death_card.is_empty(): return {}
	if play._near_ruin(p): return {"id": "search", "label": "Search the ruin"}
	if play._near_civ(p): return {"id": "trade", "label": "Trade"}
	if p.is_adult() and p.mate_cd <= 0.0 and not play.mate_candidates(p).is_empty(): return {"id": "mate", "label": "Pair with a mate"}
	if secrete_ok(p): return {"id": "secrete", "label": "Secrete " + secrete_material(p)}          # the keyboard has F for this; a phone had no way to
	return {}

## A body that can produce material (silk, wax) and has the energy and room for one more.
static func secrete_ok(p: Critter) -> bool:
	return float(p.ph.get("secrete", 0.0)) >= 0.45 and p.energy >= 0.25 and p.inv_count() < p.carry_cap()

static func secrete_material(p: Critter) -> String:
	return "silk" if p.bp == Genome.BP.ARACH or float(p.ph.get("secrete", 0.0)) > 0.7 else "wax"
