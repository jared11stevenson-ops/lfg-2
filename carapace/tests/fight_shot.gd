extends Node
# godot tests/fight_shot.tscn -- outprefix region bugA bugB seed t1 t2 ...   (demo bots, saves frames at sim times)
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var f := Fight.new(); add_child(f)
	var g := {"weapon": {"key": "mandible_greatblade", "rarity": 2}, "helm": {"key": "bronze_helm", "rarity": 1}, "plate": {"key": "bronze_plate", "rarity": 1}, "greaves": {"key": "bronze_greave", "rarity": 1}}; var h := {"weapon": {"key": "tide_trident", "rarity": 1}, "dorsal": {"key": "thorn_ridge", "rarity": 0}}
	f.start(Data.REGIONS[int(a[1])], {"species": a[2], "level": 8, "gear": g}, {"species": a[3], "level": 8, "gear": h}, "Ash", "Brakka", {"mode": "demo", "seed": int(a[4]), "skill": .8}); f.hud.show_controls = true
	for t in a.slice(5):
		if t.begins_with("i"): while f.pt < float(t.substr(1)): await get_tree().process_frame
		else:
			while f.phase == "intro": f.pt += .1; await get_tree().process_frame
			f.hud.show_controls = true
			# run the sim ahead without rendering, then let the springs settle
			while f.sim.tick < float(t) * 60 - 12 and not f.sim.over: f.sim.step([f.brains[0].think(f.sim), f.brains[1].think(f.sim)]); f.sim.events.clear()
			f._sync(0); for k in 40: f._camera(.05)
			for k in 14: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(a[0] + t + ".png")
	get_tree().quit()
