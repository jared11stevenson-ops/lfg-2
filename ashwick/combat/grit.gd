class_name Grit extends RefCounted
## The rebuilt fight: blows that land, crowds that hunt, runs that keep their shape to themselves, gear worth stopping for.
## Every class, every forest. Raids, sieges and the long road keep the older rules.
const SHAPES := ["early", "silent", "ambush", "plain"] # the lord comes in the middle | nothing moves until you take something | they were only waiting | horde, loot, lord
const CLEAR := 300.0
const FRAIL := {"prophet": 0.62, "exorcist": 0.4, "shepherd": 0.78, "watchman": 0.85} ## those who fight at arm's length and die at it
var ease := 1.0; var edge := 0.0; var wide := 1.55; var nip := 0.0 ## the first nights are kinder, the later ones are not
var run: Run; var shape := "plain"; var hush := false; var taken := 0; var wait := 0.0; var down := false; var spring := 0.0; var trap := false; var sprung := false; var leaps := {}; var cd := 5.0; var kick := Vector3.ZERO; var next_elite := 40; var said := false
static func on(cfg: Dictionary) -> bool: return OS.get_environment("RAW") != "0" and cfg.get("mode", "forest") == "forest" and not cfg.has("road")
func setup(r: Run) -> void:
	run = r; var st: Dictionary = Game.s.stats
	if st.get("shapes", []).is_empty():
		var b := SHAPES.duplicate()
		if st.has("shapes"): b.shuffle()
		st.shapes = b
	shape = OS.get_environment("SHAPE") if OS.has_environment("SHAPE") else st.shapes.pop_front(); hush = shape == "silent"; run.fx.plain = true; spring = randf_range(105, 140); ease = clampf((run.lvl - 1) / 10.0, 0, 1); edge = clampf((run.lvl - 8) / 8.0, 0, 1); var mid := clampf((run.lvl - 6) / 7.0, 0, 1.5); wide = 1.55 + 1.05 * mid; nip = 0.042 * mid * _frail(); run.crowd.nerve = edge; run.crowd.dmgmul *= 1.35 * lerpf(0.48, 1.0, ease) * (1.0 + 0.9 * edge) * _frail()
	for k in ["thud0", "thud1", "thud2", "crunch", "whoosh"]: Sfx._get_stream(k)
func begin() -> void:
	if hush: Sfx.music(run.biome.music); run.say("Nothing is moving"); return
	for i in int(lerpf(42, 70, ease)): run._spawn()
# --- the horde
func horde(d: float) -> void:
	if hush:
		wait += d; run._interact(d); if taken >= 3 or wait > 75: wake()
		return
	var k := minf(1, run.time / 45.0); run.spawn_acc += d * lerpf(15, 32, k) * lerpf(0.7, 1.0, ease); run.crowd.hpmul = run.hp0 * (1.0 + 0.55 * maxf(0, run.lvl - 7)) * (0.62 + 0.5 * minf(1, run.kills / CLEAR))
	while run.spawn_acc > 1: run.spawn_acc -= 1; if run.crowd.alive < lerpf(85, 165, k) * lerpf(0.66, 1.0, ease) * (1.0 + 0.3 * edge): run._spawn()
	if run.kills >= next_elite: next_elite += maxi(28, 62 - 2 * run.lvl); run._elite()
	if shape == "early" and run.meter > 0.42 and run.boss == null and not run.hero.dead: lord()
func wake() -> void: ## he took something he should not have
	hush = false; run.time = 20.0; run.slow = 0.7; run.say("They heard you"); run.act_node = {}; Sfx.play("roar", 3); Sfx.play("thunder", -4); Sfx.music("m_horde", 0.4); run.fx.add_shake(0.9); Game.buzz(150, 0.9)
	var many := int(lerpf(70, 130, clampf(run.lvl / 12.0, 0, 1)))
	for i in many: var a := i * TAU / many; var r := randf_range(12, 20); run.crowd.spawn(run.biome.fodder[randi() % run.biome.fodder.size()], run.hero.pos.x + cos(a) * r, run.hero.pos.z + sin(a) * r)
func lord() -> void: ## the lord walks into his own horde. The whole fight is carried to his clearing, so nothing seems to have moved but the trees
	var by := Vector3(0, 0, 9) - run.hero.pos; for i in run.crowd.n: run.crowd.px[i] += by.x; run.crowd.pz[i] += by.z
	for f in run.foes: f.pos = (f.pos + by).limit_length(17)
	for o in run.drops: o.p += by
	leaps.clear(); run.phase = Run.P.LOOT; run.ring_bell(); run.say("%s will not wait" % run.boss.d.name)
func boss_fallen() -> bool: ## true when the run goes on without him
	if shape != "early": return false
	down = true; run.phase = Run.P.LOOT; run.arena = false; run.timer = 110.0; Sfx.music(run.biome.music, 3); run.later(2.6, func(): run.say("His forest is yours, for now")); return true
func loot(d: float) -> bool: ## true while something is wrong with the quiet
	if shape != "ambush" or sprung and not trap: return false
	if not sprung and run.timer < spring and not run.dv.inside() and not run.ev.busy() and run.co.wild == null:
		sprung = true; trap = true; run.crowd.flee = false; run.slow = 0.5; run.say("They were only waiting"); Sfx.play("howl", 2); Sfx.music("m_horde", 0.5); Game.buzz(120, 0.9); run.act_node = {}
		for i in int(lerpf(38, 90, clampf(run.lvl / 14.0, 0, 1))): var a := randf() * TAU; var r := randf_range(13, 21); run.crowd.spawn(run.biome.fodder[randi() % run.biome.fodder.size()], run.hero.pos.x + cos(a) * r, run.hero.pos.z + sin(a) * r)
		run._elite()
	if trap and run.foes.is_empty() and living() < 4: trap = false; run.crowd.flee = true; run.say("Now it is yours"); Sfx.play("bell"); Sfx.music(run.biome.music, 3); boon(run.hero.pos + Vector3(2.5, 0, 0))
	return trap
func living() -> int:
	var c := 0; for i in run.crowd.n: if run.crowd.st[i] == 1: c += 1
	return c
# --- the hunters: a few at a time gather themselves, then leap at where you will be
var well := 0.0; var hp_was := -1.0; var low := 1.0; var took := 0.0; var made := 0; var landed := 0; var near_ := 0
func _mend(d: float) -> void: ## blood taken with every blow heals only so fast. Rests, levels and rescues still count in full
	var h := run.hero; var M: float = h.st.max_hp; well = minf(M * 0.06, well + M * 0.012 * d); var up := h.hp - hp_was
	if hp_was >= 0 and up > 0 and up < M * 0.1: var a := minf(up, well); h.hp = hp_was + a; well -= a
	elif hp_was >= 0 and up < 0: took -= up / M
	hp_was = h.hp; low = minf(low, h.hp / M)
func tick(d: float) -> void:
	_mend(d); kick = kick.lerp(Vector3.ZERO, minf(1, d * 14)); var h := run.hero; var c := run.crowd; if h.dead: leaps.clear(); return
	for i in leaps.keys():
		if not leaps.has(i): continue # one leap can end another
		var l: Dictionary = leaps[i]; l.t -= d
		if c.st[i] != 1 or c.poss[i] > 0 or (c.frz[i] > 0 and edge < 0.4): leaps.erase(i); continue
		if l.go:
			if l.t <= 0:
				leaps.erase(i); run.fx.burst(l.to, Color(0.4, 0.33, 0.27), 6, 5)
				landed += 1; if h.pos.distance_to(l.to) < wide: near_ += 1; h.hurt(l.dmg, c.pos(i)); run.fx.burst(h.pos + Vector3.UP, Color(0.6, 0.03, 0.03), 8, 7)
		elif l.t <= 0:
			var v: Vector3 = l.to - c.pos(i); l.go = true; l.t = 0.26; c.stun[i] = 0.5; c.vx[i] = v.x * 7.0; c.vz[i] = v.z * 7.0; c.vy[i] = 5.0; c.py[i] = 0.05; c.atk[i] = 1; c.tilt[i] = 0
		else: c.stun[i] = 0.2; c.fl[i] = 0.75 + 0.25 * sin(l.t * 40); c.tilt[i] = 0.3; c.atk[i] = 0.9
	if run.crowd.flee or hush or run.phase == Run.P.DONE: return
	cd -= d; if cd > 0: return
	var hard := clampf((run.lvl - 1) / 17.0, 0, 1); var heat := clampf(run.meter + 0.06 * (run.lvl - 1), 0, 1); cd = (1.0 - 0.25 * edge) * lerpf(2.6, 1.5, heat) * lerpf(1.15, 0.62, hard) * randf_range(0.8, 1.2); var want := int(lerpf(1, 2, ease)) + int(heat * 3 * lerpf(0.5, 1, ease)) + randi() % 2 + int(run.lvl / 9.0) + int(edge * 2); want = mini(want, 5 - leaps.size()); want -= 1 if edge <= 0 and want > 1 and FRAIL.has(Game.s.cls) else 0;  var buf := PackedInt32Array(); var k := c.near(h.pos.x, h.pos.z, 8.0 + 9.0 * edge, buf); var at := h.pos + h.vel * lerpf(0.4, 0.7, hard); var used: Array = []
	for t in mini(k, 40 + int(60 * edge)):
		var i := buf[randi() % k]; if want <= 0: break
		var p := c.pos(i); var l := p.distance_to(h.pos); var an := atan2(p.x - h.pos.x, p.z - h.pos.z)
		if leaps.has(i) or l < 2.6 or c.py[i] > 0 or c.stun[i] > 0 or c.poss[i] > 0 or c.types[c.ty[i]].beh in [1, 2, 4] or used.any(func(u): return absf(angle_difference(u, an)) < 0.7): continue
		used.append(an); want -= 1; made += 1; var to := at if used.size() == 1 else h.pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (0.6 + wide * 1.1); leaps[i] = {"guts": roundi(edge * 2), "t": lerpf(0.62, 0.45, hard), "go": false, "to": to, "dmg": maxf((11.0 + 2.6 * run.lvl) * run.dm() * lerpf(0.55, 1.0, ease), h.st.max_hp * (lerpf(0.07, 0.2, clampf((run.lvl - 1) / 11.0, 0, 1)) + 0.12 * edge)) * _frail()}; c.yaw[i] = atan2(to.x - p.x, to.z - p.z); run.fx.tele_circle(to, wide - 0.05, 0.86, Color(1, 0.1, 0.05))
	if used.is_empty(): return
	Sfx.play("growl", -5, 0.25); if not said and not Game.s.stats.get("leap_tip", false): said = true; Game.s.stats.leap_tip = true; run.hud.toast("Red ground: something will leap there", Color("ff8a70"))
func broke(i: int, dead := true) -> void:
	if not dead and leaps.has(i) and leaps[i].get("guts", 0) > 0: leaps[i].guts -= 1; return
	leaps.erase(i) # a heavy blow lands before it jumps
# --- weight
func impact(k: int, big: bool) -> void:
	if k <= 0: return
	var y := run.hero.yaw; kick = Vector3(sin(y), 0, cos(y)) * (0.55 if big else 0.2); run.hs = maxf(run.hs, 0.10 + minf(0.05, k * 0.004) if big else 0.032 + minf(0.02, k * 0.002)); run.fx.add_shake(0.62 if big else 0.2)
	if not big: Game.buzz(14, 0.45); return
	Sfx.play("crunch", 3, 0.08); Sfx.play("thud0", 3, 0.05); Game.buzz(45, 1.0)
func sound(o: Dictionary) -> void: if o.get("kb", 3) < 6: Sfx.play("thud%d" % (randi() % 3), 0.0, 0.14, 45)
# --- gear worth stopping for
func gear(p: Vector3) -> void: ## the only gear an elite carries is gear that matters
	var st: Dictionary = Game.s.stats; var dry: int = st.get("dry", 0); if randf() < 0.2 + 0.16 * dry: st.dry = 0; boon(p); return
	st.dry = dry + 1
func boon(p: Vector3) -> void:
	var own: Array = (Game.hero().equip.values() + Game.s.inv + run.loot.items + run.drops.filter(func(o): return o.has("item")).map(func(o): return o.item)).map(func(i): return i.get("boon", "")); var B: Dictionary = Db.t.boons
	var ks: Array = B.keys().filter(func(k): return not k in own and (B[k].slot != "weapon" or B[k].base in Game.cls().weapons)); if ks.is_empty(): run._gear(p, 4, Game.s.cls); return
	var it := Boons.make(ks.pick_random(), run.lvl); run.drops.append({"p": p, "item": it, "t": 0.0, "boon": true}); run.slow = maxf(run.slow, 0.5); Sfx.play("holy", 3); Sfx.play("bell", 0); run.fx.beam(p, 0.9, 14, Color(Db.t.boons[it.boon].col), 1.4); run.fx.flash(p, Color(Db.t.boons[it.boon].col), 5, 14); run.hud.toast(it.name, Color(Db.t.boons[it.boon].col)); Game.buzz(90, 0.7)
func found(it: Dictionary) -> void: ## picked up: wear it here and now, or carry it home
	var b: Dictionary = Db.t.boons[it.boon]; run.loot.items.append(it); Sfx.play("omen", 2)
	run.ask(it.name, b.desc, [["Put it on", "Now", "It works from this moment. What you were wearing goes in the bag"], ["Carry it", "Later", "It will be waiting in your gear at home"]], func(i): if i == 0: wear(it))
func wear(it: Dictionary) -> void:
	run.loot.items.erase(it); Game.give(it); Game.equip(it); var h := run.hero; var o: float = h.st.max_hp; h.st = Game.stats(); h.hp = minf(h.st.max_hp, h.hp + maxf(0, h.st.max_hp - o)); h.craft.arm(); h.combo = 0; h.chain = 0; h.ac.weapon(Game.hero().equip.weapon.base); Boons.dress(h.ac)
	run.slow = 0.4; run.fx.beam(h.pos, 1.3, 12, Color(Db.t.boons[it.boon].col), 0.9); run.hit_area(h.pos, 6, h.power(), {"kb": 12, "launch": 6.0, "proc": true})
func _frail() -> float: return lerpf(FRAIL.get(Game.s.cls, 1.0), 1.0, edge) ## the kindness wears off
