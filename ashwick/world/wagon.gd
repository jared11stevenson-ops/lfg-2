class_name Wagon extends RefCounted
## The long road: forest after forest with everything you find riding on one wagon. Some of every horde goes for it (see Crowd.step), and if it breaks, the load is gone.
const COST := [{"wood": 60, "iron": 30, "cloth": 30}, {"wood": 90, "iron": 50, "cloth": 40, "gold": 120}, {"wood": 140, "iron": 80, "cloth": 60, "gold": 300}]
const NAMES := ["", "Farm wagon", "Iron-shod wagon", "The Ark"]; const HOLD := [1.0, 1.0, 1.5, 2.1]; const EXTRA := [0.0, 0.0, 0.1, 0.2]; const CLEAR := 200.0; const LOOT := 100.0; const MEND := 8
var run: Run; var c := {}; var leg := 1; var hp := 100.0; var p := Vector3.ZERO; var n: Node3D; var yaw := 0.0; var dead := false; var share := 1; var stop := 2.0; var hot := 0.0; var said := 100.0; var creak := 0.0
static func lords() -> int: ## forests whose lord has fallen to you
	var s: Dictionary = Game.s.stats.get("slain", {}); return Db.t.biomes.values().filter(func(b): return b.bosses.any(func(k): return s.get(k, 0) > 0)).size()
static func open() -> bool: return lords() >= Db.t.biomes.size()
static func lv() -> int: return int(Game.s.town.wagon)
static func build() -> bool:
	if not open() or lv() >= 3 or not Game.pay(COST[lv()]): return false
	Game.s.town.wagon = lv() + 1; TownSim.log_("The wagon stands by the gate: %s." % NAMES[lv()].to_lower()); Game.save(); return true
static func first() -> Dictionary: return {"mode": "forest", "biome": next(""), "road": {"leg": 1, "hp": 100.0, "loot": {}, "cards": [], "life": 1.0, "lines": [], "sum": [0, 0, 0.0]}}
static func next(was: String) -> String: var B: Array = Db.t.biomes.keys().filter(func(k): return k != was); return B[Game.rng.randi() % B.size()]
func setup(r: Run, cfg: Dictionary) -> void:
	run = r; c = cfg; leg = int(c.leg); hp = c.hp; said = hp; n = Models.inst("wagon"); run.add_child(n); p = run.hero.pos + Vector3(-3.4, 0, 2.6); n.position = p; n.scale = Vector3.ONE * (0.94 + 0.06 * lv()); if not c.loot.is_empty(): run.loot = c.loot
	run.hero.hp = run.hero.st.max_hp * minf(1.0, c.life + 0.5); for k in c.cards: run.omens.take(k)
	run.fx.shake = 0; run.say("Forest %d" % leg)
func aim(_x: float, _z: float) -> Vector3: return p
func gnaw(_x: float, _z: float, m: float, _i: int) -> void:
	if dead: return
	var g := 1.0; for a in [run.co.ma, run.co.ba]: if not a.is_empty() and a.down <= 0 and a.p.distance_to(p) < 13: g -= 0.22 # they stand in the way
	hp -= m * 0.085 * g * (1.0 + 0.2 * (leg - 1)) / HOLD[lv()]; hot = 2.0; if randf() < 0.3: run.fx.burst(p + Vector3.UP, Color(0.6, 0.45, 0.3), 3, 5)
	if hp < said - 25: said = floorf(hp / 25.0) * 25.0 + 0.01; run.say("The wagon is breaking up" if hp < 30 else "They are at the wagon"); Sfx.play("drum", 0)
	if hp <= 0: _break()
func _break() -> void:
	dead = true; hp = 0; share = 0; run.loot.res = {}; run.loot.items = []; run.say("The wagon is gone, and everything on it"); run.fx.burst(p + Vector3.UP, Color(0.6, 0.45, 0.3), 40, 11); run.fx.ring(p, 8, Color(1, 0.5, 0.2), 0.7); run.fx.add_shake(1); Sfx.play("boom", 2); Game.buzz(200, 1.0); run.fx.scar(p, 3.0, Color(0.015, 0.012, 0.01), 1, 60); n.queue_free(); n = null
func tick(d: float) -> void:
	if dead: return
	hot = maxf(0, hot - d); share = 0 if run.dv.inside() or run.phase == Run.P.DONE else 1; if run.dv.inside(): return
	var g := run.hero.pos if not run.arena else Vector3(-13, 0, 13); var to := g - p; to.y = 0; var l := to.length()
	if l > 48: p = g + Vector3(-4, 0, 3); n.position = p; return # the road returns, wagon and all
	if l > (6.0 if not run.arena else 1.5):
		var s := (3.0 if hot > 0 else 5.6) * d; var q := run.forest.push(p.x + to.x / l * s, p.z + to.z / l * s, 1.1); p = Vector3(q.x, 0, q.y); yaw = lerp_angle(yaw, atan2(to.x, to.z), d * 3); creak += s; n.rotation.z = sin(creak * 2.2) * 0.03
	n.position = p; n.rotation.y = yaw
	if run.crowd.alive + run.foes.size() == 0 and (run.co.has("vault")): hp = minf(100, hp + d * 0.8) # a smith or crafter never sits still
func can_mend() -> bool: return not dead and hp < 92 and p.distance_to(run.hero.pos) < 3.8 and (run.loot.res.get("wood", 0) >= MEND or Game.res("wood") >= MEND)
func mend() -> void:
	if run.loot.res.get("wood", 0) >= MEND: run.loot.res.wood -= MEND
	else: Game.add("wood", -MEND)
	hp = minf(100, hp + 25); said = maxf(said, hp); run.fx.burst(p + Vector3.UP, Color(1, 0.85, 0.5), 12, 5); Sfx.play("hit0", 0)
func bonus(at: Vector3) -> void: ## the further out, the better the pickings
	for i in 1 + leg: run._gear(at, Game.roll_rarity(0.8, 4 if leg >= 3 and randf() < 0.12 * leg else (3 if i == 0 else 2)), Game.s.cls if i % 2 == 0 else "")
	run.got("gold", 40 * leg); if leg > Game.s.stats.get("road_best", 0): Game.s.stats.road_best = leg
	if leg >= 2: var l := Game.unlock_lore("road"); if l != "": run.loot.lore.append(l); run.hud.toast("Codex: " + Db.t.lore[l].name, Color("9fc8ff"))
func choose() -> void: ## home, or one more
	var to := next(run.bid); var b: Dictionary = Db.t.biomes[to]; var it: int = run.loot.items.size(); var rs := 0; for k in run.loot.res: rs += int(run.loot.res[k])
	run.ask("The gate, or the trees?", "On the wagon: %d pieces of gear and %d resources. The wagon is at %d%%." % [it, rs, ceili(hp)], [["Push on", b.name, "Forest %d. Enemies about 3 levels stronger, better odds on everything. You heal by half and keep your omens. If the wagon breaks, all of this is gone." % (leg + 1)], ["Turn back", "Ashwick", "Take everything home. One day has passed."]], _pick.bind(to))
func _pick(i: int, to: String) -> void:
	if i == 0: push(to)
	else: run._end({"win": true})
func push(to: String) -> void:
	var m: Array = c.sum; run.over = true; run.paused = true; run.drops_home(); var L: Array = c.lines + run.co.finish({"win": true, "boss": true}) + run.qu.lines; Game.s.stats.runs += 1; Game.s.stats.kills += run.kills; var out := {"push": {"mode": "forest", "biome": to, "road": {"leg": leg + 1, "hp": hp, "loot": run.loot, "cards": run.omens.cards, "life": run.hero.hp / run.hero.st.max_hp, "lines": L, "sum": [m[0] + run.kills, m[1] + run.elites, m[2] + run.time]}}}; Game.save(); run.finished.emit(out)
