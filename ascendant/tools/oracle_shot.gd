extends SceneTree
## Capture the Oracle panel with staged peoples. godot --path . -s res://tools/oracle_shot.gd
func _initialize():
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_new(3, "rook", 60)
	for i in 6: await process_frame
	var sim := ps.sim
	var n := 0
	for r in sim.pops.size():
		for d in sim.pops[r]:
			if d["civ"] < 0 and d["n"] > 30 and (n == 0 and d["sp"] == ps.player.sp or n > 0 and d["sp"] != ps.player.sp) and n < 5:
				var c := Civ.found(sim, d, r); c["era"] = 3 + (n % 3); c["xp"] = Civ.ERA_XP[c["era"]] * (1.0 + 0.1 * n)
				c["unrest"] = 0.2; c["wealth"] = 60.0; c["power_rank"] = n + 1
				c["orc"] = {"t": sim.tick, "x": c["xp"], "rate": [1.1, 1.4, 0.9, 0.6, 0.5][n]}
				n += 1
	var mine := Doctrine.players_civ(sim, ps.player_sp)
	if not mine.is_empty(): mine["unrest"] = 1.5; mine["wealth"] = 4.0; mine["orc"]["rate"] = 0.15
	sim.power_leaders = 3
	sim.biosphere = 0.58; sim.warming = 0.21
	var k := 0
	for c in sim.civs:
		if c["collapsed"] < 0: c["emit"] = [0.05, 0.03, 0.02, 0.01, 0.005][k % 5]; k += 1
	ps.show_oracle = true
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/oracle.png")
	ps.hud.tip_mouse = Vector2(700, 160)
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/oracle_tip.png")
	quit()
