class_name Status
extends RefCounted
## The status icons row: what is true of the player's body right now. Returns [{id, label, color}].
static func list(p: Critter, combo: int = 0) -> Array:
	var out: Array = []
	if p == null: return out
	if p.energy <= 0.05: out.append({"id": "starving", "label": "STARVING", "color": Color(1.0, 0.4, 0.35)})
	elif p.energy < 0.25: out.append({"id": "hungry", "label": "HUNGRY", "color": Color(1.0, 0.7, 0.3)})
	if p.hp < p.hp_max * 0.3: out.append({"id": "injured", "label": "INJURED", "color": Color(1.0, 0.4, 0.35)})
	if p.stamina < 0.15: out.append({"id": "tired", "label": "TIRED", "color": Color(0.7, 0.7, 1.0)})
	if p.buff_t > 0.0: out.append({"id": "empowered", "label": "POWER x2", "color": Color(1.0, 0.82, 0.35)})
	if p.stun > 0.0: out.append({"id": "stunned", "label": "STUNNED", "color": Color(1.0, 0.55, 0.9)})
	if p.burrowed: out.append({"id": "burrowed", "label": "BURROWED", "color": Color(0.8, 0.7, 0.5)})
	if p.flying: out.append({"id": "flying", "label": "FLYING", "color": Color(0.6, 0.85, 1.0)})
	if p.age_s > p.life_s * 0.75: out.append({"id": "elder", "label": "ELDER", "color": Color(0.8, 0.8, 0.8)})
	elif not p.is_adult(): out.append({"id": "young", "label": "YOUNG", "color": Color(0.8, 1.0, 0.8)})
	if combo >= 2: out.append({"id": "combo", "label": "COMBO x%d" % combo, "color": Color(1.0, 0.82, 0.35)})
	return out
