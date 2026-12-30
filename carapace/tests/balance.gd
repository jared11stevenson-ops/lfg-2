extends SceneTree
# headless bot fights: godot --headless --path . -s tests/balance.gd -- <mode> <n> <seed>
func _bug(sp: String, lv := 8, gear := {}) -> Dictionary: return {"species": sp, "level": lv, "gear": gear}
func fight(a: Dictionary, b: Dictionary, sa: float, sb: float, sd: int, swarm := true, ma := {}, mb := {}) -> FightSim:
	var s := FightSim.new(); s.setup(Data.stats(a), Data.stats(b), sd, swarm); s.set_mate(0, Data.mate(ma)); s.set_mate(1, Data.mate(mb)); s.arena = Data.REGIONS[sd % 4].key; var x := AiBrain.new(0, sa, sd * 3 + 1); var y := AiBrain.new(1, sb, sd * 5 + 2)
	while not s.over: s.step([x.think(s), y.think(s)]); _t(s)
	return s
func _t(s: FightSim) -> void:
	for e in s.events: tally[e.e] = tally.get(e.e, 0) + 1
	s.events.clear()
var tally := {}
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var n := int(a[1]); var sd := int(a[2]); var t0 := Time.get_ticks_msec(); var ticks := 0; var m := 0
	if a[0] == "species":
		var win := {}; var cnt := {}; var ks := Data.SPECIES.keys()
		for k in n: for i in ks.size(): for j in range(i + 1, ks.size()):
			var flip := (k + i + j) % 2 == 0; var p: String = ks[i] if flip else ks[j]; var q: String = ks[j] if flip else ks[i]
			var s := fight(_bug(p), _bug(q), .6, .6, sd + k * 101 + i * 11 + j); m += 1; ticks += s.tick
			var w: String = [p, q][s.winner]; win[w] = win.get(w, 0) + 1; cnt[p] = cnt.get(p, 0) + 1; cnt[q] = cnt.get(q, 0) + 1
		for k in ks: print("SP %s %d %d" % [k, win.get(k, 0), cnt[k]])
	elif a[0] == "weapon":
		var win := {}; var cnt := {}; var ks := Data.GEAR.keys().filter(func(k): return Data.GEAR[k].slot == "weapon")
		for k in n: for i in ks.size(): for j in range(i + 1, ks.size()):
			var flip := (k + i + j) % 2 == 0; var pr := [ks[i], ks[j]] if flip else [ks[j], ks[i]]; var sp: String = Data.SPECIES.keys()[(k + i * 3 + j) % Data.SPECIES.size()]
			var g := pr.map(func(w): return {} if w == "claws" else {"weapon": {"key": w, "rarity": 1}})
			var s := fight(_bug(sp, 8, g[0]), _bug(sp, 8, g[1]), .6, .6, sd + k * 101 + i * 11 + j); m += 1; ticks += s.tick
			var w: String = pr[s.winner]; win[w] = win.get(w, 0) + 1; cnt[pr[0]] = cnt.get(pr[0], 0) + 1; cnt[pr[1]] = cnt.get(pr[1], 0) + 1
		for k in ks: print("SP %s %d %d" % [k, win.get(k, 0), cnt[k]])
	elif a[0] == "mate":   # each kind of partner against each other kind, and against nobody
		var win := {}; var cnt := {}; var ks := {"strike": "goliarch", "snare": "threnody", "shield": "bastillid", "mend": "lunath", "none": ""}; var rs: Array = ks.keys()
		for k in n: for i in rs.size(): for j in range(i + 1, rs.size()):
			var flip := (k + i + j) % 2 == 0; var pr := [rs[i], rs[j]] if flip else [rs[j], rs[i]]; var sp: String = Data.SPECIES.keys()[(k * 7 + i * 3 + j) % Data.SPECIES.size()]; var mt := pr.map(func(w): return {} if w == "none" else _bug(ks[w]))
			var s := fight(_bug(sp), _bug(sp), .6, .6, sd + k * 101 + i * 11 + j, true, mt[0], mt[1]); m += 1; ticks += s.tick; var w: String = pr[s.winner]; win[w] = win.get(w, 0) + 1; cnt[pr[0]] = cnt.get(pr[0], 0) + 1; cnt[pr[1]] = cnt.get(pr[1], 0) + 1
		for k in rs: print("SP %s %d %d" % [k, win.get(k, 0), cnt[k]])
	elif a[0] == "titan":   # an average trio of the level and gear a keeper has by then. Also: how long it takes, and what does the hurting
		var why := {}
		for i in 4: for sk in ([.40, .55, .70] if a.size() < 4 else [float(a[3])]):
			var w := 0; var tm := 0; var left := 0; var fl := 0
			for k in n:
				var team := []; for j in 3: var sp: String = Data.SPECIES.keys()[(k * 5 + j * 3 + i + sd) % Data.SPECIES.size()]; team.append({"stats": Data.stats(Data.grow({"species": sp, "name": sp, "level": Titans.LIST[i].level + [0, -2, -3][j], "grade": 1, "gear": {"weapon": {"key": "censer_mace", "rarity": mini(3, i)}, "plate": {"key": "bronze_plate", "rarity": mini(3, i)}}}))})
				var s := TitanSim.new(); s.setup_titan(Titans.at(i), Titans.stats(i), team, sd + k * 31); var b := TitanBrain.new(0, sk, sd * 3 + k)
				while not s.over:
					s.step([b.think(s), FightSim.Cmd.new()])
					for e in s.events: var id: String = e.e + ("" if not e.has("k") or e.e not in ["quake", "sig"] else ":" + str(e.k)); why[id] = why.get(id, 0) + 1
					s.events.clear()
				m += 1; ticks += s.tick; tm += s.tick; if s.winner == 0: w += 1; left += s.standing()
				fl += s.falls
			print("SP %s_%.2f %d %d" % [Titans.LIST[i].key, sk, w, n]); print("TIME  %s %.2f: %d s, %.1f left, %.1f falls" % [Titans.LIST[i].key, sk, tm / 60 / n, float(left) / maxi(1, w), float(fl) / n])
		if a.size() > 3: print("TIME ", why)
	elif a[0] == "career":   # an average player (.55) with the bug and gear the circuit has handed out by then
		var g: Node = load("res://src/core/game.gd").new(); g.path = "user://test_career.save"; g.p = g.fresh(); g.rng.seed = sd; g.add_bug(g.new_bug("goliarch", 1))
		for r in Data.RIVALS:
			var w := 0; var foe: Dictionary = g.rival_bug(r.id); for k in n: var s := fight(g.active(), foe, .55, r.skill, sd + k); m += 1; ticks += s.tick; if s.winner == 0: w += 1
			print("SP %02d_%s_L%dvL%d %d %d" % [Data.RIVALS.find(r) + 1, r.id, g.active().level, foe.level, w, n]); g.begin_bout(r.id); var o: Dictionary = g.win_bout(r.id, "spare", 15, false)
			for it in o.spoils: if not g.active().gear.has(Data.GEAR[it.key].slot): g.equip(g.active(), it); break
			for sl in g.active().gear: g.temper(g.active().gear[sl])
	elif a[0] == "molt":   # each molt and etching against a plain twin
		var ks := Data.MOLTS.keys() + Data.ETCH.keys()
		for k in ks:
			var w := 0
			for z in n:
				var sp: String = Data.SPECIES.keys()[z % Data.SPECIES.size()]; var x := _bug(sp, 8, {"weapon": {"key": "thorn_axe", "rarity": 0}, "plate": {"key": "bark_plate", "rarity": 0}}); var y: Dictionary = x.duplicate(true)
				if Data.MOLTS.has(k): x.molts = [k]
				else: x.gear["weapon" if Data.ETCH[k].on == "weapon" else "plate"].etch = k
				var flip := z % 2 == 1; var s := fight(y if flip else x, x if flip else y, .6, .6, sd + z * 37); m += 1; ticks += s.tick; if s.winner == int(flip): w += 1
			print("SP %s %d %d" % [k, w, n])
	elif a[0] == "night":   # how deep each kind of player gets before falling, never walking out
		for sk in [.32, .55, .8]:
			var deep := []
			for z in n:
				var g: Node = load("res://src/core/game.gd").new(); g.path = "user://test_night_%d.save" % sd; g.p = g.fresh(); g.rng.seed = sd + z; var lv: int = [6, 12, 18][z % 3]; var b: Dictionary = Data.grow(g.new_bug(Data.SPECIES.keys()[(z * 3 + sd) % Data.SPECIES.size()], lv)); b.gear = {"weapon": g.item("thorn_axe", lv / 8), "plate": g.item("bronze_plate", lv / 8), "helm": g.item("bronze_helm", lv / 8)}; g.add_bug(b); g.night_begin()
				while g.p.night.size() and g.p.night.wave < 40:
					var s := FightSim.new(); s.setup(Data.stats(g.night_bug()), Data.stats(g.night_foe()), g.p.pending.seed); s.arena = Data.REGIONS[g.night_region()].key; s.f[0].hp *= g.p.night.hp; s.f[0].gauge = g.p.night.gauge; var x := AiBrain.new(0, sk, z); var y := AiBrain.new(1, g.night_skill(), z + 5)
					while not s.over: s.step([x.think(s), y.think(s)]); s.events.clear()
					m += 1; ticks += s.tick
					if s.winner == 0: g.night_won(s); g.night_boon("mend" if g.p.night.hp < .55 and "mend" in g.p.night.offer else g.p.night.offer[z % 3])
					else: deep.append(g.p.night.wave - 1); g.night_fall()
				g.free()
			print("NIGHT skill=%.2f watches=%s" % [sk, deep])
	elif a[0] == "arena":   # how much of the damage comes from the ground, and how long bouts last
		for r in 4:
			var hz := 0.0; var t := 0
			for z in n:
				var s := FightSim.new(); s.setup(Data.stats(_bug("goliarch")), Data.stats(_bug("lunath")), sd + z); s.arena = Data.REGIONS[r].key; var x := AiBrain.new(0, .6, z); var y := AiBrain.new(1, .6, z + 9)
				while not s.over:
					s.step([x.think(s), y.think(s)]); for e in s.events: if e.has("hz"): hz += e.a
					s.events.clear()
				t += s.tick; m += 1; ticks += s.tick
			print("ARENA %s hazard_damage=%.1f secs=%.1f" % [Data.REGIONS[r].key, hz / n, t / 60.0 / n])
	elif a[0] == "skill":
		for pr in [[.8, .3], [.6, .4], [.95, .1], [.5, .5]]:
			var w := 0
			for k in n: var s := fight(_bug("formaul"), _bug("formaul"), pr[0], pr[1], sd + k); m += 1; ticks += s.tick; if s.winner == 0: w += 1
			print("SP skill%.2fv%.2f %d %d" % [pr[0], pr[1], w, n])
	print("TIME fights=%d avg_s=%.1f real_ms=%d tally=%s" % [m, ticks / 60.0 / maxi(1, m), Time.get_ticks_msec() - t0, tally]); quit()
