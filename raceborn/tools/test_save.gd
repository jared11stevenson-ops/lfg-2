extends SceneTree
func _init():
	var g := RGame.new()
	g.new_game(5, 2, 0, 3)
	for i in 70:
		RAI.take_turn(g, g.players[0])
		g.end_turn()
		if g.transition == "crisis": g.resolve_crisis(false)
		if g.transition == "race": g.choose_race(g.free_races()[0])
	var before := [g.turn, g.age, g.cities.size(), g.units.size(), int(g.players[0].gold), g.players[0].techs.size(), g.wonders_built.size()]
	print("saved ", g.save_to("user://t.json"), " ", before)
	var g2 := RGame.load_from("user://t.json")
	var after := [g2.turn, g2.age, g2.cities.size(), g2.units.size(), int(g2.players[0].gold), g2.players[0].techs.size(), g2.wonders_built.size()]
	print("loaded ", after, " equal ", before == after)
	for i in 40:
		RAI.take_turn(g2, g2.players[0])
		g2.end_turn()
		if g2.transition == "crisis": g2.resolve_crisis(false)
		if g2.transition == "race": g2.choose_race(g2.free_races()[0])
	print("continued to turn ", g2.turn, " age ", g2.age, " cities ", g2.cities.size(), " over ", g2.game_over)
	quit()
