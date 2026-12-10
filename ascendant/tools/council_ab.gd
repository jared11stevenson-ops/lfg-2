extends SceneTree
## A/B for the council (overhaul prototype): does what the player chooses on the cards change the world? For each seed: a 'mature world' (320 ticks of history,
## as the New World screen's "Mature world"), the player's kind founded Head Start style, saved once; then the SAME start is run under several council policies:
##   off   - no council (today's game: the elders pick doctrines after 60 ticks)
##   ride  - council on, every card left to ride (its default)
##   first - council on, always the first choice (usually the bold / costly one)
##   last  - council on, always the last choice (usually the cautious / diplomatic one)
## and the player's people is measured after N ticks: age reached, age progress (xp), numbers, wealth, unrest, mean relation to its contacts, doctrines, wonders,
## space progress / orbit tick, cards dealt.
## godot --headless --path . -s res://tools/council_ab.gd -- seeds=3,5,7 ticks=350 arms=off,first,last out=/tmp/x.tsv
func _init() -> void:
	var a := {"seeds": "3,5", "ticks": "350", "arms": "off,ride,first,last", "out": ""}
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=")
		if kv.size() == 2: a[kv[0]] = kv[1]
	var arches := ["rook", "mole", "weaver", "frog", "squirrel", "nightbat", "ant", "kestrel"]
	var rows: Array = []
	for sd_s in str(a["seeds"]).split(","):
		var sd := int(sd_s)
		var arch: String = arches[sd % arches.size()]
		var base := EcoSim.new(); base.generate(sd * 101 + 13)
		for i in 320: base.step()
		Scenario.apply(base, "head_start", arch)
		var ck := "user://council_ab_%d.ckpt" % sd
		base.save_checkpoint(ck)
		for arm in str(a["arms"]).split(","):
			var sim := EcoSim.new(); sim.load_checkpoint(ck)
			var sp := -1
			for c in sim.civs:
				if c["collapsed"] < 0 and str(sim.species[c["sp"]]["arch"]) == arch: sp = int(c["sp"]); break
			sim.player_sp = sp
			if arm != "off": sim.planet_flags["council"] = true
			var t0 := Time.get_ticks_msec()
			for t in int(a["ticks"]):
				sim.step()
				if arm == "first" or arm == "last":
					var civ := Council.people(sim)
					if not civ.is_empty() and not Council.state(civ)["cur"].is_empty():
						var n: int = (Council.state(civ)["cur"]["choices"] as Array).size()
						Council.choose(sim, civ, 0 if arm == "first" else n - 1)
			var mc := Doctrine.players_civ(sim, sp) if sp >= 0 else {}
			var row := {"seed": sd, "arch": arch, "arm": arm, "alive": not mc.is_empty()}
			if not mc.is_empty():
				var rs := 0.0; var rn := 0
				for o in Diplomacy.contacts(sim, mc): rs += Diplomacy.relation(mc, o); rn += 1
				var dealt := 0
				if mc.has("council"):
					for k in mc["council"]["dealt"]: dealt += int(mc["council"]["dealt"][k])
				row.merge({"era": int(mc["era"]), "xp": snappedf(float(mc["xp"]), 0.1), "pop": snappedf(float(mc["pop"]), 0.1), "wealth": snappedf(float(mc["wealth"]), 0.1), "unrest": snappedf(float(mc["unrest"]), 0.01),
					"rel": snappedf(rs / maxf(rn, 1), 0.01), "contacts": rn, "regions": (mc["regions"] as Array).size(), "doctrines": ",".join(PackedStringArray(mc.get("doctrines", []))), "wonders": (mc.get("wonders", []) as Array).size(),
					"space": snappedf(float(mc.get("space_prog", 0.0)), 0.01), "orbit_t": int(mc.get("orbit_t", -1)), "cards": dealt, "memes": ",".join(PackedStringArray(mc.get("memes", [])))})
			row["ms"] = Time.get_ticks_msec() - t0
			rows.append(row)
			print("ROW ", JSON.stringify(row))
	if str(a["out"]) != "":
		var f := FileAccess.open(str(a["out"]), FileAccess.WRITE)
		for r in rows: f.store_line(JSON.stringify(r))
		f.close()
	quit()
