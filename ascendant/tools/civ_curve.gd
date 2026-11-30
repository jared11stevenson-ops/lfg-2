extends SceneTree
## Civilisation emergence curve: civs founded / alive / collapsed over time, and which species found them.
## godot --headless --path . -s res://tools/civ_curve.gd -- seed=10 ticks=800
func _initialize():
	var args := {"seed": "10", "ticks": "800"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var sim := EcoSim.new()
	sim.generate(int(args["seed"]))
	for t in int(args["ticks"]):
		sim.step()
		if t % 100 == 99:
			var alive := 0; var col := 0; var wars := 0
			for c in sim.civs:
				if c["collapsed"] < 0: alive += 1
				else: col += 1
			var eras := [0, 0, 0, 0, 0, 0, 0]; var amb := {"economic": 0, "military": 0, "technological": 0}; var top := 0
			for c in sim.civs:
				if c["collapsed"] < 0:
					eras[c["era"]] += 1; amb[c["ambition"]] += 1; top = maxi(top, c["era"])
			var orb := 0; var colz := 0; var trn := 0
			for c in sim.civs:
				if c["collapsed"] < 0:
					if c.get("orbit_t", -1) >= 0: orb += 1
					colz += int(c.get("colonies", 0))
					if c.get("transcended_t", -1) >= 0: trn += 1
			print("      sky: in orbit %d, colonies %d, transcended %d | first dawn tick %s, first orbit tick %s" % [orb, colz, trn, str(sim.sapient_events[0]["tick"]) if sim.sapient_events.size() > 0 else "none", str(sim.civs[sim.space_first]["orbit_t"]) if sim.space_first >= 0 else "none"])
			print("t%4d  civs founded %3d  alive %3d  collapsed %3d  species alive %d | alive by era %s  ambitions %s  top era %s  hegemon %s" % [sim.tick, sim.civs.size(), alive, col, _alive_species(sim), str(eras), str(amb), Civ.ERA_NAMES[top], str(sim.hegemon)])
	var by_sp := {}
	for c in sim.civs: by_sp[sim.species[c["sp"]]["name"]] = by_sp.get(sim.species[c["sp"]]["name"], 0) + 1
	print("civs by species: ", by_sp)
	var paths := {}
	for c in sim.civs: paths[c["path"]] = paths.get(c["path"], 0) + 1
	print("tech paths: ", paths)
	for e in sim.events:
		if e["type"] in ["hegemony", "era", "conquest", "vassal", "wonder"] and (e["type"] != "era" or e["text"].contains("Orbital") or e["text"].contains("Ascendant") or e["text"].contains("Electric")): print("  t%d %s" % [e["tick"], e["text"]])
	var ec := {}
	for e in sim.history + sim.events: ec[e["type"]] = int(ec.get(e["type"], 0)) + 1
	print("event counts: ", ec)
	quit()

func _alive_species(sim: EcoSim) -> int:
	var n := 0
	for s in sim.species: if s["extinct"] < 0: n += 1
	return n
