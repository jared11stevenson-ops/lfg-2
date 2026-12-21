extends Node
## Global game state: profile (persistent), current run (expedition), save/load, progression, settlement queries.

signal toast(text: String, color: Color)
signal bag_changed
signal profile_changed
signal level_up(level: int)
signal codex_found(id: String)

const SAVE_PATH := "user://ashwick_save.json"
const BAG_SIZE := 36
const VERSION := 1

var profile: Dictionary = {}
var player: Node = null
var world: Node = null          # current Refuge or Dungeon scene
var run: Dictionary = {}
var rng := RandomNumberGenerator.new()
var autotest := false
var touch := false
var paused_ui := false          # a UI panel is open

## Settings (user://settings.cfg, separate from the save). v1.0: performance presets over the old quality row, and
## accessibility options. `quality` is still the graphics detail the world reads (Props.quality); a preset sets it.
const SETTING_DEFAULTS := {
	"quality": 1,            # 0 low, 1 medium, 2 high (graphics detail)
	"preset": 1,             # 0 Battery, 1 Balanced, 2 Quality (fps cap + render scale + quality)
	"fps_counter": false,
	"text_scale": 1.0,       # 1.0 / 1.15 / 1.3: every menu and the HUD grow (content scale)
	"colour_safe": false,    # telegraphs: blue-orange palette with stripes and a rim instead of red-only
	"haptics": true,         # vibrate on hits taken, crits, boss phase changes
	"reduced_motion": false, # no camera shake, softer flashes, no screen-wide pulses
	"hold_to_attack": true,  # true: hold the attack button to keep attacking; false: tap once to start / stop
	"subtitle_bg": false,    # solid plates behind whispers and companion banter
	"credits_seen": false,   # finale: the credits have rolled once (Settings can replay them)
}
## Battery / Balanced / Quality: [fps cap, render scale, graphics quality]
const PRESETS := [
	{"name": "Battery", "fps": 30, "scale": 0.7, "quality": 0},
	{"name": "Balanced", "fps": 60, "scale": 0.85, "quality": 1},
	{"name": "Quality", "fps": 60, "scale": 1.0, "quality": 2},
]
const TEXT_SCALES := [1.0, 1.15, 1.3]
var settings := SETTING_DEFAULTS.duplicate()
var settings_path := "user://settings.cfg"   # tests point this elsewhere

func _ready() -> void:
	rng.randomize()
	_setup_input()
	load_settings()

func load_settings() -> void:
	settings = SETTING_DEFAULTS.duplicate()
	var cf = ConfigFile.new()
	if cf.load(settings_path) == OK:
		settings.quality = clampi(int(cf.get_value("graphics", "quality", 1)), 0, 2)
		# pre-1.0 files only hold the quality row: the matching preset keeps the same look
		settings.preset = clampi(int(cf.get_value("graphics", "preset", settings.quality)), 0, 2)
		settings.fps_counter = bool(cf.get_value("graphics", "fps_counter", false))
		for k in ["colour_safe", "haptics", "reduced_motion", "hold_to_attack", "subtitle_bg", "credits_seen"]:
			settings[k] = bool(cf.get_value("access", k, SETTING_DEFAULTS[k]))
		settings.text_scale = _snap_text_scale(float(cf.get_value("access", "text_scale", 1.0)))
	apply_settings()

func save_settings() -> void:
	var cf = ConfigFile.new()
	cf.set_value("graphics", "quality", settings.quality)
	cf.set_value("graphics", "preset", settings.preset)
	cf.set_value("graphics", "fps_counter", settings.fps_counter)
	for k in ["text_scale", "colour_safe", "haptics", "reduced_motion", "hold_to_attack", "subtitle_bg", "credits_seen"]:
		cf.set_value("access", k, settings[k])
	cf.save(settings_path)

static func _snap_text_scale(v: float) -> float:
	var best = 1.0
	for t in TEXT_SCALES:
		if absf(t - v) < absf(best - v): best = t
	return best

## Pick a performance preset: sets the fps cap, render scale and graphics quality together.
func set_preset(i: int) -> void:
	settings.preset = clampi(i, 0, 2)
	settings.quality = int(PRESETS[settings.preset].quality)
	save_settings(); apply_settings()

## Change one setting, save and apply.
func set_setting(k: String, v) -> void:
	if k == "text_scale": v = _snap_text_scale(float(v))
	settings[k] = v
	save_settings(); apply_settings()

## The render scale in force: the preset's, or the old per-quality one when a tool pinned `quality` by hand.
func render_scale() -> float:
	var pr: Dictionary = PRESETS[clampi(int(settings.get("preset", 1)), 0, 2)]
	var q: int = settings.quality
	if int(pr.quality) != q: return [0.67, 0.8, 1.0][q]
	return float(pr.scale)

## Render scale, upscaler and fps cap per preset; text scale; world detail follows Props.quality on the next world build.
func apply_settings() -> void:
	var vp = get_viewport()
	if vp == null: return
	var q: int = settings.quality
	var fsr_ok = ProjectSettings.get_setting("rendering/renderer/rendering_method", "") == "forward_plus"
	var sc := render_scale()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if (sc < 0.99 and fsr_ok) else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = sc
	vp.fsr_sharpness = 0.3
	# tests and tools run unthrottled (--fixed-fps); a player's phone gets the preset's cap
	if not "--fixed-fps" in OS.get_cmdline_args():
		Engine.max_fps = int(PRESETS[clampi(int(settings.preset), 0, 2)].fps)
	var root = get_tree().root if get_tree() else null
	if root: root.content_scale_factor = float(settings.text_scale)
	if player and is_instance_valid(player) and player.get("lantern"):
		player.lantern.shadow_enabled = q == 2 or (q == 1 and not (world is Refuge))
	Models.set_detail([0.0, 0.6, 1.0][q])

## Haptics (Settings > haptics): a short buzz on phones; nothing on desktop.
func buzz(ms: int, amp: float = -1.0) -> void:
	if not settings.get("haptics", true): return
	buzz_log.append(ms)
	if buzz_log.size() > 20: buzz_log.pop_front()
	if OS.has_feature("mobile") and not autotest: Input.vibrate_handheld(ms, amp)
var buzz_log: Array = []   # tests: the buzzes asked for

func _setup_input() -> void:
	var map = {
		"move_fwd": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN], "move_left": [KEY_A], "move_right": [KEY_D],
		"dodge": [KEY_SPACE], "interact": [KEY_F], "inventory": [KEY_I, KEY_TAB], "tree": [KEY_P], "skills": [KEY_K],
		"codex": [KEY_J], "map": [KEY_M], "flask1": [KEY_1], "flask2": [KEY_2], "flask3": [KEY_3],
		"skill3": [KEY_Q], "skill4": [KEY_E], "skill5": [KEY_R], "pause": [KEY_ESCAPE], "lockon": [KEY_T], "char": [KEY_V], "quests": [KEY_L], "flask_dummy": [],
	}
	for a in map:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in map[a]:
			var ev = InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
	for a in ["skill1", "skill2"]:
		if not InputMap.has_action(a): InputMap.add_action(a)
	var m1 = InputEventMouseButton.new(); m1.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("skill1", m1)
	var m2 = InputEventMouseButton.new(); m2.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("skill2", m2)

func msg(text: String, color: Color = Color(0.9, 0.9, 0.8)) -> void:
	toast.emit(text, color)

# ------------------------------------------------------------------ profile
func new_profile() -> void:
	profile = {
		"version": VERSION, "char": {}, "stash": [], "mats": {"timber": 10, "iron": 10, "ichor": 0, "salt": 2, "cloth": 4, "residue": 0}, "silver": 60,
		"buildings": {"lodge": 1}, "survivors": ["quartermaster"], "codex": [], "seals": [], "bosses": {}, "tier_max": 1, "cycle": 0,
		"road_seed": randi(), "deaths": 0, "runs": 0, "meals": [], "graveyard": [], "ended": false, "total_kills": 0, "intro_seen": false,
		"story": {},
		"siege": {"count": 0, "wins": 0, "marks": 0, "next_in": 3, "rank": 0, "shaken": "", "shaken_roads": 0},
		"quests": {"active": [], "done": [], "tracked": "", "bounties": {"seed": 0, "list": [], "refresh_in": 7}, "town_visits": 0},
		"kindred": {"bonds": {}, "away": "", "quests": {}, "pick": "", "seen": [], "lost": []},
	}
	Quests.ensure(profile)   # v0.7: first bounty week rolled from this profile's seed
	Endless.ensure(profile)   # v0.95: curses, weekly road, feats, collection tallies
	Wayside.ensure(profile)   # v1.0.2 depth: wayside consequences

func new_character(class_id: String, cname: String, hardcore: bool) -> void:
	var cl: Dictionary = Data.classes[class_id]
	Passives.build()
	var r = RandomNumberGenerator.new()
	r.randomize()
	var ch = {
		"class": class_id, "name": cname, "level": 1, "xp": 0, "points": 0, "respecs": 0, "hardcore": hardcore,
		"alloc": [Passives.start_of[class_id]], "equip": {}, "bag": [],
		"known": cl.skills.duplicate(), "slots": [cl.skills[0], cl.skills[1], cl.skills[2], "", ""], "sup": {},
		"flask": {"life": 3, "spirit": 0, "charges": 3, "spirit_charges": 0}, "secured": [], "kills": 0, "unspent_stats": 0,
		"mastery": {}, "looks": {}, "mtomes": 0, "path": "",
	}
	var w = Items.make_base(cl.weapon, 1, r)
	ch.equip["weapon"] = w
	if cl.offhand != "":
		ch.equip["offhand"] = Items.make_base(cl.offhand, 1, r)
	profile.char = ch
	# class-specific starting tweaks
	if class_id == "judge": ch.slots[3] = ""
	Endless.sync_points()   # v0.95: one passive point per Ascension rank, for every new calling too
	save_game()

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> void:
	if not profile.is_empty(): Endless.check()   # v0.95: feats are earned whenever the game is saved (and at boss kills)
	if autotest: return
	profile.version = VERSION
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(profile))

func load_game() -> bool:
	if not has_save(): return false
	var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
	var p = JSON.parse_string(f.get_as_text())
	if typeof(p) != TYPE_DICTIONARY: return false
	profile = p
	_normalise_ints()
	if typeof(profile.get("story")) != TYPE_DICTIONARY: profile["story"] = {}   # chapters arrive on old saves via Story.ensure()
	ensure_siege()
	Quests.ensure(profile)   # v0.7: quests, townsfolk and bounties (old saves: empty log, first bounty week)
	Kindred.ensure(profile)   # v0.9: companions (old saves: no bonds, nobody away)
	Endless.ensure(profile)   # v0.95: old saves owe a curse per cleared cycle, earn their feats silently, get rank points
	Wayside.ensure(profile)   # v1.0.2 depth: old saves start with no wayside debts or visitors
	if typeof(profile.get("char")) == TYPE_DICTIONARY and not profile.char.is_empty():
		Mastery.ensure(profile.char)   # v0.6: old characters get an empty mastery table
		Paths.ensure(profile.char)   # v1.0.3: no Path yet; characters at level 12+ get the choice card (ui/paths_ui.gd)
	Passives.build()
	if profile.char.has("alloc"):
		var a = []
		for v in profile.char.alloc: a.append(int(v))
		profile.char.alloc = a
	return true

## v0.5: night-siege state on every profile (old saves: first siege three roads after chapter III starts).
func ensure_siege() -> void:
	var s = profile.get("siege")
	if typeof(s) != TYPE_DICTIONARY:
		s = {}
		profile["siege"] = s
	for k in ["count", "wins", "marks", "rank", "shaken_roads", "knocker"]:
		s[k] = int(s.get(k, 0))
	s["next_in"] = int(s.get("next_in", 3))
	if typeof(s.get("shaken")) != TYPE_STRING: s["shaken"] = ""

func delete_save() -> void:
	if has_save(): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func ch() -> Dictionary:
	return profile.char

# ------------------------------------------------------------------ inventory
func bag() -> Array:
	return profile.char.bag

func add_item(it: Dictionary, in_run: bool = true) -> bool:
	if profile.char.bag.size() >= bag_cap():
		return false
	if in_run and not run.is_empty():
		it.run = true
	profile.char.bag.append(it)
	Endless.record_item(it)   # v0.95 collection book: uniques, set pieces, verses found
	bag_changed.emit()
	return true

## v0.9: Marta carries six more on the road.
func bag_cap() -> int:
	return BAG_SIZE + Kindred.extra_slots()

func remove_item(it: Dictionary) -> void:
	profile.char.bag.erase(it)
	bag_changed.emit()

func equip(it: Dictionary, slot: String = "") -> void:
	var c = ch()
	if slot == "":
		slot = it.slot
		if slot == "ring":
			slot = "ring1" if not c.equip.has("ring1") else ("ring2" if not c.equip.has("ring2") else "ring1")
	if it.slot == "ring" and not slot.begins_with("ring"): return
	if it.slot != "ring" and it.slot != slot: return
	var old = c.equip.get(slot)
	c.bag.erase(it)
	# two-handed weapons displace off-hand
	if slot == "weapon" and it.get("hands", 1) == 2 and c.equip.has("offhand"):
		if c.bag.size() < BAG_SIZE:
			c.bag.append(c.equip["offhand"]); c.equip.erase("offhand")
		else:
			c.bag.append(it); return
	if slot == "offhand" and c.equip.has("weapon") and c.equip.weapon.get("hands", 1) == 2:
		c.bag.append(it); msg("Two-handed weapon equipped; no room for an off-hand.", Color.ORANGE); return
	c.equip[slot] = it
	if old != null:
		c.bag.append(old)
	bag_changed.emit()
	if player and player.has_method("recalc"):
		player.recalc()

func unequip(slot: String) -> void:
	var c = ch()
	if not c.equip.has(slot): return
	if c.bag.size() >= BAG_SIZE: msg("Bag is full.", Color.ORANGE); return
	c.bag.append(c.equip[slot])
	c.equip.erase(slot)
	bag_changed.emit()
	if player and player.has_method("recalc"): player.recalc()

# ------------------------------------------------------------------ progression
func grant_xp(n: float) -> void:
	var c = ch()
	if c.level >= 60: return
	c.xp += int(n)
	while c.level < 60 and c.xp >= Data.xp_for_level(c.level + 1):
		c.xp -= Data.xp_for_level(c.level + 1)
		c.level += 1
		c.points += 1
		level_up.emit(c.level)
		msg("LEVEL %d — 1 passive point" % c.level, Color(1, 0.9, 0.4))
		Sfx.play("levelup")
		if player and player.has_method("recalc"):
			player.recalc()
			player.heal(9999.0)

func allocate(id: int) -> bool:
	var c = ch()
	if c.points <= 0 or not Passives.can_allocate(c.alloc, id): return false
	c.alloc.append(id)
	c.points -= 1
	if player: player.recalc()
	return true

func refund(id: int) -> bool:
	var c = ch()
	if not Passives.can_refund(c.alloc, id, c["class"]): return false
	c.alloc.erase(id)
	c.points += 1
	if player: player.recalc()
	return true

func respec_cost() -> int:
	return 25 + ch().level * 6

func respec_all() -> bool:
	var c = ch()
	var n: int = c.alloc.size() - 1
	if n <= 0: return false
	if not spend({"silver": respec_cost() * n / 3}): return false
	c.alloc = [Passives.start_of[c["class"]]]
	c.points += n
	if player: player.recalc()
	return true

# ------------------------------------------------------------------ economy
func can_afford(cost: Dictionary) -> bool:
	cost = Endless.price(cost)   # v0.95 Ledger of Debts
	for k in cost:
		if k == "silver":
			if profile.silver < cost[k]: return false
		elif profile.mats.get(k, 0) < cost[k]:
			return false
	return true

func spend(cost: Dictionary) -> bool:
	if not can_afford(cost): return false
	cost = Endless.price(cost)   # v0.95 Ledger of Debts
	for k in cost:
		if k == "silver": profile.silver -= int(cost[k])
		else: profile.mats[k] -= int(cost[k])
	profile_changed.emit()
	return true

func cost_text(cost: Dictionary) -> String:
	cost = Endless.price(cost)   # v0.95 Ledger of Debts
	var parts = []
	for k in cost:
		var have: int = profile.silver if k == "silver" else profile.mats.get(k, 0)
		var nm: String = "silver" if k == "silver" else Data.items.materials[k].name
		parts.append("%d %s%s" % [cost[k], nm, "" if have >= cost[k] else " (have %d)" % have])
	return ", ".join(parts)

# ------------------------------------------------------------------ settlement
func btier(id: String) -> int:
	return profile.buildings.get(id, 0)

func has_survivor(id: String) -> bool:
	return id in profile.survivors

func stash_cap() -> int:
	return [40, 80, 120][clampi(btier("lodge") - 1, 0, 2)]

func lockbox_cap() -> int:
	return ([2, 4, 8][clampi(btier("workshop") - 1, 0, 2)] if btier("workshop") > 0 else 2) + Kindred.extra_secure()   # v0.9 Marta's strongbox

func hearth_mods() -> Array:
	var out = []
	var n: int = profile.survivors.size()
	out.append(["life", "add", 8.0 * n])
	var lt = btier("lodge")
	if lt >= 2: out.append(["life", "inc", 5.0 * (lt - 1)])
	var wt = btier("wall")
	if wt >= 2:
		var v: float = [0, 8, 15][wt - 1]
		for t in ["fire", "light", "holy", "void"]: out.append(["res." + t, "add", v])
	for m in profile.meals:
		out.append_array(m.mods)
	return out

func rescue(sid: String) -> void:
	if sid in profile.survivors: return
	profile.survivors.append(sid)
	var s: Dictionary = Data.survivors[sid]
	if btier(s.building) == 0: profile.buildings[s.building] = 1
	msg("%s joins the refuge. %s services are available." % [s.name, s.role], Color(0.5, 1, 0.6))
	Sfx.play("bell")
	save_game()

func unlock_codex(id: String) -> void:
	if id in profile.codex or not Data.codex.has(id): return
	profile.codex.append(id)
	codex_found.emit(id)
	msg("Codex: " + Data.codex[id].title, Color(0.7, 0.8, 1))

func add_mats(m: Dictionary) -> void:
	for k in m: profile.mats[k] = profile.mats.get(k, 0) + int(m[k])

# ------------------------------------------------------------------ roads
const ROAD_A := ["Salt", "Widow's", "Tallow", "Chapel", "Gallows", "Ferrymen's", "Lantern", "Ember", "Hollow", "Candlewick", "Mourners'", "Drover's", "Last", "Silent"]
const ROAD_B := ["Road", "Lane", "Track", "Way", "Pike", "Path", "Run"]

func gen_roads() -> Array:
	var r = RandomNumberGenerator.new()
	r.seed = int(profile.road_seed)
	var tm: int = profile.tier_max
	var avail = ["pines", "crypt"]
	if tm >= 2: avail.append("flesh")
	if tm >= 3: avail.append("site")
	if tm >= 4: avail.append("barrow")
	for bid in Data.biomes:   # v0.8: the deeper woods open by their unlock tier (orchard 4, mill 5)
		var bd: Dictionary = Data.biomes[bid]
		if bd.has("unlock_tier") and tm >= int(bd.unlock_tier) and not (bid in avail) and not bd.get("final", false): avail.append(bid)
	var roads = []
	for i in 3:
		var biome: String = avail[r.randi() % avail.size()]
		if int(profile.get("runs", 0)) == 0 and i == 0 and "pines" in avail: biome = "pines"   # gentlest first boss
		var tier = maxi(1, tm - i)
		if i == 0 and profile.seals.size() >= 5:
			biome = "parish"; tier = tm
		tier = maxi(tier, int(Data.biomes[biome].get("unlock_tier", 1)))   # a deeper wood is never walked below its tier
		var all_mods: Array = mods_for_tier(tier)
		var mods = []
		var nm = 0
		if tier >= 2: nm = r.randi_range(0, 2) if i > 0 else r.randi_range(0, 1)
		while mods.size() < nm:
			var m: String = all_mods[r.randi() % all_mods.size()]
			if not (m in mods): mods.append(m)
		var roadname = "%s %s" % [ROAD_A[r.randi() % ROAD_A.size()], ROAD_B[r.randi() % ROAD_B.size()]]
		var rumor = ""
		if i == 1 or r.randf() < 0.4:
			for sid in Data.survivors:
				var s: Dictionary = Data.survivors[sid]
				if not (sid in profile.survivors) and s.get("biome", "") == biome and r.randf() < 0.9:
					rumor = sid; break
		roads.append({"name": roadname, "biome": biome, "tier": tier, "mods": mods, "seed": r.randi(), "rumor": rumor})
	return roads

## Road modifiers that can roll on a road of this tier (v0.8 mods carry a min_tier; older ones roll from tier 2 as before).
func mods_for_tier(tier: int) -> Array:
	var out: Array = []
	for m in Data.mods.road:
		if tier >= int(Data.mods.road[m].get("min_tier", 0)): out.append(m)
	return out

func reroll_roads() -> void:
	profile.road_seed = randi()

# ------------------------------------------------------------------ run lifecycle
func begin_run(road: Dictionary) -> void:
	var c = ch()
	run = {"road": road, "dread": 0.0, "kills": 0, "silver": 0, "mats": {}, "start_ms": Time.get_ticks_msec(), "boss_dead": false,
		"rescued": "", "dmg_bonus": 1.0, "loot_bonus": 0.0, "tough": 1.0, "xp": 0, "items": 0, "notes": 0, "elapsed": 0.0, "hunter": false}
	profile.runs += 1
	c.secured = c.secured.filter(func(u): return true)
	# meals consumed
	var left = []
	for m in profile.meals:
		m.roads -= 1
		if m.roads > 0: left.append(m)
	run.meals = profile.meals.duplicate(true)
	profile.meals = left
	for rm in road.mods:
		if rm == "famine": run.nofill = true

func end_run_success() -> Dictionary:
	run.silver = int(float(run.silver) * Endless.silver_mult(run.get("road", {})))   # v0.95: every curse pays +10% silver
	var summary = {"kills": run.kills, "silver": run.silver, "mats": run.mats.duplicate(), "items": 0, "died": false}
	profile.silver += run.silver
	add_mats(run.mats)
	var c = ch()
	for it in c.bag:
		if it.get("run", false):
			it.erase("run"); summary.items += 1
	profile.total_kills += run.kills
	if run.boss_dead:
		var t: int = run.road.tier
		if t >= profile.tier_max and profile.tier_max < 12:
			profile.tier_max += 1
	profile.road_seed = randi()
	run = {}
	if player:
		player.refill_flasks()
	save_game()
	return summary

func end_run_death() -> Dictionary:
	var c = ch()
	var lost = 0
	var keep = []
	for it in c.bag:
		if it.get("run", false) and not (it.uid in c.secured) and int(profile.get("runs", 0)) > 3:   # first roads keep their finds
			lost += 1
		else:
			it.erase("run"); keep.append(it)
	c.bag = keep
	var summary = {"kills": run.get("kills", 0), "lost_items": lost, "lost_silver": run.get("silver", 0), "died": true, "road": run.get("road", {}).get("name", "?")}
	profile.deaths += 1
	profile.total_kills += run.get("kills", 0)
	profile.road_seed = randi()
	if c.hardcore:
		profile.graveyard.append({"name": c.name, "class": c["class"], "level": c.level, "kills": c.kills})
		profile.char = {}
		summary.hardcore = true
	run = {}
	save_game()
	return summary

func secure_item(it: Dictionary) -> void:
	var c = ch()
	if it.uid in c.secured:
		c.secured.erase(it.uid)
	elif c.secured.size() < lockbox_cap():
		c.secured.append(it.uid)
	else:
		msg("Lockbox full (%d). Upgrade the Workshop for more." % lockbox_cap(), Color.ORANGE)


## JSON turns every int into a float; restore ints after loading a save.
func _normalise_ints() -> void:
	for k in ["version", "silver", "tier_max", "cycle", "road_seed", "deaths", "runs", "total_kills"]:
		if profile.has(k) and typeof(profile[k]) == TYPE_FLOAT: profile[k] = int(profile[k])
	for key in ["mats", "buildings", "bosses"]:
		var d = profile.get(key)
		if typeof(d) == TYPE_DICTIONARY:
			for k in d:
				if typeof(d[k]) == TYPE_FLOAT: d[k] = int(d[k])
	for m in profile.get("meals", []):
		if typeof(m) == TYPE_DICTIONARY and m.has("roads"): m.roads = int(m.roads)
	var c = profile.get("char", {})
	if typeof(c) == TYPE_DICTIONARY and not c.is_empty():
		for k in ["level", "xp", "points", "respecs", "kills", "unspent_stats"]:
			if c.has(k) and typeof(c[k]) == TYPE_FLOAT: c[k] = int(c[k])
		var items: Array = []
		items.append_array(c.get("bag", []))
		items.append_array(c.get("equip", {}).values())
		items.append_array(profile.get("stash", []))
		for it in items:
			if typeof(it) != TYPE_DICTIONARY: continue
			for k in ["ilvl", "q", "req", "hands", "value"]:
				if it.has(k) and typeof(it[k]) == TYPE_FLOAT: it[k] = int(it[k])
