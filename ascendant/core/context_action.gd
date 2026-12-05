class_name ContextAction
extends RefCounted
## One adaptive button: the most useful thing to do right here. Returns {id, label} (id is a PlayScene.do_action id) or {}.
static func pick(play: PlayScene) -> Dictionary:
	var p: Critter = play.player
	if not is_instance_valid(p) or play.backdrop or not play.death_card.is_empty(): return {}
	if play._near_ruin(p): return {"id": "search", "label": "Search the ruin"}
	if play._near_civ(p): return {"id": "trade", "label": "Trade"}
	if p.is_adult() and p.mate_cd <= 0.0 and not play.mate_candidates(p).is_empty(): return {"id": "mate", "label": "Pair with a mate"}
	return {}
