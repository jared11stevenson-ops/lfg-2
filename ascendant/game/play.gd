class_name PlayScene
extends Node2D
## The living world + the player's bloodline.
const SEASON_SECONDS := 45.0
const SIM_SLICE_USEC := 2500          # world-simulation time budget per frame (about 15% of a 60 fps frame)
var sim: EcoSim
var world: GameWorld
var cam: Camera2D
var critters: Array = []
var carcasses: Array = []
var player: Critter
var hud: Hud
var rng := RandomNumberGenerator.new()
var spawn_t := 0.0
var season_t := 0.0
var bloodline_id := 0
var heirs: Array = []          # critter ids queued as heirs
var chronicle: Array = []      # player-visible history lines
var observer := false
var mate_pick := 0
var mate_cands: Array = []
var deaths := 0
var generation := 1
var autoplay_input := true      # false => bots drive the player
var sim_busy := false
var backdrop := false
var focus := Vector2.ZERO
var hints_done: Dictionary = {}
var current_hint := ""
var hint_t := 0.0
var acted: Dictionary = {}
var rep: Dictionary = {}       # civ id -> standing of the bloodline (-2..2)
var searched: Dictionary = {}  # ruin keys already searched
var known: Dictionary = {}     # invention knowledge of THIS bloodline
var craft_ui: CraftUI
var items: Array = []        # Items owned by the bloodline (see core/item.gd)
var sfx: Synth.Bank
var props: PropLayer
# ---- AAA layer state (see docs/plans/AAA_30.md)
var toasts := Toasts.new()
var banners := Toasts.new()
var stats := RunStats.new()
var feel: Feel
var wevents := WorldEvents.new()
var trials: Array = []
var trials_done: Dictionary = {}
var perf := PerfTier.new()
static var _tier_toast_shown := false          # the "lighter drawing" note is shown once per launch, not at every new world
var _perf_ok_t := 0.0          # seconds of this run that held their drawing tier (counts once, at PerfTier.GOOD_SESSION_S); -1 once counted or after a raise
var hall := Hall.new()
var show_hall := false          # H: the Hall (trials, achievements, perks, bestiary, options)
var show_minimap := false       # M
var photo_hide := false         # F2 photo mode hides the interface for a moment
var aaa: AaaLayer
var touch: TouchControls
var _aaa_t := 0.0
var _flush_t := 0.0
var _last_pos := Vector2.ZERO
var _prev_energy := 1.0
var _meal_acc := 0.0
var _last_season := -1
var _last_era := -1
var _ev_counted := 0
var structs: StructureLayer
signal run_event(result: Dictionary, score: Dictionary)
var run_seen: Dictionary = {}
var oracle_log: Array = []      # [tick, your odds of reaching orbit first], one sample per 100 ticks
var run_t := 0.0
var danger := 0.0
var danger_t := 0.0
const SPEEDS := [1, 2, 4, 8, 16, 32, 64]      # world-time multipliers ([ and ] change them): at 1x a season lasts 45 s, which would make a whole civilisation take hours
var speed_idx := 0
var _offer_seen := -1
var _prev_speed := -1          # speed to restore once a doctrine choice has been made
var show_journal := false       # J
var show_oracle := false        # O
var journal: Array = []         # [{tick, text, scope}] scope: me / world / life
var journal_scroll := 0
var people_scroll := 0          # the people panel's body is taller than a phone screen: pixels scrolled (the HUD sets people_max each frame)
var people_max := 0
var journal_scope := "me"
var show_help := false          # F1
var umwelt: Umwelt
var grading: GradingLayer
var atmo: Atmosphere
var shake_amt := 0.0
var help_page := 0              # 0 controls, 1 glossary (Tab flips)
var captions: Array = []        # [{text, t}] on-screen captions for sound cues
var _danger_cap_t := 0.0
var show_blood := false         # B: bloodline panel (traits since the founder, breeding focus)
var blood_sel := 0
var blood_arm := -1             # phones: the trait cell that was tapped once (a second tap on it favours it, see panel_tap)
var breed_focus := ""
var lineage_base: PackedFloat32Array = PackedFloat32Array()
var show_diplo := false         # V: diplomacy panel (contacts, relations, actions 1-5)
var diplo_sel := 0
var diplo_msg := ""
var diplo_page := 0          # phones: 0 = the peoples you have met, 1 = what you can do about the chosen one (one contact: always page 1)
var diplo_arm := -1          # phones: the action tapped once (a second tap, or OK, does it); -1 = none
var show_people := false       # P: the people panel (doctrines, wonders and the wonder race)
var nemesis: NemesisLayer = null   # named rivals that remember the line (game/nemesis_layer.gd)
var player_sp := -1            # species the player has been playing (survives the player's death between heirs)
var ascent: Ascent = null      # Ascent mode (game/ascent.gd): the 10-minute run, or null in the sandbox

## Ascent mode: turn this play scene into a survival run (called by main.gd right after start_from_sim).
func start_ascent(arch_id: String, life_mode := false) -> Ascent:
	ascent = Ascent.new()
	ascent.life_mode = life_mode
	ascent.setup(self, arch_id)
	world.add_child(ascent)
	return ascent

func start_new(seed_: int, arch_id: String, history_ticks: int = 120) -> void:
	var s := EcoSim.new()
	s.generate(seed_)
	for i in history_ticks: s.step()
	start_from_sim(s, arch_id)

## Begin play on an already-generated (pre-historied) simulation.
func start_from_sim(s: EcoSim, arch_id: String, backdrop_mode: bool = false) -> void:
	sim = s
	rng.seed = sim.seed_ * 31 + 5
	backdrop = backdrop_mode
	world = GameWorld.new()
	add_child(world)
	world.build(sim)
	world.set_meta("critters", critters)
	world.set_meta("carcasses", carcasses)
	world.civ_attacked.connect(_on_civ_attacked)
	cam = Camera2D.new(); cam.position_smoothing_enabled = true; cam.position_smoothing_speed = 7.0
	add_child(cam)
	cam.enabled = true
	props = PropLayer.new(); props.world = world; props.cam = cam; props.z_index = 1
	world.add_child(props)
	sfx = Synth.Bank.new(); add_child(sfx); world.set_meta("sfx", sfx)
	structs = StructureLayer.new(); structs.world = world; structs.cam = cam; structs.z_index = 2
	world.add_child(structs)
	_add_view_layers()
	var layer := CanvasLayer.new(); layer.layer = 10
	add_child(layer)
	hud = Hud.new(); hud.play = self
	layer.add_child(hud)
	Touch.active = Touch.wanted() and not backdrop
	Touch.reset()
	_init_aaa(layer)
	if Touch.active:
		var tc := TouchControls.new(); tc.play = self; layer.add_child(tc); touch = tc
	_council_attach(layer)
	if not backdrop: nemesis = NemesisLayer.attach(self, layer)
	if backdrop:
		observer = true
		focus = world.region_center(sim.idx(EcoSim.RW / 2, EcoSim.RH / 2))
		cam.zoom = Vector2(0.9, 0.9); cam.position = focus
		_chronicle_new_events()
		_spawn_around(true)
		return
	_found_bloodline(arch_id)
	_spawn_around(true)

func _found_bloodline(arch_id: String) -> void:
	var pd := Scenario.player_deme(sim, arch_id)
	var best_r: int = pd["r"]; var best_sp: int = pd["sp"]; var d0: Dictionary = pd["d"]
	if pd["lost"]: chronicle.append("Your chosen species did not survive the ages. You wake as another.")
	var bp: int = sim.species[best_sp]["bp"]
	var g: PackedFloat32Array = d0["g"].duplicate()
	var c := _make_critter(g, bp, best_sp, world.region_center(best_r), 0.45)
	c.is_player = true; c.bloodline = bloodline_id
	player = c
	lineage_base = c.genome.duplicate()
	cam.position = c.position
	_set_player_cam()
	_apply_perks(c); _last_pos = c.position

## Multiplayer/server use: create a mortal individual for a joining player without making it THE local player.
func spawn_player_critter(arch_id: String) -> Critter:
	var best_r := -1; var best_sp := -1; var best_n := 0.0
	for r in EcoSim.RW * EcoSim.RH:
		for d in sim.pops[r]:
			if sim.species[d["sp"]]["arch"] == arch_id and d["n"] > best_n and sim.water[r] < 0.5: best_n = d["n"]; best_r = r; best_sp = d["sp"]
	if best_r < 0:
		for r in EcoSim.RW * EcoSim.RH:
			for d in sim.pops[r]:
				if d["n"] > best_n and sim.water[r] < 0.6: best_n = d["n"]; best_r = r; best_sp = d["sp"]
	var d0: Dictionary
	for d in sim.pops[best_r]:
		if d["sp"] == best_sp: d0 = d
	var c := _make_critter(d0["g"].duplicate(), sim.species[best_sp]["bp"], best_sp, world.region_center(best_r), 0.45)
	c.is_player = true
	return c

func _add_view_layers() -> void:
	grading = GradingLayer.new(); grading.play = self; add_child(grading)
	atmo = Atmosphere.new(); atmo.play = self; atmo.cam = cam; world.add_child(atmo)
	world.shaken.connect(func(a: float): shake_amt = maxf(shake_amt, a))
	umwelt = Umwelt.new(); umwelt.play = self; add_child(umwelt)

func _set_player_cam() -> void:
	var L: float = player.ph["L"]
	var z := clampf(90.0 / L, 0.9, 2.2)
	cam.zoom = Vector2(z, z)

func _make_critter(g: PackedFloat32Array, bp: int, sp: int, pos: Vector2, age_frac: float = -1.0) -> Critter:
	var c := Critter.new()
	c.setup(g, bp, sp, sim.species[sp]["name"], world, age_frac)
	c.kind = Society.id_for(sim.species[sp]["arch"], bp)
	c.position = world.random_land_near(pos, 120.0, rng, Genome.aquatic_bp(bp))
	if Genome.aquatic_bp(bp) and not world.is_water(c.position): c.position = pos
	world.add_child(c)
	critters.append(c)
	c.died.connect(_on_died)
	return c

func _on_died(c: Critter, killer) -> void:
	if nemesis: nemesis.on_died(c, killer)
	critters.erase(c)
	deaths += 1
	var r := world.region_of(c.position)
	for d in sim.pops[r]:
		if d["sp"] == c.sp: d["n"] = maxf(d["n"] - 1.0, 0.0); break
	if c.mass > 0.003 and c.carniv < 2.0:
		var cc := Carcass.new()
		cc.position = c.position; cc.food = clampf(0.4 + c.mass * 2.0, 0.4, 3.0); cc.art_ph = c.ph
		world.add_child(cc); carcasses.append(cc)
		cc.tree_exited.connect(func(): carcasses.erase(cc))
	if sfx and is_instance_valid(player) and c.position.distance_to(player.position) < 600.0: sfx.play("death", 0.5, 1.0 / (0.6 + c.mass))
	if ascent != null: ascent.on_died(c, killer)
	if c == player:
		_player_died(killer)

## Death is a scene, not a jump cut: a card shows how you died and your living heirs (with how their traits differ from yours); keys 1-3 choose, or after 20 s
## the most mature takes up the line. With no heir the line ends and a new bloodline begins in your people.
var death_card: Dictionary = {}

func _player_died(killer) -> void:
	if ascent != null and ascent.on_player_died(killer): return          # a stand-alone run ends in its result card; life mode goes on to the heir card
	var how := FlavorText.death(true, "", generation) if killer == null else (FlavorText.death(false, (killer as Critter).sp_name, generation) if killer is Critter else "unknown")
	if feel != null:
		stats.add("deaths"); Profile.add_marks(5); Profile.flush()
	chronicle.append("Gen %d died (%s)." % [generation, how])
	journal.append({"tick": sim.tick, "text": Journal.life("died", generation, how), "scope": "life"})
	var heirs_now: Array = []
	for c in critters:
		if is_instance_valid(c) and c.bloodline == bloodline_id and c != player and not c.is_queued_for_deletion(): heirs_now.append(c)
	heirs_now.sort_custom(func(a, b): return a.maturity() > b.maturity())
	var rows: Array = []
	for h in heirs_now.slice(0, 3):
		var rep := Lineage.report(player.genome, h.genome)
		var best_d: Dictionary = {}
		for e in rep: if best_d.is_empty() or absf(e["delta"]) > absf(best_d["delta"]): best_d = e
		rows.append({"critter": h, "name": h.display_name(), "mature": h.maturity(), "note": ("%s %s%d%%" % [best_d["name"], "+" if best_d["delta"] >= 0.0 else "−", int(absf(best_d["delta"]) * 100.0)]) if not best_d.is_empty() and absf(best_d["delta"]) >= 0.01 else "much like you"})
	death_card = {"line": FlavorText.death_sentence(killer == null, (killer as Critter).sp_name if killer is Critter else "", generation) if (killer == null or killer is Critter) else "", "epitaph": Epitaphs.line(str(sim.species[player.sp]["arch"])), "how": how, "gen": generation, "heirs": rows, "timer": 20.0 if not rows.is_empty() else 6.0, "summary": stats.summary_lines() if feel != null else [], "genome": player.genome.duplicate(), "inv": player.inv.duplicate(), "weapon": player.weapon.duplicate(), "pos": player.position, "sp": player.sp}
	_stinger("defeat", 0.7) if sfx else null
	if nemesis: nemesis.on_player_died(killer)
	if ascent != null: ascent.decorate_death_card()

func resolve_death(idx: int) -> void:
	if death_card.is_empty(): return
	var rows: Array = death_card["heirs"]
	var card := death_card; death_card = {}
	if rows.is_empty() or idx < 0 or idx >= rows.size() or not is_instance_valid(rows[idx]["critter"]):
		var alive: Array = rows.filter(func(r): return is_instance_valid(r["critter"]) and not r["critter"].is_queued_for_deletion())
		if alive.is_empty(): _begin_new_line(card); return
		idx = 0; rows = alive
	var best: Critter = rows[idx]["critter"]
	for it in items: it.transfer(best.display_name(), "inherited", sim.tick)
	best.inv = (card["inv"] as Dictionary).duplicate()
	if not (card["weapon"] as Dictionary).is_empty(): equip(best, (card["weapon"] as Dictionary)["item"])
	_become(best)
	chronicle.append("Your heir takes up the line (gen %d)." % generation)
	journal.append({"tick": sim.tick, "text": Journal.life("heir", generation), "scope": "life"})
	if nemesis: nemesis.on_heir(false)

func _begin_new_line(card: Dictionary) -> void:
	# bloodline ended: a new one begins in the SAME species whenever possible, so the player stays one of their own people (and keeps its objectives)
	bloodline_id += 1
	var pick: Critter = null; var bd := 1e9
	var psp: int = card["sp"]
	var from: Vector2 = card["pos"]
	for pass_i in 2:
		for c in critters:
			if is_instance_valid(c) and not c.is_queued_for_deletion() and c.is_adult() and (pass_i == 1 or c.sp == psp):
				var d: float = c.position.distance_to(from)
				if d < bd: bd = d; pick = c
		if pick != null: break
		if pass_i == 0:
			pick = _spawn_member(psp)          # none of our kind nearby: a new member of our own people steps forward
			if pick != null: break
	generation = 1
	chronicle.append("Your line is extinct. A new bloodline begins%s..." % ("" if pick != null and pick.sp == psp else " as another animal"))
	if pick: _become(pick, true)
	else: observer = true
	if nemesis and pick: nemesis.on_heir(true)

func _become(c: Critter, new_line: bool = false) -> void:
	var old := player
	player = c; c.is_player = true; c.bloodline = bloodline_id
	if new_line or lineage_base.is_empty(): lineage_base = c.genome.duplicate(); breed_focus = ""
	if not new_line: generation += 1
	_set_player_cam()
	c.age_s = maxf(c.age_s, c.life_s * 0.12 * 0.6)
	_apply_perks(c)
	if feel != null: feel.new_life()
	if ascent != null: ascent.begin_life(c)          # a life = a run: the heir starts a new one (life mode)

## Perks that change the body (health) are applied once to whoever becomes the player.
func _apply_perks(c: Critter) -> void:
	if c.has_meta("perked") or Meta.hp_mult() == 1.0: return
	c.set_meta("perked", true); c.hp_max *= Meta.hp_mult(); c.hp = minf(c.hp * Meta.hp_mult(), c.hp_max)

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Profile.flush()

func _process(dt: float) -> void:
	if not sim: return
	_sync_player_species()
	if not death_card.is_empty():
		death_card["timer"] = float(death_card["timer"]) - dt
		if float(death_card["timer"]) <= 0.0: resolve_death(0)
	if not backdrop and is_instance_valid(player):
		player_sp = player.sp
	if not backdrop and player_sp >= 0:
		run_t += dt
		if run_t > 2.0:
			run_t = 0.0
			var mc := Doctrine.players_civ(sim, player_sp)
			sim.player_civ_hint = int(mc["id"]) if not mc.is_empty() else -1
			auto_slow_for_offer(mc)
			restore_speed_after_offer(mc)
			if not mc.is_empty() and (oracle_log.is_empty() or sim.tick - int(oracle_log[oracle_log.size() - 1][0]) >= 100):
				for r in Oracle.forecast(sim):
					if int(r["id"]) == int(mc["id"]): oracle_log.append([sim.tick, float(r["p"])]); break
				if oracle_log.size() > 80: oracle_log = oracle_log.slice(oracle_log.size() - 80)
			var res := Legacy.check_end(sim, player_sp, run_seen)
			if not res.is_empty() and sfx: _stinger("orbit" if res["victory"] else "defeat", 1.0)
			if not res.is_empty():
				chronicle.append(str(res["title"]).capitalize() + ": " + str(res["text"]))
				var sc := Legacy.score(sim, player_sp, generation)
				sc["oracle"] = Oracle.summary(oracle_log)
				run_event.emit(res, sc)
	if sfx and is_instance_valid(player):
		var wet := 1.0 if world.is_water(player.position) else 0.0
		sfx.set_beds(0.35, 0.1 + 0.4 * wet)
	if sfx and not backdrop:
		danger_t -= dt
		if danger_t <= 0.0: danger_t = 0.3; danger = move_toward(danger, _danger_now(), 0.35)
		_danger_cap_t -= dt
		if danger > 0.35 and _danger_cap_t <= 0.0:
			_danger_cap_t = 25.0; _stinger_caption_only("danger")
		for cap in captions: cap["t"] = float(cap["t"]) - dt
		captions = captions.filter(func(c): return float(c["t"]) > 0.0)
		var mc2 := Doctrine.players_civ(sim, player_sp) if player_sp >= 0 else {}
		sfx.update_music(dt, int(mc2.get("era", 0)) if not mc2.is_empty() else 0, danger)
	if cam:
		var vs: Vector2 = get_viewport_rect().size / cam.zoom
		Critter.view_rect = Rect2(cam.position - vs * 0.5 - Vector2(260, 260), vs + Vector2(520, 520))
	critters = critters.filter(func(c): return is_instance_valid(c))
	world.set_meta("critters", critters)
	if nemesis: nemesis.step(dt)
	spawn_t -= dt
	if spawn_t <= 0.0:
		spawn_t = 0.6
		_spawn_around(false)
	season_t += dt
	_hint_tick(dt)
	if season_t >= (SEASON_SECONDS / float(SPEEDS[speed_idx]) if not backdrop else 9.0) and not sim.stepping:
		season_t = 0.0
		sim.step_begin()
	if sim.stepping:
		# advance the world a few milliseconds per frame so no frame ever pays for a whole tick
		if sim.step_slice(sim_slice_usec()): _chronicle_new_events()
	if feel != null and not backdrop: _aaa_process(dt)
	shake_amt = Impact.decay(shake_amt, dt)
	cam.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_amt * (0.0 if (Settings.reduce_motion or Settings.safe_mode) else 1.0)
	if is_instance_valid(player):
		cam.position = player.position
		if autoplay_input: _player_input(dt)
	elif observer:
		if backdrop or true:
			focus += Vector2(cos(Time.get_ticks_msec() * 0.00004), sin(Time.get_ticks_msec() * 0.00003)) * 18.0 * dt
			cam.position = focus

var _ev_seen := 0
## Contextual teaching: show the one most relevant, not-yet-learned control; never a wall of text.
func _hint_tick(dt: float) -> void:
	hint_t -= dt
	if hint_t > 0.0 or not Settings.hints or not is_instance_valid(player) or backdrop: return
	hint_t = 1.0
	if current_hint != "":
		hint_age += 1.0
		if hint_age < 14.0: return
		hint_age = 0.0; current_hint = ""; return
	play_seconds += 1.0
	var mh := Hints.people(sim, player.sp, acted, hints_done)
	if mh.is_empty(): mh = Hints.speed(acted, hints_done, play_seconds)
	if mh.is_empty() and player_sp >= 0: mh = Hints.species(str(sim.species[player_sp]["arch"]), hints_done, play_seconds)
	if not mh.is_empty():
		current_hint = mh[1]; hints_done[mh[0]] = 1; hint_key = mh[0]; hint_age = 0.0
		return
	var p := player
	var cands := [
		["move", "WASD to move · mouse to aim", true],
		["graze", "Hungry? Hold E on open ground to graze (or on a carcass to eat)", p.energy < 0.6 and p.carniv < 0.7],
		["eatmeat", "Carnivores: hold E beside a carcass to feed", p.carniv > 0.5 and p.energy < 0.6],
		["strike", "Left-click or Space to strike. Shift dodges — it makes you untouchable for a moment", _any_near(p, 380.0)],
		["ability", "Q uses your body's special move: " + p.ability_name(), p.is_adult() and _any_near(p, 380.0)],
		["gather", "Hold G to gather materials from the land — then press C to invent", p.is_adult() and Genome.get_g(p.genome, "c_manip") > 0.22],
		["mate", "R to pair with a nearby mate — Z cycles who. Your young inherit a blend, shaped by what you practise", p.is_adult() and not mate_candidates(p).is_empty()],
		["bloodline", "Press B to read your bloodline and choose which trait your young favour", acted.has("mate") or generation > 1],
		["ruin", "Ruins hold lost knowledge — stand in one and press X to search", _near_ruin(p)],
		["civ", "A settled people lives here. T trades with them — they teach what your body can use", _near_civ(p)],
	]
	for c in cands:
		if c[2] and not hints_done.has(c[0]) and not (c[0] != "move" and not acted.has("move")):
			current_hint = c[1]; hints_done[c[0]] = hints_done.get(c[0], 0) + 1
			hint_key = c[0]; hint_age = 0.0
			return
	if acted.has("move"):
		var sh := Hints.situation(_hint_state(), hints_done)
		if not sh.is_empty():
			current_hint = sh[1]; hints_done[sh[0]] = 1; hint_key = sh[0]; hint_age = 0.0
			if sh[0] == "sit_fx": Settings.fx_tips += 1; Settings.save_all()          # shown twice at most, ever

## What the situational hints look at: the player's body and, if there is one, its people.
func _hint_state() -> Dictionary:
	var p := player
	var mine := Doctrine.players_civ(sim, player_sp) if player_sp >= 0 else {}
	var foreign := false
	if not mine.is_empty():
		for o in Diplomacy.contacts(sim, mine): if o["sp"] != mine["sp"]: foreign = true; break
	return {"danger": danger, "hp_frac": p.hp / maxf(p.hp_max, 1.0), "fed": p.energy, "stamina": p.stamina, "adult": p.is_adult(), "age_frac": p.age_s / maxf(p.life_s, 1.0),
		"pack_full": p.inv_count() >= p.carry_cap(), "fx_tip": Touch.active and Settings.safe_mode and Settings.fx_tips < 2, "materials": p.inv_count() > 0, "crafted": acted.has("craft"), "generation": generation, "seconds": play_seconds, "mated": acted.has("mate"),
		"has_civ": not mine.is_empty(), "era": int(mine.get("era", 0)), "norms": (mine.get("memes", []) as Array).size(), "foreign_contact": foreign,
		"planet_stress": float(mine.get("planet_stress", 0.0)), "accord": Planet.accord_active(mine, sim.tick) if not mine.is_empty() else false,
		"unrest": float(mine.get("unrest", 0.0)), "wealth": float(mine.get("wealth", 99.0))}

var hint_key := ""
var play_seconds := 0.0
var hint_age := 0.0
## The actions the game polls every frame while a key or an on-screen button is held (Keys.is_down in _player_input). Every on-screen "hold" button must be one of these, or it does nothing.
const HELD_ACTIONS := ["strike", "dodge", "gather", "graze"]
func note_action(k: String) -> void:
	acted[k] = true
	var map := {"bloodline": "bloodline", "move": "move", "graze": "graze", "strike": "strike", "ability": "ability", "gather": "gather", "mate": "mate", "ruin": "ruin", "civ": "civ", "eatmeat": "eatmeat"}
	if map.has(k): hints_done[map[k]] = 99
	if hint_key == k: current_hint = ""
	var sk := {"mate": "mates", "craft": "crafts", "ruin": "ruins", "civ": "civ_contacts"}
	if sk.has(k) and feel != null: stats.add(sk[k])

func _any_near(p: Critter, r: float) -> bool:
	for c in critters:
		var o: Critter = c
		if is_instance_valid(o) and o != p and o.sp != p.sp and p.position.distance_to(o.position) < r: return true
	return false
func _near_ruin(p: Critter) -> bool:
	for civ in sim.civs:
		for s in civ["structures"]:
			if s["state"] == "ruin" and Vector2(s["tile"].x * 32.0 + 16.0, s["tile"].y * 32.0 + 16.0).distance_to(p.position) < 160.0: return true
	return false
func _near_civ(p: Critter) -> bool:
	for c in critters:
		var o: Critter = c
		if is_instance_valid(o) and o != p and o.civ_id >= 0 and p.position.distance_to(o.position) < 220.0: return true
	return false

## A new adult of species `sp` in the player's people's land (or the species' most abundant deme), or null if the species is gone.
func _spawn_member(sp: int) -> Critter:
	var mine := Doctrine.players_civ(sim, sp)
	var best_r := -1; var best_d: Dictionary = {}; var best_n := 0.0
	var regs: Array = (mine["regions"] if not mine.is_empty() else range(EcoSim.RW * EcoSim.RH))
	for r in regs:
		for d in sim.pops[r]:
			if d["sp"] == sp and d["n"] > best_n: best_n = d["n"]; best_r = r; best_d = d
	if best_r < 0: return null
	var bp: int = sim.species[sp]["bp"]
	var g: PackedFloat32Array = best_d["g"].duplicate()
	for i in Genome.N: g[i] = clampf(g[i] + rng.randfn(0.0, best_d["sd"]), 0.0, 1.0)
	Genome.constrain(g, bp, sim.species[sp].get("caps", {}))
	var c := _make_critter(g, bp, sp, world.region_center(best_r), 0.45)
	c.civ_id = best_d.get("civ", -1)
	c.position = world.random_land_near(world.region_center(best_r), 120.0, rng, Genome.aquatic_bp(bp))
	return c

## Play a stinger and caption it (accessibility).
func _stinger_caption_only(kind: String) -> void:
	var txt := Hints.caption(kind)
	if Settings.captions and txt != "":
		captions.append({"text": txt, "t": 3.5})

func _stinger(kind: String, vol: float = 0.8) -> void:
	if sfx: sfx.play_stinger(kind, vol)
	var txt := Hints.caption(kind)
	if Settings.captions and txt != "":
		captions.append({"text": txt, "t": 3.5})
		if captions.size() > 3: captions.pop_front()

## 0..1: how threatened the player is (a big hunter close by).
func _danger_now() -> float:
	if not is_instance_valid(player): return 0.0
	var best := 0.0
	for c in critters:
		if not is_instance_valid(c): continue          # (a freed body can sit in the list for a frame, e.g. the foes cleared when an heir wakes)
		var o: Critter = c
		if o == player or o.sp == player.sp or o.carniv < 0.5 or o.mass < player.mass * 0.6: continue
		var d := player.position.distance_to(o.position)
		if d < 360.0: best = maxf(best, 1.0 - d / 360.0)
	return best

func _chronicle_new_events() -> void:
	while _ev_seen < sim.events.size():
		var e: Dictionary = sim.events[_ev_seen]; _ev_seen += 1
		var sc := Journal.scope_of(e, player_sp)
		if sc != "" and not backdrop:
			journal.append({"tick": int(e["tick"]), "text": str(e["text"]), "scope": sc})
			if journal.size() > Journal.CAP: journal.pop_front()
		if sfx and not backdrop and e.get("sp", -1) == player_sp:
			match e["type"]:
				"era": _stinger("era")
				"wonder": _stinger("wonder")
				"space": if "reach orbit" in str(e["text"]): _stinger("orbit")
		chronicle.append("Y%d: %s" % [sim.tick / 4, e["text"]])
	if chronicle.size() > 60: chronicle = chronicle.slice(-60)

func year() -> int: return sim.tick / 4
func season_name() -> String: return ["Thaw", "Bloom", "Harvest", "Frost"][sim.tick % 4]

func _player_input(dt: float) -> void:
	var p := player
	var dir := Vector2.ZERO
	if Keys.is_down("up") or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Keys.is_down("down") or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	if Keys.is_down("left") or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Keys.is_down("right") or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	var pm := Pad.move_vector()
	if Touch.active and Touch.move != Vector2.ZERO: pm = Touch.move
	if pm != Vector2.ZERO: dir = pm
	p.move_dir = dir.normalized() if pm == Vector2.ZERO else pm
	if dir != Vector2.ZERO: note_action("move")
	var pa := Pad.aim_vector()
	if pa != Vector2.ZERO: p.aim = pa.angle(); p.use_aim = true
	elif pm != Vector2.ZERO and (Pad.connected() or Touch.active) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): p.aim = pm.angle(); p.use_aim = true
	elif Touch.active:
		p.use_aim = true     # touch: no mouse; face the nearest creature while striking, else where you last moved
		if Keys.is_down("strike"):
			var a := Touch.auto_aim(p, p.sp, critters)
			if not is_nan(a): p.aim = a
	else:
		var mp := get_global_mouse_position()
		p.aim = (mp - p.position).angle(); p.use_aim = true
	if (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Touch.active) or Keys.is_down("strike"):
		if p.start_attack(): sfx.play("swing", 0.5); note_action("strike")
	if Keys.is_down("dodge"): p.dodge()
	if Keys.is_down("gather"): note_action("gather"); gather(p, dt); p.move_dir *= 0.2
	if Keys.is_down("graze"):
		note_action("graze"); note_action("eatmeat")
		if p.carniv > 0.2 and p.eat_carcass(dt): pass
		else: p._graze(dt)
		p.move_dir *= 0.2

## Faster world time needs a bigger share of each frame for the simulation (frame rate dips a little at the top speeds; the creature stays playable).
func sim_slice_usec() -> int:
	if backdrop: return SIM_SLICE_USEC
	# 1x-8x: proportional. Above that the world is being fast-forwarded: take most of each frame for the simulation (the frame rate dips; the creature stays controllable)
	return int(SIM_SLICE_USEC * [1, 2, 4, 8, 10, 14, 20][speed_idx] * Quality.sim_share())

## A new doctrine offer for the player's people slows world time to at most 4x (once per offer) so the choice is not missed.
func auto_slow_for_offer(mine: Dictionary) -> bool:
	var off: Array = mine.get("offer", [])
	if off.is_empty() or int(mine.get("offer_t", 0)) == _offer_seen: return false
	_offer_seen = int(mine.get("offer_t", 0))
	if sfx: _stinger("offer")
	if speed_idx > 2:
		_prev_speed = speed_idx
		speed_idx = 2
		chronicle.append("A new age dawns: world time slowed to x%d for your choice." % int(SPEEDS[speed_idx]))
		return true
	return false

## After the choice (or the elders' choice) is made, return to the speed the player had chosen.
func restore_speed_after_offer(mine: Dictionary) -> bool:
	if _prev_speed >= 0 and (mine.get("offer", []) as Array).is_empty():
		var back := _prev_speed; _prev_speed = -1
		if speed_idx < back:
			speed_idx = back
			chronicle.append("World time returns to x%d." % int(SPEEDS[speed_idx]))
			return true
	return false

func change_speed(d: int) -> void:
	speed_idx = clampi(speed_idx + d, 0, SPEEDS.size() - 1)
	note_action("speed")
	chronicle.append("World time x%d." % int(SPEEDS[speed_idx]))

func _sync_player_species() -> void:
	if is_instance_valid(player): sim.player_sp = player.sp

## Gamepad buttons trigger the same actions as their keys.
func _input(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton and ev.pressed:
		var pick := -1
		match ev.button_index:
			JOY_BUTTON_A: pick = 0
			JOY_BUTTON_B: pick = 1
			JOY_BUTTON_X: pick = 2
		if pick >= 0:
			if not death_card.is_empty(): resolve_death(pick); return          # the death card: A/B/X choose heir 1/2/3
			if show_people and sim != null and player_sp >= 0 and not (Doctrine.players_civ(sim, player_sp).get("offer", []) as Array).is_empty():
				_choose_doctrine(pick); return          # with the people panel open and a doctrine on offer: A/B/X choose 1/2/3
	if ev is InputEventJoypadButton and ev.pressed and is_instance_valid(player) and death_card.is_empty():
		var act := Pad.action_for_button(ev.button_index)
		if act != "" and act not in ["strike", "dodge", "graze", "gather"]: do_action(act)

## The senses view on or off (the N key, or the Hall's "Senses view" option on a phone). Turning it on overrides the slow-machine guard: the player asked for it.
func _set_senses(on: bool) -> void:
	if umwelt == null: return
	if on and umwelt.lite:
		umwelt.lite = false; umwelt.slow_t = 0.0; umwelt.guard_enabled = false
		if atmo != null: atmo.visible = true
	umwelt.on = on

func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and not death_card.is_empty():
		match ev.keycode:
			KEY_1, KEY_2, KEY_3: resolve_death(ev.keycode - KEY_1)
			KEY_ENTER, KEY_SPACE: resolve_death(0)
		return
	if not (ev is InputEventKey and ev.pressed and not ev.echo) or not is_instance_valid(player): return
	if show_hall:
		if ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
			var msg := hall.activate()
			_set_senses(Settings.sense_view)          # the Hall's "Senses view" option (the N key, for phones)
			if msg != "": toasts.add(msg, "gold", 2.5)
			return
		if hall.key(ev.keycode): return
	match ev.keycode:
		KEY_H: do_action("hall"); return
		KEY_M: show_minimap = not show_minimap; return
		KEY_F2: take_photo(); return
	if show_diplo and _diplo_key(ev.keycode): return
	if ev.keycode == KEY_N and umwelt != null:
		_set_senses(true if umwelt.lite else not umwelt.on)
		Settings.sense_view = umwelt.on; Settings.save_all(); return
	if show_help and ev.keycode == KEY_TAB:
		help_page = 1 - help_page; return
	if show_journal and _journal_key(ev.keycode): return
	if show_people and _people_key(ev.keycode): return
	if show_blood and _blood_key(ev.keycode): return
	var act := Keys.action_for(ev.keycode)
	match ev.keycode:
		KEY_1, KEY_2, KEY_3: _choose_doctrine(ev.keycode - KEY_1); return
		KEY_EQUAL, KEY_KP_ADD: change_speed(1); return
		KEY_MINUS, KEY_KP_SUBTRACT: change_speed(-1); return
	do_action(act)

## One place for every action the player can trigger, whether by key or gamepad button.
## Id of the full-screen panel that is open (hall, journal, ...), or "": the do_action id that closes it.
func open_panel_id() -> String:
	for pr in [["show_hall", "hall"], ["show_journal", "journal"], ["show_diplo", "diplomacy"], ["show_blood", "bloodline"], ["show_people", "people"], ["show_oracle", "oracle"], ["show_help", "help"]]:
		if get(pr[0]): return pr[1]
	return ""

func do_action(act: String) -> void:
	match act:
		"help": show_help = not show_help; help_page = 0
		"journal": show_journal = not show_journal; show_oracle = false; show_people = false; show_diplo = false; show_blood = false; journal_scroll = 0; note_action("journal")
		"diplomacy": show_diplo = not show_diplo; show_oracle = false; show_people = false; show_blood = false; diplo_msg = ""; diplo_page = 0; diplo_arm = -1; note_action("diplomacy")
		"oracle": show_oracle = not show_oracle; show_people = false; show_diplo = false; show_blood = false; show_journal = false; note_action("oracle")
		"bloodline": show_blood = not show_blood; blood_arm = -1; show_oracle = false; show_people = false; show_diplo = false; note_action("bloodline")
		"ability":
			if player.use_ability(): sfx.play("swing", 0.6, 0.7); note_action("ability")
		"mate_next": mate_pick += 1
		"trade": note_action("civ"); interact_civ(player)
		"search": note_action("ruin"); search_ruin(player)
		"mate": note_action("mate"); try_mate(player)
		"observer": observer = not observer
		"people": show_people = not show_people; people_scroll = 0; show_oracle = false; show_diplo = false; show_blood = false; show_journal = false; note_action("people")
		"faster": change_speed(1)
		"slower": change_speed(-1)
		"craft": note_action("craft"); _toggle_craft("craft")
		"items": _toggle_craft("items")
		"secrete": _secrete(player)
		"hall":
			show_hall = not show_hall
			if show_hall: show_journal = false; show_oracle = false; show_people = false; show_diplo = false; show_blood = false; show_help = false
		"map": show_minimap = not show_minimap
		"snap": take_photo()

func _toggle_craft(tab: String) -> void:
	if craft_ui:
		craft_ui.queue_free(); craft_ui = null; get_tree().paused = false; return
	craft_ui = CraftUI.new(); craft_ui.play = self; craft_ui.tab = tab; craft_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	craft_ui.closed.connect(func(): craft_ui.queue_free(); craft_ui = null; get_tree().paused = false)
	hud.get_parent().add_child(craft_ui)
	get_tree().paused = true

func equip(c: Critter, it: Item) -> void:
	if it == null:
		c.weapon = {}; return
	var reach: float = {"pierce": 24.0, "cut": 10.0, "pound": 6.0, "dig": 8.0}.get(it.func_id, 0.0)
	var power: float = it.power() * {"pierce": 1.0, "cut": 1.1, "pound": 1.3, "dig": 0.6}.get(it.func_id, 0.3) + 0.0
	c.weapon = {"item": it, "reach": reach, "power": maxf(power, 0.0)}

## Gather raw materials from the ground you stand on (physical limits: carrying capacity, body type).
func gather(p: Critter, dt: float) -> void:
	if feel != null: stats.add("gather_s", dt)
	p.set_meta("gather_t", float(p.get_meta("gather_t", 0.0)) + dt)
	if float(p.get_meta("gather_t")) < 1.0: return
	p.set_meta("gather_t", 0.0)
	if p.inv_count() >= p.carry_cap():
		world.fx_text(p.position, "can't carry more", Color(1, 0.7, 0.5)); return
	var t := world.tile_of(p.position)
	var ti := t.y * GameWorld.TW + t.x
	var e := world.elev[ti]; var tr := world.tree_n[ti]
	var opts: Array = []
	for cc in carcasses:
		if is_instance_valid(cc) and cc.position.distance_to(p.position) < 60.0: opts.append_array(["bone", "chitin", "fur"])
	if e < 0.38: opts.append_array(["reed", "clay", "shell", "mud"])
	if tr > 0.1: opts.append_array(["wood", "leaf", "resin"] if tr > 0.5 else ["wood", "leaf"])
	if e > 0.58: opts.append_array(["stone", "flint", "flint"])
	if opts.is_empty(): opts.append_array(["fiber", "mud"])
	var m: String = opts[rng.randi() % opts.size()]
	if m == "resin" and tr < 0.5: m = "wood"
	p.inv[m] = p.inv.get(m, 0) + 1
	toasts.add("+1 %s  (have %d)" % [m, int(p.inv[m])], "info", 1.8)
	p.train("c_spatial", 0.002)
	world.fx_text(p.position, "+ " + m, Color(0.85, 0.95, 0.7))

func _secrete(p: Critter) -> void:
	var sec: float = p.ph["secrete"]
	if sec < 0.45 or p.energy < 0.25 or p.inv_count() >= p.carry_cap():
		world.fx_text(p.position, "can't secrete" if sec < 0.45 else "too tired/full", Color(1, 0.8, 0.6)); return
	var m := ContextAction.secrete_material(p)
	p.inv[m] = p.inv.get(m, 0) + 1; p.energy -= 0.12
	world.fx_text(p.position, "+ " + m, Color(0.95, 0.95, 1.0))

func mate_candidates(p: Critter) -> Array:
	var out: Array = []
	for c in critters:
		var o: Critter = c
		if o == p or not is_instance_valid(o) or o.sp != p.sp or not o.is_adult() or o.mate_cd > 0.0 or o.energy < 0.4: continue
		if p.position.distance_to(o.position) < 220.0 + p.radius(): out.append(o)
	out.sort_custom(func(a, b): return a.position.distance_to(p.position) < b.position.distance_to(p.position))
	return out

## The three traits where a prospective mate differs most from you (what you'd be choosing).
func mate_traits(p: Critter, o: Critter) -> Array:
	var diffs: Array = []
	for n in ["size", "speed", "strength", "armor", "vision", "smell", "toxin", "camo", "c_manip", "c_comm", "c_coop", "c_plan", "c_learn", "metab", "lifespan", "fertility", "burrow", "aqua", "climb"]:
		var d: float = Genome.get_g(o.genome, n) - Genome.get_g(p.genome, n)
		diffs.append([n, d])
	diffs.sort_custom(func(a, b): return absf(a[1]) > absf(b[1]))
	return diffs.slice(0, 3)

func _on_civ_attacked(civ_id: int, victim) -> void:
	rep[civ_id] = float(rep.get(civ_id, 0.0)) - 0.5
	for c in critters:
		var o: Critter = c
		if is_instance_valid(o) and o.civ_id == civ_id and is_instance_valid(player) and o.position.distance_to(victim.position) < 450.0:
			o.aggro_to = player; o.state = "hunt"; o.target = player
	if is_instance_valid(player): world.fx_text(player.position, "The %s remember this." % sim.civs[civ_id]["name"], Color(1, 0.5, 0.5))
	chronicle.append("You struck a member of %s. Their standing toward your line falls." % sim.civs[civ_id]["name"])

## Trade for knowledge: a civ member teaches a technique your body can use, for the materials it needs.
func interact_civ(p: Critter) -> void:
	var near: Critter = null; var bd := 160.0
	for c in critters:
		var o: Critter = c
		if is_instance_valid(o) and o != p and o.civ_id >= 0 and p.position.distance_to(o.position) < bd: bd = p.position.distance_to(o.position); near = o
	if near == null:
		world.fx_text(p.position, "no one to talk to", Color(1, 0.8, 0.6)); return
	var civ: Dictionary = sim.civs[near.civ_id]
	var r: float = float(rep.get(near.civ_id, 0.0))
	if r < -0.4:
		world.fx_text(p.position, "They will not deal with you.", Color(1, 0.5, 0.5)); near.aggro_to = p; return
	if near.sp != p.sp and civ["bp"] != p.bp and r < 0.5:
		pass  # cross-species dealings are allowed but cost more below
	var offered := []
	for fn in civ["know"]:
		if known.has(fn): continue
		var d: Dictionary = civ["know"][fn]
		if not Invention.evaluate(fn, d["design"], p.genome)["ok"]: continue
		offered.append(fn)
	if offered.is_empty():
		rep[near.civ_id] = r + 0.1
		world.fx_text(p.position, "They have nothing you can use (or you know it all).", Color(0.9, 0.9, 0.7)); return
	var fn: String = offered[0]
	var d: Dictionary = civ["know"][fn]
	var need := {}
	for role in d["design"]: need[d["design"][role]] = need.get(d["design"][role], 0) + 1
	for m in need:
		if p.inv.get(m, 0) < need[m]:
			world.fx_text(p.position, "They'll teach the %s for: %s" % [d["name"], ", ".join(need.keys().map(func(k): return "%d %s" % [need[k], k]))], Color(1, 0.9, 0.6)); return
	for m in need: p.inv[m] -= need[m]
	known[fn] = {"score": d["score"], "design": d["design"].duplicate(), "name": d["name"]}
	rep[near.civ_id] = r + 0.4
	p.train("c_learn", 0.01)
	chronicle.append("%s teach you the %s." % [civ["name"], d["name"]])
	world.fx_text(p.position, "Learned: " + d["name"], Color(0.6, 1.0, 0.7))
	if sfx: sfx.play("chime", 0.6)

## Rediscovery: abandoned structures hold artifacts and the memory of dead technologies.
func search_ruin(p: Critter) -> void:
	for civ in sim.civs:
		var i := 0
		for s in civ["structures"]:
			i += 1
			if s["state"] != "ruin": continue
			var pos := Vector2(s["tile"].x * GameWorld.TILE + 16.0, s["tile"].y * GameWorld.TILE + 16.0)
			if pos.distance_to(p.position) > 70.0: continue
			var key := "%d_%d" % [civ["id"], i]
			if searched.has(key):
				world.fx_text(p.position, "already searched", Color(0.8, 0.8, 0.8)); return
			searched[key] = true
			var fns: Array = civ["know"].keys()
			if fns.is_empty() or rng.randf() < 0.3:
				world.fx_text(p.position, "only rubble and roots", Color(0.8, 0.8, 0.8)); return
			var fn: String = fns[rng.randi() % fns.size()]
			var d: Dictionary = civ["know"][fn]
			var it := Item.create(fn, d["design"], clampf(d["score"], 0.3, 0.95), civ["leader"], civ["founded"], sim.species[civ["sp"]]["name"])
			it.owners = [civ["leader"], "the dead of " + civ["name"]]
			it.log_event(sim.tick, "found", "Recovered from the ruins of %s by %s." % [civ["name"], p.display_name()], 1.5)
			items.append(it)
			chronicle.append("You unearth a %s in the ruins of %s." % [it.name, civ["name"]])
			world.fx_text(p.position, "Found: " + it.name, Color(0.9, 0.8, 0.4))
			if not known.has(fn) and Invention.evaluate(fn, d["design"], p.genome)["ok"]:
				known[fn] = {"score": d["score"], "design": d["design"].duplicate(), "name": d["name"]}
				chronicle.append("Studying it, your line rediscovers the %s." % d["name"])
			if sfx: sfx.play("chime", 0.6)
			return
	world.fx_text(p.position, "nothing to search here", Color(0.8, 0.8, 0.8))

func try_mate(p: Critter) -> bool:
	if p.mate_cd > 0.0 or not p.is_adult() or p.energy < 0.45: return false
	var cands := mate_candidates(p)
	var best: Critter = null
	if not cands.is_empty(): best = cands[mate_pick % cands.size()]
	if best == null:
		world.fx_text(p.position, "no mate near", Color(1, 0.8, 0.5)); return false
	var litter := clampi(int(round(0.8 + p.ph["bite"] * 0.0 + Genome.get_g(p.genome, "fertility") * 3.0 / (0.6 + p.mass * 0.4))), 1, 5)
	for i in litter:
		var g := Genome.cross(p.genome, best.genome, rng)
		# practice shapes the young: what the parent trained leans the offspring that way (bounded)
		for gn in p.practice: Genome.set_g(g, gn, Genome.get_g(g, gn) + float(p.practice[gn]) * 0.5)
		g = Lineage.apply_focus(g, p.genome, best.genome, breed_focus)
		g = Genome.mutate(g, p.bp, rng, 0.14, 0.05, sim.species[p.sp].get("caps", {}))
		var kid := _make_critter(g, p.bp, p.sp, p.position + Vector2(rng.randf_range(-30, 30), rng.randf_range(-30, 30)), 0.0)
		kid.bloodline = p.bloodline if p.bloodline >= 0 else -1
		kid.gen = p.gen + 1; kid.parents = [p.id, best.id]
		kid.energy = 0.7
	if not p.practice.is_empty(): chronicle.append("Your practiced skills echo in the young."); p.practice.clear()
	p.mate_cd = 25.0; best.mate_cd = 25.0; p.energy -= 0.25; best.energy -= 0.2
	world.fx_text(p.position, "%d young!" % litter, Color(1, 0.7, 0.8))
	for d in sim.pops[world.region_of(p.position)]:
		if d["sp"] == p.sp: d["n"] += litter
	return true

func _spawn_around(initial: bool) -> void:
	var pr := world.region_of(player.position if is_instance_valid(player) else focus)
	var px := pr % EcoSim.RW; var py := pr / EcoSim.RW
	var have := {}
	for c in critters:
		var k: String = "%d_%d" % [world.region_of(c.position), c.sp]
		have[k] = have.get(k, 0) + 1
	var cap := 90
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var x := px + dx; var y := py + dy
			if not sim.in_bounds(x, y): continue
			var r := sim.idx(x, y)
			for d in sim.pops[r]:
				var tiny := sim.mass_of(d["g"], sim.species[d["sp"]]["bp"]) < 0.004
				var want := clampi(int(ceil(log(d["n"] + 1.0) / log(3.0))), 1, 3 if not tiny else 2)
				var k := "%d_%d" % [r, d["sp"]]
				var cur: int = have.get(k, 0)
				while cur < want and critters.size() < cap:
					var bp: int = sim.species[d["sp"]]["bp"]
					var g: PackedFloat32Array = d["g"].duplicate()
					for i in Genome.N: g[i] = clampf(g[i] + rng.randfn(0.0, d["sd"]), 0.0, 1.0)
					Genome.constrain(g, bp, sim.species[d["sp"]].get("caps", {}))
					var c := _make_critter(g, bp, d["sp"], world.region_center(r), -1.0)
					c.civ_id = d.get("civ", -1)
					c.position = world.random_land_near(world.region_center(r), 120.0, rng, Genome.aquatic_bp(bp))
					cur += 1
					if is_instance_valid(player) and c.position.distance_to(player.position) < 260.0 and not backdrop:
						c.position += (c.position - player.position).normalized() * 260.0
	# despawn far critters (their demes persist in the simulation)
	var anchor := player.position if is_instance_valid(player) else focus
	if true:
		for c in critters:
			var cc: Critter = c
			if cc != player and cc.bloodline < 0 and cc.position.distance_to(anchor) > 2300.0:
				cc.died.disconnect(_on_died)
				critters.erase(cc); cc.queue_free()

## Resume from a SaveGame dictionary.
func load_game(d: Dictionary) -> void:
	sim = EcoSim.new()
	sim.load_dict(d["sim"])
	rng.seed = sim.seed_ * 31 + sim.tick
	world = GameWorld.new(); add_child(world); world.build(sim)
	world.set_meta("critters", critters); world.set_meta("carcasses", carcasses)
	cam = Camera2D.new(); cam.position_smoothing_enabled = true; cam.position_smoothing_speed = 7.0
	add_child(cam); cam.enabled = true
	props = PropLayer.new(); props.world = world; props.cam = cam; props.z_index = 1; world.add_child(props)
	structs = StructureLayer.new(); structs.world = world; structs.cam = cam; structs.z_index = 2; world.add_child(structs)
	_add_view_layers()
	var layer := CanvasLayer.new(); layer.layer = 10; add_child(layer)
	hud = Hud.new(); hud.play = self; layer.add_child(hud)
	Touch.active = Touch.wanted()
	Touch.reset()
	_init_aaa(layer)
	if Touch.active:
		var tc2 := TouchControls.new(); tc2.play = self; layer.add_child(tc2); touch = tc2
	_council_attach(layer)
	nemesis = NemesisLayer.attach(self, layer)
	nemesis.adopt(d.get("nemesis", {}))
	generation = d["generation"]; bloodline_id = d["bloodline"]; chronicle = d["chronicle"]; season_t = d["season_t"]; deaths = d["deaths"]; _ev_seen = d["ev_seen"]
	rep = d.get("rep", {}); searched = d.get("searched", {}); known = d.get("known", {})
	# everything the player has built up besides the world: the story, the bloodline's founder genome and breeding focus, tutorial progress, announced run events, speed
	journal = d.get("journal", []); lineage_base = d.get("lineage_base", PackedFloat32Array()); breed_focus = d.get("breed_focus", "")
	speed_idx = clampi(int(d.get("speed_idx", 0)), 0, SPEEDS.size() - 1); acted = d.get("acted", {}); hints_done = d.get("hints_done", {}); run_seen = d.get("run_seen", {}); oracle_log = d.get("oracle_log", []); play_seconds = float(d.get("play_seconds", 0.0))
	for idict in d["items"]: items.append(Item.from_dict(idict))
	for k in d["kin"]:
		var c := Critter.new()
		c.setup(k["g"], k["bp"], k["sp"], sim.species[k["sp"]]["name"], world, 0.5)
		c.id = k["id"]; Critter.next_id = maxi(Critter.next_id, c.id + 1)
		c.position = k["pos"]; c.age_s = k["age"]; c.hp = k["hp"]; c.energy = k["energy"]; c.bloodline = k["bloodline"]; c.gen = k["gen"]; c.parents = k["parents"]; c.kills = k["kills"]
		world.add_child(c); critters.append(c); c.died.connect(_on_died)
		if c.id == d["player_id"]:
			c.is_player = true; player = c
	if player == null: observer = true
	else:
		cam.position = player.position; _set_player_cam(); _apply_perks(player); _last_pos = player.position
	_spawn_around(true)


func _init_aaa(layer: CanvasLayer) -> void:
	if backdrop: return
	Profile.load_all()
	feel = Feel.new(toasts, stats)
	world.set_meta("feel", feel); world.set_meta("wevents", wevents)
	trials = Trials.pick(sim.seed_)
	hall.trials = trials; hall.stats = stats; hall.done = trials_done
	aaa = AaaLayer.new(); aaa.play = self; layer.add_child(aaa)
	Quality.tier = PerfTier.start_tier(Settings.perf_start, Quality.tier)          # a phone that had to go lighter last time starts there (apply_cap below reads the tier)
	PerfTier.apply_cap()
	if Quality.tier > 0 and not _tier_toast_shown: _tier_toast_shown = true; toasts.add("Lighter drawing: this phone ran slowly last time", "info", 5.0)
	if is_instance_valid(player): _apply_perks(player); _last_pos = player.position
	show_minimap = Touch.active

## Per frame: the AAA systems that need the player (combo and hit-stop clocks, heartbeat, run counters, world events).
func _aaa_process(dt: float) -> void:
	toasts.update(dt); banners.update(dt)
	Engine.time_scale = feel.time_scale()
	var p := player
	if is_instance_valid(p):
		if feel.update(dt, p.hp / maxf(p.hp_max, 0.01)) and sfx: sfx.play("bite", 0.25, 0.35)
		stats.add("run_seconds", dt)
		var d := p.position.distance_to(_last_pos)
		if d < 400.0: stats.add("distance", d)
		_last_pos = p.position
		var de := p.energy - _prev_energy
		if de > 0.0 and de < 0.5:
			_meal_acc += de
			if _meal_acc >= 0.25: _meal_acc -= 0.25; stats.add("meals")
		_prev_energy = p.energy
		stats.peak("generations", float(generation))
	else:
		feel.update(dt, 1.0)
	var ev := wevents.update(dt, rng)
	if ev != "": banners.add(str(WorldEvents.DEFS[ev]["name"]), str(WorldEvents.DEFS[ev]["kind"]), 4.0)
	if wevents.seen > _ev_counted: _ev_counted = wevents.seen; stats.add("events_seen")
	if not backdrop and speed_idx < 4:                  # fast-forward dips the frame rate on purpose: do not read that as a slow phone
		var up := perf.sample(dt)
		if up == 1: toasts.add("Running slowly: lighter drawing, 30 fps", "warn", 5.0)
		elif up == 2: toasts.add(_still_slow_response(), "warn", 6.0)
		if up > 0: PerfTier.note_raised(Quality.tier); Settings.save_all(); _perf_ok_t = -1.0
		elif _perf_ok_t >= 0.0:
			_perf_ok_t += dt
			if _perf_ok_t >= PerfTier.GOOD_SESSION_S:
				_perf_ok_t = -1.0
				if PerfTier.note_good_session(): Settings.save_all()
	_aaa_t += dt; _flush_t += dt
	if _aaa_t >= 1.0: _aaa_t = 0.0; _aaa_slow()
	if _flush_t >= 20.0: _flush_t = 0.0; Profile.flush()

## The frame rate stayed too low even at the lighter tier: effects go off for good measure (safe mode is the lightest setting). Returns the toast text, which says so
## when the player had switched Full effects on themselves, so a slow phone does not silently undo that choice.
func _still_slow_response() -> String:
	if Settings.safe_mode: return "Still slow: lightest drawing"
	Settings.safe_mode = true; Settings.save_all()
	return "Still slow: Full effects switched off"

## Once a second: discoveries, trials, achievements, season and age cards.
func _aaa_slow() -> void:
	if is_instance_valid(player):
		for c in critters:
			var o: Critter = c
			if not is_instance_valid(o) or o == player or not Critter.view_rect.has_point(o.position): continue
			var arch := str(sim.species[o.sp]["arch"])
			if Bestiary.note(arch, year()):
				toasts.add("New kind: " + o.sp_name, "gold", 3.5); stats.add("new_species"); stats.peak("species_seen", float(Bestiary.seen_count()))
	for t in trials:
		if not trials_done.has(str(t["id"])) and Trials.progress(t, stats) >= 1.0:
			trials_done[str(t["id"])] = true; Profile.add_marks(int(t["reward"])); stats.add("trials_done")
			toasts.add("Trial complete: %s (+%d marks)" % [t["text"], int(t["reward"])], "gold", 4.5)
	for a in Achievements.evaluate(): toasts.add("Achievement: " + str(a["name"]) + "  (+15 marks)", "gold", 4.5)
	var si := sim.tick % 4
	if si != _last_season:
		if _last_season >= 0: banners.add(["Thaw: the ground softens", "Bloom: the land is rich", "Harvest: gather what you can", "Frost: the lean months"][si], "info", 3.5)
		_last_season = si
	var mc := Doctrine.players_civ(sim, player_sp) if player_sp >= 0 else {}
	if not mc.is_empty():
		var era := int(mc.get("era", 0))
		if era != _last_era:
			if _last_era >= 0 and era > _last_era: banners.add("The Age of %s begins" % Civ.ERA_NAMES[era], "gold", 5.0)
			_last_era = era

## F2 / SNAP: hide the interface for two frames, save the picture.
func take_photo() -> void:
	if photo_hide or backdrop or not is_inside_tree(): return
	photo_hide = true
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	photo_hide = false
	var path := Photo.save(img)
	if path != "": stats.add("photos")
	toasts.add(("Photo saved: " + path) if path != "" else "Could not save the photo", "good" if path != "" else "warn", 6.0)

## The council cards (overhaul prototype, sim/council.gd + ui/council_cards.gd): the age layer dealt as choices. Added last so it sits over the touch buttons.
var council_ui: CouncilCards
func _council_attach(layer: CanvasLayer) -> void:
	if backdrop or sim == null: return
	sim.planet_flags["council"] = true
	council_ui = CouncilCards.new(); council_ui.play = self; layer.add_child(council_ui)

## The player's people (its strongest living culture) may be waiting on a doctrine choice; keys 1-3 pick among the offered.
func _choose_doctrine(idx: int) -> void:
	if not is_instance_valid(player): return
	var mine := Doctrine.players_civ(sim, player.sp)
	if mine.is_empty(): return
	var off: Array = mine.get("offer", [])
	if idx < 0 or idx >= off.size(): return
	Doctrine.adopt(sim, mine, off[idx])
	note_action("doctrine")


## Diplomacy panel keys: Up/Down choose a people, 1-5 perform an action. Returns true if the key was used.
func _diplo_key(code: int) -> bool:
	var mine := Doctrine.players_civ(sim, player_sp)
	if mine.is_empty(): return false
	var cs := Diplomacy.contacts(sim, mine)
	match code:
		KEY_UP: diplo_sel = maxi(diplo_sel - 1, 0); diplo_arm = -1; return true
		KEY_DOWN: diplo_sel = mini(diplo_sel + 1, maxi(cs.size() - 1, 0)); diplo_arm = -1; return true
		KEY_LEFT: diplo_page = 0; diplo_arm = -1; return true          # phones: the pad's < and > flip between the peoples and the actions
		KEY_RIGHT: diplo_page = 1; diplo_arm = -1; return true
		KEY_ENTER, KEY_KP_ENTER:          # phones: OK does the action that was tapped once
			if diplo_arm < 0 or cs.is_empty(): return false
			var armed := diplo_arm; diplo_arm = -1
			return _diplo_key(KEY_1 + armed)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
			if cs.is_empty(): return true
			diplo_arm = -1
			var act: Array = Diplomacy.ACTIONS[code - KEY_1]
			var res := Diplomacy.act(sim, mine, cs[mini(diplo_sel, cs.size() - 1)], act[0])
			diplo_msg = str(res["text"])
			chronicle.append(diplo_msg)
			_stinger("deal" if res["ok"] else "refused")
			return true
	return false


## Bloodline panel keys: Up/Down choose a trait, Enter/Space favour it in future litters (again to clear). Returns true if the key was used.
func _blood_key(code: int) -> bool:
	match code:
		KEY_UP: blood_sel = maxi(blood_sel - 1, 0); blood_arm = -1; return true
		KEY_DOWN: blood_sel = mini(blood_sel + 1, Lineage.FOCUS_TRAITS.size() - 1); blood_arm = -1; return true
		KEY_ENTER, KEY_SPACE:
			blood_arm = -1
			var t: String = Lineage.FOCUS_TRAITS[blood_sel]
			breed_focus = "" if breed_focus == t else t
			chronicle.append("You favour %s in your young." % Lineage.FOCUS_NAMES[t] if breed_focus != "" else "You stop steering your line.")
			return true
	return false


## A tap on a Hall row (see Hall.tap_row): the first tap chooses it, the second does it, with the same side effects as OK.
func hall_tap_row(i: int) -> void:
	var msg := hall.tap_row(i)
	if msg == "": return
	_set_senses(Settings.sense_view)          # the Hall's "Senses view" option
	toasts.add(msg, "gold", 2.5)

## A tap on a row of the open panel (Hud.panel_taps): choose a people, or perform a diplomacy action (the pad only has keys 1-5 and there are eight actions), or a Journal tab, or a Bloodline trait cell. Returns true if used.
func panel_tap(tp: Dictionary) -> bool:
	if str(tp.get("kind", "")) == "blood_cell":          # the Bloodline panel's trait cells (phones): a tap chooses, a second tap on the same one favours / clears it (it changes every later litter)
		var bi := int(tp.get("idx", -1))
		if not show_blood or bi < 0 or bi >= Lineage.FOCUS_TRAITS.size(): return false
		if blood_sel != bi or blood_arm != bi: blood_sel = bi; blood_arm = bi; return true
		return _blood_key(KEY_ENTER)
	if str(tp.get("kind", "")) == "journal_tab":
		var i := int(tp.get("idx", -1))
		if not show_journal or i < 0 or i >= Hud.JOURNAL_TABS.size(): return false
		var scope: String = str(Hud.JOURNAL_TABS[i][0])
		if scope != journal_scope: journal_scope = scope; journal_scroll = 0     # the same switch the pad's < > makes
		return true
	if not show_diplo: return false
	match str(tp.get("kind", "")):
		"diplo_sel": diplo_sel = int(tp["idx"]); diplo_msg = ""; diplo_arm = -1; diplo_page = 1; return true          # a tap on a people opens its page
		"diplo_page": diplo_page = int(tp["idx"]); diplo_msg = ""; diplo_arm = -1; return true
		"diplo_act":
			# eight actions cost wealth and can anger a people: a tap chooses one (the panel describes it), the same action tapped again does it
			var idx := int(tp["idx"])
			if diplo_arm != idx: diplo_arm = idx; diplo_msg = ""; return true
			diplo_arm = -1
			return _diplo_key(KEY_1 + idx)
	return false

## A vertical swipe on the open Journal or People panel (TouchControls.swipe_by): `steps` > 0 is the finger moving down, so earlier lines come into view (the same as UP), < 0 the other way. Returns true if used.
func panel_scroll(steps: int) -> bool:
	if show_journal: journal_scroll = maxi(journal_scroll + steps, 0); return true
	if show_people: people_scroll = clampi(people_scroll - steps * 40, 0, people_max); return true
	return false

## People panel keys: Up/Down/PageUp/PageDown scroll the body when it is taller than the panel (phones). Returns true if used.
func _people_key(code: int) -> bool:
	match code:
		KEY_UP: people_scroll = maxi(people_scroll - 40, 0); return true
		KEY_DOWN: people_scroll = mini(people_scroll + 40, people_max); return true
		KEY_PAGEUP: people_scroll = maxi(people_scroll - 160, 0); return true
		KEY_PAGEDOWN: people_scroll = mini(people_scroll + 160, people_max); return true
	return false

## Journal keys: Up/Down/PageUp/PageDown scroll, Left/Right switch between your people's story and the world's. Returns true if used.
func _journal_key(code: int) -> bool:
	match code:
		KEY_UP: journal_scroll += 1; return true
		KEY_DOWN: journal_scroll = maxi(journal_scroll - 1, 0); return true
		KEY_PAGEUP: journal_scroll += 10; return true
		KEY_PAGEDOWN: journal_scroll = maxi(journal_scroll - 10, 0); return true
		KEY_LEFT, KEY_RIGHT: journal_scope = "world" if journal_scope == "me" else "me"; journal_scroll = 0; return true
	return false
