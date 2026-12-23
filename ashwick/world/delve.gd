class_name Delve extends RefCounted
## Climbing inside a hollow tree during the loot phase. The loot clock never stops. kind: lair (two hordes, then a mini boss), place (something was left here), portal (another forest).
var run: Run; var kind := ""; var room := 0; var state := 0; var left := 0; var acc := 0.0; var outer: Forest; var back := Vector3.ZERO; var h: Hollow; var chief: Foe = null; var won: Array = []; var hp1 := 1.0; var t := 0.0; var other := ""
func inside() -> bool: return h != null
static func smell(k: String) -> String: return {"lair": "Something breathes inside", "place": "It is very quiet inside", "portal": "The air inside smells of another forest"}.get(k, "")
func enter(n: Dictionary) -> void:
	n.done = true; kind = n.get("in", "lair"); outer = run.forest; back = n.p + Vector3(0, 0, 2.6); room = 0; state = 0; left = 0; chief = null; t = 0; run.crowd.clear_all(); run.crowd.flee = false; run.drops_home(); hp1 = run.crowd.hpmul; run.crowd.hpmul = run.hp0 * 1.5
	var bio: Dictionary = run.biome; if kind == "portal": var ks: Array = Db.t.biomes.keys().filter(func(k): return k != run.bid); other = ks.pick_random(); bio = Db.t.biomes[other]
	h = Hollow.new(); run.remove_child(outer); run.add_child(h); h.carve(bio, randi(), {"lair": [11.5, 12.5, 15.0], "place": [10.5], "portal": [15.0]}[kind]); run.forest = h; _go(h.rooms[0].c + Vector3(0, 0, h.rooms[0].r - 6.4)); Sfx.play("horn", -8); Sfx.play("growl", -4)
	_node("hollow_out", h.rooms[0].c + Vector3(0, 0, h.rooms[0].r - 1.6))
	match kind:
		"lair": run.say("Something lives in here"); Sfx.music("m_horde", 1.0)
		"place": run.say("It is quiet"); _place()
		"portal": run.say("This is not the same forest"); for i in 9: var a := i * TAU / 9 + randf() * 0.4; h._node(bio.nodes.pick_random() if i else "chest", h.rooms[0].c + Vector3(cos(a), 0, sin(a) * 0.8) * randf_range(5, 11))
func _go(p: Vector3) -> void: run.hero.pos = p; run.hero.kb = Vector3.ZERO; run.cam_p = p; run.fader = 1.0; run.act_node = {}; run.act_t = 0; run.shots.clear(); run.eshots.clear(); run.hazards.clear(); run.waves.clear(); run.zones.clear(); run.hero.lock = null
func _node(k: String, p: Vector3) -> Dictionary: var n := {"k": k, "p": p, "done": false, "node": null}; h.nodes.append(n); run.fx.pool(p, 1.5, h.glow * 0.5, 600); return n
func _place() -> void: # one of three rooms somebody left
	var c: Vector3 = h.rooms[0].c; match randi() % 3:
		0: h.prop("camp", c + Vector3(0, 0, -2), 0, 0); for i in 8: var a := i * TAU / 8; h.prop("stump", c + Vector3(cos(a) * 3.4, 0, sin(a) * 2.6 - 2), a, 0.5, 0.55 if i else 0.35)
		1: for i in 13: h.prop("grave", c + Vector3((i % 5 - 2) * 2.4, 0, -5 + (i / 5) * 2.4), 0, 0.4, 0.75)
		2: h.prop("b_well", c + Vector3(0, 0, -3), 0, 1.3, 0.9); for i in 4: h.prop("fence", c + Vector3((i - 1.5) * 2.6, 0, -7), 0, 0.0)
	_node("echo", c + Vector3(0, 0, 1.0)); h._node("chest", c + Vector3(5.5, 0, -3)); h._node("relic", c + Vector3(-5.5, 0, -3))
func leave(drag := false) -> void:
	if h == null: return
	run.crowd.clear_all(); run.crowd.flee = true; run.crowd.hpmul = hp1; for f in run.foes: f.dead = true; f.queue_free()
	run.foes.clear(); run.drops_home(); run.forest = outer; run.remove_child(h); h.queue_free(); h = null; run.add_child(outer); if chief and kind == "lair" and state >= 9: won.append(chief.id)
	var p := back; if kind == "portal": for n in outer.nodes: if n.k == "hollow" and n.p.distance_to(back) > 30: p = n.p + Vector3(0, 0, 2.6) # you do not come out where you went in
	_go(p); if not drag: run.say("Out again" if kind != "portal" else "You come out of a different tree"); Sfx.music(run.biome.music, 2)
func goal() -> Vector3: ## where to walk next, by way of the doors, for the arrow and for bots
	var g := _aim(); if g == Vector3.INF or h.rooms.size() < 2: return g
	var hp := run.hero.pos; var a := h.room_at(hp); var z := h.room_at(g); if a == z: return g
	var i := a if z > a else a - 1; var l: Array = h.links[i]; var from: Vector3 = l[0] if z > a else l[1]; var to: Vector3 = l[1] if z > a else l[0]; var dir := (to - from).normalized(); var side := (hp - from) - dir * (hp - from).dot(dir)
	if side.length() < 1.6: return to # lined up with the door: straight through
	return from + dir * (h.rooms[a].r - 2.5) # stand before the door first
func _aim() -> Vector3:
	if h == null: return Vector3.INF
	if kind == "lair" and state == 0 and room > 0: return h.rooms[room].c
	if kind != "lair" or state >= 9: for n in h.nodes: if not n.done and n.k != "hollow_out": return n.p
	if kind != "lair" or state >= 9: return h.nodes.back().p if state >= 9 else h.nodes[0].p
	return Vector3.INF
func status() -> String:
	if kind != "lair": return "Take what you came for"
	if state >= 9: return "It is quiet now. Get out"
	return "Deeper in" if state == 0 and room > 0 else (chief.d.title if chief else "Chamber %d of 3    %d left" % [room + 1, left + run.crowd.alive])
func _spawn() -> void:
	var m: Dictionary = h.rooms[room]; var p := Vector3.ZERO
	for i in 6: var a := randf() * TAU; p = m.c + Vector3(cos(a), 0, sin(a)) * (m.r - 1.0); if p.distance_to(run.hero.pos) > 7: break
	run.crowd.spawn(run.biome.fodder.pick_random(), p.x, p.z)
func tick(d: float) -> void:
	if h == null or kind != "lair" or run.hero.dead: return
	t += d; var m: Dictionary = h.rooms[room]
	match state:
		0:
			if run.hero.pos.distance_to(m.c) < m.r - 1.5:
				state = 1; left = [40, 50, 0][room] + mini(20, run.lvl); if room == 1: run.foes.append(run._foe(run.biome.elites.pick_random(), m.c + Vector3(0, 0, -m.r * 0.6)))
				if room == 2: left = 0; chief = run._foe(run.biome.minis.pick_random(), m.c + Vector3(0, 0, -m.r * 0.45)); run.foes.append(chief); run.hero.lock = chief; run.say(chief.d.name); Sfx.music(Db.t.bosses[run.biome.boss].music, 0.8); run.fx.ring(chief.pos, 12, chief.col, 1.0)
		1:
			acc += d * 38; while acc > 1: acc -= 1; if left > 0 and run.crowd.alive < 75: left -= 1; _spawn()
			if room == 2:
				if chief.dead: _spoils()
				elif run.crowd.alive < 14 and randf() < d * 5: _spawn()
			elif left <= 0 and run.crowd.alive <= 3 and run.foes.is_empty(): run.crowd.clear_all(); room += 1; state = 0; h.unplug(); run.say("The roots let go"); Sfx.play("bell", -6); run.fx.add_shake(0.5); run.hero.hp = minf(run.hero.st.max_hp, run.hero.hp + run.hero.st.max_hp * 0.2)
func _spoils() -> void:
	state = 9; run.crowd.clear_all(); run.crowd.flee = true; var p: Vector3 = chief.pos; run.omens.due += 1; Sfx.play("bell"); Sfx.music(run.biome.music, 3); run.say("%s is still" % chief.d.name)
	for i in 4: run._gear(p, Game.roll_rarity(0.8, 3 if i == 0 else 2), Game.s.cls if i < 3 else "")
	for i in 2: run.drops.append({"p": p + Vector3(i * 2 - 1, 0, 1), "k": Db.t.bosses[run.biome.boss].unique, "n": 1, "t": 0.0})
	run.got("gold", 40 + run.lvl * 6); for k in ["iron", "stone"]: run.got(k, 6 + run.lvl / 3)
	Game.s.stats.minis = int(Game.s.stats.get("minis", 0)) + 1; if randf() < 0.45: lore()
	_node("hollow_out", h.rooms[2].c + Vector3(0, 0, 3))
func lore() -> void: var l := Game.unlock_lore("hollow"); if l != "": run.loot.lore.append(l); run.hud.toast("Codex: " + Db.t.lore[l].name, Color("9fc8ff")); Sfx.play("holy")
func look() -> void: # the thing in the middle of a quiet room
	lore(); run.omens.due += 1; run.hero.hp = run.hero.st.max_hp; run.fx.beam(run.hero.pos, 1.0, 9, h.glow, 1.0); run.say("You have been here before")
