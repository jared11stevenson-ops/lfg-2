extends SceneTree
## For each kind: in 40 random starting genomes, how often is the hands gate open, and through which route? godot --headless --path . -s res://tools/hands_gate_audit.gd
func _initialize():
	for u in OS.get_cmdline_user_args(): if u == "lowsilk=1": Genome.low_wild_secretion = true
	var sim := EcoSim.new()
	for a in Archetypes.LIST:
		var r := RandomNumberGenerator.new(); r.seed = 11
		var n := 40; var open := 0; var by_hand := 0; var by_silk := 0; var by_dig := 0
		for i in n:
			var g := Archetypes.make_genome(a, r, 0.03)
			var hand: float = maxf(Genome.get_g(g, "c_manip"), Genome.get_g(g, "grip") * 0.9)
			var silk: bool = Genome.get_g(g, "secrete") > 0.5 or 0.6 * Genome.get_g(g, "secrete") > 0.28
			var dig: bool = Genome.get_g(g, "burrow") > 0.5
			var h: bool = hand > 0.28
			if h or silk or dig: open += 1
			if h: by_hand += 1
			elif silk: by_silk += 1
			elif dig: by_dig += 1
		print("%-12s gate open in %2d/40 (hands %2d, only silk %2d, only burrow %2d)  template secrete=%s burrow=%s" % [a["id"], open, by_hand, by_silk, by_dig, str(a["g"].get("secrete", "-")), str(a["g"].get("burrow", "-"))])
	quit()
