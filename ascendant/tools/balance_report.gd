extends SceneTree
## Balance summary of a saved world. godot --headless --path . -s res://tools/balance_report.gd -- ckpt=/path.ckpt
func _initialize():
	var sim := EcoSim.new()
	for u in OS.get_cmdline_user_args(): if u.begins_with("ckpt="): sim.load_checkpoint(u.substr(5))
	var live := 0; var eras := [0, 0, 0, 0, 0, 0, 0]; var orb: Array = []; var trans := 0; var wonders := 0; var docs := {}; var sigs := 0; var by_sp := {}
	var first_orbit := 99999; var first_sp := ""
	for c in sim.civs:
		var a: String = sim.species[c["sp"]]["arch"]
		by_sp[a] = int(by_sp.get(a, 0)) + 1
		if c["collapsed"] < 0:
			live += 1; eras[int(c["era"])] += 1
			wonders += (c.get("wonders", []) as Array).size()
			for d in c.get("doctrines", []):
				docs[d] = int(docs.get(d, 0)) + 1
				if (Doctrine.POOL[d] as Dictionary).has("arch"): sigs += 1
		if c.get("orbit_t", -1) >= 0:
			orb.append(int(c["orbit_t"]))
			if int(c["orbit_t"]) < first_orbit: first_orbit = int(c["orbit_t"]); first_sp = a
		if c.get("transcended_t", -1) >= 0: trans += 1
	orb.sort()
	var orb_kinds: Array = []
	for c in sim.civs: if c.get("orbit_t", -1) >= 0: orb_kinds.append("%s@%d" % [sim.species[c["sp"]]["arch"], int(c["orbit_t"])])
	orb_kinds.sort_custom(func(a, b): return int(a.split("@")[1]) < int(b.split("@")[1]))
	print("orbiters in order: ", orb_kinds)
	print("tick %d: live %d / founded %d, eras %s" % [sim.tick, live, sim.civs.size(), str(eras)])
	print("orbit: first tick %s (%s), reached orbit %d peoples at ticks %s, transcended %d" % [str(first_orbit) if first_orbit < 99999 else "none", first_sp, orb.size(), str(orb.slice(0, 8)), trans])
	print("wonders held %d, doctrines held %d (signature %d), hegemon %s" % [wonders, docs.values().reduce(func(a, b): return a + b, 0), sigs, str(sim.civs[sim.hegemon]["name"] + " (" + sim.species[sim.civs[sim.hegemon]["sp"]]["arch"] + ")") if sim.hegemon >= 0 else "none"])
	var top := by_sp.keys(); top.sort_custom(func(a, b): return by_sp[a] > by_sp[b])
	print("peoples founded per kind (top 6): ", top.slice(0, 6).map(func(k): return "%s %d" % [k, by_sp[k]]))
	quit()
