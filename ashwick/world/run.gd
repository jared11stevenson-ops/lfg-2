class_name Run extends Node3D
## One outing: HORDE -> LOOT -> BOSS -> DONE. mode: forest | siege | raid.
signal finished(result: Dictionary)
enum P { HORDE, LOOT, BOSS, DONE, DEAD }
const CLEAR := 300.0; const LOOT_T := 180.0
var mode := "forest"; var biome: Dictionary; var bid := ""; var phase := P.HORDE; var forest: Forest; var crowd: Crowd; var fx: Fx; var hero: Hero; var allies: Allies; var arts: Arts; var hud: Control; var cam: Camera3D
var foes: Array[Foe] = []; var shots: Array = []; var eshots: Array = []; var hazards: Array = []; var zones: Array = []; var waves: Array = []; var drops: Array = []; var q: Array = []; var buf := PackedInt32Array(); var buf2 := PackedInt32Array()
var time := 0.0; var kills := 0; var elites := 0; var meter := 0.0; var timer := LOOT_T; var hits := 0; var hide_dist := 34.0; var near_n := 0; var marked := 0; var hs := 0.0; var slow := 0.0; var flash := 0.0; var hud_hurt := 0.0; var msg := ""; var msg_t := 0.0; var lvl := 1; var boss: Foe = null; var next_elite := 45; var spawn_acc := 0.0; var drum := 0.0; var act_node := {}; var act_t := 0.0; var wall := 100.0; var arena := false; var fader := 0.0; var streak := 0; var streak_t := 0.0; var rival := {}
var loot := {"res": {}, "items": [], "surv": [], "lore": [], "xp": 0.0, "levels": 0}; var run_boss := ""; var over := false; var paused := false; var auto := false; var danger := 0; var cam_p := Vector3.ZERO; var leader: Foe = null; var omens: Omens; var cine := 0.0; var arn: Arena; var ev: Events; var dv: Delve; var sg: Siege = null; var wg: Wagon = null; var qu: Quest; var grit: Grit = null; var co: Company; var signs: Signs; var places: Places; var wild: Wild = null; var hp0 := 1.0; var salt := randi() % 9999
func start(cfg: Dictionary) -> void:
	mode = cfg.get("mode", "forest"); bid = cfg.get("biome", "pines"); biome = Db.t.biomes[bid].duplicate(true); run_boss = cfg.get("boss", ""); rival = cfg.get("rival", {}); danger = int(cfg.get("danger", 0)); var hl: int = Game.hero().level; lvl = level_for(biome, hl) + int(cfg.get("danger", 0)) * 4
	if cfg.has("road"): danger = mini(4, int(cfg.road.leg) - 1); lvl = level_for(biome, hl) + 2 + 3 * (int(cfg.road.leg) - 1)
	if mode == "raid": biome.fodder = ["rogue", "rogue", "rogue", "rogue", "rogue", "rogue_archer"]; biome.elites = ["captain"]; lvl = maxi(lvl, int(rival.get("strength", 1)) * 3)
	if mode == "siege" and cfg.get("raiders", false): biome.fodder = ["rogue", "rogue_archer", "rogue"]
	fx = Fx.new(); add_child(fx); forest = Forest.new(); add_child(forest); forest.build(biome, int(cfg.get("seed", randi())), mode); hide_dist = 46.0
	crowd = Crowd.new(); add_child(crowd); crowd.setup(self, biome.fodder + (["bats", "ghoul", "shambler", "crawler", "imp"] if mode == "forest" else [])); crowd.hpmul = (28.0 if mode == "forest" else 5.0) * scale_hp(); crowd.dmgmul = (lerpf(0.5, 1.05, minf(1, (lvl - 1) / 12.0)) if mode == "forest" else 1.0) * (1.0 + 0.07 * (lvl - 1))
	hp0 = crowd.hpmul; for bk in biome.get("bosses", []): for ph in Db.t.bosses[bk].phases: for at in ph: if at.has("who"): crowd._type(at.who)
	co = Company.new(); co.run = self; dv = Delve.new(); dv.run = self; ev = Events.new(); ev.run = self; omens = Omens.new(); omens.run = self; allies = Allies.new(); allies.run = self; add_child(allies); hero = Hero.new(); add_child(hero); var p0: Vector3 = forest.zones[7].c if mode == "forest" else Vector3(0, 0, 11 if mode == "raid" else 0); hero.setup(self, p0); arts = Arts.new(); add_child(arts); arts.setup(self); cam = Camera3D.new(); cam.fov = 48; cam.far = 130; add_child(cam); forest.motes(cam); cam.make_current(); cam_p = p0
	if mode == "siege": sg = Siege.new(); sg.setup(self)
	co.setup(self); _warm(); hud = load("res://ui/hud.gd").new(); hud.run = self; var cl := CanvasLayer.new(); add_child(cl); cl.add_child(hud); qu = Quest.new(); qu.run = self; qu.place()
	Sfx.music("m_horde"); say({"forest": biome.name, "siege": "Hold the wall", "raid": rival.get("name", "Raid")}[mode]); if cfg.has("road"): wg = Wagon.new(); wg.setup(self, cfg.road)
	signs = Signs.new(); signs.run = self; signs.setup(); places = Places.new(); places.run = self; if mode == "forest": wild = Wild.new(); add_child(wild); wild.setup(self)
	if Grit.on(cfg): grit = Grit.new(); grit.setup(self); grit.begin()
	for i in 0 if grit else (150 if mode == "forest" else (80 if mode == "raid" else 45)): _spawn()
func _warm() -> void: ## load everything this road can throw at you now, not in the middle of the fight
	for k in biome.elites + (biome.minis if mode == "forest" else []): var e: Dictionary = Db.t.enemies[k]; Models.scene(e.model); if e.get("weapon", "") != "": Models.scene(e.weapon)
	if mode == "forest":
		for k in biome.bosses: Models.scene(Db.t.bosses[k].model); if Db.t.bosses[k].weapon != "": Models.scene(Db.t.bosses[k].weapon)
		for k in ["villager0", "villager1", "villager2", "villager3", "dog", "sheep", "roots", "lamp", "pillar", "lantern"]: Models.scene(k)
	for k in ["boom", "heavy", "crit", "gore", "roar", "growl", "howl", "die", "bell", "holy", "horn", "drum", "fire", "hoof", "level", "omen", "pickup", "swing0", "swing1", "hit0", "hit1", "hit2"]: Sfx._get_stream(k)
	for k in ["m_horde", biome.music] + ([Db.t.bosses[biome.boss].music] if mode == "forest" else []): Sfx._get_stream(k)
func drops_home() -> void: ## nothing on the ground is lost when the ground changes
	for o in drops:
		if o.has("item"): loot.items.append(o.item)
		else: got(o.k, o.n)
	drops.clear()
static func level_for(b: Dictionary, hl: int) -> int: ## how hard a forest is for this hero: never far above them, and never below them once they know what they are doing
	return mini(maxi(int(b.level), roundi(hl * lerpf(0.85, 1.0, clampf((hl - 6) / 8.0, 0, 1)))), hl + 3 if b.level > 1 else 99)
func scale_hp() -> float: return 1.0 + 0.15 * (lvl - 1) + 0.012 * (lvl - 1) * (lvl - 1)
func dm() -> float: return 1.0 + 0.07 * (lvl - 1)
var quote := ""; var quote_t := 0.0; var quote_c := Color.WHITE
func voice(f: Foe, i: int) -> void: ## what a lord has to say for itself, at the foot of the screen
	if f.d.has("voice"): quote = f.d.voice[i].replace("*", ""); quote_t = clampf(quote.length() * 0.062, 2.6, 5.5); quote_c = f.col
func say(t: String) -> void: msg = t; msg_t = 3.2
func later(t: float, f: Callable) -> void: q.append([t, f])
func impact(k: int, big: bool) -> void:
	if grit: grit.impact(k, big); return
	if k <= 0: return
	fx.add_shake(minf(0.75, 0.12 + k * 0.02 + (0.2 if big else 0.0))); hs = maxf(hs, minf(0.09, 0.022 + k * 0.002 + (0.03 if big else 0.0))); if big: Sfx.play("heavy", -1); Game.buzz(28, 0.6)
	elif k > 9: Game.buzz(12, 0.3)
func _process(rd: float) -> void:
	if paused: return
	rd = minf(rd, 0.05); var d := rd
	if hs > 0: hs -= rd; d = rd * 0.06
	elif slow > 0: slow -= rd; d = rd * 0.35
	step(d, rd)
func step(d: float, rd: float) -> void:
	time += d; fx.tick(d); forest.air.tick(rd, self); msg_t -= rd; quote_t -= rd; flash = maxf(0, flash - rd); hud_hurt = maxf(0, hud_hurt - rd * 2.5); fader = maxf(0, fader - rd * 1.4); streak_t -= d; if streak_t <= 0: streak = 0
	for i in range(q.size() - 1, -1, -1): q[i][0] -= d; if q[i][0] <= 0: var f: Callable = q[i][1]; q.remove_at(i); f.call()
	if over: return
	hero.tick(d); if grit: grit.tick(d)
	signs.tick(d); places.tick(rd); if wild: wild.tick(d)
	crowd.step(d); allies.tick(d); co.tick(d); if wg: wg.tick(d)
	for i in range(foes.size() - 1, -1, -1):
		if foes[i].dead: foes.remove_at(i)
		else: foes[i].tick(d)
	near_n = crowd.near(hero.pos.x, hero.pos.z, 6, buf2)
	if hero.mech == "verdict": marked = 0; for i in crowd.n: if crowd.mark[i] and crowd.st[i] == 1: marked += 1
	if omens.due > 0 and not hero.dead and phase != P.DONE and phase != P.DEAD and hs <= 0 and slow <= 0: omens.due -= 1; offer()
	_shots(d); _drops(d); _director(d); _camera(rd)
func _camera(d: float) -> void:
	var g := hero.pos + hero.vel * 0.18; if boss and not boss.dead: g = g.lerp(boss.pos, 0.28)
	cam_p = cam_p.lerp(g, minf(1, d * 6)); var s: float = fx.shake * fx.shake * 0.55 * Game.setting("shake", 1.0); cine = maxf(0, cine - d); var h := ((10.9 if grit == null else 10.0) + (2.6 if boss and not boss.dead else 0.0)) * (1.0 - 0.34 * smoothstep(0.0, 0.35, cine) * smoothstep(1.0, 0.8, cine)); cam.position = cam_p + (grit.kick if grit else Vector3.ZERO) + Vector3(randf_range(-s, s), h + randf_range(-s, s), h * 0.95); cam.rotation_degrees = Vector3(-45.5, 0, randf_range(-s, s) * 1.5)
func bound(h: Hero) -> void:
	if dv.inside(): return
	if arena or mode != "forest":
		var c := Vector3.ZERO; var R := 20.5 if mode != "siege" or sg.stage > 0 else 34.0; if h.pos.distance_to(c) > R: h.pos = c + (h.pos - c).normalized() * R
		return
	var p := h.pos; var H := Forest.HALF # every road returns
	if absf(p.x) > H or absf(p.z) > H:
		if absf(p.x) > H: p.x = -signf(p.x) * (H - 2)
		if absf(p.z) > H: p.z = -signf(p.z) * (H - 2)
		h.pos = p; cam_p = p; fader = 1.0; say("The road returns."); for i in crowd.n: if crowd.st[i] == 1: crowd._recycle(i, p.x, p.z)
# --- hits
func hit_area(c: Vector3, r: float, dmg: float, o := {}) -> int:
	var k := crowd.near(c.x, c.z, r + 0.4, buf); var n := 0; var ang: bool = o.has("half") and o.half < PI - 0.05; var kb: float = o.get("kb", 3) * (1.0 + hero.S("knock")); var once = o.get("once"); var h := hero; var ln: float = o.get("launch", 0.0); var fm := 1.0 + h.S("fodder_dmg"); var ids := buf.slice(0, k)
	for i in ids:
		if crowd.st[i] != 1: continue
		if once != null: if once.has(i): continue
		var dx := crowd.px[i] - c.x; var dz := crowd.pz[i] - c.z
		if ang and dx * dx + dz * dz > 1.2 and absf(angle_difference(atan2(dx, dz), o.yaw)) > o.half: continue
		if once != null: once[i] = true
		var l := sqrt(dx * dx + dz * dz) + 0.01; var v := dmg * fm * randf_range(0.88, 1.12); var cr := randf() < h.crit() or h.mech == "still" and (crowd.stun[i] > 0 or crowd.frz[i] > 0); if cr: v *= 1.0 + h.S("critd")
		var t: Dictionary = crowd.types[crowd.ty[i]]
		if o.has("banish") and t.get("demon", 0): v *= 2.0
		var mx: float = t.hp * crowd.hpmul; if (o.has("exec") and crowd.hp[i] < mx * o.exec) or (h.flag("executioner") and crowd.hp[i] < mx * 0.2): v = 99999
		if o.has("vs"): v *= Craft.vs(o, crowd.burn[i], crowd.frz[i])
		n += 1; _procs(i, v, cr, o); if v < 9999 and (cr or n < 5) and not o.has("quiet") and grit == null: fx.number(Vector3(crowd.px[i], 0, crowd.pz[i]), v, cr)
		if n < 7 and not o.has("quiet"): fx.burst(Vector3(crowd.px[i], 1.1, crowd.pz[i]), (Color(1, 0.75, 0.4) if not cr else Color(1, 0.95, 0.6)) if grit == null else Color(0.55, 0.03, 0.025), 3 if grit == null else 5, 8, 0.3)
		var dead := crowd.hurt(i, v, dx / l * kb, dz / l * kb, Color.WHITE, ln * randf_range(0.7, 1.2) if ln > 0 else 0.0)
		if dead and o.has("kill"): h.craft.slain(o, Vector3(crowd.px[i], 0, crowd.pz[i]))
		if dead and o.has("banish"): fx.beam(Vector3(crowd.px[i], 0, crowd.pz[i]), 0.35, 5, Color(1, 0.85, 0.5), 0.4); if h.flag("purify") and randf() < 0.4: h.gain(2); later(0.1, func(): hit_area(Vector3(crowd.px[i], 0, crowd.pz[i]), 2.2, dmg * 0.4, {"kb": 3, "proc": true, "quiet": true}))
		if dead and o.has("trample") and h.flag("pale_rider") and randf() < 0.012: allies.rider(randi() % 4, Vector3(dx, 0, dz), 3, h.power() * 2, {"kb": 8}, Color.WHITE)
	for f in foes:
		if f.dead or o.get("nofoe") == f: continue
		var v3 := f.pos - c; if v3.length() > r + f.d.radius * f.d.scale: continue
		if ang and absf(angle_difference(atan2(v3.x, v3.z), o.yaw)) > o.half + 0.35: continue
		if once != null: if once.has(f): continue
		if once != null: once[f] = true
		var v := dmg * (1.0 + h.S("elite_dmg")) * randf_range(0.9, 1.1); var cr := randf() < h.crit() or h.mech == "still" and (f.stun > 0 or f.frz > 0); if cr: v *= 1.0 + h.S("critd")
		h.trial_n += 0.7
		if h.mech == "faith" and f.d.get("demon", 0): v *= 1.5
		if o.has("big"): v *= o.big
		if o.has("vs"): v *= Craft.vs(o, f.burn, f.frz)
		if o.has("exec") and not o.has("banish") and not f.boss and not f.d.has("mini") and not f.d.has("ward") and not f.d.has("beast") and f.hp < f.max_hp * o.exec: v = 1e7
		if o.has("mark") or (h.mech == "verdict" and o.has("basic")): f.mark = true
		for s: String in o.get("st", {}): f.status(s, o.st[s], h.st.power * 0.6)
		for s in ["burn", "bleed", "freeze"]: if randf() < h.S(s) * 0.7: f.status(s, 3.0, h.st.power * 0.5)
		f.hurt(v, v3.normalized() * kb); fx.number(f.pos + Vector3.UP, v, cr, Color(1, 0.85, 0.5)); fx.burst(f.pos + Vector3(0, 1.4, 0), Color(1, 0.7, 0.35), 5, 9); n += 1; h.hp = minf(h.st.max_hp, h.hp + v * h.S("lifesteal")); h.ult = minf(100, h.ult + 0.35); if f.dead and o.has("kill"): h.craft.slain(o, f.pos)
	if n > 0 and not o.has("quiet"): (grit.sound(o) if grit else Sfx.hit()); if o.has("basic") and h.mech == "fervor": h.gain(minf(8, n * 1.6))
	if o.has("heal") and n > 0: h.hp = minf(h.st.max_hp, h.hp + h.st.max_hp * o.heal * n)
	return n
func _procs(i: int, v: float, cr: bool, o: Dictionary) -> void:
	var h := hero; h.hp = minf(h.st.max_hp, h.hp + minf(v, 400) * h.S("lifesteal") * 0.5); var dp: float = h.st.power * 0.6
	for s: String in o.get("st", {}): crowd.status(i, s, o.st[s], dp)
	if o.has("proc"): return
	if randf() < h.S("burn"): crowd.status(i, "burn", 3.0, dp)
	if randf() < h.S("bleed"): crowd.status(i, "bleed", 4.0, dp)
	if randf() < h.S("freeze"): crowd.status(i, "freeze", 2.0)
	if randf() < h.S("stun"): crowd.status(i, "stun", 1.0)
	if o.has("mark") or (h.mech == "verdict" and o.has("basic") and randf() < 0.75): crowd.mark[i] = 1
	if cr:
		Sfx.play("crit", -7); if randf() < h.S("chain"): var p := crowd.pos(i); later(0.06, func(): fx.ring(p, 4, Color(0.6, 0.8, 1), 0.25); fx.burst(p + Vector3.UP, Color(0.6, 0.8, 1), 8, 12, 0.25); hit_area(p, 4, h.power() * 0.7, {"kb": 1, "proc": true, "quiet": true}))
func sentence(dmg: float, er: float, o: Dictionary, col: Color) -> void:
	var c := 0
	for i in crowd.n:
		if crowd.st[i] == 1 and crowd.mark[i]:
			if not o.has("keep"): crowd.mark[i] = 0
			var p := crowd.pos(i); c += 1; if c < 16: fx.beam(p, 0.5, 8, col, 0.45); fx.ring(p, er, col, 0.35)
			var ex: bool = (hero.flag("exec_sentence") or o.has("ex")) and crowd.hp[i] < crowd.types[crowd.ty[i]].hp * crowd.hpmul * (0.3 if hero.flag("exec_sentence") else o.ex); var gone := crowd.hurt(i, 99999.0 if ex else dmg, randf_range(-4, 4), randf_range(-4, 4), col, 6)
			if gone and o.has("kill"): hero.craft.slain(o, p)
			if c < 40: later(0.05 + c * 0.004, func(): hit_area(p, er, dmg * 0.35, o.merged({"proc": true, "quiet": true}, true)))
	for f in foes:
		if not f.mark or f.dead: continue
		var v: float = dmg * 2.2 * o.get("big", 1.0); f.mark = o.has("keep"); f.hurt(v); fx.beam(f.pos, 1.2, 10, col, 0.5); fx.number(f.pos, v, true); c += 1
		if f.dead and o.has("kill"): hero.craft.slain(o, f.pos)
	impact(c, true); Sfx.play("boom")
func crowd_pull(c: Vector3, r: float) -> void: var k := crowd.near(c.x, c.z, r, buf); for a in k: var i := buf[a]; crowd.vx[i] += (c.x - crowd.px[i]) * 3.2; crowd.vz[i] += (c.z - crowd.pz[i]) * 3.2
func enemy_shot(p: Vector3, dir: Vector3, spd: float, dmg: float, col: Color) -> void: if eshots.size() < 90: eshots.append({"p": p, "v": dir * spd, "t": 4.0, "dmg": dmg, "col": col})
func _shots(d: float) -> void:
	fx.orb_begin(); omens.tick(d); arts.tick(d)
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]; s.p += s.v * d; s.life -= d; fx.orb(s.p, 0.35 + s.r * 0.5, s.col); var k := crowd.near(s.p.x, s.p.z, s.r + 0.3, buf); var ids := buf.slice(0, k); var dead: bool = s.life <= 0
		for j in ids:
			if s.hit.has(j) or dead: continue
			s.hit[j] = true; s.pierce -= 1; var v: float = s.dmg * randf_range(0.9, 1.1) * (1.0 + hero.S("fodder_dmg")); var cr := randf() < hero.crit(); if cr: v *= 1.0 + hero.S("critd")
			if s.o.has("vs"): v *= Craft.vs(s.o, crowd.burn[j], crowd.frz[j])
			if s.o.has("exec") and crowd.hp[j] < crowd.types[crowd.ty[j]].hp * crowd.hpmul * s.o.exec: v = 99999
			_procs(j, v, cr, s.o); fx.number(crowd.pos(j), v, cr); fx.burst(s.p, s.col, 3, 7, 0.3); var n: Vector3 = s.v.normalized() * s.o.get("kb", 3); if crowd.hurt(j, v, n.x, n.z) and s.o.has("kill"): hero.craft.slain(s.o, crowd.pos(j))
			Sfx.hit(); if hero.mech == "fervor" and s.o.has("basic"): hero.gain(1.5)
			if s.pierce < 0: dead = true
		for f in foes: if not dead and not f.dead and not s.hit.has(f) and Vector2(f.pos.x - s.p.x, f.pos.z - s.p.z).length() < s.r + f.d.radius: s.hit[f] = true; hit_area(f.pos, 0.3, s.dmg, s.o.merged({"kb": s.o.get("kb", 3)})); s.pierce -= 3; if s.pierce < 0: dead = true
		if dead: shots.remove_at(i); if s.get("end"): Skills.sub(hero, s.end, s.k, Vector3(s.p.x, 0, s.p.z))
	for i in range(eshots.size() - 1, -1, -1):
		if i >= eshots.size(): continue # the boss fell to a reflected hit
		var s: Dictionary = eshots[i]; s.p += s.v * d; s.t -= d; fx.orb(s.p, 0.75, s.col); if Vector2(hero.pos.x - s.p.x, hero.pos.z - s.p.z).length() < 0.85: hero.hurt(s.dmg, s.p); s.t = 0
		if s.t <= 0 and i < eshots.size(): eshots.remove_at(i)
	for i in range(hazards.size() - 1, -1, -1): var z: Dictionary = hazards[i]; z.t -= d; z.cd -= d; if z.cd <= 0 and hero.pos.distance_to(z.p) < z.r: z.cd = 0.5; hero.hurt(z.dmg, z.p, true)
	hazards = hazards.filter(func(z): return z.t > 0)
	for i in range(waves.size() - 1, -1, -1):
		if i >= waves.size(): continue
		var w: Dictionary = waves[i]; var r0: float = w.r; w.r += w.spd * d; if r0 > 0 and int(r0 / 1.1) != int(w.r / 1.1): fx._q(w.p, 0, w.r * 1.08, w.r * 1.08, w.col, 0.3, 1)
		var hd := hero.pos.distance_to(w.p); if not w.hit and w.r > 0 and absf(hd - w.r) < 0.7: w.hit = true; hero.hurt(w.dmg, w.p)
		if w.r > w.max and i < waves.size(): waves.remove_at(i)
	for i in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[i]; z.t -= d; z.n -= d; if z.follow: z.p = hero.pos
		if z.has("roam"):
			var k := crowd.near(z.p.x, z.p.z, 13, buf2); var g := hero.pos if k == 0 else crowd.pos(buf2[int(z.t * 1.5) % k])
			for f in foes: if not f.dead and f.pos.distance_to(z.p) < 13: g = f.pos
			z.p = z.p.move_toward(g, z.roam * d)
		if z.has("walk"): z.p += z.dir * z.walk * d
		if z.has("trail"): z.tn -= d; if z.tn <= 0: z.tn = 0.45; Skills.sub(hero, z.trail, z.k, z.p)
		if z.has("mend") and hero.pos.distance_to(z.p) < z.r + 0.5: hero.hp = minf(hero.st.max_hp, hero.hp + hero.st.max_hp * z.mend * d)
		var goes: bool = z.follow or z.has("roam") or z.has("walk")
		if z.has("suck") and z.n <= 0: crowd_pull(z.p, z.suck)
		if z.n <= 0: z.n = z.tick; hit_area(z.p, z.r, z.dmg, z.o); if z.beam: fx.beam(z.p, z.r * 0.6, 9, z.col, 0.5); fx.burst(z.p, z.col, 7, 9)
		if goes: fx.burst(z.p + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)) * z.r * 0.7, z.col, 3, 5)
		if goes and int(time * 8) % 3 == 0: fx._q(z.p, 0, z.r, z.r, z.col * 0.3, 0.12, 5)
		if z.t <= 0: zones.remove_at(i); if z.get("end"): Skills.sub(hero, z.end, z.k, z.p)
# --- kills and drops
func on_kill(i: int) -> void:
	kills += 1; streak += 1; streak_t = 2.0; var t: Dictionary = crowd.types[crowd.ty[i]]; var p := crowd.pos(i); hero.on_kill(p); if phase == P.HORDE: omens.on_kills(kills)
	xp(t.xp * (1 + lvl * 0.12)); if kills % 5 == 0: Sfx.play("gore", -9)
	if crowd.burn[i] > 0 and hero.flag("wildfire") or hero.flag("spread") and (crowd.burn[i] > 0 or crowd.bleed[i] > 0 or crowd.frz[i] > 0): var k := crowd.near(p.x, p.z, 2.6, buf2); for a in mini(k, 3): crowd.status(buf2[a], "burn" if crowd.burn[i] > 0 else ("bleed" if crowd.bleed[i] > 0 else "freeze"), 3.0, hero.st.power * 0.6)
	if crowd.mark[i] and hero.flag("mark_spread"): var k := crowd.near(p.x, p.z, 3, buf2); for a in mini(k, 2): crowd.mark[buf2[a]] = 1
	_drop(t.loot, p, t.get("drop", "bone"), t.id); if kills % 2 == 0: fx.scar(p, randf_range(0.7, 1.35), Color(0.020, 0.0035, 0.003), 0, 34.0)
	if phase == P.HORDE: _meter()
func _meter() -> void:
	meter = clampf((kills + minf(elites, 3) * 33.4) / (Grit.CLEAR if grit else (CLEAR if wg == null else Wagon.CLEAR)), 0, 1)
	if meter >= 1 and mode != "siege": _cleared()
func _drop(L: Dictionary, p: Vector3, rk: String, src := "") -> void:
	var lk := (1.0 + hero.S("loot")) * (1.0 if mode == "forest" else 0.2) * (1.0 + 0.6 * danger); if randf() < L.res * lk: drops.append({"p": p, "k": rk, "n": 1 + randi() % 2, "t": 0.0})
	if grit and src != "" and not Db.t.enemies.get(src, {}).has("mini"):
		if L.gear > 0.1: grit.gear(p)
	elif randf() < L.rare * lk: _gear(p, Game.roll_rarity(0.3, 2))
	elif randf() < L.gear * lk: _gear(p, 0 if L.gear < 0.1 else Game.roll_rarity(0.4, 1))
	for u in Db.t.items: if src in Db.t.items[u].get("drop_from", []) and randf() < Db.t.items[u].drop_rate: drops.append({"p": p, "item": Game.make_unique(u, lvl), "t": 0.0})
func _gear(p: Vector3, r: int, c := "") -> void: drops.append({"p": p + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (0.5 if c == "" else 4.0), "item": Game.make_item(lvl, r, c), "t": 0.0})
func got(k: String, n: int) -> void: loot.res[k] = loot.res.get(k, 0) + n
func xp(v: float) -> void:
	v *= (1 + hero.S("xp")) * (1.0 if mode == "forest" else 0.3); loot.xp += v; var u := Game.gain_xp(v)
	if u > 0: loot.levels += u; var o: float = hero.st.max_hp; hero.st = Game.stats(); hero.hp = minf(hero.st.max_hp, hero.hp + hero.st.max_hp - o + hero.st.max_hp * (0.3 if grit == null else 0.15)); say("Level %d" % Game.hero().level); fx.beam(hero.pos, 1.4, 12, Color(1, 0.8, 0.4), 1.0); fx.ring(hero.pos, 6, Color(1, 0.8, 0.4), 0.7); Sfx.play("level")
func _drops(d: float) -> void:
	var mag := 3.2 * (1 + hero.S("magnet")) + (30.0 if phase == P.DONE or grit and grit.down else 0.0)
	for i in range(drops.size() - 1, -1, -1):
		var o: Dictionary = drops[i]
		if o.t == 0.0 and forest is Forest and forest.hill: var q: Vector2 = forest.hill.hold(o.p.x, o.p.z, 0.8); o.p = Vector3(q.x, o.p.y, q.y) # what falls on the hill rolls down to the road
		o.t += d; var to: Vector3 = hero.pos - o.p; var l := to.length(); var g: bool = o.has("item"); var col := Color(Db.t.rarity[str(int(o.item.rar))].col) if g else Color(Db.t.resources[o.k].col); if o.t > 0.5 and l < mag: o.p += to / maxf(l, 0.1) * d * (7 + o.t * 6)
		if l < 45: fx.orb(o.p + Vector3(0, 0.55 + sin(time * 4 + i) * 0.12, 0), 0.75 if g else 0.42, col)
		if o.has("boon"):
			if int((time + i) * 60) % 20 == 0: fx.beam(o.p, 0.34, 13, Color(Db.t.boons[o.item.boon].col), 0.7)
		elif g and o.item.rar >= 2 and int((time + i * 0.37) * 60) % 45 == 0: fx.beam(o.p, 0.16, 7, col, 0.9)
		if o.t > 0.5 and l < 0.9:
			if o.has("boon"): drops.remove_at(i); grit.found(o.item) if grit else loot.items.append(o.item); break
			if g: loot.items.append(o.item); hud.toast(o.item.name, col); Sfx.play("pickup", 2)
			else: got(o.k, o.n); hud.toast("+%d %s" % [o.n, Db.t.resources[o.k].name], col); Sfx.play("pickup", -6)
			drops.remove_at(i)
	fx.orb_end()
func on_foe_dead(f: Foe) -> void:
	hero.on_kill(f.pos); xp(f.d.xp * (1 + lvl * 0.12)); slow = 0.25; fx.add_shake(0.8)
	if f.boss: _boss_dead(f); return
	if f.d.has("ward"): return
	hero.craft.fire("elite")
	if f.d.has("mini"): var sl: Dictionary = Game.s.stats.get_or_add("slain", {}); sl[f.id] = sl.get(f.id, 0) + 1; kills += 1; slow = 0.8; Game.buzz(120, 0.9); _drop(f.d.loot, f.pos, "iron", f.id); return
	elites += 1; kills += 1; omens.rerolls += 1; _drop(f.d.loot, f.pos, ["iron", "herbs", "salt", "cloth"][randi() % 4], f.id); got("gold", 8 + lvl * 2)
	if f == leader: _finish_raid()
	elif phase == P.HORDE: _meter()
func _boss_dead(f: Foe) -> void: # 5-8 items, 3+ class items, 1+ epic, unique resource
	phase = P.DONE; Game.buzz(220, 1.0); Game.s.stats.bosses += 1; arn.stop(); if not Game.s.stats.has("slain"): Game.s.stats.slain = {}
	Game.s.stats.slain[f.id] = Game.s.stats.slain.get(f.id, 0) + 1; slow = 1.0; crowd.flee = true; hazards.clear(); waves.clear(); eshots.clear(); var n := 5 + randi() % 4 if grit == null else 4; if grit: grit.boon(f.pos + Vector3(0, 0, 3))
	for i in n: _gear(f.pos, Game.roll_rarity(0.8, 3 if i == 0 else 2 if grit else 1), Game.s.cls if i < 4 else "")
	for i in 3 + lvl / 8: drops.append({"p": f.pos + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), "k": f.d.unique, "n": 1, "t": 0.0})
	for u in Db.t.items: if f.id in Db.t.items[u].get("drop_from", []) and randf() < Db.t.items[u].drop_rate * 5: drops.append({"p": f.pos, "item": Game.make_unique(u, lvl), "t": 0.0})
	got("gold", 60 + lvl * 8); var l := Game.unlock_lore("boss", f.id); if l != "": loot.lore.append(l)
	if wg and not wg.dead: wg.bonus(f.pos)
	voice(f, 3); say("%s has fallen" % f.d.name)
	if f.id == "ferry": var fw := Way.ferry(); if fw != "": quote = fw; quote_t = 6.0; loot.lore.append("w11")
	Sfx.play("bell"); if grit and grit.boss_fallen(): return
	Sfx.music(biome.music, 4)
# --- director
func _spawn() -> void:
	var a := randf() * TAU; var r := randf_range(17, 26); var p := hero.pos + Vector3(cos(a), 0, sin(a)) * r
	if sg: p = sg.edge()
	elif mode == "raid": p = Vector3(cos(a), 0, sin(a)) * randf_range(12, 22)
	crowd.spawn(biome.fodder[randi() % biome.fodder.size()], p.x, p.z)
func _elite() -> void:
	if foes.size() >= 4: return
	var a := randf() * TAU; var p := hero.pos + Vector3(cos(a), 0, sin(a)) * 15; if sg: p = sg.edge()
	foes.append(_foe(biome.elites[randi() % biome.elites.size()], p))
func _foe(id: String, p: Vector3) -> Foe: var f := Foe.new(); add_child(f); return f.setup(self, id, p, scale_hp() * (1.5 if Db.t.bosses.has(id) else 1.5 if Db.t.enemies[id].has("beast") else 2.0 if Db.t.enemies[id].has("mini") else 2.4), dm() * (0.82 if Db.t.bosses.has(id) else 0.8) * (1.0 if grit == null else lerpf(0.95, 1.4, grit.ease) + 0.07 * maxf(0, lvl - 8)))
func _director(d: float) -> void:
	Sfx.heat({P.HORDE: crowd.alive / 330.0 + minf(0.35, streak / 160.0) + (0.25 if foes.size() > 0 else 0.0), P.BOSS: 0.4 + 0.3 * boss.phase + (0.3 if boss.vuln > 1.1 else 0.0) if boss else 0.4}.get(phase, 0.0), d * 0.7)
	match phase:
		P.HORDE when mode == "siege": sg.tick(d)
		P.HORDE when grit: grit.horde(d)
		P.HORDE:
			var want := lerpf(170, 290, minf(1, time / 30.0)) if mode == "forest" else lerpf(60, 220, minf(1, time / 60.0)); spawn_acc += d * (lerpf(16, 34, minf(1, time / 30.0)) if mode == "forest" else 55.0); crowd.hpmul = hp0 * (1.0 + minf(1.6, kills / 300.0) * (1.1 if mode == "forest" else 0.7))
			while spawn_acc > 1: spawn_acc -= 1; if crowd.alive < want: _spawn()
			if kills >= next_elite: next_elite += 62 if mode == "forest" else 170; _elite()
		P.LOOT:
			if grit and grit.loot(d): return
			timer -= d if not ev.busy() else 0.0; ev.tick(d); dv.tick(d); _interact(d); drum -= d
			if drum <= 0 and timer < 75: drum = clampf(timer / 28.0, 0.32, 2.6); Sfx.play("drum", lerpf(4, -12, clampf(timer / 75.0, 0, 1)), 0.05); fx.add_shake(0.08)
			if timer <= 0 and mode == "forest": ring_bell()
		P.BOSS:
			if boss and not boss.dead: arn.tick(d)
			if boss and not boss.dead and foes.size() < 2 and crowd.alive < (26 if grit == null else 48) and int(time * 2) != int((time - d) * 2): _spawn()
		P.DONE:
			for f in foes.duplicate(): if not f.dead and f != boss: f.dead = true; foes.erase(f); fx.burst(f.pos + Vector3.UP, Color(0.6, 0.6, 0.65), 14, 6); f.queue_free() # nothing outlives its master, however late it was called
			_interact(d)
func _cleared() -> void:
	if mode == "raid":
		if leader == null: say("%s comes out" % rival.leader.name); leader = _foe("captain", Vector3(0, 0, -12)); leader.max_hp *= 2.2; leader.hp = leader.max_hp; foes.append(leader)
		return
	phase = P.LOOT; omens.due += 1; hero.hp = minf(hero.st.max_hp, hero.hp + hero.st.max_hp * (0.4 if grit == null else 0.15)); crowd.flee = true; timer = (LOOT_T if wg == null else Wagon.LOOT) + co.extra_time(); say("Cleared. The forest is yours, for now."); Sfx.play("bell"); Sfx.music(biome.music, 3); slow = 0.8; fx.ring(hero.pos, 24, Color(1, 0.85, 0.5), 1.2)
	for f in foes: if not f.dead: f.hp = minf(f.hp, f.max_hp * 0.25)
func _finish_raid() -> void: phase = P.LOOT; crowd.flee = true; timer = 60; got("food", 25 + int(rival.pop) * 2); got("gold", 60); for i in 3: _gear(leader.pos, Game.roll_rarity(0.6, 1), Game.s.cls)
var pushes := 0 ## how many more forests a test player will choose
func ask(title: String, text: String, opts: Array, cb: Callable) -> void: ## a choice that stops the world. opts: [label, name, what it does]
	if over: return
	if auto: pushes -= 1; cb.call(0 if wg == null or not opts[0][0] == "Push on" or pushes >= 0 else 1); return
	paused = true; hud.choice(title, text, opts, func(i): paused = false; cb.call(i))
func offer() -> void: ## choose one of three
	var cs := omens.roll(); if auto: omens.take(cs.pick_random()); return
	paused = true; hud.offer(cs)
func pick_boss() -> String: ## a forest's first lord until he has fallen once, then any of them
	if run_boss != "": return run_boss
	var L: Array = biome.get("bosses", [biome.boss]); return biome.boss if not Game.s.stats.get("slain", {}).has(biome.boss) else L.pick_random()
func blast(p: Vector3, v: float) -> void: ## a Wickling goes off: bad for you, worse for them
	fx.tele_circle(p, 2.8, 0.4, Color(1, 0.4, 0.1)); later(0.4, func():
		fx.ring(p, 3.4, Color(1, 0.6, 0.2), 0.35); fx.burst(p + Vector3.UP * 0.6, Color(1, 0.5, 0.15), 14, 10); Sfx.play("boom", -9); if hero.pos.distance_to(p) < 2.8: hero.hurt(v, p, true)
		hit_area(p, 3.2, hero.st.power * 1.6, {"kb": 8, "proc": true, "quiet": true, "launch": 5.0}))
func ring_bell() -> void:
	if grit and grit.down: phase = P.DONE; say("The road home is open"); return
	if phase != P.LOOT or ev.busy(): return
	co.scatter()
	if dv.inside(): dv.leave(true); say("It has come for you")
	act_node = {}; act_t = 0; phase = P.BOSS; arena = true; fader = 1.0; Sfx.play("bell", 5); crowd.flee = false; hero.pos = Vector3(0, 0, 9); cam_p = hero.pos; boss = _foe(pick_boss(), Vector3(0, 0, -1)); boss.max_hp *= (1.0 + 0.15 * ev.vows) * minf(1.0, 0.65 + 0.07 * lvl); boss.hp = boss.max_hp; arn = Arena.new(); arn.setup(self); foes.append(boss); hero.lock = boss; hero.hp = minf(hero.st.max_hp, hero.hp + hero.st.max_hp * (0.4 if grit == null else 0.2)); Sfx.music(boss.d.music, 0.8); say(boss.d.name); later(1.6, func(): voice(boss, 0)); fx.ring(boss.pos, 18, boss.col, 1.2); fx.pool(Vector3.ZERO, 21.5, boss.col * 0.18, 600)
func _interact(d: float) -> void:
	var best := {}; var bd := 2.6; if ev.busy(): act_node = {}; act_t = 0; return
	if grit and grit.hush: for n in forest.nodes: if not n.done and Db.t.nodes.get(n.k, {}).has("res"): var l: float = n.p.distance_to(hero.pos); if l < bd: bd = l; best = n
	if phase == P.LOOT: for n in forest.nodes: if not n.done and (n.k != "hollow_out" or foes.is_empty() and crowd.alive < 6): var l: float = n.p.distance_to(hero.pos); if l < bd: bd = l; best = n
	if phase == P.LOOT and best.is_empty() and mode == "forest" and not dv.inside() and hero.pos.distance_to(forest.bell) < 4.2: best = {"k": "bell"}
	if phase == P.LOOT and co.wild and co.wild.has_meta("calm") and co.wild.pos.distance_to(hero.pos) < 4.6: best = {"k": "tame"}
	if phase == P.DONE and mode == "forest" or phase == P.LOOT and mode == "raid" and best.is_empty(): best = {"k": "home"}
	if wg and (best.is_empty() or best.k == "home") and phase in [P.LOOT, P.DONE] and crowd.alive + foes.size() < 6 and wg.can_mend(): best = {"k": "mend"}
	if best.get("k", "") != act_node.get("k", "") or best.get("p") != act_node.get("p"): act_node = best; act_t = 0; act_new = not hero.in_atk
	if not hero.in_atk: act_t = 0; act_new = true
	elif not best.is_empty() and (act_new or not best.k in ["hollow", "hollow_out", "bell", "home"]): # leaving takes a fresh press, not the tail of a fight
		act_t += d; if act_t >= need(): act_t = 0; _collect(best)
var act_new := true
func need() -> float: return {"cage": 2.0, "cabin": 2.0, "bell": 1.0, "home": 0.7, "ev_shrine": 1.2, "ev_chest": 1.0, "ev_hunt": 1.0, "ev_caravan": 1.0, "ev_lamps": 0.8, "hollow": 0.8, "hollow_out": 1.4, "echo": 1.0, "tame": 1.4, "ev_quest": 1.0, "mend": 0.9, "place": 1.0, "den": 0.9, "vault": 2.0}.get(act_node.get("k", ""), 0.5)
func _collect(n: Dictionary) -> void:
	if n.k == "bell": ring_bell(); return
	if n.k == "tame": co.tame(); act_node = {}; return
	if n.k == "den": n.done = co.rouse(n.p); act_node = {}; act_new = false; return
	if n.k == "vault":
		if not co.has("vault"): say("Sealed. A smith or crafter could open it"); act_new = false; return
		n.done = true; act_node = {}; fx.burst(n.p + Vector3.UP, Color(1, 0.8, 0.4), 30, 9); fx.add_shake(0.6); Sfx.play("boom", -2); for i in 3: _gear(n.p, Game.roll_rarity(0.9, 2), Game.s.cls if i == 0 else ""); got("iron", 8); got("gold", 25 + lvl * 3); say("%s broke the seal" % co.ma.name); return
	if n.k == "hollow": co.scatter(); dv.enter(n); return
	if n.k == "hollow_out": dv.leave(); return
	if n.k == "echo": n.done = true; act_node = {}; dv.look(); return
	if n.k.begins_with("ev_"): n.done = true; act_node = {}; ev.start(n); return
	if n.k == "mend": wg.mend(); return
	if n.k in ["stake", "mile", "straight"]: signs.take(n); return
	if n.k == "place": places.take(n); return
	if n.k == "home":
		if wg and not wg.dead: wg.choose()
		else: _end({"win": true})
		return
	if grit: grit.taken += 1
	n.done = true; act_node = {}; var t: Dictionary = Db.t.nodes[n.k]; fx.burst(n.p + Vector3.UP, Color(1, 0.85, 0.5), 14, 6); Sfx.play("pickup", 3)
	if t.has("res"): var c := int(randi_range(int(t.n[0]), int(t.n[1])) * (1.0 + 0.1 * TownSim.crew("scout"))); c = co.take(t.res, c); got(t.res, c); hud.toast("+%d %s" % [c, Db.t.resources[t.res].name], Color(Db.t.resources[t.res].col))
	if t.has("gear"): for i in int(t.gear) if grit == null else 1: _gear(n.p, Game.roll_rarity(0.7, 1 if grit == null else 2))
	if t.has("lore"): var l := Game.unlock_lore("relic"); if l != "": loot.lore.append(l); hud.toast("Codex: " + Db.t.lore[l].name, Color("9fc8ff")); Sfx.play("holy")
	if t.has("survivor"): var v := TownSim.make(); loot.surv.append(v); say("%s will come home with you" % v.name); Sfx.play("holy"); var a := Actor.new(); add_child(a); a.setup("villager%d" % v.look, 1.0); a.position = n.p + Vector3(1.2, 0, 1); later(3.0, a.queue_free)
	if n.node and not n.k in ["cabin", "cage"]: n.node.queue_free()
func on_death() -> void:
	if sg and sg.stage == 0: slow = 1.0; say("You fall. Hands drag you back."); Sfx.play("roar", -4); later(1.6, sg.breach.bind(true)); return
	phase = P.DEAD; slow = 1.6; say("The road takes you"); Sfx.play("roar"); later(2.4, func(): _end({"win": false, "dead": true}))
func _end(r: Dictionary) -> void:
	if over: return
	over = true; paused = true; Game.s.stats.runs += 1; Game.s.stats.kills += kills; r.mode = mode; r.kills = kills; r.elites = elites; r.time = time; r.boss = phase == P.DONE and mode == "forest"; r.loot = loot; r.omens = omens.picked; r.lost = {}
	if r.get("dead", false): # half of unbanked resources, all survivors found; gear and XP stay
		Game.s.stats.deaths += 1; loot.surv.clear(); for k in loot.res: var l := ceili(loot.res[k] / 2.0); r.lost[k] = l; loot.res[k] -= l
	for k in loot.res: Game.add(k, loot.res[k])
	for i in loot.items: Game.give(i)
	for v in loot.surv: TownSim.add_survivor(v)
	if mode == "siege":
		r.dead = false; r.breach = sg.stage > 0; r.fallen = sg.lost.map(func(v): return v.name); sg.keep(); TownSim.siege_result(r.win, r.breach, sg.lost); if not r.win: r.fall = Game.fall()
	if mode == "raid" and not rival.is_empty(): rival.grudge = minf(100, rival.grudge + 25); if r.win and phase == P.LOOT: rival.pop = int(rival.pop / 2); TownSim.log_("Ashwick raided %s." % rival.name); if rival.pop < 3: Game.s.town.rivals.erase(rival); TownSim.log_("%s is empty now." % rival.name)
	if not r.has("fall"): qu.finish(r.get("dead", false))
	r.company = co.finish(r) + qu.lines if not r.has("fall") else []
	if wg: r.road = {"leg": wg.leg - (0 if phase == P.DONE else 1), "lost": wg.dead}; r.company = wg.c.lines + r.company; r.kills += wg.c.sum[0]; r.elites += wg.c.sum[1]; r.time += wg.c.sum[2]
	Game.last_run = r; Game.save(); finished.emit(r)
