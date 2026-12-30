extends Node
# godot tests/titan_shot.tscn -- out no [s<seconds of bot play> | act:<name>:<ticks> | swing:<limb>:<dir>:<ticks> | down | intro:<s>] ...
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var i := int(a[1]); var f := TitanFight.new(); add_child(f); var L: int = Titans.LIST[i].level
	var g := {"weapon": {"key": "mandible_greatblade", "rarity": 2}, "helm": {"key": "bronze_helm", "rarity": 1}, "plate": {"key": "bronze_plate", "rarity": 1}, "greaves": {"key": "bronze_greave", "rarity": 1}}
	f.start_titan(Data.REGIONS[i], i, [{"species": "goliarch", "level": L, "gear": g, "name": "Ash"}, {"species": "lunath", "level": L, "gear": {}, "name": "Fen"}, {"species": "manthrax", "level": L, "gear": {}, "name": "Pike"}], 0, {"bot": .6, "seed": 4}); f.set_process(false); f.set_physics_process(false); var s := f.ts; get_viewport().disable_3d = true
	for t: String in a.slice(2):
		var c := t.split(":")
		match c[0]:
			"intro": f.phase = "intro"; f.pt = 0; for k in int(float(c[1]) * 30): f._process(1 / 30.0)
			"s": f.phase = "fight"; for k in int(float(c[1]) * 60): if not s.over: s.step([f.brains[0].think(s), FightSim.Cmd.new()]); f._events(s.events); s.events = []; f._process(1 / 60.0); f.focus = 0
			"act", "swing", "down":
				f.phase = "fight"; s.f[0].pos = Vector2(1.4, 3.6) if c[0] != "act" else Vector2(1.2, 6.5); s.tp = Vector2(0, -2.5); s.ty = 0; s.open = false; s.zones = []; s.hidden = false; s.legs.fill(s.leg_max); s.cd = 99999; s.sig_cd = 99999; s.f[1].set_st(0, 0); s.f[0].locked = true; s._aim(); for k in 40: f._process(1 / 30.0)
				var n := 0
				if c[0] == "act": s.act = c[1]; s.at = 0; s.f[1].set_st(2, 9999); n = int(c[2])
				elif c[0] == "swing": s.limb = int(c[1]); var o := s.f[1]; o.kind = 1; o.dir = int(c[2]); o.wind = 56; o.act = 4; o.set_st(1, 106); n = int(c[3])
				else: s.legs[0] = 0; s.legs[1] = 0; s._topple(); n = 60
				for k in n: s.hitstop = 0; s.step([FightSim.Cmd.new(), FightSim.Cmd.new()]); f._events(s.events); s.events = []; f._process(1 / 60.0); f.focus = 0
		get_viewport().disable_3d = false; for k in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [a[0], t.replace(":", "_")]); get_viewport().disable_3d = true
	get_tree().quit()
