extends Node
# godot tests/fight_shot.tscn -- outprefix region bugA bugB seed t1 t2 ...   (demo bots, saves frames at sim times)
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var f := Fight.new(); add_child(f)
	var g := {"weapon": {"key": "mandible_greatblade", "rarity": 2}, "helm": {"key": "bronze_helm", "rarity": 1}, "plate": {"key": "bronze_plate", "rarity": 1}, "greaves": {"key": "bronze_greave", "rarity": 1}}; var h := {"weapon": {"key": "tide_trident", "rarity": 1}, "dorsal": {"key": "thorn_ridge", "rarity": 0}}
	f.start(Data.REGIONS[int(a[1])], {"species": a[2], "level": 8, "gear": g}, {"species": a[3], "level": 8, "gear": h}, "Ash", "Brakka", {"mode": "demo", "seed": int(a[4]), "skill": .8, "mates": [{"species": OS.get_environment("MATE"), "level": 8, "gear": {}, "name": "Pip"}, {"species": "threnody", "level": 8, "gear": {}, "name": "Foe"}] if OS.get_environment("MATE") else [{}, {}]}); f.hud.show_controls = true
	for t in a.slice(5):
		if t.begins_with("i"): while f.pt < float(t.substr(1)): await get_tree().process_frame
		else:
			var plain: bool = t.is_valid_float(); get_viewport().disable_3d = plain   # 3D only for the last frames: the software rasteriser is slow
			while f.phase == "intro": f.pt += .1; await get_tree().process_frame
			if not plain: get_viewport().disable_3d = false
			f.hud.show_controls = true
			# run the sim ahead without rendering, then let the springs settle
			if t.begins_with("a"):   # aN: A opens its frenzy art next to B, photographed N ticks in
				var s := f.sim; s.f[0].pos = Vector2(0, 1.4); s.f[1].pos = Vector2(0, -1.4); s.f[1].set_st(3, 40); s.f[0].gauge = 100; f.brains = [null, null]; s.step([FightSim.Cmd.new(Vector2.ZERO, -1, 16), FightSim.Cmd.new()]); s.hitstop = 0; f.set_physics_process(false); f._sync(0); for k in 30: f._camera(.05)
				for k in int(t.substr(1)): s.hitstop = 0; s.step([FightSim.Cmd.new(), FightSim.Cmd.new()]); f._events(s.events); s.events = []; f._sync(.0167); get_viewport().disable_3d = k < int(t.substr(1)) - 8; if k % 6 == 0: await get_tree().process_frame
				get_viewport().disable_3d = false
				for k in 2: await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(a[0] + t + ".png"); get_tree().quit(); return
			if t.begins_with("p"):   # pN: B's second wind as champion <a[2] is the bug you play>, N tenths into the roar
				var id: String = {"0": "root", "1": "khepra", "2": "nyx", "3": "emperor"}[a[1]]; f.mode = "ai"; f.sim.f[1].champ = id; Game.path = "user://shot.save"; f.sim.f[0].pos = Vector2(0, 1.4); f.sim.f[1].pos = Vector2(0, -1.4); f._sync(0); for k in 30: f._camera(.05)
				f.set_physics_process(false); f.set_process(false); f.sim.f[0].venom = 60; f.sim._hurt(1, f.sim.f[1].hpmax * .55); f._events(f.sim.events); f.sim.events = []; for k in int(t.substr(1)): f._process(.1); await get_tree().process_frame
				if int(t.substr(1)) > 15: for k in 20: f._camera(.05)
				for k in 2: await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(a[0] + t + ".png"); get_tree().quit(); return
			if t.begins_with("m"):   # mN: A's partner <first of the two sprites after a colon> photographed N ticks after the call
				f.set_physics_process(false); f.brains = [null, null]; var s := f.sim; s.f[0].pos = Vector2(0, 1.8); s.f[1].pos = Vector2(0, -1.8); s.f[0].horn = 100; f._sync(0); for k in 30: f._camera(.05)
				for k in int(t.substr(1)): s.hitstop = 0; s.step([FightSim.Cmd.new(Vector2.ZERO, -1, FightSim.CALL if k == 0 else 0), FightSim.Cmd.new()]); f._events(s.events); s.events = []; f._sync(.0167); if k % 5 == 0: await get_tree().process_frame
				for k in 2: await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(a[0] + t + ".png"); get_tree().quit(); return
			if t.begins_with("h"):   # hN: hazard photographed N ticks after its omen
				var s := f.sim; f.brains = [null, null]; f.set_physics_process(false); s.f[0].pos = Vector2(0, 1.8); s.f[1].pos = Vector2(0, -1.8); s.hz_t = 1; s.step([FightSim.Cmd.new(), FightSim.Cmd.new()]); f._events(s.events); s.events = []; f._sync(0); for k in 30: f._camera(.05)
				for k in int(t.substr(1)): s.hitstop = 0; s.step([FightSim.Cmd.new(), FightSim.Cmd.new()]); f._events(s.events); s.events = []; if k % 6 == 0: await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(a[0] + t + ".png"); get_tree().quit(); return
			while f.sim.tick < float(t) * 60 - 12 and not f.sim.over: f.sim.step([f.brains[0].think(f.sim), f.brains[1].think(f.sim)]); f.sim.events.clear()
			f._sync(0); for k in 40: f._camera(.05)
			for k in 12: await get_tree().process_frame
			get_viewport().disable_3d = false; for k in 2: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[0] + t + ".png")
	get_tree().quit()
