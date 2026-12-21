class_name Story
extends Node
## Chapter/goal chain, scripted scenes and first-road onboarding.
## Lives under main for the whole session. Reads game state (Game.profile / Game.run / Game.world)
## and never edits actors: progress is polled, scenes are queued and played when it is safe.
## Persisted in Game.profile.story (missing on old saves -> migrated and fast-forwarded silently).

signal step_done(ch: int, step: int, goal: String)
signal chapter_started(ch: int)

const DATA_PATH := "res://data/story.json"

var data := {}
var main
var dialogue: Dialogue
var hints: Hints
var quiet := false          # no dialogue, hints or banners (autotest, other screenshot tools)
var _t := 0.0
var _queue: Array = []      # scene ids waiting for a safe moment in the refuge
var _markers := {}          # sid -> Label3D over refuge NPCs with something to say
var _marker_world = null
var _whisper_t := -1.0
var _whisper_text := ""
var _banner_hold := 0.0   # keep whispers off the screen while a chapter banner shows
var _recent_voices: Array = []
var _migrating := false   # true while an old save is fast-forwarded

static func find(tree: SceneTree) -> Story:
	return tree.get_first_node_in_group("story") as Story if tree else null

func _ready() -> void:
	add_to_group("story")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f = FileAccess.open(DATA_PATH, FileAccess.READ)
	if f:
		var p = JSON.parse_string(f.get_as_text())
		if typeof(p) == TYPE_DICTIONARY: data = p
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tool=") and not ("story" in a): quiet = true
	dialogue = Dialogue.new(); dialogue.story = self; add_child(dialogue)
	hints = Hints.new(); hints.story = self; add_child(hints)

func silent() -> bool:
	return quiet or Game.autotest

# ------------------------------------------------------------------ state
func st() -> Dictionary:
	ensure()
	return Game.profile.get("story", {})

func ensure() -> void:
	var p = Game.profile
	if p.is_empty(): return
	var s = p.get("story")
	if typeof(s) == TYPE_DICTIONARY and s.has("ch"):
		for k in ["seen", "hints", "walked"]:
			if typeof(s.get(k)) != TYPE_ARRAY: s[k] = []
		if typeof(s.get("tiers")) != TYPE_DICTIONARY: s["tiers"] = {}
		if typeof(s.get("known")) != TYPE_ARRAY: s["known"] = p.get("survivors", []).duplicate()
		return
	# first time this profile meets the story layer (new game, or a save from before chapters)
	var runs: int = int(p.get("runs", 0))
	s = {"v": 1, "ch": 0, "step": 0, "seen": [], "hints": [], "walked": [], "tiers": {},
		"extracts": maxi(0, runs - int(p.get("deaths", 0))), "known": p.get("survivors", []).duplicate()}
	p["story"] = s
	if runs > 0: s.hints = data.get("hints", {}).keys()
	if p.get("intro_seen", false): s.seen.append("intro")
	for sid in p.get("survivors", []): s.seen.append("rescue_" + str(sid))
	for bid in p.get("buildings", {}): s.tiers[bid] = int(p.buildings[bid])
	_migrating = true
	_advance(true)
	_migrating = false
	var chs: Array = data.get("chapters", [])
	for i in mini(int(s.ch), chs.size()):
		if str(chs[i].opener) != "" and not (chs[i].opener in s.seen): s.seen.append(chs[i].opener)

func chapters() -> Array:
	return data.get("chapters", [])

func is_complete() -> bool:
	return int(st().get("ch", 0)) >= chapters().size()

## {ch, step, steps, title, goal, sub, done} for the HUD card.
func current() -> Dictionary:
	if Game.profile.is_empty(): return {}
	var s = st()
	var chs = chapters()
	var ci: int = int(s.ch)
	if ci >= chs.size():
		var ep: Dictionary = data.get("epilogue", {})
		return {"ch": chs.size(), "step": 0, "steps": 0, "title": ep.get("title", ""), "goal": ep.get("goal", ""),
			"sub": str(ep.get("sub", "")).replace("%d", str(int(Game.profile.get("cycle", 0)))), "epilogue": true}
	var c: Dictionary = chs[ci]
	var si: int = clampi(int(s.step), 0, c.steps.size() - 1)
	var sub: String = c.steps[si].get("sub", "")
	if Game.world is Dungeon and str(c.steps[si].check.get("type", "")) in ["talk", "upgrades", "home_ended", "dawn"]:
		sub = "Waits at the refuge · extract to go home"
	return {"ch": ci, "step": si, "steps": c.steps.size(), "title": c.title, "goal": c.steps[si].goal, "sub": sub}

## One line for the title screen ("Chapter III · Raise the Refuge"), read from a saved profile.
func summary_for(p: Dictionary) -> String:
	var s = p.get("story")
	if typeof(s) != TYPE_DICTIONARY or not s.has("ch"): return ""
	var chs = chapters()
	var ci: int = int(s.ch)
	if ci >= chs.size(): return "Epilogue · " + str(data.get("epilogue", {}).get("title", ""))
	return "Chapter %s · %s" % [["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][clampi(ci, 0, 9)], chs[ci].title]

func mark_seen(id: String) -> void:
	var s = st()
	if not (id in s.seen): s.seen.append(id)

func seen(id: String) -> bool:
	return id in st().seen

func hint_done(id: String) -> bool:
	return Game.profile.is_empty() or id in st().hints

func mark_hint(id: String) -> void:
	var s = st()
	if not (id in s.hints): s.hints.append(id)

func skip_all_hints() -> void:
	var s = st()
	for k in data.get("hints", {}): if not (k in s.hints): s.hints.append(k)

# ------------------------------------------------------------------ checks
func _upgrades() -> int:
	var n = 0
	for bid in Game.profile.get("buildings", {}): n += maxi(0, int(Game.profile.buildings[bid]) - 1)
	return n

func check(c: Dictionary) -> bool:
	var p = Game.profile
	var s: Dictionary = p.get("story", {})
	var n: int = int(c.get("n", 1))
	var id: String = str(c.get("id", ""))
	match str(c.get("type", "")):
		"runs": return int(p.runs) >= n
		"extracts": return int(s.get("extracts", 0)) >= n
		"survivors": return p.survivors.size() >= n
		"survivor": return id in p.survivors
		"upgrades": return _upgrades() >= n
		"level": return not p.char.is_empty() and int(p.char.level) >= n
		"bosses": return p.bosses.size() >= n
		"boss": return int(p.bosses.get(id, 0)) > 0
		"tier": return int(p.tier_max) >= n
		"seals": return p.seals.size() >= n
		"seal": return id in p.seals
		"codex": return p.codex.size() >= n
		"walked": return id in s.get("walked", [])
		"talk": return str(c.get("scene", "")) in s.get("seen", []) or (_migrating and c.get("skip_old", false))
		"home_ended": return bool(p.get("ended", false)) and Game.world is Refuge
		"dawn": return bool(s.get("dawn", false))   # v1.0: walked the Dawn Road and saw the ending through
		"siege_wins": return typeof(p.get("siege")) == TYPE_DICTIONARY and int(p.siege.get("wins", 0)) >= n   # v0.5
		"any":
			for sub in c.get("of", []):
				if check(sub): return true
	return false

## Complete every satisfied step in order. silent: no signals (migration / load).
func _advance(silent_: bool) -> void:
	var s: Dictionary = Game.profile.story
	var chs = chapters()
	for guard in 40:
		var ci: int = int(s.ch)
		if ci >= chs.size(): return
		var steps: Array = chs[ci].steps
		var si: int = int(s.step)
		if si >= steps.size():
			s.ch = ci + 1; s.step = 0
			if not silent_: _banner_hold = 6.0; chapter_started.emit(ci + 1)
			continue
		if not check(steps[si].check): return
		s.step = si + 1
		if not silent_: step_done.emit(ci, si, str(steps[si].goal))
		if s.step >= steps.size():
			s.ch = ci + 1; s.step = 0
			if not silent_:
				Sfx.play("levelup", -4)
				_banner_hold = 6.0; chapter_started.emit(ci + 1)
		elif not silent_:
			Sfx.play("paper", -2)
		if not silent_ and Game.world is Refuge: Game.save_game()   # mid-run progress saves with the run's end

# ------------------------------------------------------------------ hooks (called from main)
func on_run_start(road: Dictionary) -> void:
	if Game.profile.is_empty(): return
	var s = st()
	var b: String = str(road.get("biome", ""))
	if b != "" and not (b in s.walked): s.walked.append(b)
	if not silent() and randf() < 0.65: _schedule_whisper(6.5)

func on_run_done(summary: Dictionary) -> void:
	if Game.profile.is_empty(): return
	var s = st()
	if summary.get("ok", false): s.extracts = int(s.get("extracts", 0)) + 1
	Game.save_game()

func on_refuge() -> void:
	if Game.profile.is_empty(): return
	ensure()
	_marker_world = null
	if not silent() and randf() < 0.3: _schedule_whisper(4.0)

func play_intro() -> bool:
	if silent() or seen("intro"): return false
	play("intro")
	return true

## Rescue cards from the dungeon arrive through main.show_text("<name> — <role>", ...); play the scene instead.
func intercept_text(title: String) -> bool:
	if Game.profile.is_empty(): return false
	for sid in Data.survivors:
		var sv: Dictionary = Data.survivors[sid]
		if title == "%s — %s" % [sv.name, sv.role] and data.get("scenes", {}).has("rescue_" + sid):
			if silent():
				mark_seen("rescue_" + sid); return false
			var lines: Array = data.scenes["rescue_" + sid].duplicate()
			lines.append({"who": "ledger", "text": "%s will be waiting at the refuge." % str(sv.name).split(" ")[0]})
			play_lines("rescue_" + sid, lines)
			return true
	return false

## Talking to a refuge NPC: a pending scene plays first, then `then` (usually the station panel).
func on_talk(sid: String, then: Callable) -> bool:
	if silent() or Game.profile.is_empty() or dialogue.active(): return false
	var sc = pending_talk(sid)
	if sc == "": return false
	play(sc, then)
	return true

func pending_talk(sid: String) -> String:
	if Game.profile.is_empty(): return ""
	var cur = _cur_step()
	if not cur.is_empty() and str(cur.check.get("type", "")) == "talk" and str(cur.check.get("id", "")) == sid:
		var sc: String = str(cur.check.scene)
		if not seen(sc): return sc
	if not Data.survivors.has(sid): return ""
	var u = "unlock_" + str(Data.survivors[sid].building)
	if data.get("scenes", {}).has(u) and not seen(u): return u
	return ""

## v0.7: true when the live story step can only progress at the refuge (the HUD then shows the tracked quest on roads).
func refuge_bound() -> bool:
	var cur = _cur_step()
	return cur.is_empty() or str(cur.get("check", {}).get("type", "")) in ["talk", "upgrades", "home_ended", "dawn"]

func _cur_step() -> Dictionary:
	var s = st(); var chs = chapters()
	if int(s.ch) >= chs.size(): return {}
	var steps: Array = chs[int(s.ch)].steps
	return steps[int(s.step)] if int(s.step) < steps.size() else {}

# ------------------------------------------------------------------ scenes
func speaker(who: String) -> Dictionary:
	var sp: Dictionary = data.get("speakers", {})
	if sp.has(who):
		var d: Dictionary = sp[who].duplicate()
		d.color = Color.html(d.get("color", "#c9a45a"))
		return d
	if who == "you" and not Game.profile.is_empty() and not Game.profile.char.is_empty():
		var c = Game.ch()
		var cl: Dictionary = Data.classes.get(c["class"], {})
		return {"name": str(c.name), "color": Color.html(cl.get("color", "#c9a45a")), "player": c["class"]}
	if Data.survivors.has(who):
		var sv: Dictionary = Data.survivors[who]
		return {"name": sv.name, "role": sv.role, "color": Color.html(sv.color), "survivor": who}
	var tf: Dictionary = Quests.folk()   # v0.7 townsfolk of Ashwick proper
	if tf.has(who):
		var t: Dictionary = tf[who]
		return {"name": str(t.name), "role": str(t.role), "color": Color.html(str(t.get("color", "#c9a45a"))).lerp(UiTheme.BONE, 0.25), "townsfolk": who}
	return {"name": who.capitalize(), "color": UiTheme.BONE}

func play(id: String, then: Callable = Callable()) -> void:
	var lines: Array = data.get("scenes", {}).get(id, [])
	if lines.is_empty():
		if then.is_valid(): then.call()
		return
	play_lines(id, lines, then)

func play_lines(id: String, lines: Array, then: Callable = Callable()) -> void:
	mark_seen(id)
	if silent():
		if then.is_valid(): then.call()
		return
	if Game.world is Refuge: Game.save_game()
	dialogue.play(lines, then)

func _schedule_whisper(delay: float) -> void:
	var vs: Array = data.get("voices", [])
	if vs.is_empty(): return
	var pick = vs[randi() % vs.size()]
	for i in 6:
		if not (pick in _recent_voices): break
		pick = vs[randi() % vs.size()]
	_recent_voices.append(pick)
	if _recent_voices.size() > 6: _recent_voices.pop_front()
	_whisper_text = pick
	_whisper_t = delay

func _safe(refuge_only: bool) -> bool:
	if silent() or dialogue.active(): return false
	if main and main.get("panel") != null: return false
	if Game.paused_ui or get_tree().paused: return false
	if Siege.current != null and is_instance_valid(Siege.current) and Siege.current.busy(): return false   # v0.5: no scenes mid-siege
	var p = Game.player
	if p == null or not is_instance_valid(p) or not p.alive: return false
	if refuge_only and not (Game.world is Refuge): return false
	return Game.world != null and is_instance_valid(Game.world)

func _process(dt: float) -> void:
	_banner_hold = maxf(_banner_hold - dt, 0.0)
	if _whisper_t >= 0.0 and not get_tree().paused and _banner_hold <= 0.0:
		_whisper_t -= dt
		if _whisper_t < 0.0 and Game.world != null and not silent() and not dialogue.active():
			dialogue.whisper(_whisper_text)
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	if Game.profile.is_empty() or Game.profile.get("char", {}).is_empty(): return
	ensure()
	var s: Dictionary = Game.profile.story
	# rescues seen through other paths (scripts, tests) count as heard
	for sid in Game.profile.survivors:
		if not (sid in s.known):
			s.known.append(sid)
			if not dialogue.active(): mark_seen("rescue_" + str(sid))
	# building upgrades -> a line from the owner next time we're home
	for bid in Game.profile.buildings:
		var t: int = int(Game.profile.buildings[bid])
		var old: int = int(s.tiers.get(bid, t))
		if t > old and t >= 2 and data.get("scenes", {}).has("up_" + bid) and not ("up_" + bid in _queue):
			_queue.append("up_" + bid)
		s.tiers[bid] = t
	if Game.world == null or not is_instance_valid(Game.world): return
	_advance(false)
	# chapter opener plays once, the next time we're safely home
	var chs = chapters()
	if int(s.ch) < chs.size():
		var op: String = str(chs[int(s.ch)].opener)
		if op != "" and not seen(op) and not (op in _queue) and (op != "intro" or bool(Game.profile.get("intro_seen", false))):
			_queue.push_front(op)
	_quest_tick()   # v0.7
	if main and main.has_method("in_town") and main.in_town(): _update_town_markers()
	if Game.world is Refuge:
		_dawn_tick()   # v1.0
		_update_markers()
		if not _queue.is_empty() and _safe(true):
			var id = _queue.pop_front()
			if not seen(id) or id.begins_with("up_"): play(id)

# ------------------------------------------------------------------ refuge markers
func _update_markers() -> void:
	var w = Game.world
	if _marker_world != w:
		_markers = {}; _marker_world = w
	var want := {}
	for n in get_tree().get_nodes_in_group("interactables"):
		if not (n is Interactable) or not (n.kind in ["station", "stash"]): continue
		var sid: String = str(n.data.get("sid", ""))
		if sid == "" or silent() or pending_talk(sid) == "": continue
		want[sid] = true
		if not _markers.has(sid) or not is_instance_valid(_markers[sid]):
			var l = Label3D.new()
			l.text = "!"
			l.font = UiTheme.serif(); l.font_size = 200; l.pixel_size = 0.006
			l.modulate = UiTheme.GOLD; l.outline_modulate = Color(0.12, 0.05, 0.0, 0.9); l.outline_size = 28
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = false
			l.shaded = false; l.double_sided = true
			w.add_child(l)
			l.global_position = n.global_position + Vector3(0, 2.55, 0)
			_markers[sid] = l
	for sid in _markers.keys():
		var l = _markers[sid]
		if not want.has(sid):
			if is_instance_valid(l): l.queue_free()
			_markers.erase(sid)
		elif is_instance_valid(l):
			var tt = Time.get_ticks_msec() * 0.001
			l.position.y = 2.55 + 0.08 * sin(tt * 2.6 + l.position.x)

# ------------------------------------------------------------------ v0.7 quests: ready notes + townsfolk markers
var _q_ready := {}
var _q_profile = null
var _tmarkers := {}
var _tmarker_world = null

## Read/give/siege quests become ready without an event of their own: say so once.
func _quest_tick() -> void:
	var first = _q_profile != Game.profile.get("quests")
	if first:
		_q_profile = Game.profile.get("quests"); _q_ready = {}
	for d in Quests.active_defs():
		if Quests.is_ready(d.id):
			if not _q_ready.has(d.id):
				_q_ready[d.id] = true
				if not first and d.kind in ["read", "give", "siege"]:
					Game.msg("%s — return to %s" % [d.title, Quests.first_name(d.npc)], UiTheme.GOLD)
		else: _q_ready.erase(d.id)

func _update_town_markers() -> void:
	var w = Game.world
	if _tmarker_world != w:
		_tmarkers = {}; _tmarker_world = w
	for n in get_tree().get_nodes_in_group("interactables"):
		if not (n is Interactable) or n.kind != "townsfolk": continue
		var id: String = str(n.data.get("id", ""))
		var mk: String = "" if silent() else Quests.marker_for(id)
		var l = _tmarkers.get(id)
		if mk == "":
			if l != null and is_instance_valid(l): l.visible = false
			continue
		if l == null or not is_instance_valid(l):
			l = Label3D.new()
			l.font = UiTheme.serif(); l.font_size = 200; l.pixel_size = 0.006
			l.outline_modulate = Color(0.12, 0.05, 0.0, 0.9); l.outline_size = 28
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.shaded = false; l.double_sided = true
			n.add_child(l)
			_tmarkers[id] = l
		l.visible = true
		l.text = mk
		l.modulate = UiTheme.TEAL if mk == "?" else UiTheme.GOLD
		var h = 2.55 * float(Quests.folk().get(id, {}).get("height", 1.0))
		l.position = Vector3(0, h + 0.08 * sin(Time.get_ticks_msec() * 0.0026 + float(id.length())), 0)


# ------------------------------------------------------------------ v1.0 chapter IX: the Dawn Road, the ending, dawn at home
var _gate: Node3D = null
var _gate_world = null
var _dawn_world = null

## True while chapter IX's step waits (the lit gap behind the milepost is open).
func dawn_open() -> bool:
	var cur = _cur_step()
	return not cur.is_empty() and str(cur.get("check", {}).get("type", "")) == "dawn"

func dawn_walked() -> bool:
	return not Game.profile.is_empty() and bool(st().get("dawn", false))

func dawn_line(sid: String) -> String:
	var d: Dictionary = data.get("dawn", {})
	if sid == "watchers": return str(d.get("watchers", ""))
	return str(d.get("lines", {}).get(sid, ""))

## [{t, dur, text, who, ref}] for the ending's narration.
func ending_lines() -> Array:
	return data.get("ending", [])

func _dawn_tick() -> void:
	var w = Game.world
	# the gate behind the milepost while chapter IX waits
	if _gate_world != w:
		_gate_world = w; _gate = null
	var want := dawn_open()
	if want and (_gate == null or not is_instance_valid(_gate)):
		var g = DawnRoad.Gate.new()
		g.on_use = _ask_dawn
		g.setup("dawn_gate", Vector3(0, 0, 22.0), {})
		_gate = g
	elif not want and _gate != null and is_instance_valid(_gate):
		_gate.queue_free(); _gate = null
	# after the ending the refuge wakes at first light (unless the night has come for it)
	if dawn_walked() and _dawn_world != w and "atmos" in w and w.atmos:
		var night: bool = float(w.get("tod")) > 0.05 or (Siege.current != null and is_instance_valid(Siege.current) and Siege.current.busy())
		if not night:
			_dawn_world = w
			w.atmos.set_tod(0.34, true)

func _ask_dawn() -> void:
	if main == null or dialogue.active(): return
	main.confirm("The Dawn Road", "Everyone you brought home walks with you. Nothing on this road will lift a hand against you.\n\nThere is no turning back once you set out.", func(): start_dawn())

## Leave the refuge for the Dawn Road (main's own scene swap, done from here so main's menus stay untouched).
func start_dawn(auto: bool = false) -> DawnRoad:
	if main == null: return null
	if Game.world is Refuge: Game.save_game()
	main._close_panel()
	main._clear_world()
	if main.has_method("_free_backdrop"): main._free_backdrop()
	if main.title_root:
		main.title_root.queue_free(); main.title_root = null
	var d := DawnRoad.new()
	d.main = main
	d.autowalk = auto
	main.add_child(d)
	main.world = d
	d.build()
	if main.has_method("_fade_from_black"): main._fade_from_black()
	return d

## The credits have rolled: chapter IX is done, and someone has something to say by the fire.
func on_dawn_done() -> void:
	if Game.profile.is_empty(): return
	var s = st()
	s["dawn"] = true
	if not seen("dawn_home") and not ("dawn_home" in _queue): _queue.append("dawn_home")
	Game.save_game()
