extends Node
## Sixty days of Ashwick, many times over: nobody in charge, the best people in charge, the worst. Prints averages.
func _ready() -> void:
	Game.save_path = "user://days_%s.json" % OS.get_cmdline_user_args()[0]
	for how in OS.get_cmdline_user_args():
		var o := {"alive": 0.0, "sanity": 0.0, "food": 0.0, "gold": 0.0, "dead": 0.0, "rogue": 0.0, "acts": 0.0, "row": 0.0, "walk": 0.0, "low": 0.0, "souls_lost": 0.0, "toll": 0.0, "nights": 0.0}; var N := 12
		for g in N: run(how, g, o)
		var line: String = "%-9s" % how; for k in o: line += " %s %.1f" % [k, o[k] / N]
		print(line)
	get_tree().quit()
func run(how: String, g: int, o: Dictionary) -> void:
	Game.new_game(); Game.pick_class("nazarite"); Game.rng.seed = 100 + g; seed(g); TownSim.start(); var T: Dictionary = Game.s.town; var peak := 0
	for d in 60:
		if d % 3 == 0 and TownSim.ppl().size() < 22: TownSim.add_survivor()
		for q in [["food", 11], ["water", 7], ["wood", 12], ["stone", 9], ["iron", 3], ["cloth", 3], ["herbs", 2], ["seeds", 2], ["gold", 14]]: Game.add(q[0], q[1] + d / 6)
		if d % 2 == 0: for b in ["bunkhouse", "well", "chapel", "farm", "kitchen", "tavern", "infirmary", "graveyard", "walls", "storehouse", "watchtower", "stage"]: if TownSim.can_build(b) == "": TownSim.build(b); break
		if how != "none":
			for k in Leaders.open_seats():
				if not Leaders.who(k).is_empty(): continue
				var P := TownSim.ppl().filter(func(v): return Leaders.seat_of(v) == "" and Leaders.why_not(v) == ""); if P.is_empty(): continue
				P.sort_custom(func(a, b): return Leaders.fit(a, k) > Leaders.fit(b, k)); var v: Dictionary = P[0] if how != "worst" else P.back()
				if how in Db.t.seats.steward.ways: v.flaw = Db.t.tempers.keys().filter(func(f): return Db.t.tempers[f] == how).pick_random()
				Leaders.appoint(k, v)
			var q := Leaders.quarrel(); if not q.is_empty(): o.row += 1; var i := randi() % 2; if Leaders.can_back(q, i): Leaders.settle(q, i)
		for v in TownSim.ppl(): if v.job == "idle": v.job = "farmer" if TownSim.food_make() < TownSim.food_need() else ("water" if TownSim.water_make() < TownSim.water_need() else Leaders._trade(v))
		for c in TownWork.open().slice(0, 2): TownWork.perform(c)
		var held := Leaders.all().size(); var r0: int = T.rivals.size(); TownSim.end_day({"mood": 0.0}); o.acts += T.acts.size(); o.walk += maxi(0, held - Leaders.all().size()); o.rogue += T.rivals.size() - r0; o.low += int(T.sanity < 50); if T.siege: TownSim.siege_result(true)
		for q in T.queue.duplicate(): T.queue.erase(q); _tale(q, how, g); o.nights += int(q.k == "walk")
		if how != "cold" and not Souls.here().is_empty() and T.hours > 0: Souls.sit(Souls.here().pick_random())
		T.erase("pending"); peak = maxi(peak, TownSim.ppl().size())
	o.souls_lost += T.graves.size(); o.toll += T.toll; o.alive += TownSim.ppl().size(); o.sanity += T.sanity; o.food += Game.res("food"); o.gold += Game.res("gold"); o.dead += T.log.filter(func(l): return " died" in l[1]).size()
func _tale(q: Dictionary, how: String, g: int) -> void: ## "cold" never sits up, never goes out at night
	match q.k:
		"scene": Souls.choose(q, 0)
		"visit": if how != "cold" and not Souls.prey().is_empty(): Souls.sit_up(Souls.prey())
		"walk":
			var P := TownSim.ppl().duplicate(); P.shuffle()
			if how == "cold": Night.stay_in()
			else: Night.settle(P.slice(0, 3), P.slice(3, 4) if randf() < 0.45 else [], false)
		"gone": Souls.bury(q.id, 0)
		"tell": Souls.tell(g % 2 == 0)
