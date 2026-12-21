extends Node
## QA playtest bot. Plays real runs through main.gd's flow like a (mediocre) phone player:
## new character -> refuge -> milepost -> road -> rooms (dungeon AStar) -> fights with the class kit and
## flasks -> loot, chests, cages, notes, shrines -> boss -> extract or die -> refuge: equip, passives,
## spend silver/materials, save/load round trip -> next road.
##
## Run (headless, fast):  godot --headless --path . --fixed-fps 60 -- --tool=res://tools/playtest.gd --touch
##       --classes=nazarite,judge --runs=3 --tag=a
## Rendered with screenshots (slow): xvfb-run ... --resolution 2340x1080 --fixed-fps 30 -- --tool=... --shots
## Other args: --gauntlet=<boss_id>,<boss_id> (boss fights only, char levelled for that tier),
##   --level=N --tier=N (gauntlet), --maxrun=SECONDS (game time per road, default 600), --skill=0..1 (dodge chance)
## Night sieges (v0.5): --siege=N plays N nights per class at the refuge (char levelled for --tier, default 2;
##   --wall=0..3 palisade tier, default 1; --level=N; --siege_from=K starts at night K+1, e.g. 2 = a boss night). Every third night is a boss night (The Knocker).
##   Campaign runs also play any siege that falls due between roads.
## Output: QA lines on stdout, JSON summary at /tmp/qa/<tag>.json, screenshots /tmp/qa/*.png.

var main
var out_dir := "/tmp/qa"
var tag := "pt"
var classes: Array = []
var runs_per_class := 3
var shots := false
var shots_3d := false     # --shots3d: keep 3D on all the time (slow, for watching)
var max_run := 600.0
var dodge_skill := 0.55
var gauntlet: Array = []
var gauntlet_mode := false
var full_roads: Array = []   # v0.8 --roads=orchard,mill: a geared character for --tier walks a whole road there (--mods=a,b)
var road_mods: Array = []
var full_road := false
var verbose := false
var g_level := 0
var g_tier := 0
var siege_nights := 0
var quests_on := true      # v0.7: visit Ashwick proper between roads (take / hand in quests, claim bounties); --noquests turns it off
var s_wall := 1
var s_from := 0
var kin_mode := "auto"     # v0.9 --kin=auto|none|<sid>[,<sid>]: who walks with the bot (auto rotates through the available)
var kin_n := 0
var report := {"sieges": [], "runs": [], "stuck": [], "enemy_stuck": [], "ttk": {}, "dmg_src": {}, "events": [], "biomes": {}, "bosses": {}, "saveload": []}
var rng := RandomNumberGenerator.new()
var shot_n := 0
var rd: Dictionary = {}          # current run record
var _summary = null
var t_game := 0.0

const PROFILE := {
	"nazarite": {"keep": 1.8, "ranged": false}, "judge": {"keep": 1.7, "ranged": false}, "horseman": {"keep": 2.0, "ranged": false},
	"exorcist": {"keep": 6.5, "ranged": true}, "shepherd": {"keep": 8.5, "ranged": true}, "watchman": {"keep": 9.5, "ranged": true},
	"prophet": {"keep": 9.0, "ranged": true},
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.seed = 7
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--classes="): classes = Array(a.substr(10).split(","))
		elif a.begins_with("--runs="): runs_per_class = int(a.substr(7))
		elif a.begins_with("--tag="): tag = a.substr(6)
		elif a == "--shots": shots = true
		elif a == "--noquests": quests_on = false
		elif a == "--verbose": verbose = true
		elif a == "--shots3d": shots = true; shots_3d = true
		elif a.begins_with("--maxrun="): max_run = float(a.substr(9))
		elif a.begins_with("--skill="): dodge_skill = float(a.substr(8))
		elif a.begins_with("--gauntlet="): gauntlet = Array(a.substr(11).split(","))
		elif a.begins_with("--roads="): full_roads = Array(a.substr(8).split(","))
		elif a.begins_with("--mods="): road_mods = Array(a.substr(7).split(","))
		elif a.begins_with("--level="): g_level = int(a.substr(8))
		elif a.begins_with("--tier="): g_tier = int(a.substr(7))
		elif a.begins_with("--seed="): rng.seed = int(a.substr(7))
		elif a.begins_with("--siege="): siege_nights = int(a.substr(8))
		elif a.begins_with("--mastery="): mastery_preset = int(a.substr(10))   # v0.6: start every known skill at this rank
		elif a.begins_with("--wall="): s_wall = int(a.substr(7))
		elif a.begins_with("--siege_from="): s_from = int(a.substr(13))
		elif a.begins_with("--kin="): kin_mode = a.substr(6)
		elif a.begins_with("--path="): path_pick = int(a.substr(7))   # v1.0.3: 0 / 1 = always the calling's first / second Path
	if classes.is_empty(): classes = Data.class_order.duplicate()
	Skills.dmg_log_on = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.touch = true
	if shots and not shots_3d: get_viewport().disable_3d = true
	_main_loop()

func _process(dt: float) -> void:
	t_game += dt

func log_q(s: String) -> void:
	print("QA %7.1f %s" % [t_game, s])

func ev(kind: String, txt: String) -> void:
	report.events.append({"t": t_game, "kind": kind, "txt": txt})
	log_q("[%s] %s" % [kind, txt])

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func secs(s: float) -> void:
	var end = t_game + s
	while t_game < end: await get_tree().physics_frame

## In --shots mode the 3D view is off between milestones (llvmpipe renders ~4 fps at 2340x1080);
## it is switched on for a few frames per screenshot so lights/fog/particles settle.
func shot(name: String) -> void:
	if not shots: return
	get_viewport().disable_3d = false
	for i in 4: await get_tree().process_frame
	if not shots_3d: pass
	shot_n += 1
	var path = "%s/%s_%02d_%s.png" % [out_dir, tag, shot_n, name]
	get_viewport().get_texture().get_image().save_png(path)
	log_q("shot " + path)
	if not shots_3d: get_viewport().disable_3d = true

# ======================================================================= driver
func _main_loop() -> void:
	await frames(2)
	if siege_nights > 0:
		for c in classes: await _siege_campaign(c)
	elif not gauntlet.is_empty():
		for c in classes:
			for bid in gauntlet: await _gauntlet(c, bid)
	elif not full_roads.is_empty():
		full_road = true
		for c in classes:
			for k in runs_per_class:
				for b in full_roads: await _gauntlet(c, Data.biomes[b].bosses[0], k)
	else:
		for c in classes: await _campaign(c)
	_write_report()
	log_q("PLAYTEST DONE")
	get_tree().quit()

func _write_report() -> void:
	var f = FileAccess.open("%s/%s.json" % [out_dir, tag], FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	# compact digest
	for r in report.runs:
		log_q("RUN %s" % JSON.stringify(_digest(r)))
	for sr in report.sieges:
		log_q("SIEGE %s" % JSON.stringify(sr))
	for k in report.ttk:
		var a: Array = report.ttk[k]
		var s = 0.0
		for v in a: s += v
		log_q("TTK %-16s n=%3d avg=%.2fs" % [k, a.size(), s / maxf(a.size(), 1)])
	var ks = report.dmg_src.keys()
	ks.sort_custom(func(x, y): return report.dmg_src[x] > report.dmg_src[y])
	for k in ks.slice(0, 15): log_q("DMGSRC %-16s %d" % [k, int(report.dmg_src[k])])

func _digest(r: Dictionary) -> Dictionary:
	var d = r.duplicate()
	d.erase("rooms")
	return d

func _close_panels() -> void:
	if main.panel and is_instance_valid(main.panel):
		var acc = _find_button(main.panel, "Accept")
		if acc:
			acc.pressed.emit()
		else:
			main._close_panel()

func _find_button(n: Node, txt: String) -> Button:
	for c in n.find_children("*", "Button", true, false):
		if c.text == txt: return c
	return null

# ======================================================================= campaign
func _campaign(cls: String) -> void:
	log_q("===== CLASS %s =====" % cls)
	Game.new_profile()
	Game.new_character(cls, "QA " + cls, false)
	main.go_refuge(true)
	await frames(3)
	await shot("%s_refuge_intro" % cls)
	_close_panels()
	await frames(2)
	for i in runs_per_class:
		if Game.profile.char.is_empty(): break
		await _refuge_phase(cls, i)
		await _town_phase(cls)
		var road = Game.gen_roads()[0] if int(Game.profile.get("runs", 0)) == 0 else _pick_road()
		await _walk_to_milepost()
		_kin_pick()
		main.go_run(road)
		await _play_run(cls, i, road)
		await _after_run(cls)
	report[cls + "_final"] = {"level": Game.ch().get("level", 0), "tier_max": Game.profile.tier_max, "silver": Game.profile.silver, "deaths": Game.profile.deaths}
	if quests_on and not Game.profile.is_empty():
		var qs = Quests.st()
		var act = {}
		for d in Quests.active_defs(): act[d.id] = Quests.progress_text(d)
		report[cls + "_quests"] = {"done": qs.done.duplicate(), "active": act, "bounties_claimed": Quests.bounties().filter(func(b): return b.claimed).size(), "town_visits": int(qs.town_visits)}
		log_q("QUESTS %s %s" % [cls, JSON.stringify(report[cls + "_quests"])])

## v0.7: walk into Ashwick proper, talk to every townsfolk (meet, run errands, hand in, accept), come back
## through the gate and claim finished bounties at the board. Skipped when a siege is due (it starts at the refuge).
func _town_phase(cls: String) -> void:
	if not quests_on or Game.profile.char.is_empty() or Siege.due(): return
	var before = Quests.st().done.size()
	if ResourceLoader.exists("res://world/town.gd"):
		main.go_town()
		await frames(3)
		var w = Game.world
		for npc in Quests.folk():
			var it: Interactable = null
			for n in get_tree().get_nodes_in_group("interactables"):
				if n is Interactable and n.kind == "townsfolk" and str(n.data.get("id", "")) == npc: it = n
			if it and Game.player: Game.player.global_position = it.global_position + Vector3(0, 0.1, 1.6)
			for k in 3:
				if it: main.on_town_interact(it)
				else: main.talk_townsfolk(npc)
				await frames(2)
				_close_panels()
				await frames(1)
		if shots: await shot("%s_town" % cls)
		main.leave_town()
		await frames(3)
	else:   # no town scene in this build: the rules still run (talk straight to each townsfolk)
		for npc in Quests.folk():
			for k in 3:
				main.talk_townsfolk(npc)
				await frames(2)
				_close_panels()
				await frames(1)
	var claims = 0
	main.open_board()
	await frames(2)
	for guard in 6:
		var cb = _find_button(main.panel, "Claim") if main.panel else null
		if cb == null: break
		cb.pressed.emit(); claims += 1
		await frames(2)
		var cont = _find_button(main.panel, "Continue") if main.panel else null
		if cont: cont.pressed.emit()
		await frames(2)
	main._close_panel()
	var qs = Quests.st()
	ev("quests", "town: %d handed in this visit, %d active, %d done, %d bounties claimed" % [qs.done.size() - before, qs.active.size(), qs.done.size(), claims])

func _pick_road() -> Dictionary:
	var roads = Game.gen_roads()
	var best = roads[0]
	var bs = -1e9
	for r in roads:
		var sc = r.tier * 10.0 - r.mods.size() * 3.0
		if not report.biomes.has(r.biome): sc += 25.0
		if r.rumor != "": sc += 4.0
		if sc > bs: bs = sc; best = r
	return best

func _walk_to_milepost() -> void:
	var p: Player = Game.player
	var mp: Interactable = null
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.kind == "milepost": mp = n
	if mp == null or p == null:
		ev("bug", "refuge: no milepost or player"); return
	p.bot = true
	var t0 = t_game
	while t_game - t0 < 25.0:
		var to = mp.global_position - p.global_position; to.y = 0
		if to.length() < mp.radius * 0.8: break
		p.bot_move = Vector2(to.x, to.z).normalized()
		_face_cam(p, to, 0.1)
		await get_tree().physics_frame
	p.bot_move = Vector2.ZERO
	if (mp.global_position - p.global_position).length() > mp.radius + 0.5:
		ev("stuck", "refuge: could not reach the milepost in 25s (at %s)" % str(p.global_position))
	else:
		mp.use(p)   # opens the road panel (exercises open_roads)
		await frames(3)
		await shot("milepost")
		main._close_panel()

# ======================================================================= one road
var dun: Dungeon
var visited := {}
var room_dmg := {}
var cur_room := -1
var last_hp := 0.0
var last_prog_pos := Vector3.ZERO
var last_prog_t := 0.0
var wp_path: Array = []
var wp_goal := Vector3.INF
var wp_t := 0.0
var dodge_seen := {}
var enemy_first_hit := {}
var enemy_track := {}
var flask_uses := 0
var boss_engaged_t := -1.0
var boss_dmg_taken := 0.0
var shots_taken := {}
var dodges := 0
var hits_taken := 0

func _play_run(cls: String, idx: int, road: Dictionary) -> void:
	await get_tree().physics_frame
	dun = Game.world
	var p: Player = Game.player
	p.bot = true
	_summary = null
	var orig: Callable = dun.done_cb
	dun.done_cb = func(s):
		_summary = s
		orig.call(s)
	visited = {}; room_dmg = {}; cur_room = -1; dodge_seen = {}; enemy_first_hit = {}; enemy_track = {}
	flask_uses = 0; dashes = 0; boss_engaged_t = -1.0; boss_dmg_taken = 0.0; shots_taken = {}; dodges = 0; hits_taken = 0
	wp_path = []; wp_goal = Vector3.INF
	last_hp = p.hp
	last_prog_pos = p.global_position; last_prog_t = t_game
	var start_t = t_game
	rd = {"class": cls, "run": idx, "biome": road.biome, "tier": road.tier, "mods": road.mods, "area_lvl": dun.area_lvl,
		"lvl_start": Game.ch().level, "boss": dun.boss.bid if dun.boss else "", "result": "?", "time": 0.0, "kills": 0,
		"dmg_taken": 0.0, "flasks": 0, "rooms": {}, "boss_ttk": -1.0, "boss_dmg_taken": 0.0, "chests": 0, "cages": 0, "notes": 0, "shrines": 0,
		"items_picked": 0, "death_by": "", "teleports": 0, "max_hp": p.max_hp, "weapon_dps": 0.0}
	report.biomes[road.biome] = report.biomes.get(road.biome, 0) + 1
	log_q("RUN START %s #%d %s t%d lvl%d area%d boss=%s mods=%s hp=%d" % [cls, idx, road.biome, road.tier, Game.ch().level, dun.area_lvl, rd.boss, str(road.mods), p.max_hp])
	await frames(5)
	await shot("%s_run%d_start" % [cls, idx])
	var forced_death = (idx == 1 and cls == classes[0])   # once per campaign batch: test the abandon/death flow
	while _summary == null:
		await get_tree().physics_frame
		if main.panel and is_instance_valid(main.panel):
			if not shots_taken.has("panel"):
				shots_taken["panel"] = true
				await shot("panel")
			_close_panels()
			continue
		if not is_instance_valid(p): break
		if p.alive:
			_bot_tick(p, get_physics_process_delta_time())
		elif rd.death_by == "":
			var src = p.last_hit_by
			rd.death_by = (src.cid + ":" + str(src.state) + ":" + str(src.cur_ab.get("kind", "")) if src is Enemy else "?") if is_instance_valid(src) else "?"
			rd.death_room = dun.gen.rooms[cur_room].role if cur_room >= 0 else "?"
			if last_hp > 0.0: rd.death_hit = last_hp
		if forced_death and p.alive and t_game - start_t > 70.0:
			forced_death = false
			ev("test", "forcing abandon-the-road death (tests death flow + item loss)")
			p.hp = 0; p._die(null)
		if t_game - start_t > max_run and p.alive:
			ev("timeout", "%s run %d exceeded %ds; abandoning (room %d, boss %s)" % [cls, idx, int(max_run), cur_room, str(dun.boss.alive if dun.boss else "-")])
			rd.result = "timeout"
			p.hp = 0; p._die(null)
	rd.time = t_game - start_t
	rd.kills = Game.run.get("kills", 0) if not Game.run.is_empty() else (_summary.get("kills", 0) if _summary else 0)
	if _summary:
		rd.kills = _summary.get("kills", rd.kills)
		if rd.result == "?": rd.result = "extracted" if _summary.ok else "died"
	rd.flasks = flask_uses
	rd.rooms = room_dmg
	rd.boss_dmg_taken = boss_dmg_taken
	rd.lvl_end = Game.ch().get("level", 0)
	rd.dodges = dodges
	rd.dashes = dashes
	rd.hits_taken = hits_taken
	rd.woods = woods_stats.duplicate()   # v0.8: grasp escapes, sluices thrown, seconds in deep water
	# v0.9 companion: damage share of the party, downs, revives
	var ks: Dictionary = Kindred.run
	if not ks.is_empty():
		var kd = float(ks.get("dmg", 0.0)); var pd = float(ks.get("pdmg", p.dmg_dealt_total if is_instance_valid(p) else 0.0))
		rd.kin = ks.sid
		rd.kin_share = snappedf(kd / maxf(1.0, kd + pd), 0.001)
		rd.kin_dmg = int(kd); rd.player_dmg = int(pd)
		rd.kin_downed = int(_kin_used.get("downed", 0)); rd.kin_revives = int(ks.get("revives", 0)); rd.kin_left = ks.get("downed_end", false)
		rd.kin_used = _kin_used.duplicate()
		log_q("KIN %s %s t%d share=%.3f kin=%d player=%d downed=%d revived=%d left=%s used=%s" % [cls, ks.sid, road.tier, rd.kin_share, rd.kin_dmg, rd.player_dmg, rd.kin_downed, rd.kin_revives, str(rd.kin_left), str(_kin_used)])
	_kin_used = {}
	woods_stats = {"grasp_escapes": 0, "sluices": 0, "deep_t": 0.0}
	report.runs.append(rd)
	log_q("RUN END %s" % JSON.stringify(_digest(rd)))

var _kin_used := {}
## v0.9: the milepost pick for the bot.
func _kin_pick() -> void:
	if kin_mode == "none": Kindred.choose(""); return
	var pool: Array = []
	if kin_mode == "auto": pool = Kindred.candidates().filter(func(s): return Kindred.unavailable(s) == "")
	else: pool = Array(kin_mode.split(",")).filter(func(s): return Kindred.unavailable(s) == "")
	if pool.is_empty(): Kindred.choose(""); return
	Kindred.choose(pool[kin_n % pool.size()])
	kin_n += 1

func _after_run(cls: String) -> void:
	await frames(4)
	await shot("%s_summary_%s" % [cls, rd.result])
	if main.title_root: main.title_root.queue_free(); main.title_root = null
	if Game.profile.char.is_empty():
		ev("info", "hardcore char gone"); return
	main.go_refuge()
	await frames(3)
	if Siege.current != null: await _play_siege(cls)

# ======================================================================= bot brain
func _room_of(pos: Vector3) -> int:
	var c = dun.gen.world_to_cell(pos)
	for r in dun.gen.rooms:
		if r.rect.has_point(c) or Vector2(c - r.c).length() <= r.r: return r.id
	return -1

func _bot_tick(p: Player, dt: float) -> void:
	# --- bookkeeping
	var room = _room_of(p.global_position)
	if room != -1:
		if room != cur_room:
			cur_room = room
			if not visited.has(room):
				visited[room] = t_game
				var role = dun.gen.rooms[room].role
				if not room_dmg.has(str(room)): room_dmg[str(room)] = {"role": role, "dmg": 0.0, "enter": t_game}
	if p.hp < last_hp - 0.01:
		var loss = last_hp - p.hp
		rd.dmg_taken += loss
		hits_taken += 1
		var key = str(cur_room)
		if room_dmg.has(key): room_dmg[key].dmg += loss
		var src = p.last_hit_by
		var sk = (src.cid if src is Enemy else "?") if is_instance_valid(src) else "?"
		report.dmg_src[sk] = report.dmg_src.get(sk, 0.0) + loss
		if boss_engaged_t >= 0.0 and dun.boss and dun.boss.alive: boss_dmg_taken += loss
		if p.hp <= 0.0: rd.death_by = sk
	last_hp = p.hp
	if not Game.run.is_empty(): rd.items_picked = Game.run.get("items", 0)
	_track_enemies(p)
	if not p.alive: return
	# --- survival
	if p.hp < p.max_hp * 0.42 and p.flask_charges > 0 and p.flask_cd <= 0.0:
		if p.use_life_flask(): flask_uses += 1
	if p.spirit < p.max_spirit * 0.18 and p.spirit_charges > 0 and p.flask_cd <= 0.0:
		p.use_spirit_flask()
	for i in 5: p.bot_cast[i] = false
	p.bot_dodge = false
	# --- v0.8 woods: tear free of a grasp, step out of stirring soil, get out of deep water
	if _woods_tick(p, dt): return
	# --- threats
	var dodge_dir = _threat_dodge(p)
	if dodge_dir != Vector3.ZERO and p.dodge_cd <= 0.0:
		p.bot_move = Vector2(dodge_dir.x, dodge_dir.z)
		p.bot_dodge = true
		dodges += 1
		return
	# QA r4: a person whose roll is on cooldown uses the movement skill to get out (Chariot of Fire,
	# Run to the Giant): stick away from the threat + dash button.
	if dodge_dir != Vector3.ZERO and _defensive_dash(p, dodge_dir):
		return
	# panic button: low life with a foe in your face -> dash away (ranged kits) like a human would
	if PROFILE.get(p.class_id, {}).get("ranged", false) and p.hp < p.max_hp * 0.5:
		var close = _closest_foe(p, 3.2)
		if close and _defensive_dash(p, Actor.flat_dir(close.global_position, p.global_position)):
			return
	# --- step out of enemy ground zones (delayed blasts, pools) like a player who sees the red circle
	var zd = _zone_escape(p)
	if zd != Vector3.ZERO:
		p.bot_move = Vector2(zd.x, zd.z)
		var tz = _pick_target(p)
		if tz: _use_skills(p, tz, p.global_position.distance_to(tz.global_position))
		return
	# --- v0.9 a downed companion: go and stand by them when nothing is in your face
	var kc = Kindred.current
	if kc != null and is_instance_valid(kc):
		_kin_used = kc.used
		if kc.downed and _closest_foe(p, 5.0) == null:
			var kd = Actor.flat_dir(p.global_position, kc.global_position)
			p.bot_move = Vector2(kd.x, kd.z) if p.global_position.distance_to(kc.global_position) > 1.4 else Vector2.ZERO
			return
	# --- boss mechanics
	var b: Boss = dun.boss
	if b and b.alive and b.active and verbose and Engine.get_physics_frames() % 600 == 0:
		var adds = []
		for e in get_tree().get_nodes_in_group("enemies"):
			if e is Enemy and e.alive and not (e is Boss) and e.global_position.distance_to(b.global_position) < 25.0: adds.append("%s:%d/%d@%.0fm" % [e.cid, e.hp, e.max_hp, e.global_position.distance_to(p.global_position)])
		log_q("BOSSDBG hp %d/%d ph %d taken x%.2f state %s d %.1f php %d spirit %d tgt %s adds %s" % [b.hp, b.max_hp, b.phase_idx, b.dmg_taken_mult, b.state, b.dist_to(p), p.hp, p.spirit, str(_pick_target(p).cid if _pick_target(p) else "-"), str(adds)])
	if b and b.alive and b.active:
		if boss_engaged_t < 0.0:
			boss_engaged_t = t_game
			Skills.dmg_log = {}
			ev("boss", "%s engaged (hp %d) by %s lvl %d" % [b.bid, b.max_hp, rd.class, Game.ch().level])
			_shot_later("%s_boss_%s" % [rd.class, b.bid])
		if b.darkness and not b.breakers.is_empty():
			var br = null; var bd = 1e9
			for x in b.breakers:
				if is_instance_valid(x) and not x.used:
					var dd = p.global_position.distance_to(x.global_position)
					if dd < bd: bd = dd; br = x
			if br:
				if bd < br.radius * 0.8:
					br.use(p); ev("boss", "breaker thrown")
				else:
					_nav_to(p, br.global_position, dt)
				return
	# --- fight
	var tgt = _pick_target(p)
	if tgt:
		_fight(p, tgt, dt)
		return
	# --- boss dead -> extract
	if b and not b.alive and rd.boss_ttk < 0.0 and boss_engaged_t >= 0.0:
		rd.boss_ttk = t_game - boss_engaged_t
		ev("boss", "%s slain in %.1fs, took %d dmg" % [b.bid, rd.boss_ttk, int(boss_dmg_taken)])
		var parts = []
		for k in Skills.dmg_log: parts.append("%s %d" % [k, int(Skills.dmg_log[k])])
		ev("boss", "damage to boss by skill: " + ", ".join(parts))
		rd["boss_by_skill"] = Skills.dmg_log.duplicate()
		report.bosses[b.bid] = report.bosses.get(b.bid, []) + [{"class": rd.class, "ttk": rd.boss_ttk, "dmg": boss_dmg_taken, "lvl": Game.ch().level}]
		_shot_later("%s_boss_dead" % rd.class)
	# loot nearby
	var loot = _near_loot(p, 12.0) if not (gauntlet_mode and b and b.alive) else null
	if loot:
		_nav_to(p, loot.global_position, dt); return
	# interactables
	var it = _next_interactable(p)
	if it:
		var dd = Vector2(it.global_position.x - p.global_position.x, it.global_position.z - p.global_position.z).length()
		if dd < it.radius * (0.92 if it.kind in ["exit", "altar_exit"] else 0.75):
			p.bot_move = Vector2.ZERO
			if it.kind in ["exit", "altar_exit"]:
				if dun.extract_t < 0.0:
					it.use(p)
					if not shots_taken.has("extract"): shots_taken["extract"] = true; _shot_later("%s_extracting" % rd.class)
			else:
				match it.kind:
					"chest": rd.chests += 1
					"cage": rd.cages += 1; ev("rescue", "cage opened: %s" % it.data.get("sid", "?"))
					"note": rd.notes += 1
					"shrine": rd.shrines += 1
				it.use(p)
		else:
			_nav_to(p, it.global_position, dt)
		return
	# explore
	var goal = _next_room(p)
	if goal != Vector3.INF:
		_nav_to(p, goal, dt)
	else:
		p.bot_move = Vector2.ZERO

## v0.8 Deeper Woods bot behaviour: what a careful player does with grasp patches, deep water and sluices.
var woods_stats := {"grasp_escapes": 0, "sluices": 0, "deep_t": 0.0}
func _woods_tick(p: Player, dt: float) -> bool:
	var w = dun.get("woods")
	if w == null: return false
	# rooted by hands: roll out (when the roll is up)
	if p.statuses.has("bind") and p.dodge_cd <= 0.0 and p.dodge_t <= 0.0:
		var g = w.in_patch(p.global_position)
		var away = Actor.flat_dir(g.pos, p.global_position) if not g.is_empty() else Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		if rng.randf() < dodge_skill + 0.3:
			p.bot_move = Vector2(away.x, away.z); p.bot_dodge = true
			woods_stats.grasp_escapes += 1
			return true
	# soil stirring under you: walk (or roll) out
	var gp = w.in_patch(p.global_position)
	if not gp.is_empty() and gp.state == "charging":
		var key = "g%d_%d" % [int(gp.pos.x), int(gp.pos.z)]
		if not zone_seen.has(key) or Engine.get_physics_frames() % 120 == 0: zone_seen[key] = rng.randf() < dodge_skill + 0.25
		if zone_seen[key]:
			var aw = Actor.flat_dir(gp.pos, p.global_position)
			p.bot_move = Vector2(aw.x, aw.z)
			if gp.t > 0.55 and p.dodge_cd <= 0.0: p.bot_dodge = true
			return true
	# deep water: throw the nearest ready sluice when the way is clear (or in a boss fight when it is close)
	if w.water_on and w.p_state == 2:
		woods_stats.deep_t += dt
		var sl = w.nearest_ready_sluice(p.global_position)
		var b: Boss = dun.boss
		var fighting_boss = b and b.alive and b.active
		var near_foe = _closest_foe(p, 4.0)
		if verbose and Engine.get_physics_frames() % 120 == 0: log_q("WOODSDBG deep step %d sluice %s d %.1f foe %s boss %s" % [w.step, str(sl != null), p.global_position.distance_to(sl.global_position) if sl else -1.0, str(near_foe != null), str(fighting_boss)])
		if sl and (near_foe == null or fighting_boss):
			var dd = Vector2(sl.global_position.x - p.global_position.x, sl.global_position.z - p.global_position.z).length()
			if dd < (22.0 if fighting_boss else 30.0):
				if dd < sl.radius * 0.9:
					p.bot_move = Vector2.ZERO
					sl.use(p)
					woods_stats.sluices += 1
					ev("woods", "sluice thrown (step %d)" % w.step)
				else:
					_nav_to(p, sl.global_position, dt)
				return true
	return false

func _own_ward_zone(p: Player) -> Zone:
	for z in get_tree().get_nodes_in_group("zones"):
		if is_instance_valid(z) and z is Zone and z.ward > 0.0 and z.src == p and z._t < z.dur - 0.8: return z
	return null

var dashes := 0
func _defensive_dash(p: Player, away: Vector3) -> bool:
	var slots: Array = Game.ch().slots
	for i in 5:
		var sid: String = slots[i]
		if sid == "" or not Data.skills.has(sid) or p.cd[i] > 0.0: continue
		var def: Dictionary = Data.skills[sid]
		if def.kind != "dash": continue
		if p.spirit < def.get("cost", 0.0): return false
		# prefer a direction with floor ahead (dashing into a wall wastes it)
		var dir = away
		if not _clear(p.global_position, p.global_position + dir * 4.0):
			var side = away.cross(Vector3.UP).normalized()
			dir = side if _clear(p.global_position, p.global_position + side * 4.0) else -side
		p.bot_move = Vector2(dir.x, dir.z)
		p.bot_cast[i] = true
		dashes += 1
		return true
	return false

func _closest_foe(p: Player, r: float) -> Enemy:
	var best: Enemy = null; var bd = r
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Enemy) or not e.alive or e.team != "enemy" or e.disguised: continue
		var d = p.global_position.distance_to(e.global_position) - e.radius
		if d < bd: bd = d; best = e
	return best

func _shot_later(nm: String) -> void:
	if not shots or shots_taken.has(nm): return
	shots_taken[nm] = true
	shot(nm)

func _track_enemies(p: Player) -> void:
	if Engine.get_physics_frames() % 15 != 0: return
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Enemy): continue
		var id = e.get_instance_id()
		if e.alive and e.hp < e.max_hp and not enemy_first_hit.has(id):
			enemy_first_hit[id] = t_game
		if not e.alive and enemy_first_hit.has(id) and enemy_first_hit[id] >= 0.0 and not e.reviving:
			var k = e.cid if not e.is_boss else "BOSS_" + e.cid
			if "elite" in e.tags and not e.is_boss: k = "elite:" + k
			if not report.ttk.has(k): report.ttk[k] = []
			report.ttk[k].append(t_game - enemy_first_hit[id])
			enemy_first_hit[id] = -1.0
		# stuck enemies: aware, chasing the player, out of attack range, not moving
		if e.state != "chase" or not e.alive:
			enemy_track.erase(id)
		elif e.aware and e.team == "enemy" and e.target == p and not e.asleep and not e.is_rooted() and e.def.get("move", "") not in ["static", "statue", "averted", "mimic"]:
			var d = e.dist_to(p)
			var tr = enemy_track.get(id, {"pos": e.global_position, "t": t_game, "rep": false})
			if e.global_position.distance_to(tr.pos) > 0.6 or d < e._attack_range() + 1.5:
				tr = {"pos": e.global_position, "t": t_game, "rep": false}
			elif t_game - tr.t > 4.0 and not tr.rep and d < 30.0:
				tr.rep = true
				var near_prop = _near_prop(e.global_position)
				report.enemy_stuck.append({"cid": e.cid, "pos": str(e.global_position), "d": d, "prop": near_prop, "biome": rd.biome, "path": e.path.size()})
				ev("enemy_stuck", "%s stuck 4s at %s, %.1fm from player, near prop collider: %s, path %d" % [e.cid, str(e.global_position.snapped(Vector3.ONE * 0.1)), d, str(near_prop), e.path.size()])
			enemy_track[id] = tr

func _near_prop(pos: Vector3) -> bool:
	var space = dun.get_world_3d().direct_space_state
	var q = PhysicsShapeQueryParameters3D.new()
	var sh = SphereShape3D.new(); sh.radius = 1.0
	q.shape = sh
	q.transform = Transform3D(Basis(), pos + Vector3(0, 0.8, 0))
	q.collision_mask = 16
	return not space.intersect_shape(q, 1).is_empty()

func _pick_target(p: Player) -> Enemy:
	var best: Enemy = null
	var bs = 1e9
	var b: Boss = dun.boss
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Enemy) or not e.alive or e.team != "enemy" or e.disguised: continue
		if e is Boss and not e.active: continue
		var d = p.global_position.distance_to(e.global_position)
		var engage = 16.0 if e.aware else 11.0
		if d > engage: continue
		if d > 6.0 and not e.aware and not _los(p, e): continue
		var sc = d
		if e.cid == "blood_coffin": sc -= 8.0
		if e is Boss and b.dmg_taken_mult < 0.2: sc += 12.0   # invulnerable phase: hit the adds first
		if sc < bs: bs = sc; best = e
	return best

func _los(p: Player, e: Node3D) -> bool:
	var q = PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 1.2, 0), e.global_position + Vector3(0, 1.2, 0), 1)
	return p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _threat_dodge(p: Player) -> Vector3:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Enemy) or not e.alive or e.team != "enemy" or e.state != "windup": continue
		var a: Dictionary = e.cur_ab
		var d = e.dist_to(p)
		if d > 14.0: continue
		var id = str(e.get_instance_id()) + str(e.ab_total) + a.kind
		var danger = false
		var away = Actor.flat_dir(e.global_position, p.global_position)
		match a.kind:
			"melee": danger = d < a.get("range", 1.5) + 1.2 and e.ab_t < 0.3
			"slam": danger = d < a.get("radius", 3.0) + 0.6 and e.ab_t < 0.45
			"leap": danger = p.global_position.distance_to(e.tele_pos) < a.get("radius", 1.5) + 1.0 and e.ab_t < 0.35
			"charge", "line":
				danger = e.ab_t < 0.35 and absf((p.global_position - e.global_position).cross(e.lock_dir).y) < 2.0
				away = e.lock_dir.cross(Vector3.UP).normalized()
			"scream": danger = d < a.get("radius", 4.0) + 0.5 and e.ab_t < 0.4
			"grasp", "fruit":   # v0.8: ground rings under you
				for gp in e.multi_pos:
					if Vector2(p.global_position.x - gp.x, p.global_position.z - gp.z).length() < a.get("radius", 2.0) + 0.6 and e.ab_t < 0.45:
						danger = true; away = Actor.flat_dir(gp, p.global_position)
			"pull", "snatch":
				if a.kind == "pull": danger = e.ab_t < 0.35 and absf((p.global_position - e.global_position).cross(e.lock_dir).y) < a.get("width", 1.6) * 0.5 + 0.8 and d < a.get("range", 8.0) + 0.5
				else: danger = d < a.get("range", 2.4) + 1.0 and e.ab_t < 0.3
				away = e.lock_dir.cross(Vector3.UP).normalized() if a.kind == "pull" else away
			"gaze":
				# look away (camera) instead of dodging
				if not dodge_seen.has(id):
					dodge_seen[id] = rng.randf() < 0.7
				if dodge_seen[id]: _face_cam(p, -Actor.flat_dir(p.global_position, e.global_position), 1.0)
				continue
		if not danger: continue
		if not dodge_seen.has(id):
			dodge_seen[id] = rng.randf() < dodge_skill
		if dodge_seen[id]:
			dodge_seen[id] = false   # one dodge per telegraph
			return away
	return Vector3.ZERO

var zone_seen := {}
var altar_fail := {}
func _zone_escape(p: Player) -> Vector3:
	var out = Vector3.ZERO
	for z in get_tree().get_nodes_in_group("zones"):
		if not is_instance_valid(z) or z.team == "player" or z.mode == "trap": continue
		var to = p.global_position - z.global_position; to.y = 0
		if to.length() > z.radius + 0.7: continue
		var id = z.get_instance_id()
		if not zone_seen.has(id): zone_seen[id] = rng.randf() < dodge_skill + 0.15
		if not zone_seen[id]: continue
		out += (to.normalized() if to.length() > 0.1 else Vector3.RIGHT) * (z.radius + 0.7 - to.length())
	return out.normalized() if out.length() > 0.01 else Vector3.ZERO

func _face_cam(p: Player, d: Vector3, rate: float) -> void:
	if d.length() < 0.05: return
	var want = atan2(-d.x, -d.z)
	p.yaw = lerp_angle(p.yaw, want, clampf(rate, 0.0, 1.0))
	if p.cam_pivot: p.cam_pivot.rotation = Vector3(p.pitch, p.yaw, 0)

var kiting := false
func _fight(p: Player, e: Enemy, dt: float) -> void:
	if shots:
		if not shots_taken.has("fight") and e.dist_to(p) < 6.0 and e.hp < e.max_hp: _shot_later("%s_fight" % rd.class); shots_taken["fight"] = true
		if e is Boss and e.hp < e.max_hp * 0.5 and not shots_taken.has("bossmid"): shots_taken["bossmid"] = true; _shot_later("%s_boss_half" % rd.class)
	var prof: Dictionary = PROFILE.get(p.class_id, {"keep": 2.0, "ranged": false})
	var to = e.global_position - p.global_position; to.y = 0
	var d = to.length()
	# a touch player swings the camera toward the fight; aim assist does the rest (with a little error)
	_face_cam(p, to.rotated(Vector3.UP, sin(t_game * 1.7) * 0.25), 0.25)
	var keep: float = prof.keep + e.radius
	var mv = Vector3.ZERO
	# QA r4: a person playing a caster against a melee boss/elite walks out of bite range between casts
	# instead of casting into its face (casting slows you to 40%). Hysteresis: back off until 5.5 m away.
	# QA r4: a person who drops a Binding Circle fights from inside it (30% less damage taken there)
	var ward_z = _own_ward_zone(p)
	if ward_z:
		var tz = ward_z.global_position - p.global_position; tz.y = 0
		var mvw = tz.normalized() if tz.length() > ward_z.radius * 0.6 else to.normalized().cross(Vector3.UP) * 0.3 * signf(sin(t_game * 0.5))
		p.bot_move = Vector2(mvw.x, mvw.z)
		kiting = false
		_use_skills(p, e, d)
		_progress(p, true)
		return
	var big_melee = (e.is_boss or "elite" in e.tags) and e.state != "windup"
	if prof.ranged and big_melee and (d < 3.6 + e.radius or (kiting and d < 5.5 + e.radius)):
		kiting = true
		var away = -to.normalized()
		var side = away.cross(Vector3.UP) * 0.45 * signf(sin(t_game * 0.4))
		var dir = (away + side).normalized()
		if not _clear(p.global_position, p.global_position + dir * 2.5):
			dir = side.normalized() if side.length() > 0.01 else away.cross(Vector3.UP)
			if not _clear(p.global_position, p.global_position + dir * 2.5): dir = -dir
		p.bot_move = Vector2(dir.x, dir.z)
		_progress(p, true)
		return
	kiting = false
	if d > keep + 0.6:
		var wp = _path_step(p, e.global_position, dt)
		mv = wp
	elif prof.ranged and d < keep * 0.55:
		mv = -to.normalized()
		var side = to.normalized().cross(Vector3.UP)
		mv = (mv + side * 0.6 * signf(sin(t_game * 0.6))).normalized()
	elif prof.ranged:
		mv = to.normalized().cross(Vector3.UP) * 0.5 * signf(sin(t_game * 0.5))
	p.bot_move = Vector2(mv.x, mv.z)
	_use_skills(p, e, d)
	_progress(p, true)

func _use_skills(p: Player, e: Enemy, d: float) -> void:
	var slots: Array = Game.ch().slots
	var near = 0
	for f in Skills.foes_in_radius(p, p.global_position, 6.0): near += 1
	for i in 5:
		var sid: String = slots[i]
		if sid == "" or not Data.skills.has(sid) or p.cd[i] > 0.0: continue
		var def: Dictionary = Paths.eff(sid)   # v1.0.3: a Path can change a skill's shape
		var r: float = def.get("range", 20.0)
		var want = false
		match def.kind:
			"pt_boomerang": want = d <= float(def.get("throw_len", 11.0)) - 1.0
			"pt_tether": want = d <= float(def.get("tether_r", 9.0))
			"melee_arc", "grapple": want = d <= r + e.radius + 0.4
			"projectile": want = d <= 22.0
			"chain", "cone", "banish", "ground_aoe", "drain": want = d <= r + e.radius
			"slam": want = d <= def.get("radius", 3.0) + def.get("leap", 0.0) * 0.8
			"nova": want = d <= def.get("radius", 5.0) * 0.8 and (near >= 2 or e.is_boss or "elite" in e.tags)
			"zone", "trap": want = d <= 9.0 and (near >= 2 or e.is_boss or "elite" in e.tags)
			"buff":
				var bid = sid
				want = d <= 9.0 and not p.has_buff(bid) and not p.has_buff(sid)
			"dash": want = d >= 5.0 and d <= def.get("dist", 8.0) + 2.0 and (not PROFILE.get(p.class_id, {}).get("ranged", false) or d < 8.0)
			"summon", "mark": want = d <= 14.0
			_: want = d <= 10.0
		if i > 0 and def.get("cost", 0.0) > 0.0 and p.spirit < def.cost + 2.0: want = false
		p.bot_cast[i] = want

var hard_pos := Vector3.ZERO
var hard_t := 0.0
func _progress(p: Player, fighting: bool) -> void:
	# QA r4: hard watchdog that fighting does not reset (a foe behind a wall kept the bot "fighting" in place
	# for 9 minutes): no real movement for 25 s -> hop toward the current goal like the soft unstick does.
	if p.global_position.distance_to(hard_pos) > 2.0:
		hard_pos = p.global_position; hard_t = t_game
	elif t_game - hard_t > 25.0 and _closest_foe(p, 8.0) == null:
		var goal = wp_goal if wp_goal != Vector3.INF else _next_room(p)
		if goal != Vector3.INF:
			var path = dun.find_path(p.global_position, goal)
			var tgt = path[mini(3, path.size() - 1)] if path.size() > 0 else dun.clamp_to_floor(goal)
			p.global_position = Vector3(tgt.x, 0.1, tgt.z)
			rd.teleports += 1
			ev("stuck", "hard watchdog: no movement for 25s while fighting/looting, hopped toward the goal")
		hard_pos = p.global_position; hard_t = t_game
	if p.global_position.distance_to(last_prog_pos) > 1.5 or fighting:
		last_prog_pos = p.global_position; last_prog_t = t_game
		return
	var stuck_for = t_game - last_prog_t
	if stuck_for > 6.0 and stuck_for < 6.0 + get_physics_process_delta_time() * 1.5:
		ev("stuck", "player stuck 6s at %s room %d (goal %s)" % [str(p.global_position.snapped(Vector3.ONE * 0.1)), cur_room, str(wp_goal.snapped(Vector3.ONE * 0.1)) if wp_goal != Vector3.INF else "-"])
		report.stuck.append({"pos": str(p.global_position), "room": cur_room, "biome": rd.biome, "prop": _near_prop(p.global_position)})
		wp_path = []
	if stuck_for > 6.0:
		# jiggle sideways
		var a = t_game * 2.3
		p.bot_move = Vector2(cos(a), sin(a))
	if stuck_for > 12.0:
		for n in get_tree().get_nodes_in_group("interactables"):
			if n.kind == "altar_exit" and n.global_position.distance_to(wp_goal) < 1.0 and not altar_fail.has(n.get_instance_id()):
				altar_fail[n.get_instance_id()] = true
				var c = dun.gen.world_to_cell(n.global_position)
				ev("bug", "altar exit unreachable at %s (cell %s floor=%s); falling back to the start stone" % [str(n.global_position.snapped(Vector3.ONE * 0.1)), str(c), str(dun.gen.is_floor(c.x, c.y))])
	if stuck_for > 14.0 and wp_goal != Vector3.INF:
		var cell = dun.gen.world_to_cell(p.global_position)
		var path = dun.find_path(p.global_position, wp_goal)
		var tgt = path[mini(3, path.size() - 1)] if path.size() > 0 else dun.clamp_to_floor(wp_goal)
		p.global_position = Vector3(tgt.x, 0.1, tgt.z)
		rd.teleports += 1
		ev("stuck", "teleported player out of stuck spot (cell %s)" % str(cell))
		last_prog_t = t_game; last_prog_pos = p.global_position

func _path_step(p: Player, goal: Vector3, dt: float) -> Vector3:
	wp_t -= dt
	if wp_t <= 0.0 or wp_goal.distance_to(goal) > 2.0 or wp_path.is_empty():
		wp_t = 0.6
		wp_goal = goal
		wp_path = dun.find_path(p.global_position, goal)
	while not wp_path.is_empty() and Actor.flat_dir(p.global_position, wp_path[0]).length() > 0.0 and p.flat_dist(p.global_position, wp_path[0]) < 0.9:
		wp_path.pop_front()
	var tgt = wp_path[0] if not wp_path.is_empty() else goal
	# look a couple of cells ahead when the line is clear (smoother than cell-by-cell)
	if wp_path.size() > 2:
		tgt = wp_path[2] if _clear(p.global_position, wp_path[2]) else wp_path[0]
	return Actor.flat_dir(p.global_position, tgt)

func _clear(a: Vector3, b: Vector3) -> bool:
	var q = PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.5, 0), b + Vector3(0, 0.5, 0), 1 | 16)
	return dun.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _nav_to(p: Player, goal: Vector3, dt: float) -> void:
	var dir = _path_step(p, goal, dt)
	p.bot_move = Vector2(dir.x, dir.z)
	_face_cam(p, dir, 0.08)
	_progress(p, false)

func _near_loot(p: Player, r: float) -> Loot:
	var best: Loot = null; var bd = r
	for n in dun.get_children():
		if n is Loot and n.landed and n.kind == "item":
			var d = p.global_position.distance_to(n.global_position)
			if d < bd and Game.bag().size() < Game.bag_cap(): bd = d; best = n
	return best

func _next_interactable(p: Player) -> Interactable:
	var b: Boss = dun.boss
	var boss_done = b == null or not b.alive
	var best: Interactable = null; var bd = 1e9
	for n in get_tree().get_nodes_in_group("interactables"):
		var it: Interactable = n
		if it.used or it.prompt == "": continue
		var d = p.global_position.distance_to(it.global_position)
		match it.kind:
			"chest", "cage", "note", "shrine", "quest_item", "quest_mark":
				if d > 22.0 or gauntlet_mode: continue
			"altar_exit":
				if not boss_done: continue
				if altar_fail.has(it.get_instance_id()): continue
				d -= 100.0
			"exit":
				if not boss_done: continue
			_: continue
		if it.kind == "breaker": continue
		if d < bd: bd = d; best = it
	return best

func _next_room(p: Player) -> Vector3:
	var b: Boss = dun.boss
	var best = Vector3.INF; var bd = 1e9
	var pc = dun.gen.world_to_cell(p.global_position)
	for r in dun.gen.rooms:
		if visited.has(r.id) or gauntlet_mode: continue
		if r.role == "boss": continue
		var d = Vector2(r.c - pc).length()
		if d < bd: bd = d; best = dun.gen.cell_to_world(r.c)
	if best == Vector3.INF and b and b.alive:
		return b.global_position
	return best

# ======================================================================= refuge management
var mastery_preset := 0
var path_pick := -1

## v1.0.3 Paths: the bot walks the first Path on even runs and the second on odd ones (or always --path=N),
## and keeps it (a player changes Paths rarely). Logged.
func _pick_path(idx: int) -> String:
	var c = Game.ch()
	if not Paths.pending(c): return ""
	var ids: Array = Paths.for_calling(str(c["class"]))
	if ids.is_empty(): return ""
	var pid: String = ids[(path_pick if path_pick >= 0 else idx) % ids.size()]
	Paths.choose(c, pid)
	if Game.player: Game.player.recalc()
	return "path -> " + pid

func _refuge_phase(cls: String, idx: int) -> void:
	var p: Player = Game.player
	if p == null: return
	p.bot = true
	var c = Game.ch()
	var log_lines = []
	# 1) equip better gear (evaluated by actually equipping and measuring)
	var changed = _equip_upgrades(p)
	if changed > 0: log_lines.append("equipped %d upgrades" % changed)
	# 2) passive points
	var n = 0
	while c.points > 0 and n < 20:
		var id = _best_passive(p)
		if id < 0: break
		Game.allocate(id); n += 1
	if n > 0: log_lines.append("allocated %d passives" % n)
	# 3) spend: building upgrades, a meal, forge augment on the weapon
	var spent = _spend(p)
	if spent != "": log_lines.append(spent)
	if mastery_preset > 0:
		for sid in c.known:
			var me0 = Mastery.entry(c, sid)
			if int(me0.rank) < mastery_preset:
				me0.xp = float(Mastery.thresholds()[mini(mastery_preset, 5) - 1]); me0.rank = mini(mastery_preset, 5)
		Mastery.invalidate()
	# 3b) v0.6 masteries: take any open path (first option on even runs, second on odd), log ranks
	var mlog: Array = []
	for sid in c.known:
		var pend = Mastery.pending(c, sid)
		while pend > 0:
			var opts = Mastery.options(sid, pend)
			var o = opts[(idx + pend) % opts.size()]
			Mastery.choose(c, sid, pend, o.id)
			mlog.append("%s r%d -> %s" % [sid, pend, o.id])
			pend = Mastery.pending(c, sid)
		var me = Mastery.entry(c, sid)
		if float(me.xp) > 0.0: mlog.append("%s M%d (%d xp)" % [sid, int(me.rank), int(me.xp)])
	if not mlog.is_empty(): log_lines.append("mastery: " + ", ".join(mlog))
	var pl = _pick_path(idx)
	if pl != "": log_lines.append(pl)
	# 4) salvage junk to keep bag space
	var junk = 0
	for it in Game.bag().duplicate():
		if it.get("kind", "gear") == "gear" and it.get("rarity", "normal") in ["normal", "magic"]:
			Game.add_mats(Items.salvage_yield(it, Game.rng)); Game.remove_item(it); junk += 1
	if junk > 0: log_lines.append("salvaged %d" % junk)
	p.recalc()
	log_q("REFUGE %s before run %d: lvl %d hp %d dps %.1f ehp %.0f silver %d | %s" % [cls, idx, c.level, p.max_hp, _power(p), _ehp(p), Game.profile.silver, "; ".join(log_lines)])
	if idx > 0: await _save_load_check(cls)
	await frames(2)
	if idx == 0: await shot("%s_refuge" % cls)

func _power(p: Player) -> float:
	var sid: String = Game.ch().slots[0]
	if sid == "": return 0.0
	var sup = Skills.supports_of(p, sid)
	var tot = 0.0
	for k in 6:
		var tm = Skills.build_template(p, sid, sup)
		for t in tm.dmg: tot += tm.dmg[t]
	tot /= 6.0
	var crit = Skills.crit_chance(p, {"crit_bonus": 0.0}) / 100.0
	tot *= 1.0 + crit * (0.5 + p.stats.a("crit.mult") / 100.0)
	return tot / Skills.cast_time(p, sid, sup)

func _ehp(p: Player) -> float:
	var r = 0.0
	for t in ["fire", "light", "holy", "void"]: r += p.res.get(t, 0.0)
	r /= 4.0
	return p.max_hp * (1.0 + p.armor / 300.0) / maxf(0.25, 1.0 - r / 100.0 * 0.4) / p.dmg_taken_mult * (1.0 + p.stats.a("block") / 100.0)

func _score(p: Player) -> float:
	p.recalc()
	return _power(p) * pow(_ehp(p), 0.8)

func _equip_upgrades(p: Player) -> int:
	var n = 0
	var base = _score(p)
	var cls_w: Dictionary = Data.items.bases.get(Data.classes[p.class_id].weapon, {})
	for it in Game.bag().duplicate():
		if it.get("kind", "gear") != "gear": continue
		if Game.ch().level < it.get("req", 0): continue
		if it.slot == "weapon" and ("ranged" in it.get("tags", [])) != ("ranged" in cls_w.get("tags", [])):
			# melee <-> ranged swaps would break the class's kit (sling skills on a sword) - skip
			continue
		var slots = ["ring1", "ring2"] if it.slot == "ring" else [it.slot]
		for s in slots:
			var old = Game.ch().equip.get(s)
			Game.equip(it, s)
			var sc = _score(p)
			if sc > base * 1.01:
				base = sc; n += 1
				break
			else:
				# revert
				if old != null: Game.equip(old, s)
				else: Game.unequip(s)
	return n

func _best_passive(p: Player) -> int:
	var c = Game.ch()
	var best = -1; var bs = -1e9
	var base = _score(p)
	var cands = []
	for id in c.alloc:
		for l in Passives.nodes[id].links:
			if not (l in c.alloc) and not (l in cands): cands.append(l)
	for id in cands:
		c.alloc.append(id)
		var sc = _score(p) - base
		c.alloc.erase(id)
		var nd = Passives.nodes[id]
		if nd.type == "keystone": sc -= base * 0.05   # keystones have drawbacks the score can't see
		if sc > bs: bs = sc; best = id
	p.recalc()
	return best

func _spend(p: Player) -> String:
	var out = []
	for bid in Data.buildings:
		var t = Game.btier(bid)
		if t <= 0 or t >= 3: continue
		var cost = Data.buildings[bid].tiers[t].cost
		if Game.can_afford(cost) and (cost.get("silver", 0) <= Game.profile.silver * 0.7):
			Game.spend(cost); Game.profile.buildings[bid] = t + 1; out.append("%s->%d" % [bid, t + 1])
	var cap = Game.btier("kitchen")
	if cap > 0 and Game.profile.meals.size() < cap and Game.can_afford({"timber": 1, "cloth": 1}):
		Game.spend({"timber": 1, "cloth": 1}); Game.profile.meals.append({"name": "Hunter's Stew", "mods": [["life", "add", 30.0 * cap], ["regen.life", "add", 2.0]], "roads": 1})
		out.append("meal")
	var w = Game.ch().equip.get("weapon")
	if w and Game.btier("forge") > 0 and w.rarity in ["normal", "magic", "rare"] and w.get("mods", []).size() < 4 and Game.can_afford({"iron": 3, "silver": 15}) and Game.profile.silver > 60:
		Game.spend({"iron": 3, "silver": 15})
		if Items.craft_augment(w, Game.rng): out.append("augment weapon")
	p.recalc()
	return ", ".join(out)

func _norm(v):
	return JSON.parse_string(JSON.stringify(v))

func _save_load_check(cls: String) -> void:
	Game.save_game()
	var before = JSON.stringify(_norm(Game.profile))
	if not Game.load_game():
		ev("bug", "load_game() failed after save"); return
	var after = JSON.stringify(_norm(Game.profile))
	var ok = before == after
	report.saveload.append({"class": cls, "ok": ok})
	if not ok:
		ev("bug", "save/load round trip changed the profile (%d vs %d chars)" % [before.length(), after.length()])
	# rebuild the refuge from the loaded profile (like Continue)
	main.go_refuge()
	await frames(3)
	var p: Player = Game.player
	if p == null: ev("bug", "no player after reload"); return
	p.bot = true
	log_q("SAVELOAD %s ok=%s hp=%d lvl=%d equip=%d bag=%d" % [cls, str(ok), p.max_hp, Game.ch().level, Game.ch().equip.size(), Game.bag().size()])

# ======================================================================= boss gauntlet
func _gauntlet(cls: String, bid: String, road_k: int = 0) -> void:
	var bdef: Dictionary = Data.bosses[bid]
	var biome: String = bdef.biome
	var tier = g_tier
	if g_tier <= 0: tier = {"pines": 1, "crypt": 1, "flesh": 2, "site": 3, "barrow": 4, "parish": 5, "orchard": 4, "mill": 5}.get(biome, 1)
	var lvl = g_level if g_level > 0 else Data.area_level(tier) + 1
	log_q("===== GAUNTLET %s vs %s (tier %d, lvl %d) =====" % [cls, bid, tier, lvl])
	Game.new_profile()
	Game.new_character(cls, "QA " + cls, false)
	var c = Game.ch()
	while c.level < lvl: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.tier_max = tier
	Game.profile.survivors = Data.survivors.keys()
	for b in ["forge", "infirmary", "workshop", "circle", "lab", "kitchen", "tower"]: Game.profile.buildings[b] = mini(1 + tier / 3, 3)
	main.go_refuge()
	await frames(3)
	_close_panels()
	var p: Player = Game.player
	p.bot = true
	# gear: what a player would plausibly wear by now (magic/rare drops of the area level)
	var r = RandomNumberGenerator.new(); r.seed = hash(cls + bid)
	for k in 8:
		var rar = "rare" if k % 4 == 0 else "magic"
		var it = Items.generate(maxi(1, lvl - 1), r, rar)
		Game.add_item(it, false)
	_equip_upgrades(p)
	while c.points > 0:
		var id = _best_passive(p)
		if id < 0: break
		Game.allocate(id)
	var gpl = _pick_path(road_k)   # v1.0.3 paths
	p.recalc()
	log_q("GAUNTLET char: lvl %d hp %d dps %.1f ehp %.0f path %s" % [c.level, p.max_hp, _power(p), _ehp(p), Paths.path_of(c) if gpl != "" or Paths.path_of(c) != "" else "-"])
	var road = {"name": "QA Road", "biome": biome, "tier": tier, "mods": [], "seed": hash(bid) & 0xffffff, "rumor": ""}
	if full_road:
		road.seed = (hash(bid + cls) + road_k * 7919) & 0xffffff
		road.mods = road_mods.filter(func(m): return Data.mods.road.has(m))
		_kin_pick()
		main.go_run(road)
		await frames(2)
		dun = Game.world
		await _play_run(cls, road_k, road)
		await _after_run(cls)
		return
	main.go_run(road)
	await frames(2)
	dun = Game.world
	p = Game.player
	if dun.boss == null or dun.boss.bid != bid:
		# swap the rolled boss for the one under test
		var old = dun.boss
		var bpos = old.global_position if old else dun.boss_room_center
		if old: old.queue_free()
		var nb = Boss.new()
		dun.add_child(nb)
		nb.setup_boss(bid, dun.area_lvl + 2, dun.boss_room_center)
		dun._collide_with_props(nb)
		dun.boss = nb
		await frames(1)
	# clear trash between, then teleport near the boss room
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and not (e is Boss) and e.global_position.distance_to(dun.boss_room_center) > 18.0: e.queue_free()
	var path = dun.find_path(dun.boss_room_center, p.global_position)
	var spot = path[mini(20, path.size() - 1)] if path.size() > 0 else dun.boss_room_center + Vector3(0, 0, 19)
	p.global_position = Vector3(spot.x, 0.1, spot.z)
	await frames(2)
	gauntlet_mode = true
	await _play_run(cls, 0, road)
	gauntlet_mode = false
	await _after_run(cls)

# ======================================================================= night siege (v0.5)
func _siege_campaign(cls: String) -> void:
	var tier = g_tier if g_tier > 0 else 2
	var lvl = g_level if g_level > 0 else Data.area_level(tier) + 1
	log_q("===== SIEGE %s (tier %d, lvl %d, wall %d, %d nights) =====" % [cls, tier, lvl, s_wall, siege_nights])
	Game.new_profile()
	Game.new_character(cls, "QA " + cls, false)
	var c = Game.ch()
	while c.level < lvl: Game.grant_xp(Data.xp_for_level(c.level + 1) + 1)
	Game.profile.tier_max = tier
	Game.profile.intro_seen = true
	Game.profile.story = {"v": 1, "ch": 2 + mini(tier - 1, 3), "step": 0, "seen": ["intro", "ch2_open", "ch3_open", "ch4_open", "ch5_open", "siege_first", "siege_boss"], "hints": [], "walked": [], "tiers": {}, "extracts": 4, "known": []}
	var svs = ["blacksmith", "physician", "carpenter", "scout", "cook"]
	if tier >= 3: svs.append("occultist")
	for sid in svs: Game.rescue(sid)
	for b in ["forge", "infirmary", "workshop", "circle", "lab", "kitchen", "tower"]:
		if Game.btier(b) > 0: Game.profile.buildings[b] = mini(1 + (tier - 1) / 2, 3)
	Game.profile.buildings["wall"] = s_wall
	var r = RandomNumberGenerator.new(); r.seed = hash(cls + "siege")
	for k in 8:
		Game.add_item(Items.generate(maxi(1, lvl - 1), r, "rare" if k % 4 == 0 else "magic"), false)
	for n in siege_nights:
		Game.profile.mats = {"timber": 20, "iron": 12, "ichor": 2, "salt": 6, "cloth": 6, "residue": 0}
		Game.profile.siege.count = n + s_from
		Game.profile.siege.next_in = 0
		main.go_refuge()
		await frames(3)
		_close_panels()
		var p: Player = Game.player
		p.bot = true
		_equip_upgrades(p)
		while c.points > 0:
			var id = _best_passive(p)
			if id < 0: break
			Game.allocate(id)
		p.recalc()
		if Siege.current == null:
			ev("bug", "siege did not start"); return
		await _play_siege(cls)

var s_rec := {}
func _play_siege(cls: String) -> void:
	var sg: Siege = Siege.current
	var p: Player = Game.player
	p.bot = true
	var t0 = t_game
	s_rec = {"class": cls, "night": sg.night_no, "boss": sg.boss_night, "lvl": Game.ch().level, "mlvl": sg.level, "tier": sg.tier,
		"wall": Game.btier("wall"), "result": "?", "wave": 0, "time": 0.0, "kills": 0, "hearth": 0.0, "dmg_taken": 0.0, "flasks": 0,
		"wards": [], "breaches": 0, "survivors_down": 0, "knocker_ttk": -1.0, "death_by": ""}
	flask_uses = 0
	last_hp = p.hp
	dodge_seen = {}
	var boss_t = -1.0
	await shot("%s_siege%d_dusk" % [cls, sg.night_no])
	while is_instance_valid(sg) and sg.phase not in ["dawn", "done"]:
		await get_tree().physics_frame
		if main.panel and is_instance_valid(main.panel): _close_panels(); continue
		if sg.phase == "dusk": continue
		if sg.phase == "prep":
			_siege_wards(sg)
			await shot("%s_siege%d_prep" % [cls, sg.night_no])
			sg.ready_up()
			continue
		if not is_instance_valid(p) or not p.alive: continue
		if p.hp < last_hp - 0.01:
			s_rec.dmg_taken += last_hp - p.hp
			var src = p.last_hit_by
			var sk = (src.cid if src is Enemy else "?") if is_instance_valid(src) else "?"
			report.dmg_src[sk] = report.dmg_src.get(sk, 0.0) + (last_hp - p.hp)
			if p.hp <= 0.0: s_rec.death_by = sk
		last_hp = p.hp
		if sg.boss and is_instance_valid(sg.boss) and sg.boss.alive and boss_t < 0.0: boss_t = t_game
		if boss_t >= 0.0 and s_rec.knocker_ttk < 0.0 and sg.boss and (not is_instance_valid(sg.boss) or not sg.boss.alive): s_rec.knocker_ttk = t_game - boss_t
		_siege_tick(p, sg, get_physics_process_delta_time())
		if t_game - t0 > 900.0:
			ev("timeout", "siege ran 15 min; ending as lost"); sg.lost_reason = "timeout"; sg._finish(false)
	if not is_instance_valid(sg): return
	s_rec.result = "won" if sg.won else "lost:" + sg.lost_reason
	s_rec.wave = sg.wave
	s_rec.time = t_game - t0
	s_rec.kills = sg.tally.kills
	s_rec.hearth = snappedf(sg.hearth.hp / maxf(1.0, sg.hearth.max_hp), 0.01) if is_instance_valid(sg.hearth) else 0.0
	s_rec.flasks = flask_uses
	s_rec.breaches = range(sg.gates.size()).filter(func(i): return sg.gate_breached(i)).size()
	s_rec.survivors_down = sg.survivors.filter(func(t): return is_instance_valid(t) and not t.alive).size()
	s_rec.dmg_taken = int(s_rec.dmg_taken)
	report.sieges.append(s_rec)
	log_q("SIEGE END %s" % JSON.stringify(s_rec))
	await frames(3)
	await shot("%s_siege%d_dawn" % [cls, sg.night_no])
	sg.close()
	await frames(4)

## Prep like a player: salt and caltrops in front of each gate, braziers on boss nights (one by the busiest gate,
## one near the fire), spend what the bag holds.
func _siege_wards(sg: Siege) -> void:
	var plan: Array = []
	for gi in sg.gates.size():
		var near = range(sg.spots.size())
		near.sort_custom(func(a, b): return sg.spots[a].distance_to(sg.gates[gi]) < sg.spots[b].distance_to(sg.gates[gi]))
		plan.append([near[0], "salt"]); plan.append([near[1], "caltrops"])
		if sg.boss_night and gi < 2: plan.append([near[2], "brazier"])
	if sg.boss_night:
		plan.push_front([_nearest_spot(sg, sg.hearth.global_position + Vector3(0, 0, -6)), "brazier"])
	for pr in plan:
		if sg.ward_at(pr[0]).is_empty():
			var kind = pr[1]
			if not sg.can_place(kind): kind = "caltrops" if kind == "salt" else ("salt" if kind == "caltrops" else kind)
			if sg.place_ward(pr[0], kind): s_rec.wards.append(kind)
	if sg.can_place("brazier") and not sg.boss_night:
		pass

func _nearest_spot(sg: Siege, pos: Vector3) -> int:
	var best = 0; var bd = 1e9
	for i in sg.spots.size():
		var d = sg.spots[i].distance_to(pos)
		if d < bd and sg.ward_at(i).is_empty(): bd = d; best = i
	return best

var s_stuck_t := 0.0
var s_last_pos := Vector3.ZERO
func _siege_tick(p: Player, sg: Siege, dt: float) -> void:
	if p.hp < p.max_hp * 0.42 and p.flask_charges > 0 and p.flask_cd <= 0.0:
		if p.use_life_flask(): flask_uses += 1
	if p.spirit < p.max_spirit * 0.18 and p.spirit_charges > 0 and p.flask_cd <= 0.0:
		p.use_spirit_flask()
	for i in 5: p.bot_cast[i] = false
	p.bot_dodge = false
	var dodge_dir = _threat_dodge(p)
	if dodge_dir != Vector3.ZERO and p.dodge_cd <= 0.0:
		p.bot_move = Vector2(dodge_dir.x, dodge_dir.z); p.bot_dodge = true; return
	if dodge_dir != Vector3.ZERO and _defensive_dash(p, dodge_dir): return
	var zd = _zone_escape(p)
	if zd != Vector3.ZERO:
		p.bot_move = Vector2(zd.x, zd.z); return
	var prof: Dictionary = PROFILE.get(p.class_id, {"keep": 2.0, "ranged": false})
	# The Knocker: drag it into the light (stand on lit ground near it so it follows, fight it there)
	var b: Boss = sg.boss if is_instance_valid(sg.boss) and sg.boss.alive else null
	if b and b.dist_to(p) < 16.0:
		var lit_spot = _lit_spot(sg, p.global_position)
		var in_light = sg.is_lit(b.global_position)
		if not in_light and lit_spot != Vector3.INF and p.global_position.distance_to(lit_spot) > 1.5:
			_s_move(p, lit_spot, dt)
			var tz = b.global_position - p.global_position
			_face_cam(p, tz, 0.2)
			_use_skills(p, b, tz.length())
			return
	var tgt = _siege_target(p, sg)
	if tgt == null:
		# wait between the fire and the busiest gate
		var g = sg.gates[0]
		var best_n = -1
		for gi in sg.gates.size():
			var n = sg.enemies.filter(func(e): return is_instance_valid(e) and e.alive and e.siege_gate == gi).size()
			if n > best_n: best_n = n; g = sg.gates[gi]
		var wait = sg.hearth.global_position.lerp(g, 0.62)
		if p.global_position.distance_to(wait) > 2.0: _s_move(p, wait, dt)
		else: p.bot_move = Vector2.ZERO
		return
	var to = tgt.global_position - p.global_position; to.y = 0
	var d = to.length()
	_face_cam(p, to.rotated(Vector3.UP, sin(t_game * 1.7) * 0.2), 0.25)
	var keep: float = prof.keep + tgt.radius
	var mv = Vector3.ZERO
	if d > keep + 0.6: mv = _s_dir(p, tgt.global_position)
	elif prof.ranged and d < keep * 0.55:
		mv = (-to.normalized() + to.normalized().cross(Vector3.UP) * 0.6 * signf(sin(t_game * 0.6))).normalized()
	elif prof.ranged: mv = to.normalized().cross(Vector3.UP) * 0.5 * signf(sin(t_game * 0.5))
	p.bot_move = Vector2(mv.x, mv.z)
	_use_skills(p, tgt, d)
	_s_unstick(p, dt)

## What a person would hit: creatures inside the wall or at a gate within reach, closest to the fire weighted in.
func _siege_target(p: Player, sg: Siege) -> Enemy:
	var best: Enemy = null; var bs = 1e9
	for e in sg.enemies:
		if not is_instance_valid(e) or not e.alive: continue
		var r = Vector2(e.global_position.x, e.global_position.z).length()
		var d = p.global_position.distance_to(e.global_position)
		if r > 22.0 and d > 3.5: continue   # outside the wall: wait for the gate (or let the tower work)
		var sc = d + 0.35 * e.global_position.distance_to(sg.hearth.global_position)
		if e is Boss and e.dmg_taken_mult < 0.5: sc += 10.0
		if sc < bs: bs = sc; best = e
	return best

func _lit_spot(sg: Siege, from: Vector3) -> Vector3:
	var best = Vector3.INF; var bd = 1e9
	for w in sg.wards:
		if w.kind == "brazier":
			var d = from.distance_to(w.pos)
			if d < bd: bd = d; best = w.pos
	var h = sg.hearth.global_position + Vector3(0, 0, 3.0)
	if from.distance_to(h) < bd: best = h
	return best

func _s_dir(p: Player, goal: Vector3) -> Vector3:
	var dir = Actor.flat_dir(p.global_position, goal)
	var space = p.get_world_3d().direct_space_state
	var q = PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.6, 0), p.global_position + Vector3(0, 0.6, 0) + dir * 2.0, 1 | 16)
	q.exclude = [p.get_rid()]
	if not space.intersect_ray(q).is_empty():
		for ang in [0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
			var d2 = dir.rotated(Vector3.UP, ang)
			var q2 = PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.6, 0), p.global_position + Vector3(0, 0.6, 0) + d2 * 2.0, 1 | 16)
			q2.exclude = [p.get_rid()]
			if space.intersect_ray(q2).is_empty(): return d2
	return dir

func _s_move(p: Player, goal: Vector3, dt: float) -> void:
	var dir = _s_dir(p, goal)
	p.bot_move = Vector2(dir.x, dir.z)
	_face_cam(p, dir, 0.08)
	_s_unstick(p, dt)

func _s_unstick(p: Player, dt: float) -> void:
	if p.global_position.distance_to(s_last_pos) > 0.8:
		s_last_pos = p.global_position; s_stuck_t = 0.0; return
	if p.bot_move.length() < 0.1: return
	s_stuck_t += dt
	if s_stuck_t > 2.0:
		var a = t_game * 2.3
		p.bot_move = Vector2(cos(a), sin(a))
	if s_stuck_t > 6.0:
		p.global_position = p.global_position.lerp(Vector3(0, 0.1, 6), 0.3)
		s_stuck_t = 0.0
