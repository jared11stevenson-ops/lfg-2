class_name Ascent
extends Node2D
## Ascent mode: a 10-minute survival run on top of the creature layer (Vampire Survivors / Brotato shape). Lives under the world node, so it
## draws the XP pickups, venom, webs and pulses in world space; the run's HUD, mutation cards and result card are AscentHud (ui/ascent_hud.gd).
## Waves of real Critters (other species of this world) are told to hunt the player; kills and forage drop XP; level-ups offer Mutations cards.
## Rules and numbers: core/ascent_rules.gd, core/mutations.gd.
signal finished(action: String)
## Hooks for the BLOODLINE direction (a life = a run inside the normal game): the Nemesis reads life_ended's killer, the heir card reads the picks.
signal life_ended(info: Dictionary)          # {cause: "killed"|"old age"|"triumph"|"died", killer: {sp, name, tier, critter_id} or {}, picks: [[t, id]], owned, evolved, score, xp_total, level, t}
signal mutation_picked(id: String, kind: String, stack: int)
signal level_up(level: int, t: float)
signal threat_telegraphed(info: Dictionary)   # storyteller: {sp, name, dir (Vector2), lands_in (s)}
## true: this run is one LIFE of the normal game (old age ends it at LIFE_LEN, no boss clock); false: the stand-alone 10-minute Ascent mode.
var life_mode := false
const LIFE_DMG_EARLY := 0.25
const LIFE_DMG_LATE := 0.65
const LIFE_LEN := 300.0
func run_len() -> float: return LIFE_LEN if life_mode else AscentRules.RUN_LEN
## Storyteller: a telegraphed threat from the species' real predators every 40-90 s (first at ~30 s).
var story_next := 45.0
var tele: Array = []              # pending threats: {p, sp, t (s until it lands), name}
var threats := 0
var xp_total := 0
var calm_t := 0.0
var _old_age := false
var raid_pending := 0
var den: Dictionary = {}                 # safe den from the council (shelter): {p, t}
var food_mult := 1.0
var helpers := 0
var life_mods: Dictionary = {}           # the council's modifiers this life started with (consumed)
var inherited: Dictionary = {}           # mutations this life began with (from the previous life)
var last_life: Dictionary = {}           # the last life_ended info
var lives := 0
var _woke := true
var _promoted_this_life := false
var nemeses_made := 0
var live_t := 0.0
var play: Node
var hud: AscentHud
var arch := ""
var t := 0.0
var xp := 0
var level := 1
var kills := 0
var bosses := 0
var owned: Dictionary = {}
var evolved: Dictionary = {}
var picks: Array = []             # [t, id] in the order taken (the bot reports them)
var levelups: Array = []          # times of each level-up
var foes: Array = []              # {c: Critter, tier}
var allies: Array = []
var orbs: Array = []              # {p, xp, kind: "xp"|"food"}
var spits: Array = []             # {p, v, dmg, ttl}
var strikes: Array = []           # lightning: {p, t}
var rings: Array = []             # visual: {p, r, t, col}
var traits: Dictionary = {}
var rng := RandomNumberGenerator.new()
var spawn_t := 0.0
var forage_t := 0.0
var venom_t := 0.0
var echo_t := 0.0
var silk_t := 0.0
var gust_t := 0.0
var storm_t := 0.0
var thorn_t := 0.0
var auto_attack := true            # Brotato-style: the animal strikes the nearest foe in reach by itself (the AUTO button turns it off)
var pending_cards: Array = []      # offers waiting (several level-ups at once queue)
var cards: Array = []              # the offer on screen
var over := false
var triumph := false
var result: Dictionary = {}
var base_bite := 1.0
var base_hp := 10.0
var _prev_dodge := 0.0
var shock := ""
var max_alive_seen := 0
var dmg_taken := 0.0

func setup(p: Node, arch_id: String) -> Ascent:
	play = p; arch = arch_id
	rng.seed = int(p.sim.seed_) * 977 + 13
	z_index = 60
	_prep_body(p.player)
	return self

## A run body: tougher than an ordinary life so the first minute is about killing, not dying. Used for the founder and for every heir.
func _prep_body(pl: Critter) -> void:
	traits = Mutations.traits_of(pl.ph, pl.genome)
	base_bite = float(pl.ph["bite"]) * 5.0
	if not pl.has_meta("asc_body"):
		pl.set_meta("asc_body", true)
		pl.hp_max = maxf(pl.hp_max, 45.0 if life_mode else 30.0) * (2.0 if life_mode else 1.5)          # (a young heir is small: the floor keeps it a fighter)
	pl.hp = pl.hp_max
	base_hp = pl.hp_max
	pl.age_s = pl.life_s * 0.3

## Life mode: the share of incoming damage the player's animal takes (critter.take_hit reads the meta). A young life is forgiving, an old one is not:
## the target is a median life of 3-5 minutes in the bot (docs/overhaul/proto_ascent.md).
static func life_dmg_mult(t_: float) -> float:
	return lerpf(LIFE_DMG_EARLY, LIFE_DMG_LATE, clampf(t_ / 270.0, 0.0, 1.0))

func _ready() -> void:
	var layer := CanvasLayer.new(); layer.layer = 12
	play.add_child(layer)
	hud = AscentHud.new(); hud.asc = self
	layer.add_child(hud)
	if play.hud != null: play.hud.visible = false          # the sandbox HUD (peoples, seasons, chronicle) is not this mode's: the run draws its own (life mode shows it again for the death card)
	if life_mode:
		play.toasts.add("A life lasts about five minutes. Hunt, eat, mutate: your heir inherits.", "gold", 5.0)
		_apply_life_mods()
	else:
		play.toasts.add("ASCENT: survive 10 minutes. Kill, eat, mutate.", "gold", 4.0)

func player() -> Critter:
	return play.player if is_instance_valid(play.player) else null

func alive_foes() -> int:
	return foes.size()

# ------------------------------------------------------------------ the run
func _process(dt: float) -> void:
	if over: queue_redraw(); return
	var p := player()
	if p == null: return
	var t0 := t
	t += dt
	if life_mode: p.set_meta("dmg_mult", life_dmg_mult(t))
	shock = AscentRules.shock_at(t)
	p.age_s = p.life_s * 0.3                         # the run never ages you out
	p.energy = maxf(p.energy, 0.62)                  # hunger is not this mode's pressure (forage heals instead)
	foes = foes.filter(func(f): return is_instance_valid(f["c"]) and not (f["c"] as Critter).is_queued_for_deletion())
	allies = allies.filter(func(a): return is_instance_valid(a) and not (a as Critter).is_queued_for_deletion())
	max_alive_seen = maxi(max_alive_seen, foes.size())
	for e in AscentRules.events_between(t0, t):
		if not life_mode or str(e["kind"]) == "shock": _event(e)
	_storyteller(dt, p)
	if shock != "" and AscentRules.shock_at(t0) != shock: _shock_start(shock)
	spawn_t -= dt
	if spawn_t <= 0.0:
		spawn_t = AscentRules.spawn_every(t)
		for i in AscentRules.group_size(t):
			if foes.size() < (mini(AscentRules.max_alive(t), 5 + int(t / 25.0)) if life_mode else AscentRules.max_alive(t)): _spawn_foe("fodder")
	_steer_foes(dt, p)
	calm_t -= dt
	if calm_t <= 0.0:
		calm_t = 0.4
		for c in (play.critters as Array):
			var o: Critter = c
			if is_instance_valid(o) and not o.has_meta("asc_tier") and not o.has_meta("asc_ally") and (o.target == p or o.aggro_to == p):
				o.target = null; o.aggro_to = null; o.state = "wander"
	live_t += dt
	if live_t >= 6.0: live_t = 0.0; gain_xp(1)          # surviving is XP too
	_steer_allies(p)
	_forage(dt, p)
	_pickups(dt, p)
	_mutation_effects(dt, p)
	_spits(dt)
	_storm(dt, p)
	if auto_attack: _auto_strike(p)
	for r in rings: r["t"] = float(r["t"]) - dt
	rings = rings.filter(func(r): return float(r["t"]) > 0.0)
	if t >= run_len():
		if life_mode: _old_age = true; p.die(null)          # old age: the normal death card and heir follow (play._player_died)
		else: _finish(true, null, "triumph")
	if raid_pending > 0 and t >= 15.0:
		for i in raid_pending: _spawn_foe("elite", true)
		play.banners.add("Raiders come for the heir!", "danger", 3.0)
		raid_pending = 0
	if not den.is_empty():
		den["t"] = float(den["t"]) - dt
		var dp: Vector2 = den["p"]
		if p.position.distance_to(dp) < 150.0: p.hp = minf(p.hp + p.hp_max * 0.02 * dt, p.hp_max)
		var keep_out: Array = foes.map(func(f): return f["c"])
		if play.nemesis != null: keep_out.append_array(play.nemesis.bodies.values())
		for fc in keep_out:
			if not is_instance_valid(fc): continue
			var dd: Vector2 = (fc as Critter).position - dp
			if dd.length() < 150.0: (fc as Critter).position = dp + dd.normalized() * 150.0
		if float(den["t"]) <= 0.0: den = {}
	queue_redraw()

func _event(e: Dictionary) -> void:
	match str(e["kind"]):
		"swarm":
			for i in int(e["n"]): _spawn_foe("fodder", true)
			play.banners.add("A swarm closes in!", "danger", 3.0)
		"elite":
			for i in int(e["n"]): _spawn_foe("elite", true)
			play.banners.add("Elite hunter%s!" % ("s" if int(e["n"]) > 1 else ""), "danger", 3.0)
		"boss":
			_spawn_foe("boss", true)
			play.banners.add("THE APEX PREDATOR HUNTS YOU", "danger", 4.0)
			if play.sfx: play._stinger("danger", 1.0)

func _shock_start(id: String) -> void:
	var d: Dictionary = AscentRules.SHOCKS[id]
	play.banners.add(str(d["name"]), "event", 4.0)
	play.toasts.add(str(d["text"]), "info", 4.0)

## A hostile animal of another species, from just off screen. Bosses are the world's biggest land hunter, elites a heavier one.
func _spawn_foe(tier: String, ring := false) -> void:
	var p := player()
	if p == null: return
	var sp := _pick_species(tier, p)
	if sp < 0: return
	var g: PackedFloat32Array = _genome_of(sp)
	if g.is_empty(): return
	var pos := Vector2.ZERO
	for tries in 8:
		var a := rng.randf() * TAU
		pos = p.position + Vector2.RIGHT.rotated(a) * rng.randf_range(560.0, 720.0) / maxf(play.cam.zoom.x, 0.5)
		var lim: float = play.world.world_px() - 40.0
		pos = pos.clamp(Vector2(40, 40), Vector2(lim, lim))
		if not play.world.is_water(pos): break
	var c: Critter = play._make_critter(g, int(play.sim.species[sp]["bp"]), sp, pos, 0.35)
	c.position = pos
	c.set_meta("asc_tier", tier)
	var hp := base_bite * AscentRules.foe_hp(t) * AscentRules.tier_hp(tier)
	c.hp_max = hp; c.hp = hp
	var bite_dmg := base_hp * AscentRules.foe_bite(t) * AscentRules.tier_bite(tier)
	c.ph = c.ph.duplicate()
	c.ph["bite"] = bite_dmg / 5.0
	c.ph["speed"] = float(p.ph["speed"]) * {"fodder": rng.randf_range(0.55, 0.8), "elite": 0.85, "boss": 0.72}[tier]
	c.ph["toxin"] = minf(float(c.ph["toxin"]), 0.4)          # no stun-lock from poisonous fodder
	if tier == "elite": c.scale = Vector2.ONE * 1.35; c.modulate = Color(1.15, 0.85, 0.8)
	if tier == "boss": c.scale = Vector2.ONE * 1.9; c.modulate = Color(1.2, 0.75, 0.7)
	foes.append({"c": c, "tier": tier})
	if ring: rings.append({"p": pos, "r": 60.0, "t": 0.8, "col": Color(1, 0.3, 0.2, 0.8)})

func _genome_of(sp: int) -> PackedFloat32Array:
	for r in play.sim.pops.size():
		for d in play.sim.pops[r]:
			if int(d["sp"]) == sp and float(d["n"]) > 0.0: return (d["g"] as PackedFloat32Array).duplicate()
	return PackedFloat32Array()

var _sp_cache: Dictionary = {}
func _pick_species(tier: String, p: Critter) -> int:
	if not _sp_cache.has(tier):
		var cands: Array = []
		for i in play.sim.species.size():
			var s: Dictionary = play.sim.species[i]
			if i == p.sp or Genome.aquatic_bp(int(s["bp"])): continue
			var g := _genome_of(i)
			if g.is_empty(): continue
			var ph := Phenotype.build(g, int(s["bp"]))
			if float(ph["speed"]) < 20.0: continue          # snails and worms cannot chase
			cands.append([i, float(ph["mass"]), float(ph["carniv"])])
		if tier == "boss" or tier == "elite":
			cands.sort_custom(func(a, b): return a[1] * (0.5 + a[2]) > b[1] * (0.5 + b[2]))
			cands = cands.slice(0, 2 if tier == "boss" else 5)
		_sp_cache[tier] = cands.map(func(c): return c[0])
	var list: Array = _sp_cache[tier]
	if list.is_empty(): return -1
	return int(list[rng.randi() % list.size()])

func _steer_foes(dt: float, p: Critter) -> void:
	var sh: Dictionary = AscentRules.SHOCKS.get(shock, {})
	for f in foes:
		var c: Critter = f["c"]
		c.state = "hunt"; c.target = p; c.think_t = 0.5; c.aggro_to = p
		c.energy = 0.6
		c.age_s = c.life_s * 0.3
		if not sh.is_empty() and float(sh["foe_speed"]) != 1.0: c.vel *= lerpf(1.0, float(sh["foe_speed"]), clampf(dt * 4.0, 0.0, 1.0))
		# a foe left far behind is recycled ahead of the player (keeps the pressure on without more animals)
		if c.position.distance_to(p.position) > 1500.0:
			c.position = p.position + (p.position - c.position).normalized() * 650.0

func _steer_allies(p: Critter) -> void:
	var want := int(owned.get("pack", 0)) + (1 if evolved.has("chorus") else 0) + helpers
	if allies.size() < want and foes.size() > 0:
		var a: Critter = play._make_critter(p.genome.duplicate(), p.bp, p.sp, p.position, 0.35)
		a.hp_max = base_hp * 0.6; a.hp = a.hp_max; a.ph = a.ph.duplicate(); a.ph["bite"] = float(p.ph["bite"]) * 0.8
		a.modulate = Color(1.0, 0.95, 0.7)
		a.set_meta("asc_ally", true)
		allies.append(a)
		rings.append({"p": a.position, "r": 50.0, "t": 0.6, "col": Color(1, 0.8, 0.3, 0.8)})
	for a in allies:
		var best: Critter = null; var bd := 600.0
		for f in foes:
			var d: float = (f["c"] as Critter).position.distance_to(a.position)
			if d < bd: bd = d; best = f["c"]
		a.age_s = a.life_s * 0.3; a.energy = 0.7
		if best != null: a.state = "hunt"; a.target = best; a.think_t = 0.5
		elif a.position.distance_to(p.position) > 140.0: a.state = "wander"; a.wander_to = p.position; a.think_t = 0.5

func _forage(dt: float, p: Critter) -> void:
	var mult: float = (float(AscentRules.SHOCKS[shock]["forage"]) if shock != "" else 1.0) * food_mult
	forage_t -= dt * mult
	if forage_t <= 0.0:
		forage_t = 2.5
		var food := orbs.filter(func(o): return str(o["kind"]) == "food").size()
		if food < 14:
			var pos: Vector2 = play.world.random_land_near(p.position, 380.0, rng)
			orbs.append({"p": pos, "xp": 1, "kind": "food"})

func _pickups(dt: float, p: Critter) -> void:
	var reach := (90.0 + p.radius()) * (1.0 + 0.45 * int(owned.get("nose", 0)))
	var keep: Array = []
	for o in orbs:
		var d: Vector2 = p.position - (o["p"] as Vector2)
		if d.length() < reach:
			o["p"] = (o["p"] as Vector2) + d.normalized() * minf(d.length(), dt * 520.0)
		if d.length() < p.radius() + 14.0:
			gain_xp(int(o["xp"]))
			if str(o["kind"]) == "food":
				p.hp = minf(p.hp + p.hp_max * 0.04, p.hp_max)
				play.world.fx_text(p.position, "+food", Color(0.6, 1.0, 0.5))
			continue
		keep.append(o)
	orbs = keep

func gain_xp(n: int) -> void:
	var mult := 1.0 + 0.1 * int(owned.get("nose", 0))
	xp += int(ceil(float(n) * mult)); xp_total += int(ceil(float(n) * mult))
	while xp >= Mutations.xp_to_next(level):
		xp -= Mutations.xp_to_next(level)
		level += 1
		levelups.append(t); level_up.emit(level, t)
		pending_cards.append(true)
	if not pending_cards.is_empty() and cards.is_empty(): _open_cards()

func _open_cards() -> void:
	pending_cards.pop_front()
	cards = Mutations.offer(traits, owned, evolved, rng, 3)
	if cards.is_empty(): return
	get_tree().paused = true
	Touch.reset()
	if play.sfx: play._stinger("offer", 0.8)
	if hud: hud.open_cards()

## The player chose card i (the HUD calls this on a tap).
func choose(i: int) -> void:
	if i < 0 or i >= cards.size(): return
	var c: Dictionary = cards[i]
	cards = []
	Mutations.take(c, owned, evolved)
	mutation_picked.emit(str(c["id"]), str(c["kind"]), int(c["stack"]))
	picks.append([snappedf(t, 0.1), str(c["id"])])
	_apply_now(str(c["id"]), str(c["kind"]) == "evo")
	get_tree().paused = false
	Touch.reset()
	var p := player()
	if p != null:
		rings.append({"p": p.position, "r": 120.0, "t": 0.7, "col": Mutations.CATALOG.get(c["id"], {"col": Color(1, 0.85, 0.3)})["col"]})
		play.world.fx_burst(p.position, Color(1, 0.9, 0.5), 16, 160.0)
	play.toasts.add(("EVOLVED: " if str(c["kind"]) == "evo" else "") + str(c["name"]), "gold", 2.5)
	if not pending_cards.is_empty(): _open_cards()

## One-off changes a card makes to the body itself (the creature art reads the same phenotype, so some show: quills, toxin colours, wings, glow).
func _apply_now(id: String, evo: bool) -> void:
	var p := player()
	if p == null: return
	if evo:
		match id:
			"fortress": p.ph["armor"] = minf(float(p.ph["armor"]) + 0.1, 0.85)
			"blur": p.ph["speed"] = float(p.ph["speed"]) * 1.1
			"jaws": p.ph["bite"] = float(p.ph["bite"]) * 1.35
		p.art.queue_redraw()
		return
	match id:
		"fangs": p.ph["bite"] = float(p.ph["bite"]) * 1.22
		"hide": p.ph["armor"] = minf(float(p.ph["armor"]) + 0.1, 0.8); p.hp_max *= 1.1; p.hp = minf(p.hp * 1.1, p.hp_max)
		"sprint": p.ph["speed"] = float(p.ph["speed"]) * 1.12
		"heart": p.hp_max *= 1.22; p.hp = p.hp_max
		"venom": p.ph["toxin"] = minf(float(p.ph["toxin"]) + 0.25, 1.0)
		"thorns": p.ph["quills"] = minf(float(p.ph["quills"]) + 0.3, 1.0)
		"wings": p.ph["speed"] = float(p.ph["speed"]) * 1.08; p.ph["wing"] = minf(float(p.ph["wing"]) + 0.2, 1.0)
		"echo": p.ph["glow"] = minf(float(p.ph["glow"]) + 0.2, 1.0)
	p.art.queue_redraw()

func on_died(c: Critter, killer) -> void:
	var tier := str(c.get_meta("asc_tier", ""))
	if tier == "" and not (killer is Critter and (killer as Critter).is_player): return
	var by_player: bool = killer is Critter and ((killer as Critter).is_player or (killer as Critter).has_meta("asc_ally"))
	if not by_player: return
	kills += 1
	if tier == "": tier = "fodder"
	if tier == "boss":
		bosses += 1
		play.banners.add("APEX FELLED", "gold", 3.5)
	var n := AscentRules.tier_xp(tier)
	for i in mini(n, 6):
		var off := Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(0.0, 22.0 + 4.0 * n)
		orbs.append({"p": c.position + off, "xp": maxi(1, n / mini(n, 6)), "kind": "xp"})
	var p := player()
	if p != null and evolved.has("jaws"): p.hp = minf(p.hp + p.hp_max * 0.04, p.hp_max)

## play._player_died calls this first. Stand-alone run: the result card, returns true (play stops there). Life mode: the nemesis is told, life_ended
## is emitted and false is returned so the normal death card / heir follow.
func on_player_died(killer) -> bool:
	if over: return not life_mode
	if not life_mode:
		_finish(false, killer); return true
	var cause := "old age" if _old_age else ("killed" if killer is Critter else "died")
	_ensure_heirs()
	if play.nemesis != null and killer is Critter: play.nemesis.on_player_death("killed", killer, {"gen": play.generation})
	_finish(false, killer, cause)
	return false

## A life is short (5 min): too short to court a mate. When the line has no young, two kin young (the parent's genome, lightly varied) wait nearby, so
## the death card always offers an heir and the inheritance / nemesis feud carry on. (Mating, when it happens, still makes real heirs.)
func _ensure_heirs() -> void:
	var p := player()
	if p == null: return
	for c in play.critters:
		if is_instance_valid(c) and c != p and c.bloodline == play.bloodline_id and not c.is_queued_for_deletion(): return
	for i in 2:
		var g: PackedFloat32Array = p.genome.duplicate()
		for k in g.size(): g[k] = clampf(g[k] + rng.randfn(0.0, 0.03), 0.0, 1.0)
		var at: Vector2 = p.position + Vector2.RIGHT.rotated(rng.randf() * TAU) * 320.0
		var h: Critter = play._make_critter(g, p.bp, p.sp, at, 0.1)
		h.bloodline = play.bloodline_id

## After play built the death card: each heir row says which mutations it inherits.
func decorate_death_card() -> void:
	if play.death_card.is_empty(): return
	var inh := inherit_from(owned)
	var names: Array = inh.keys().map(func(k): return Mutations.name_of(k))
	play.death_card["inherit"] = names
	if names.is_empty(): return
	for r in (play.death_card.get("heirs", []) as Array): r["note"] = "%s · inherits %s" % [r["note"], ", ".join(names)]

## Which mutations an heir inherits: the two most-stacked, at half their stacks (rounded up). Pure.
static func inherit_from(o: Dictionary) -> Dictionary:
	var ids: Array = o.keys()
	ids.sort_custom(func(a, b): return int(o[a]) > int(o[b]) or (int(o[a]) == int(o[b]) and str(a) < str(b)))
	var out := {}
	for id in ids.slice(0, 2): out[id] = int(ceil(float(o[id]) / 2.0))
	return out

## play._become calls this when the heir (or a new line's founder) takes over. The between-lives screen (ui/between_lives.gd, another work package) runs first
## if it exists; the heir wakes when it calls back, or after 60 s at the latest.
func begin_life(c: Critter) -> void:
	if not life_mode: return
	_woke = false
	var info := last_life.duplicate()
	info["gen"] = maxi(int(play.generation) - 1, 1)          # the generation that just ended (the heir is play.generation)
	info["heir_gen"] = play.generation
	info["heir_picks"] = inherit_from(owned).keys()
	info["killer_name"] = str((last_life.get("killer", {}) as Dictionary).get("name", ""))
	var path := "res://ui/between_lives.gd"
	if ResourceLoader.exists(path) and is_inside_tree():          # (a scene that is not in a live tree, e.g. a unit test, wakes the heir at once)
		var cls = load(path)
		if cls != null and cls.has_method("begin"):
			var bl = cls.call("begin", play, info, func(): _wake(c))
			_bl_fallback(bl, c, 60.0)
			return
	_wake(c)

## The between-lives sequence must never soft-lock a life: after `secs` the heir wakes anyway. A council card the player is still reading gets
## up to two more 30 s grace periods; anything else still running is closed (its pause and hidden layers are restored by abort()).
func _bl_fallback(bl, c: Critter, secs: float, grace: int = 2) -> void:
	if not is_inside_tree(): return
	get_tree().create_timer(secs, true).timeout.connect(func():
		if _woke: return
		if is_instance_valid(bl) and not bool(bl.get("finished")):
			if str(bl.get("stage")) == "card" and grace > 0: _bl_fallback(bl, c, 30.0, grace - 1); return
			var lay = bl.get_parent()
			if bl.has_method("abort"): bl.abort()
			if is_instance_valid(lay) and lay is CanvasLayer: lay.queue_free()
		_wake(c))

func _wake(c: Critter) -> void:
	if _woke: return
	_woke = true
	if not is_instance_valid(c): return
	var inh := inherit_from(owned)
	for f in foes: if is_instance_valid(f["c"]): (f["c"] as Critter).queue_free()
	for a in allies: if is_instance_valid(a): (a as Critter).queue_free()
	foes = []; allies = []; orbs = []; spits = []; strikes = []; tele = []; rings = []
	t = 0.0; xp = 0; level = 1; kills = 0; picks = []; levelups = []; evolved = {}; owned = {}
	_promoted_this_life = false
	story_next = 45.0; spawn_t = 2.0; over = false; _old_age = false; _sp_cache.erase("pred")
	_prep_body(c)
	inherited = inh
	for id in inh:
		for k in int(inh[id]):
			owned[id] = int(owned.get(id, 0)) + 1
			_apply_now(id, false)
	if not inh.is_empty(): play.toasts.add("Inherited: " + ", ".join(inh.keys().map(func(k): return Mutations.name_of(k))), "gold", 4.0)
	_apply_life_mods()

## The council's next-life effects (sim/council.gd life_modifiers), read and consumed when a life begins: food (forage rate), raiders (elites at 15 s),
## heir_vigor (health), helpers (kin allies), shelter (a safe den at the start: heals, foes kept out, 90 s).
func _apply_life_mods() -> void:
	life_mods = Council.consume_life_modifiers(play.sim) if play.sim != null else {}
	food_mult = clampf(1.0 + float(life_mods.get("food", 0.0)), 0.2, 3.0)
	raid_pending = int(life_mods.get("raiders", 0))
	helpers = int(life_mods.get("helpers", 0))
	var p := player()
	if p != null:
		var v := float(life_mods.get("heir_vigor", 0.0))
		if v != 0.0: p.hp_max *= clampf(1.0 + v, 0.5, 2.0); p.hp = p.hp_max
		den = {"p": p.position, "t": 90.0 if int(life_mods.get("shelter", 0)) > 0 else (45.0 if lives > 0 else 0.0)} if int(life_mods.get("shelter", 0)) > 0 or lives > 0 else {}          # every heir wakes in a 30 s den (no spawn-kill by a waiting nemesis); a council shelter makes it 90 s
	if not life_mods.is_empty():
		var bits: Array = []
		for k in life_mods: bits.append("%s %s" % [k.replace("_", " "), str(life_mods[k])])
		play.toasts.add("This life: " + ", ".join(bits), "info", 5.0)

func _finish(won: bool, killer = null, cause := "") -> void:
	over = true; triumph = won
	var sc := AscentRules.score(t, kills, level, evolved.size(), bosses, won)
	var mk := AscentRules.marks_for(sc)
	Profile.add_marks(mk)
	var best_key := "best_" + arch
	var best := int(Profile.get_val("ascent", best_key, 0))
	if sc > best: Profile.set_val("ascent", best_key, sc)
	Profile.add_life("ascent_runs", 1.0)
	Profile.flush()
	var killer_name := (killer as Critter).sp_name if killer is Critter else ""
	result = {"triumph": won, "t": t, "kills": kills, "level": level, "score": sc, "marks": mk, "best": maxi(best, sc), "new_best": sc > best,
		"muts": owned.duplicate(), "evos": evolved.keys(), "bosses": bosses, "killer": killer_name,
		"species": str(play.sim.species[play.player_sp]["name"]) if play.player_sp >= 0 else arch}
	if won and play.sfx: play._stinger("orbit", 1.0)
	var kinfo := {}
	if killer is Critter and is_instance_valid(killer):
		var kc: Critter = killer
		kinfo = {"sp": kc.sp, "name": kc.sp_name, "tier": str(kc.get_meta("asc_tier", "wild")), "critter_id": kc.id}
	result["cause"] = cause if cause != "" else ("killed" if not kinfo.is_empty() else "died")
	last_life = {"cause": result["cause"], "killer": kinfo, "picks": picks.duplicate(), "owned": owned.duplicate(), "evolved": evolved.keys(), "score": sc, "xp_total": xp_total, "level": level, "t": t, "kills": kills}
	lives += 1
	life_ended.emit(last_life)
	if life_mode: return
	get_tree().paused = true
	Touch.reset()
	if hud: hud.open_result()

func again() -> void: finished.emit("again")
func to_title() -> void: finished.emit("title")

# ------------------------------------------------------------------ mutations that act over time
func _mutation_effects(dt: float, p: Critter) -> void:
	var sh_regen: float = float(AscentRules.SHOCKS[shock]["regen"]) if shock != "" else 1.0
	var rg := int(owned.get("regen", 0))
	if rg > 0: p.hp = minf(p.hp + p.hp_max * 0.01 * rg * (2.0 if evolved.has("fortress") else 1.0) * sh_regen * dt, p.hp_max)
	var fr := int(owned.get("frenzy", 0))
	if fr > 0: p.cooldown = maxf(p.cooldown - dt * 0.22 * fr / (1.0 - minf(0.2 * fr, 0.8)) * 0.5, 0.0)
	if evolved.has("blur") and p.windup > 0.0: p.stamina = minf(p.stamina + 0.12, 1.0)
	var ln := int(owned.get("lungs", 0))
	if ln > 0: p.stamina = minf(p.stamina + dt * 0.25 * 0.35 * ln, 1.0)
	# thorns: anything pressing against you is pricked twice a second
	var th := int(owned.get("thorns", 0))
	if th > 0:
		thorn_t -= dt
		if thorn_t <= 0.0:
			thorn_t = 0.5
			var dmg := base_bite * 0.18 * th * (2.0 if evolved.has("bramble") else 1.0)
			for f in foes:
				var c: Critter = f["c"]
				if c.position.distance_to(p.position) < p.radius() + c.radius() + 26.0:
					c.take_hit(dmg, p, (c.position - p.position).normalized() * 60.0)
					if evolved.has("bramble"): c.stun = maxf(c.stun, 0.5)
	# venom spit at the nearest foe
	var vn := int(owned.get("venom", 0))
	if vn > 0:
		venom_t -= dt
		if venom_t <= 0.0:
			var tgt := _nearest_foe(p.position, 520.0)
			if tgt != null:
				venom_t = maxf(1.6 - 0.2 * vn, 0.6)
				for k in (1 if vn < 3 else 2):
					var dir := (tgt.position - p.position).normalized().rotated((k - 0.5) * 0.25 if vn >= 3 else 0.0)
					spits.append({"p": p.position, "v": dir * 520.0, "dmg": base_bite * (0.55 + 0.2 * vn), "ttl": 1.2})
	# echo pulse: a ring that stuns and hurts
	var ec := int(owned.get("echo", 0))
	if ec > 0:
		echo_t -= dt
		if echo_t <= 0.0:
			echo_t = maxf(4.0 - 0.4 * ec, 2.0) * (0.75 if evolved.has("night") else 1.0)
			var rad := (150.0 + 25.0 * ec) * (1.6 if evolved.has("night") else 1.0)
			for f in foes:
				var c: Critter = f["c"]
				if c.position.distance_to(p.position) < rad:
					c.take_hit(base_bite * (0.35 + 0.15 * ec), p, (c.position - p.position).normalized() * 120.0); c.stun = maxf(c.stun, 0.7)
			if evolved.has("chorus"):
				for a in allies: a.hp = minf(a.hp + a.hp_max * 0.2, a.hp_max)
			rings.append({"p": p.position, "r": rad, "t": 0.45, "col": Color(0.75, 0.6, 1.0, 0.8)})
	# silk: webs slow everything near you
	var sk := int(owned.get("silk", 0))
	if sk > 0:
		silk_t -= dt
		if silk_t <= 0.0:
			silk_t = 3.0
			var rad2 := 130.0 + 20.0 * sk
			for f in foes:
				var c: Critter = f["c"]
				if c.position.distance_to(p.position) < rad2:
					c.stun = maxf(c.stun, 0.6 + 0.25 * sk)
					if evolved.has("widow"): c.take_hit(base_bite * 0.4, p, Vector2.ZERO)
			rings.append({"p": p.position, "r": rad2, "t": 0.6, "col": Color(0.95, 0.97, 1.0, 0.7)})
	# wing gust: throw the closest foes back
	var wg := int(owned.get("wings", 0))
	if wg > 0:
		gust_t -= dt
		if gust_t <= 0.0:
			gust_t = maxf(5.0 - 0.6 * wg, 2.5)
			for f in foes:
				var c: Critter = f["c"]
				var d := c.position - p.position
				if d.length() < 170.0: c.vel += d.normalized() * 700.0; c.stun = maxf(c.stun, 0.3)
			rings.append({"p": p.position, "r": 170.0, "t": 0.35, "col": Color(0.7, 0.9, 1.0, 0.7)})
	# burrow burst on every dodge
	var bw := int(owned.get("burrow", 0))
	if bw > 0 and p.dodge_t > 0.2 and _prev_dodge <= 0.0:
		var dmg2 := base_bite * (0.8 + 0.4 * bw) * (3.0 if evolved.has("ambush") else 1.0)
		for f in foes:
			var c: Critter = f["c"]
			if c.position.distance_to(p.position) < 120.0: c.take_hit(dmg2, p, (c.position - p.position).normalized() * 200.0)
		rings.append({"p": p.position, "r": 120.0, "t": 0.4, "col": Color(0.7, 0.55, 0.3, 0.9)})
		play.world.shake(4.0)
	_prev_dodge = p.dodge_t

func _nearest_foe(at: Vector2, max_d: float) -> Critter:
	var best: Critter = null; var bd := max_d
	for f in foes:
		var c: Critter = f["c"]
		var d := c.position.distance_to(at)
		if d < bd and c.targetable(): bd = d; best = c
	return best

func _spits(dt: float) -> void:
	var keep: Array = []
	for s in spits:
		s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * dt
		s["ttl"] = float(s["ttl"]) - dt
		var hit := false
		for f in foes:
			var c: Critter = f["c"]
			if c.position.distance_to(s["p"]) < c.radius() + 12.0:
				c.take_hit(float(s["dmg"]), player(), (s["v"] as Vector2).normalized() * 80.0); c.stun = maxf(c.stun, 0.4)
				hit = true; break
		if not hit and float(s["ttl"]) > 0.0: keep.append(s)
	spits = keep

func _storm(dt: float, p: Critter) -> void:
	for s in strikes: s["t"] = float(s["t"]) - dt
	for s in strikes.filter(func(x): return float(x["t"]) <= 0.0):
		var at: Vector2 = s["p"]
		for c in (play.critters as Array):
			if is_instance_valid(c) and (c as Critter).position.distance_to(at) < 70.0:
				(c as Critter).take_hit(base_bite * 2.0 if not (c as Critter).is_player else base_hp * 0.12, null, Vector2.ZERO)
		rings.append({"p": at, "r": 80.0, "t": 0.3, "col": Color(0.85, 0.9, 1.0, 1.0)})
		play.world.shake(6.0)
	strikes = strikes.filter(func(x): return float(x["t"]) > 0.0)
	if shock != "storm": return
	storm_t -= dt
	if storm_t <= 0.0:
		storm_t = 1.6
		strikes.append({"p": p.position + Vector2(rng.randf_range(-260, 260), rng.randf_range(-180, 180)), "t": 1.1})

## Auto-attack: face the nearest foe in reach and strike (the STRIKE button still works and aims the same way).
func _auto_strike(p: Critter) -> void:
	var reach: float = float(p.ph["L"]) * 0.62 * p.body_scale() + 26.0
	var tgt := _nearest_foe(p.position, reach + 60.0)
	if tgt == null: return
	if p.position.distance_to(tgt.position) > reach + tgt.radius(): return
	var a := (tgt.position - p.position).angle()
	p.aim = a; p.use_aim = true
	if p.windup > 0.0: p.heading = a
	elif p.start_attack():
		p.heading = a
		if play.sfx: play.sfx.play("swing", 0.4)

# ------------------------------------------------------------------ drawing (world space)
func _draw() -> void:
	for o in orbs:
		var food := str(o["kind"]) == "food"
		var pp: Vector2 = o["p"]
		if food:
			draw_circle(pp, 9.0, Color(0.35, 0.75, 0.25, 0.95)); draw_circle(pp + Vector2(-3, -3), 3.5, Color(0.8, 1.0, 0.6))
		else:
			var r := 6.0 + 2.0 * minf(float(o["xp"]), 6.0)
			draw_circle(pp, r + 3.0, Color(0.4, 0.85, 1.0, 0.35)); draw_circle(pp, r, Color(0.55, 0.95, 1.0, 0.95))
	for s in spits:
		draw_circle(s["p"], 7.0, Color(0.55, 1.0, 0.25, 0.95))
		draw_line(s["p"], (s["p"] as Vector2) - (s["v"] as Vector2) * 0.04, Color(0.55, 1.0, 0.25, 0.6), 4.0)
	for s in strikes:
		var k := 1.0 - float(s["t"]) / 1.1
		draw_arc(s["p"], 70.0, 0, TAU, 32, Color(1.0, 1.0, 0.6, 0.3 + 0.6 * k), 3.0)
		draw_circle(s["p"], 70.0 * k, Color(1.0, 1.0, 0.7, 0.15))
	var pp0 := player()
	for th in tele:
		var k2 := 1.0 - float(th["t"]) / 2.5
		draw_circle(th["p"], 40.0 + 30.0 * k2, Color(0, 0, 0, 0.25 + 0.3 * k2))
		draw_arc(th["p"], 70.0, 0, TAU, 32, Color(1, 0.25, 0.2, 0.5 + 0.5 * k2), 4.0)
		if pp0 != null:
			var dd: Vector2 = ((th["p"] as Vector2) - pp0.position).normalized()
			var a0 := pp0.position + dd * (pp0.radius() + 40.0)
			var tip := a0 + dd * 60.0
			draw_line(a0, tip, Color(1, 0.3, 0.2, 0.9), 6.0)
			draw_colored_polygon(PackedVector2Array([tip + dd * 18.0, tip + dd.orthogonal() * 12.0, tip - dd.orthogonal() * 12.0]), Color(1, 0.3, 0.2, 0.95))
	for r in rings:
		var col: Color = r["col"]
		col.a *= clampf(float(r["t"]) / 0.4, 0.0, 1.0)
		draw_arc(r["p"], float(r["r"]) * (1.15 - 0.15 * clampf(float(r["t"]) / 0.4, 0.0, 1.0)), 0, TAU, 48, col, 4.0)
	# foes' tier marks and the player's mutation halo
	for f in foes:
		if not is_instance_valid(f["c"]): continue
		var c: Critter = f["c"]
		if str(f["tier"]) != "fodder":
			var rr := c.radius() * c.scale.x + 10.0
			draw_arc(c.position, rr, 0, TAU, 32, Color(1.0, 0.3, 0.2, 0.7) if str(f["tier"]) == "boss" else Color(1.0, 0.7, 0.2, 0.6), 3.0)
			var w := 70.0 if str(f["tier"]) == "elite" else 140.0
			var bar := Rect2(c.position + Vector2(-w * 0.5, -rr - 16.0), Vector2(w, 7))
			draw_rect(bar, Color(0, 0, 0, 0.6)); draw_rect(Rect2(bar.position, Vector2(w * clampf(c.hp / c.hp_max, 0.0, 1.0), 7)), Color(1, 0.3, 0.2))
	var p := player()
	if p != null:          # find yourself at a glance: a pulsing gold ring on the ground
		var pr := p.radius() + 8.0 + 3.0 * sin(t * 5.0)
		draw_arc(p.position, pr, 0, TAU, 40, Color(1.0, 0.9, 0.35, 0.85), 3.0)
		draw_arc(p.position, pr + 5.0, 0, TAU, 40, Color(0, 0, 0, 0.35), 2.0)
	if not den.is_empty():
		draw_arc(den["p"], 150.0, 0, TAU, 48, Color(0.5, 1.0, 0.6, 0.5), 3.0)
	if p != null and not owned.is_empty():
		var k := 0
		for id in owned:
			var col2: Color = Mutations.CATALOG[id]["col"]; col2.a = 0.55
			draw_arc(p.position, p.radius() + 14.0 + 4.0 * k, -PI * 0.5, -PI * 0.5 + TAU * float(owned[id]) / Mutations.MAX_STACK, 24, col2, 2.5)
			k += 1

# ------------------------------------------------------------------ storyteller: telegraphed threats from real predators
## The species' real predators in this world: land carnivores at least 70% of your mass. Falls back to the elite pool.
func _predators(p: Critter) -> Array:
	if _sp_cache.has("pred"): return _sp_cache["pred"]
	var out: Array = []
	for i in play.sim.species.size():
		var s: Dictionary = play.sim.species[i]
		if i == p.sp or Genome.aquatic_bp(int(s["bp"])): continue
		var g := _genome_of(i)
		if g.is_empty(): continue
		var ph := Phenotype.build(g, int(s["bp"]))
		if float(ph["carniv"]) > 0.55 and float(ph["mass"]) >= float(p.ph["mass"]) * 0.7 and float(ph["speed"]) >= 20.0: out.append(i)
	if out.is_empty():
		_pick_species("elite", p); out = _sp_cache["elite"]
	_sp_cache["pred"] = out
	return out

func _storyteller(dt: float, p: Critter) -> void:
	if t >= story_next:
		story_next = t + rng.randf_range(40.0, 90.0)
		var preds := _predators(p)
		if not preds.is_empty():
			var sp: int = preds[rng.randi() % preds.size()]
			var dir := Vector2.RIGHT.rotated(rng.randf() * TAU)
			var at: Vector2 = p.position + dir * 520.0
			var lim: float = play.world.world_px() - 40.0
			at = at.clamp(Vector2(40, 40), Vector2(lim, lim))
			var nm := str(play.sim.species[sp]["name"])
			tele.append({"p": at, "sp": sp, "t": 2.5, "name": nm})
			threats += 1
			play.banners.add("A %s is stalking you!" % nm, "danger", 3.0)
			if play.sfx: play._stinger("danger", 0.9)
			Touch.buzz(40)
			threat_telegraphed.emit({"sp": sp, "name": nm, "dir": dir, "lands_in": 2.5})
	for th in tele:
		th["t"] = float(th["t"]) - dt
		if float(th["t"]) <= 0.0:
			var c := _spawn_foe_sp("elite", int(th["sp"]), th["p"])
			if c != null:
				c.set_meta("asc_story", true); c.set_meta("asc_until", t + 22.0)          # a stalker gives up after ~20 s if it has not got you
				var d: Vector2 = (p.position - c.position).normalized()
				c.heading = d.angle(); c.vel = d * float(p.ph["speed"]) * 2.2          # the pounce: a straight rush you can sidestep or DODGE through
	tele = tele.filter(func(x): return float(x["t"]) > 0.0)
	for f in foes.filter(func(f): return (f["c"] as Critter).has_meta("asc_until") and t > float((f["c"] as Critter).get_meta("asc_until"))):
		var gc: Critter = f["c"]
		foes.erase(f); gc.remove_meta("asc_until")
		gc.state = "wander"; gc.target = null; gc.aggro_to = null; gc.think_t = 3.0
		gc.wander_to = gc.position + (gc.position - p.position).normalized() * 900.0
		play.toasts.add("The %s gives up the hunt" % gc.sp_name, "info", 2.0)
	if play.nemesis != null and not _promoted_this_life and p.aggro_to != null and is_instance_valid(p.aggro_to) and p.aggro_to.has_meta("asc_story"):
		var st: Critter = p.aggro_to
		var n: Dictionary = play.nemesis.promote(st, "wounded")
		if not n.is_empty():
			_promoted_this_life = true; nemeses_made += 1
			foes = foes.filter(func(f): return f["c"] != st)          # the nemesis layer steers it from now on
			play.banners.add("%s will remember you" % Nemesis.full_name(n), "danger", 3.5)

func _spawn_foe_sp(tier: String, sp: int, pos: Vector2) -> Critter:
	var g := _genome_of(sp)
	var p := player()
	if g.is_empty() or p == null: return null
	var c: Critter = play._make_critter(g, int(play.sim.species[sp]["bp"]), sp, pos, 0.35)
	c.position = pos
	c.set_meta("asc_tier", tier)
	c.hp_max = base_bite * AscentRules.foe_hp(t) * AscentRules.tier_hp(tier) * 0.6; c.hp = c.hp_max
	c.ph = c.ph.duplicate()
	c.ph["bite"] = base_hp * AscentRules.foe_bite(t) * AscentRules.tier_bite(tier) * clampf(t / 240.0, 0.45, 1.0) / 5.0          # early stalkers scare more than they kill
	c.ph["speed"] = float(p.ph["speed"]) * 0.9
	c.ph["toxin"] = minf(float(c.ph["toxin"]), 0.4)
	c.scale = Vector2.ONE * 1.3; c.modulate = Color(1.1, 0.8, 0.8)
	foes.append({"c": c, "tier": tier})
	return c
