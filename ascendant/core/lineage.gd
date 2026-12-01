class_name Lineage
extends RefCounted
## The player's bloodline over generations: which traits have risen or fallen since the founder, and a breeding focus the player can steer.
const FOCUS_TRAITS := ["speed", "strength", "armor", "size", "vision", "c_manip", "c_plan", "c_comm", "social", "fertility", "lifespan", "metab"]
const FOCUS_NAMES := {"speed": "Speed", "strength": "Strength", "armor": "Armour", "size": "Size", "vision": "Sight", "c_manip": "Dexterity", "c_plan": "Planning", "c_comm": "Communication", "social": "Sociability", "fertility": "Fertility", "lifespan": "Lifespan", "metab": "Metabolism"}
const FOCUS_STEP := 0.04          # per litter the favoured trait is pulled toward the better parent's value and nudged up by this much

## [{trait, name, now, base, delta}] for every focus trait, in FOCUS_TRAITS order.
static func report(base: PackedFloat32Array, cur: PackedFloat32Array) -> Array:
	var out: Array = []
	for t in FOCUS_TRAITS:
		var n := Genome.get_g(cur, t); var b := Genome.get_g(base, t)
		out.append({"trait": t, "name": FOCUS_NAMES[t], "now": n, "base": b, "delta": n - b})
	return out

## The biggest risers (positive) and fallers (negative) since the founder.
static func movers(rep: Array, k: int = 2) -> Dictionary:
	var sorted := rep.duplicate()
	sorted.sort_custom(func(a, b): return a["delta"] > b["delta"])
	var up: Array = sorted.filter(func(e): return e["delta"] > 0.02).slice(0, k)
	var down: Array = sorted.filter(func(e): return e["delta"] < -0.02)
	down.reverse()
	return {"up": up, "down": down.slice(0, k)}

## Selective breeding: pull the child's favoured trait toward the better parent and nudge it up. Returns the changed genome (the input is not modified).
static func apply_focus(child: PackedFloat32Array, pa: PackedFloat32Array, pb: PackedFloat32Array, focus_trait: String) -> PackedFloat32Array:
	if focus_trait == "" or not Genome.IDX.has(focus_trait): return child
	var g := child.duplicate()
	var best := maxf(Genome.get_g(pa, focus_trait), Genome.get_g(pb, focus_trait))
	var v := Genome.get_g(g, focus_trait)
	Genome.set_g(g, focus_trait, clampf(lerpf(v, best, 0.5) + FOCUS_STEP, 0.0, 1.0))
	return g
