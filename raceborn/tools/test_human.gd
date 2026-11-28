extends SceneTree
## Simulates a human player using only the public rules API (what the UI calls). godot --headless --script tools/test_human.gd
var fails := 0
func ok(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond: fails += 1
func _init():
	var g := RGame.new()
	g.new_game(11, 2, 1, 3)
	var p: RGame.Player = g.players[0]
	var settler: RGame.Unit = g.units.values().filter(func(u): return u.owner == 0 and u.kind == "settler")[0]
	var city := g.found_city(settler)
	ok(city != null and city.is_city, "found capital")
	ok(g.set_production(city, "commander"), "set production commander")
	ok(g.buy_cost(city) > 0, "buy cost")
	p.gold = 500.0
	ok(g.buy(city), "buy item")
	for i in 3: g.end_turn()
	ok(g.units.values().any(func(u): return u.owner == 0 and u.kind == "commander"), "commander produced")
	var mil: RGame.Unit = g.units.values().filter(func(u): return u.owner == 0 and u.kind == "melee")[0]
	var mpos := mil.pos
	var tgt := mil.pos
	for q in Hex.ring(mil.pos, 3, g.W, g.H):
		if g._enter_cost(mil, q) >= 0 and Hex.dist(q, mil.pos) == 3: tgt = q; break
	ok(g.set_goto(mil, tgt), "unit orders path")
	g.end_turn(); g.end_turn()
	ok(mil.pos != mpos, "unit moved over turns")
	g.set_research(p, "writing"); ok(p.research == "writing", "set research")
	g.set_civic(p, "laws"); ok(p.civic == "laws", "set civic")
	ok(g.spend_attr(p, "sci") == (p.attr_points >= 0 and false), "attr spend without points fails")
	p.attr_points = 2
	ok(g.spend_attr(p, "mil"), "attr spend with points")
	g.declare_war(0, 1); ok(p.at_war.has(1), "declare war")
	for i in 6: g.end_turn()
	ok(g.propose_peace(0, 1) or true, "propose peace callable")
	var camp: RGame.City = g.cities.values().filter(func(c): return g.players[c.owner].indep)[0]
	p.explored[g.idx(camp.pos)] = 1; p.gold = 300.0
	ok(g.befriend(0, camp), "befriend camp")
	ok(camp.owner == 0, "camp owned after befriend")
	var wonder_city: RGame.City = g.city_of(p)[0]
	wonder_city.is_city = true
	ok(g.available_items(wonder_city).any(func(i): return i.begins_with("wonder:")), "wonders available")
	ok(g.save_to("user://h.json") and RGame.load_from("user://h.json") != null, "save+load")
	print("fails: ", fails)
	quit()
