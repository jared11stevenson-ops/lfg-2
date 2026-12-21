extends "res://tools/playtest.gd"
## v1.0 showcase recorder (reel). Run under Godot's Movie Maker, one scenario per run:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 --write-movie out.avi --fixed-fps 30 \
##     -- --tool=res://tools/reel.gd --scen=<name> --frames=<n> [--touch] [--nohud]
## Builds the scenario with the 1.0 rules and content, plays it live (the QA playtest bot drives the hero: real
## combat with the class kit, dodges, flasks), moves the camera slowly, records <n> frames after the
## "REEL START" line and quits. Setup frames are rendered with the 3D view off and cut away by tools/reel/cut.py.
## Never writes the player's save (Game.autotest stays on except where a rule needs it off; the batch script
## backs the save up around every run).

var scen := "title"
var nframes := 240
var hud_on := true
var seed_n := 1
var f0 := 0
var cam2: Camera3D = null
var keep_toasts := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scen="): scen = a.substr(7)
		elif a.begins_with("--frames="): nframes = int(a.substr(9))
		elif a == "--nohud": hud_on = false
		elif a.begins_with("--seed="): seed_n = int(a.substr(7))
	rng.seed = 7 + seed_n
	Game.touch = true
	Game.autotest = true
	main.story.quiet = true
	_go.call_deferred()

func _go() -> void:
	await get_tree().process_frame
	_fast(true)
	if has_method("_s_" + scen):
		await call("_s_" + scen)
	else:
		print("REEL unknown scenario ", scen)
	print("REEL DONE ", scen)
	get_tree().quit()

# ------------------------------------------------------------------ helpers
func _fast(on: bool) -> void:
	get_viewport().disable_3d = on

func _wait(s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().process_frame
		t += get_process_delta_time()

## Start the clip: 3D back on, HUD per flag, mark the frame the cut starts from.
func _start() -> void:
	_fast(false)
	_hud(hud_on)
	await get_tree().process_frame
	_no_toasts()
	f0 = Engine.get_frames_drawn()
	print("REEL START %d" % f0)

func _hud(on: bool) -> void:
	if main.hud and is_instance_valid(main.hud): main.hud.visible = on
	for n in main.ui.get_children():
		if n is SiegeHud: n.visible = on
	for n in main.get_children():
		if n is TouchControls:
			for c in n.get_children():
				if c is CanvasItem: c.visible = on
				elif c is CanvasLayer: c.visible = on
			if n is CanvasLayer: n.visible = on

## Feat toasts earned by the set-up (every survivor rescued at once) are not part of the clip.
func _no_toasts() -> void:
	if keep_toasts: return
	Endless.toasts.clear()
	if main.hud and is_instance_valid(main.hud) and main.hud.toasts:
		for c in main.hud.toasts.get_children(): c.queue_free()

func _left() -> int:
	return nframes - (Engine.get_frames_drawn() - f0)

## A character fitted out for `tier` the way the QA gauntlet does it (level, gear, passives, survivors, buildings).
func _char(cls: String, tier: int, extra_lvl: int = 1) -> void:
	Game.new_profile()
	Game.new_character(cls, "Thorne", false)
	var c = Game.ch()
	var lvl = Data.area_level(tier) + extra_lvl
	while c.level < lvl: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.tier_max = tier
	Game.profile.intro_seen = true
	Game.profile.story = {"v": 1, "ch": 2 + mini(tier, 5), "step": 0, "seen": ["intro", "ch2_open", "ch3_open", "ch4_open", "ch5_open", "ch6_open", "siege_first", "siege_boss"], "hints": [], "walked": [], "tiers": {}, "extracts": 6, "known": []}
	for sid in Data.survivors: Game.rescue(sid)
	for b in ["forge", "infirmary", "workshop", "circle", "lab", "kitchen", "tower"]: Game.profile.buildings[b] = mini(1 + tier / 3, 3)
	var r = RandomNumberGenerator.new(); r.seed = hash(cls + str(tier) + str(seed_n))
	for k in 8:
		Game.add_item(Items.generate(maxi(1, lvl - 1), r, "rare" if k % 3 == 0 else "magic"), false)
	Endless.check(true)
	Endless.toasts.clear()

func _gear_up() -> void:
	var p: Player = Game.player
	p.bot = true
	_equip_upgrades(p)
	var c = Game.ch()
	var n := 0
	while c.points > 0 and n < 60:
		var id = _best_passive(p)
		if id < 0: break
		Game.allocate(id); n += 1
	p.recalc()
	p.hp = p.max_hp

func _road(biome: String, tier: int, mods: Array = []) -> Dictionary:
	return {"name": "The Long Return", "biome": biome, "tier": tier, "mods": mods, "seed": (hash(biome) + seed_n * 7919) & 0xffffff, "rumor": ""}

## Bot state for a clip, as _play_run sets it up.
func _bot_init() -> void:
	dun = Game.world
	var p: Player = Game.player
	p.bot = true
	visited = {}; room_dmg = {}; cur_room = -1; dodge_seen = {}; enemy_first_hit = {}; enemy_track = {}
	flask_uses = 0; dashes = 0; boss_engaged_t = -1.0; boss_dmg_taken = 0.0; shots_taken = {}; dodges = 0; hits_taken = 0
	wp_path = []; wp_goal = Vector3.INF
	last_hp = p.hp
	last_prog_pos = p.global_position; last_prog_t = t_game
	rd = {"class": p.class_id, "run": 0, "biome": "", "tier": 0, "mods": [], "area_lvl": 0,
		"lvl_start": 0, "boss": "", "result": "?", "time": 0.0, "kills": 0,
		"dmg_taken": 0.0, "flasks": 0, "rooms": {}, "boss_ttk": -1.0, "boss_dmg_taken": 0.0, "chests": 0, "cages": 0, "notes": 0, "shrines": 0,
		"items_picked": 0, "death_by": "", "teleports": 0, "max_hp": p.max_hp, "weapon_dps": 0.0}

## Keep the hero standing for the camera (the clip is about the fight, not a death screen).
func _keep_alive(p: Player) -> void:
	_no_toasts()
	if p.hp < p.max_hp * 0.4: p.hp = p.max_hp * 0.75
	if p.spirit < p.max_spirit * 0.3: p.spirit = p.max_spirit * 0.7

## Smoother camera than the QA bot: follow the fight without the wobble.
func _face_cam(p: Player, d: Vector3, rate: float) -> void:
	if d.length() < 0.05: return
	var want = atan2(-d.x, -d.z)
	p.yaw = lerp_angle(p.yaw, want, clampf(rate * 0.35, 0.0, 1.0))
	if p.cam_pivot: p.cam_pivot.rotation = Vector3(p.pitch, p.yaw, 0)

## Play the dungeon live with the bot for the clip. Camera arm eases from arm0 to arm1.
func _fight_clip(arm0: float = 6.2, arm1: float = 5.0, preroll: float = 1.5) -> void:
	_bot_init()
	var p: Player = Game.player
	var t := 0.0
	while t < preroll:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		_close_panels()
		if is_instance_valid(p) and p.alive: _bot_tick(p, get_physics_process_delta_time()); _keep_alive(p)
	await _start()
	var fr0 := Engine.get_frames_drawn()
	while _left() > 0:
		await get_tree().physics_frame
		if main.panel and is_instance_valid(main.panel): _close_panels()
		if not is_instance_valid(p): break
		var k := clampf(float(Engine.get_frames_drawn() - fr0) / float(maxi(1, nframes)), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		if p.cam_arm: p.cam_arm.spring_length = lerpf(arm0, arm1, k)
		if p.alive:
			_bot_tick(p, get_physics_process_delta_time())
			_keep_alive(p)

## Put the hero a few metres from the biggest pack (ignoring the boss), facing it.
func _near_pack(dist: float = 7.0, max_from_start: float = 1e9) -> void:
	var p: Player = Game.player
	var best = null; var bn := -1
	var foes = get_tree().get_nodes_in_group("enemies").filter(func(e): return e is Enemy and not (e is Boss) and e.alive)
	for e in foes:
		if e.global_position.distance_to(p.global_position) > max_from_start: continue
		var n := 0
		for f in foes:
			if f.global_position.distance_to(e.global_position) < 7.0: n += 1
		if n > bn: bn = n; best = e
	if best == null: return
	var path = dun.find_path(best.global_position, p.global_position) if dun else []
	var spot: Vector3 = best.global_position + Vector3(0, 0, dist)
	if path.size() > 0:
		var acc := 0.0
		for i in range(1, path.size()):
			acc += path[i].distance_to(path[i - 1])
			spot = path[i]
			if acc >= dist: break
	p.global_position = Vector3(spot.x, 0.1, spot.z)
	var to = best.global_position - p.global_position
	p.yaw = atan2(-to.x, -to.z)
	if p.cam_pivot: p.cam_pivot.rotation = Vector3(p.pitch, p.yaw, 0)

func _free_cam(parent: Node) -> Camera3D:
	cam2 = Camera3D.new(); cam2.fov = 55.0; cam2.far = 220.0
	parent.add_child(cam2)
	cam2.make_current()
	return cam2

## A slow camera move: position and look-at eased between two keys over the clip.
func _move_clip(a_pos: Vector3, b_pos: Vector3, a_look: Vector3, b_look: Vector3, tick: Callable = Callable()) -> void:
	await _start()
	var fr0 := Engine.get_frames_drawn()
	while _left() > 0:
		var k := clampf(float(Engine.get_frames_drawn() - fr0) / float(maxi(1, nframes)), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		if cam2:
			cam2.global_position = a_pos.lerp(b_pos, k)
			cam2.look_at(a_look.lerp(b_look, k), Vector3.UP)
		if tick.is_valid(): tick.call(k)
		await get_tree().process_frame

# ------------------------------------------------------------------ scenarios
func _s_title() -> void:
	main.show_title()
	await _wait(0.5)
	await _start()
	while _left() > 0: await get_tree().process_frame

## Combat with one calling in one wood (HUD on).
func _combat(cls: String, biome: String, tier: int, arm0 := 6.4, arm1 := 5.2, mods: Array = []) -> void:
	_char(cls, tier)
	Kindred.choose("")
	main.go_run(_road(biome, tier, mods))
	await frames(3)
	dun = Game.world
	_gear_up()
	_near_pack(8.0)
	await _fight_clip(arm0, arm1, 1.2)

func _s_c_nazarite() -> void: await _combat("nazarite", "pines", 2)
func _s_c_prophet() -> void: await _combat("prophet", "crypt", 2)
func _s_c_horseman() -> void: await _combat("horseman", "flesh", 3)
func _s_c_watchman() -> void: await _combat("watchman", "site", 3)
func _s_c_shepherd() -> void: await _combat("shepherd", "barrow", 4)
func _s_c_exorcist() -> void: await _combat("exorcist", "parish", 4)
func _s_c_judge() -> void: await _combat("judge", "pines", 3)

## The woods without a fight: the hero walks the road, HUD off, a high slow follow.
func _s_woods() -> void:
	_char("watchman", 2)
	main.go_run(_road("pines", 2))
	await frames(3)
	dun = Game.world
	_gear_up()
	for e in get_tree().get_nodes_in_group("enemies"): if e is Enemy: e.asleep = true
	_bot_init()
	var p: Player = Game.player
	for i in 40:
		await get_tree().physics_frame
		_bot_tick(p, get_physics_process_delta_time())
	await _start()
	var fr0 := Engine.get_frames_drawn()
	while _left() > 0:
		await get_tree().physics_frame
		var k := clampf(float(Engine.get_frames_drawn() - fr0) / float(maxi(1, nframes)), 0.0, 1.0)
		p.cam_arm.spring_length = lerpf(8.0, 6.5, k)
		_bot_tick(p, get_physics_process_delta_time())

## The refuge by day: a slow crane over the hearth and the buildings (HUD off).
func _s_refuge() -> void:
	_char("nazarite", 3)
	for b in Data.buildings: Game.profile.buildings[b] = 2
	main.go_refuge(false)
	await frames(3)
	_close_panels()
	var r = Game.world
	if r.has_method("set_time_of_day"): r.set_time_of_day(0.25)
	_free_cam(r)
	await _wait(0.4)
	await _move_clip(Vector3(-14, 7.5, 22), Vector3(-4, 5.0, 16), Vector3(0, 1.0, 0), Vector3(2, 1.2, 0))

## The milepost's road picker over the refuge (the roads that return).
func _s_milepost() -> void:
	_char("prophet", 4)
	main.go_refuge(false)
	await frames(3)
	_close_panels()
	_gear_up()
	await _wait(0.5)
	main.open_roads()
	await _start()
	while _left() > 0: await get_tree().process_frame

## A boss fight (gauntlet set-up: trash cleared, the hero a few rooms short of the hall).
func _boss(cls: String, bid: String, tier: int = 0, preroll := 6.0, arm0 := 7.0, arm1 := 5.8) -> void:
	var bdef: Dictionary = Data.bosses[bid]
	var biome: String = bdef.biome
	if tier <= 0: tier = {"pines": 1, "crypt": 2, "flesh": 2, "site": 3, "barrow": 4, "parish": 5, "orchard": 5, "mill": 6}.get(biome, 2)
	_char(cls, tier, 3)
	Kindred.choose("")
	main.go_run(_road(biome, tier))
	await frames(3)
	dun = Game.world
	_gear_up()
	var p: Player = Game.player
	if dun.boss == null or dun.boss.bid != bid:
		var old = dun.boss
		if old: old.queue_free()
		var nb = Boss.new()
		dun.add_child(nb)
		nb.setup_boss(bid, dun.area_lvl + 2, dun.boss_room_center)
		dun._collide_with_props(nb)
		dun.boss = nb
		await frames(1)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and not (e is Boss) and e.global_position.distance_to(dun.boss_room_center) > 18.0: e.queue_free()
	var path = dun.find_path(dun.boss_room_center, p.global_position)
	var spot = path[mini(9, path.size() - 1)] if path.size() > 0 else dun.boss_room_center + Vector3(0, 0, 12)
	p.global_position = Vector3(spot.x, 0.1, spot.z)
	var to = dun.boss_room_center - p.global_position
	p.yaw = atan2(-to.x, -to.z)
	await frames(2)
	gauntlet_mode = true
	await _fight_clip(arm0, arm1, preroll)

func _s_b_moon() -> void: await _boss("nazarite", "moon_alpha")
func _s_b_antlered() -> void: await _boss("judge", "antlered_one")
func _s_b_count() -> void: await _boss("exorcist", "pale_count")
func _s_b_maw() -> void: await _boss("horseman", "maw_of_many")
func _s_b_custodian() -> void: await _boss("watchman", "keeper_of_site")
func _s_b_stone() -> void: await _boss("judge", "mother_of_stone")
func _s_b_tally() -> void: await _boss("prophet", "tally_keeper")
func _s_b_orchardist() -> void: await _boss("nazarite", "orchardist")
func _s_b_millwife() -> void: await _boss("shepherd", "millwife")

## A night siege at the refuge, live: wards placed, survivors at their posts, waves at the palisade.
func _siege(night: int, preroll: float) -> void:
	Game.autotest = false   # Siege.due() is off under autotest
	var tier := 3
	_char("judge", tier, 2)
	Game.profile.buildings["wall"] = 2
	for b in ["forge", "infirmary", "workshop", "circle", "lab", "kitchen", "tower"]: Game.profile.buildings[b] = 2
	Game.profile.mats = {"timber": 30, "iron": 20, "ichor": 4, "salt": 10, "cloth": 8, "residue": 0}
	Game.profile.siege.count = night
	Game.profile.siege.next_in = 0
	main.go_refuge()
	await frames(3)
	_close_panels()
	_gear_up()
	var sg: Siege = Siege.current
	if sg == null:
		print("REEL siege did not start"); return
	var p: Player = Game.player
	s_rec = {"wards": []}
	var t := 0.0
	var fought := 0.0
	# dusk and prep at speed (3D off), then the waves; the clip starts once the fight has been going `preroll` s
	while is_instance_valid(sg) and sg.phase not in ["dawn", "done"]:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		if main.panel and is_instance_valid(main.panel): _close_panels(); continue
		if sg.phase == "dusk": continue
		if sg.phase == "prep":
			_siege_wards(sg)
			sg.ready_up()
			continue
		if not p.alive: continue
		_keep_alive(p)
		_siege_tick(p, sg, dt)
		fought += dt
		if night % 3 == 2:
			# the clip is about The Knocker: call it to the first gate now, then let it come on for a few seconds
			if sg.boss == null and sg.phase == "wave":
				sg.spawn("knocker", 0, true)
				var gp: Vector3 = sg.gates[0]
				p.global_position = gp.lerp(sg.hearth.global_position, 0.3) + Vector3(0, 0.1, 0)
				var tg = gp - p.global_position
				p.yaw = atan2(-tg.x, -tg.z)
				fought = 0.0
			if sg.boss and is_instance_valid(sg.boss) and fought > preroll: break
			if fought > 60.0: break
		elif fought >= preroll:
			var close := sg.enemies.filter(func(e): return is_instance_valid(e) and e.alive and e.global_position.distance_to(p.global_position) < 7.0).size()
			if close >= 2 or fought > preroll + 40.0: break
		if t > 240.0: break
	# a free camera inside the palisade, looking out at the busiest gate (the Knocker's on a boss night), easing in
	var gi := 0
	if night % 3 != 2:
		var bn := -1
		for i in sg.gates.size():
			var n := sg.enemies.filter(func(e): return is_instance_valid(e) and e.alive and e.global_position.distance_to(sg.gates[i]) < 12.0).size()
			if n > bn: bn = n; gi = i
	var gate: Vector3 = sg.gates[gi]
	var home: Vector3 = sg.hearth.global_position
	var side: Vector3 = Vector3(gate.z, 0, -gate.x).normalized()
	_free_cam(Game.world)
	cam2.fov = 58.0
	var a_pos: Vector3 = gate.lerp(home, 0.62) + side * 3.0 + Vector3(0, 5.2, 0)
	var b_pos: Vector3 = gate.lerp(home, 0.44) + side * 2.0 + Vector3(0, 3.6, 0)
	var look_y := 3.2 if night % 3 == 2 else 1.2
	var a_look: Vector3 = gate.lerp(home, 0.08) + Vector3(0, look_y, 0)
	var b_look: Vector3 = gate + Vector3(0, look_y + 0.4, 0)
	await _start()
	for n in main.get_children():
		if n is TouchControls: n.visible = false
	var fr0 := Engine.get_frames_drawn()
	while _left() > 0 and is_instance_valid(sg):
		await get_tree().physics_frame
		if main.panel and is_instance_valid(main.panel): _close_panels()
		var k := clampf(float(Engine.get_frames_drawn() - fr0) / float(maxi(1, nframes)), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		cam2.global_position = a_pos.lerp(b_pos, k)
		cam2.look_at(a_look.lerp(b_look, k), Vector3.UP)
		if p.alive and sg.phase not in ["dawn", "done"]:
			_siege_tick(p, sg, get_physics_process_delta_time()); _keep_alive(p)

func _s_siege() -> void: await _siege(0, 30.0)
func _s_knocker() -> void: await _siege(2, 5.0)

## v0.6: a mastered kit with relics (rank-5 forms and uniques with visible effects).
func _s_mastery() -> void:
	_char("nazarite", 4, 3)
	var c = Game.ch()
	Mastery.ensure(c)
	var th = Mastery.thresholds()
	for sid in c.known:
		var me0 = Mastery.entry(c, sid)
		me0.xp = float(th[4]) + 10.0; me0.rank = 5
	Mastery.invalidate()
	for sid in c.known:
		var pend = Mastery.pending(c, sid)
		var g := 0
		while pend > 0 and g < 4:
			var opts = Mastery.options(sid, pend)
			Mastery.choose(c, sid, pend, opts[(pend + g) % opts.size()].id)
			pend = Mastery.pending(c, sid); g += 1
	for k in ["u_dagon_pillar", "u_gaza_doors", "u_jawbone_ass"]:
		if Data.items.uniques.has(k): Game.add_item(Items.make_unique(k, Data.area_level(4) + 2, Game.rng), false)
	for pid in ["s_nz_head", "s_nz_chest"]:
		var it = Items.make_set_piece(pid, Game.rng)
		if it: Game.add_item(it, false)
	Kindred.choose("")
	main.go_run(_road("barrow", 4))
	await frames(3)
	dun = Game.world
	_gear_up()
	# wear the relics whatever the scorer thinks (the clip is about how they look)
	var p: Player = Game.player
	for it in c.bag.duplicate():
		if typeof(it) == TYPE_DICTIONARY and (str(it.get("rarity", "")) in ["unique", "set"]):
			if Game.has_method("equip"): Game.equip(it)
	p.recalc(); p.hp = p.max_hp
	_near_pack(8.0)
	await _fight_clip(6.2, 5.0, 1.2)

## The skills panel with mastery bars and a branch choice (UI, over the refuge).
func _s_mastery_ui() -> void:
	_char("nazarite", 3, 3)
	var c = Game.ch()
	Mastery.ensure(c)
	var th = Mastery.thresholds()
	c.mastery.jaw_cleave = {"xp": float(th[2]) + 700.0, "rank": 3, "branch3": "", "branch5": ""}
	c.mastery.pillars_down = {"xp": float(th[4]) + 10.0, "rank": 5, "branch3": "aftershocks", "branch5": "temple_falls"}
	main.go_refuge()
	await frames(3)
	_close_panels()
	await _wait(0.5)
	MasteryUi.open_branch(main, "jaw_cleave", 3)
	await _start()
	while _left() > 0: await get_tree().process_frame

## v0.7 Ashwick proper: a slow move across the square (HUD off), townsfolk going about.
func _s_town() -> void:
	_char("shepherd", 3)
	Game.autotest = false
	main.go_town()
	await frames(3)
	_close_panels()
	Game.autotest = true
	var w = Game.world
	var p: Player = Game.player
	var c0: Vector3 = p.global_position
	_free_cam(w)
	await _wait(0.6)
	await _move_clip(c0 + Vector3(-9, 6.5, 10), c0 + Vector3(3, 4.5, 8), c0 + Vector3(-2, 1.5, -14), c0 + Vector3(4, 1.8, -16))

func _s_questlog() -> void:
	_char("shepherd", 3)
	for i in 4:
		for npc in Quests.folk(): main.talk_townsfolk(npc); await frames(1); _close_panels()
	main.go_refuge()
	await frames(3)
	_close_panels()
	await _wait(0.4)
	main.open_quests()
	await _start()
	while _left() > 0: await get_tree().process_frame

## v0.8 Deeper Woods
func _s_orchard() -> void: await _combat("judge", "orchard", 5)
func _s_mill() -> void:
	_char("exorcist", 5)
	Kindred.choose("")
	main.go_run(_road("mill", 5))
	await frames(3)
	dun = Game.world
	_gear_up()
	_near_pack(8.0)
	if dun.has_method("set_water_level"): dun.set_water_level(0.15, 0.1)
	_bot_init()
	await _fight_clip(6.6, 5.4, 1.0)

func _s_mill_rise() -> void:
	_char("exorcist", 5)
	Kindred.choose("")
	main.go_run(_road("mill", 5))
	await frames(3)
	dun = Game.world
	_gear_up()
	for e in get_tree().get_nodes_in_group("enemies"): if e is Enemy: e.asleep = true
	var p: Player = Game.player
	if dun.has_method("set_water_level"): dun.set_water_level(0.1, 0.1)
	await _wait(0.5)
	p.cam_arm.spring_length = 7.5
	await _start()
	var fr0 := Engine.get_frames_drawn()
	var rose := false
	while _left() > 0:
		await get_tree().process_frame
		var f := Engine.get_frames_drawn() - fr0
		if f > 20 and not rose and dun.has_method("set_water_level"):
			rose = true; dun.set_water_level(1.1, 3.0)
		p.yaw += 0.0025
		if p.cam_pivot: p.cam_pivot.rotation = Vector3(p.pitch, p.yaw, 0)

## v0.9 Kindred: a companion fights beside you.
func _kin(sid: String, cls: String, biome: String, tier: int) -> void:
	_char(cls, tier)
	Kindred.add_xp(sid, 1200)
	Kindred.choose(sid)
	main.go_run(_road(biome, tier))
	await frames(3)
	dun = Game.world
	_gear_up()
	_near_pack(9.0)
	await frames(2)
	var kc = Kindred.current
	if kc and is_instance_valid(kc):
		kc.global_position = Game.player.global_position + Vector3(1.6, 0.0, 1.2)
	await _fight_clip(7.0, 5.6, 1.4)

func _s_kin_blacksmith() -> void: await _kin("blacksmith", "prophet", "crypt", 3)
func _s_kin_scout() -> void: await _kin("scout", "nazarite", "flesh", 3)
func _s_kin_occultist() -> void: await _kin("occultist", "horseman", "barrow", 4)

## v0.95 The Endless Count
func _endless_profile() -> void:
	_char("watchman", 5, 2)
	Game.profile.ended = true
	Game.profile.cycle = 2
	var e = Endless.st()
	for bid in ["antlered_one", "moon_alpha", "pale_count", "maw_of_many", "tally_keeper"]: Game.profile.bosses[bid] = 1
	var i := 0
	for cid in Data.creatures:
		i += 1
		if i % 4 == 0: continue
		e.seen[cid] = 3 + i % 7
		if i % 5 != 0: e.slain[cid] = (i * 13) % 90 + 1
	var k := 0
	for uid in Data.items.uniques:
		k += 1
		if k % 3 == 0: e.found.uniques.append(uid)
	for vid in Data.verses.keys().slice(0, 9): e.found.verses.append(vid)
	for id in Data.codex_order.slice(0, 14): Game.profile.codex.append(id)
	e.stats.extracts = 14
	Game.profile.total_kills = 640
	Game.profile.siege.next_in = 9
	Endless.choose(Endless.offer()[0])
	Endless.sync_points()
	Endless.check(true)
	Endless.record_weekly(Endless.iso_week().key, 1840, 61, 512, true)
	for w in [["2026-W50", 1420, true], ["2026-W49", 610, false], ["2026-W47", 2210, true], ["2026-W46", 980, true]]:
		Endless.record_weekly(w[0], w[1], w[1] / 30, 600, w[2])

func _s_picker() -> void:
	_endless_profile()
	main.go_refuge()
	await frames(3)
	main._close_panel()
	await _wait(0.6)
	main.open_roads()
	await _start()
	while _left() > 0: await get_tree().process_frame

func _s_weekly() -> void:
	_endless_profile()
	Endless.choose(Endless.offer()[1])
	main.go_refuge()
	await frames(3)
	main._close_panel()
	await _wait(0.6)
	main.open_roads()
	await _start()
	while _left() > 0: await get_tree().process_frame

func _s_book() -> void:
	_endless_profile()
	Endless.choose(Endless.offer()[1])
	main.go_refuge()
	await frames(3)
	main._close_panel()
	await _wait(0.6)
	var pages: Array = CollectionUi.PAGES
	CollectionUi.open(main, pages[0][0])
	await _start()
	var per := nframes / maxi(1, mini(3, pages.size()))
	var shown := 0
	while _left() > 0:
		await get_tree().process_frame
		var want: int = mini((nframes - _left()) / maxi(1, per), mini(3, pages.size()) - 1)
		if want != shown:
			shown = want
			main._close_panel()
			CollectionUi.open(main, pages[shown][0])

func _s_endless_run() -> void:
	_endless_profile()
	Endless.choose(Endless.offer()[1])
	var road = Endless.weekly_road()
	main.go_run(road)
	await frames(3)
	dun = Game.world
	_gear_up()
	_near_pack(8.0)
	await _fight_clip(6.4, 5.2, 1.2)

## v1.0 the Dawn Road: the group walks out of the dark toward first light (HUD off).
func _dawn_setup() -> DawnRoad:
	Game.new_profile()
	Game.new_character("nazarite", "Thorne", false)
	Game.profile.intro_seen = true
	for sid in Data.survivors: Game.rescue(sid)
	Game.profile.story = {"v": 1, "ch": 8, "step": 0, "seen": main.story.data.scenes.keys(), "hints": main.story.data.hints.keys(), "walked": [], "tiers": {}, "extracts": 20, "known": Game.profile.survivors.duplicate()}
	main.story.quiet = false
	var d: DawnRoad = main.story.start_dawn(false)
	return d

func _s_dawn() -> void:
	var d := _dawn_setup()
	await _wait(0.6)
	var at := 60.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="): at = float(a.substr(5))
	d.jump_to(at)
	var p: Player = d.player
	d.autowalk = true
	await _wait(1.0)
	_hud(false)
	# a free camera that walks with the group: behind and above, looking down the road toward the light
	_free_cam(d)
	cam2.fov = 50.0
	await _start()
	var fr0 := Engine.get_frames_drawn()
	while _left() > 0:
		await get_tree().process_frame
		var k := clampf(float(Engine.get_frames_drawn() - fr0) / float(maxi(1, nframes)), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var s: float = d.project(p.global_position).x
		var tg: Vector3 = d.tangent(s); var rt: Vector3 = d.right(s)
		var base: Vector3 = d.at(s)
		cam2.global_position = base - tg * lerpf(8.5, 6.5, k) + rt * lerpf(2.2, 1.2, k) + Vector3(0, lerpf(3.6, 2.6, k), 0)
		cam2.look_at(base + tg * 10.0 + Vector3(0, 1.2, 0), Vector3.UP)

## The ending cinematic from a given second (--at=), letterboxed by the game itself.
func _s_ending() -> void:
	var d := _dawn_setup()
	await _wait(0.6)
	var at := 44.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="): at = float(a.substr(5))
	var p: Player = d.player
	p.input_enabled = true
	d.jump_to(d.L - 8.5)
	var g := 0
	while d.ending == null and g < 600:
		await get_tree().process_frame; g += 1
	var e: Ending = d.ending
	if e == null:
		print("REEL no ending"); return
	p.global_position = d.end_frame().base + Vector3(0, 0.05, 0)
	e.seek(at)
	await _wait(0.3)
	e.seek(at)
	_hud(false)
	if e._skip: e._skip.visible = false
	await _start()
	while _left() > 0: await get_tree().process_frame
