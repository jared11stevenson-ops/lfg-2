class_name Awakening
extends RefCounted
## Why has this kind not awakened into a people? The four gates the simulation checks (see EcoSim's dawn rule), measured on the kind's average animal:
## a mind (cognition index above 0.30), hands (dexterity, silk or claws: manipulation above 0.28, silk above 0.5, or burrowing above 0.5), numbers (a deme of 60+),
## and accumulated culture (the ratchet reaching 70). Each row: {name, now, need, frac, ok, text}.
const MIND_NEED := 0.30
const HANDS_NEED := 0.28
const NUMBERS_NEED := 60.0
const RATCHET_NEED := 70.0

static func report(sim: EcoSim, sp_id: int) -> Array:
	var sum := PackedFloat32Array(); sum.resize(Genome.N)
	var n_all := 0.0; var biggest := 0.0; var ratchet := 0.0
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if d["sp"] != sp_id: continue
			var n: float = d["n"]; n_all += n; biggest = maxf(biggest, n); ratchet = maxf(ratchet, float(d.get("ratchet", 0.0)))
			var g: PackedFloat32Array = d["g"]
			for i in Genome.N: sum[i] += n * g[i]
	if n_all <= 0.0: return []
	for i in Genome.N: sum[i] /= n_all
	var mind: float = sim.cog_index(sum)
	var eff: float = Invention.effective_manip(sum)
	var hands: float = maxf(eff / HANDS_NEED, maxf(sum[Genome.I_SECRETE] / 0.5, sum[Genome.I_BURROW] / 0.5))
	var rows := []
	rows.append(_row("A mind", mind, MIND_NEED, "cognition %.2f of %.2f needed" % [mind, MIND_NEED]))
	rows.append(_row("Hands, silk or claws", hands, 1.0, "%d%% of what a tool-making body needs" % int(round(100.0 * minf(hands, 9.99)))))
	rows.append(_row("Numbers", biggest, NUMBERS_NEED, "your largest group is %d of %d needed" % [int(biggest), int(NUMBERS_NEED)]))
	rows.append(_row("Accumulated culture", ratchet, RATCHET_NEED, "%d of %d (builds while minds are strong enough)" % [int(ratchet), int(RATCHET_NEED)]))
	return rows

static func _row(name: String, now: float, need: float, text: String) -> Dictionary:
	return {"name": name, "now": now, "need": need, "frac": clampf(now / maxf(need, 0.0001), 0.0, 1.0), "ok": now >= need, "text": text}
