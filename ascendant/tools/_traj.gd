extends SceneTree
func _initialize():
	var sim := EcoSim.new()
	sim.generate(1)
	var marks := [0, 5, 20, 40, 80, 160, 280]
	var names := ["Moss Snail", "Lantern Worm", "Dusk Bat", "Moon Jelly", "Abyss Crab", "Meadow Vole", "Dew Weaver", "Quarry Ant", "Ember Stoat"]
	print("tick   " + "  ".join(names.map(func(n): return n.substr(0, 8))))
	for t in 281:
		if t in marks:
			var tot := {}
			for r in sim.pops.size():
				for d in sim.pops[r]:
					var nm: String = sim.species[d["sp"]]["name"]
					tot[nm] = tot.get(nm, 0.0) + d["n"]
			print("%4d   " % t + "  ".join(names.map(func(n): return "%8d" % int(tot.get(n, 0.0)))))
		sim.step()
	quit()
