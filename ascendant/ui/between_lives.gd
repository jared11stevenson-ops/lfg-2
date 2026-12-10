class_name BetweenLives
extends Control
## BLOODLINE, the AGE beat between two lives (overhaul WP2). After a death the world turns forward a block of seasons ("while you slept") behind a full-screen
## parchment montage, the dead animal's life's work feeds its kin, the first awakening of the player's kind gets a scripted beat, and one council card may be dealt.
##   BetweenLives.begin(play, info, on_done)   info: {gen, cause, killer_name, score, xp_total, level, picks, heir_picks, food_brought, kills, life_s (optional)}
## Stages: block (time-sliced ticks) -> summary -> awaken (once per run) -> card (if due) -> after_card -> done (on_done.call(result) or on_done.call()).
## Time slicing: the world advances with EcoSim.step_begin/step_slice, a few milliseconds per frame; one call of pump() never completes more than ONE tick, and a
## slow frame lowers the budget (a very slow frame skips the sim entirely), so a phone never freezes. The scene tree is paused while this runs (the life is over)
## and the pause is restored even if the play scene is freed mid-block (_exit_tree).

const BLOCK_TICKS := 14            # seasons per life at generation 1 for a ~4-minute life (tunable)
const MIN_TICKS := 8
const MAX_TICKS := 24
const BUDGET_USEC := 8000          # per-frame world time at the start of the block
const MIN_BUDGET_USEC := 2500
const MAX_BUDGET_USEC := 12000
const SKIP_BUDGET_USEC := 22000    # after SKIP: bigger slices, still at most one tick per frame
const SLOW_FRAME_S := 0.12         # a frame slower than this: do no sim work next frame (let the phone breathe)
const KIN_CAP := 20                # the most kin one life can feed
const KIN_FRAC_CAP := 0.25         # ... and never more than a quarter of the deme it feeds
const LORE_CAP := 8.0              # the most lore (civ xp) one life can teach
const CULTURE_CAP := 6.0           # before a people exists: the most culture (deme ratchet, the 4th gate of the dawn) one life adds
const SUMMARY_AUTO_S := 7.0
const AWAKEN_S := 10.0
const AFTER_CARD_S := 4.5

var play: Node
var sim: EcoSim
var info: Dictionary = {}
var on_done: Callable
var psp := -1
var stage := "block"
var ticks_total := 0
var ticks_done := 0
var budget_usec := BUDGET_USEC
var skipping := false
var start_tick := 0
var lines: Array = []              # ranked montage lines [{head, text, score, t}]
var effect: Dictionary = {}        # what the life's work did (feed())
var awakened := false
var card_type := ""
var card_choice := ""
var after_line := ""
var frame_ms: Array = []           # real frame times during the block
var pump_ms: Array = []            # sim work per frame during the block
var finished := false
var _carry := false                # a tick the play scene had started: finished first, not counted
var _last_pump_ms := 0.0
var _skip_next := false            # true right after a frame given back to the phone
var _stage_t := 0.0
var _was_paused := false
var _paused_by_me := false
var _restore_modes: Array = []     # [[node, mode]]
var _hidden: Array = []            # [[node, visible]] layers hidden under the opaque montage
var _cam_zoom0 := Vector2.ONE
var _cards: CouncilCards = null
var _btn := Rect2()
var _press := Vector2(-1, -1)
var _seen_events := 0
var _awaken_lines: Array = []
var _awaken_title := ""

# ------------------------------------------------------------------ entry point
## Start the between-lives sequence on top of the play scene. Returns the node (a child of a new CanvasLayer under play).
static func begin(p: Node, inf: Dictionary, done: Callable = Callable()) -> BetweenLives:
	var bl := BetweenLives.new()
	bl.play = p; bl.info = inf; bl.on_done = done
	bl.sim = p.sim
	var layer := CanvasLayer.new(); layer.layer = 60; layer.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.name = "BetweenLivesLayer"
	p.add_child(layer)
	layer.add_child(bl)
	return bl

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	if is_inside_tree(): UiKit.fit_safe(self)
	setup()
	if is_inside_tree():
		_was_paused = get_tree().paused
		if not _was_paused: get_tree().paused = true; _paused_by_me = true
		for n in [play.get("sfx"), play.get("cam")]:          # the stinger and the slow pull-back must run while the world is paused
			if n is Node: _restore_modes.append([n, (n as Node).process_mode]); (n as Node).process_mode = Node.PROCESS_MODE_ALWAYS
		var cam = play.get("cam")
		if cam is Camera2D: _cam_zoom0 = (cam as Camera2D).zoom
		# the montage is opaque: stop drawing the world and the HUD under it (on a phone the creature art is the biggest per-frame cost, and every
		# millisecond not spent drawing goes to the world simulation instead). The world comes back for the awakening's pull-back.
		for ch in play.get_children():
			if ch == get_parent(): continue
			if ch is CanvasLayer: _hidden.append([ch, (ch as CanvasLayer).visible]); (ch as CanvasLayer).visible = false
			elif ch is CanvasItem and ch == play.get("world"): _hidden.append([ch, (ch as CanvasItem).visible]); (ch as CanvasItem).visible = false

## Everything that does not need the tree (tests call it directly).
func setup() -> void:
	if sim == null and play != null: sim = play.sim
	var pp = play.get("player_sp") if play != null else null
	psp = int(pp) if pp != null and int(pp) >= 0 else sim.player_sp
	if psp >= 0: sim.player_sp = psp
	ticks_total = ticks_for(info)
	start_tick = sim.tick
	_seen_events = sim.events.size()
	_carry = sim.stepping
	# a people that already existed before this block (a mature world) gets no awakening scene: it woke long ago
	if psp >= 0 and not sim.planet_flags.has("bl_awakened") and not Doctrine.players_civ(sim, psp).is_empty() and not bool(info.get("force_awakening", false)):
		sim.planet_flags["bl_awakened"] = "before"
	effect = feed(sim, psp, info)

func _exit_tree() -> void:
	_release()

func _release() -> void:
	if _paused_by_me and is_inside_tree(): get_tree().paused = _was_paused
	_paused_by_me = false
	for pr in _restore_modes:
		if is_instance_valid(pr[0]): (pr[0] as Node).process_mode = pr[1]
	_restore_modes = []
	for pr in _hidden:
		if is_instance_valid(pr[0]): pr[0].visible = pr[1]
	_hidden = []
	var cam = play.get("cam") if is_instance_valid(play) else null
	if is_instance_valid(cam) and cam is Camera2D: (cam as Camera2D).zoom = _cam_zoom0

## Seasons this death turns the world: a longer life and a later generation mean a longer sleep.
static func ticks_for(inf: Dictionary) -> int:
	if inf.has("ticks"): return int(inf["ticks"])
	var life_s: float = float(inf.get("life_s", 240.0))
	var gen: int = int(inf.get("gen", 1))
	var t: float = float(BLOCK_TICKS) * clampf(life_s / 240.0, 0.6, 1.5) + 0.5 * float(mini(maxi(gen - 1, 0), 10))
	return clampi(int(round(t)), MIN_TICKS, MAX_TICKS)

# ------------------------------------------------------------------ the time-sliced block
## Do up to budget microseconds of world work. Completes at most ONE tick per call; returns true when this call completed a counted tick.
func pump(budget: int) -> bool:
	if sim == null: return false
	if not sim.stepping:
		if ticks_done >= ticks_total: return false
		sim.step_begin()
	if sim.step_slice(budget):
		if _carry: _carry = false; return false
		ticks_done += 1
		_collect()
		return true
	return false

func block_done() -> bool: return ticks_done >= ticks_total and not sim.stepping

func skip() -> void:
	skipping = true
	if stage == "block": budget_usec = SKIP_BUDGET_USEC

func _process(dt: float) -> void:
	if finished: return
	if sim == null or not is_instance_valid(play) or play.get("sim") != sim:
		abort(); return
	_stage_t += dt
	match stage:
		"block":
			frame_ms.append(dt * 1000.0)
			# the budget follows what the frame can afford: drawing cost = frame time minus our own sim work; keep the frame under ~45 ms (>= 22 fps)
			var draw_ms: float = maxf(dt * 1000.0 - _last_pump_ms, 0.0)
			var cap: int = SKIP_BUDGET_USEC if skipping else MAX_BUDGET_USEC
			var room: int = int((45.0 - draw_ms) * 1000.0)
			budget_usec = clampi(mini(room, int(budget_usec * 1.2) + 300), MIN_BUDGET_USEC, cap)
			if dt > SLOW_FRAME_S and _last_pump_ms > 0.5 * dt * 1000.0 and not _skip_next:          # our own work made the last frame very slow: give this one back (never two in a row)
				_skip_next = true
				pump_ms.append(0.0); _last_pump_ms = 0.0
			else:
				_skip_next = false
				var t0 := Time.get_ticks_usec()
				pump(budget_usec)
				_last_pump_ms = (Time.get_ticks_usec() - t0) / 1000.0
				pump_ms.append(_last_pump_ms)
			if block_done(): _goto("summary")
		"summary":
			if _stage_t > (2.5 if skipping else SUMMARY_AUTO_S): _advance()
		"awaken":
			var cam = play.get("cam")
			if cam is Camera2D:
				var k: float = clampf(_stage_t / 7.0, 0.0, 1.0)
				(cam as Camera2D).zoom = _cam_zoom0 * lerpf(1.0, 0.55, k * k * (3.0 - 2.0 * k))
			if _stage_t > AWAKEN_S: _advance()
		"card":
			var civ := Council.people(sim)
			if civ.is_empty() or (Council.state(civ)["cur"] as Dictionary).is_empty():
				var lg: Array = Council.chronicle(civ, 1) if not civ.is_empty() else []
				if not lg.is_empty():
					var e: Dictionary = lg[0]
					after_line = str(e["text"]); card_choice = after_line
					var chips: Array = e.get("chips", [])
					if not chips.is_empty(): after_line += "\n" + "  ·  ".join(PackedStringArray(chips.slice(0, 5)))
				if is_instance_valid(_cards): _cards.queue_free()
				_goto("after_card" if after_line != "" else "done")
		"after_card":
			if _stage_t > AFTER_CARD_S: _advance()
	queue_redraw()

func _goto(s: String) -> void:
	stage = s; _stage_t = 0.0
	_show_world(s == "awaken")
	if s == "awaken":
		var snd = play.get("sfx")
		if snd != null and snd.has_method("play_stinger"): snd.play_stinger("wonder", 0.9)
	elif s == "card":
		var c := Council.deal_between_lives(sim)
		if c.is_empty(): _goto("done"); return
		card_type = str(c.get("type", "?"))
		_cards = CouncilCards.new(); _cards.play = play; _cards.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_cards)
		_cards.position = Vector2.ZERO; _cards.size = size          # this node already keeps clear of the notch
	elif s == "done":
		_finish()

func _show_world(on: bool) -> void:
	for pr in _hidden:
		if is_instance_valid(pr[0]) and pr[0] == play.get("world"): pr[0].visible = on and bool(pr[1])

## Next stage after the current one has been read (tap or timer).
func _advance() -> void:
	match stage:
		"block": skip()
		"summary":
			if awakening_due(sim, psp, info):
				sim.planet_flags["bl_awakened"] = sim.tick; awakened = true
				_build_awakening(); _goto("awaken")
			else: _goto("card")
		"awaken": _goto("card")
		"after_card": _goto("done")

func _finish() -> void:
	if finished: return
	finished = true
	if is_instance_valid(play) and play.has_method("_chronicle_new_events"): play._chronicle_new_events()     # the play scene's chronicle and journal catch up
	var res := result()
	_release()
	var layer := get_parent()
	if is_instance_valid(layer) and layer is CanvasLayer: layer.queue_free()
	else: queue_free()
	if on_done.is_valid():
		if on_done.get_argument_count() >= 1: on_done.call(res)
		else: on_done.call()

## The play scene went away mid-block: stop quietly (no callback; the pause is restored in _exit_tree).
func abort() -> void:
	finished = true
	_release()
	if is_inside_tree(): queue_free()

func result() -> Dictionary:
	var fs: Array = frame_ms.duplicate(); fs.sort()
	var ps: Array = pump_ms.duplicate(); ps.sort()
	return {"ticks": ticks_done, "ticks_total": ticks_total, "lines": lines.map(func(l): return str(l["head"]) + ": " + str(l["text"])), "effect": effect,
		"awakened": awakened, "card": card_type, "choice": card_choice, "frames": fs.size(),
		"frame_ms_max": fs.back() if not fs.is_empty() else 0.0, "frame_ms_p95": fs[int(fs.size() * 0.95)] if not fs.is_empty() else 0.0,
		"pump_ms_max": ps.back() if not ps.is_empty() else 0.0, "pump_ms_p95": ps[int(ps.size() * 0.95)] if not ps.is_empty() else 0.0}

# ------------------------------------------------------------------ what happened: the drama ranking
const WEIGHT := {"dawn": 100, "space": 95, "hegemony": 80, "wonder": 80, "collapse": 72, "conquest": 70, "war": 62, "era": 60, "extinction": 58, "civ": 55,
	"disaster": 50, "reckoning": 50, "schism": 48, "famine": 45, "crisis": 45, "speciation": 40, "vassal": 40, "planet": 40, "heretic_return": 40, "alliance": 38,
	"domestication": 36, "new_tongue": 35, "doctrine": 35, "contact": 34, "invention": 32, "innovation": 30, "theft": 30, "tech": 28, "harm": 25, "succession": 25,
	"meme": 20, "trade": 15, "build": 12, "expand": 10}
const HEAD := {"dawn": "A DAWN OF MIND", "space": "TO THE SKY", "hegemony": "AN EMPIRE RISES", "wonder": "A WONDER STANDS", "collapse": "A PEOPLE FALLS",
	"conquest": "CONQUEST", "war": "WAR", "era": "A NEW AGE", "extinction": "GONE FOREVER", "civ": "A PEOPLE", "disaster": "THE WORLD SHAKES", "reckoning": "RECKONING",
	"schism": "SCHISM", "famine": "FAMINE", "crisis": "CRISIS", "speciation": "A NEW KIND", "vassal": "BENT THE KNEE", "planet": "THE PLANET", "alliance": "ALLIANCE",
	"domestication": "TAMED", "new_tongue": "A NEW TONGUE", "doctrine": "A CREED", "contact": "FIRST CONTACT", "invention": "DISCOVERY", "innovation": "DISCOVERY",
	"theft": "STOLEN", "tech": "DISCOVERY", "heretic_return": "THE EXILES", "succession": "SUCCESSION", "meme": "AN IDEA SPREADS", "trade": "TRADE", "build": "BUILT",
	"harm": "HARM", "expand": "SPREAD"}

## Drama of one event for this player: type weight, +40 when it is the player's own kind, +10 for a plague. Pure and deterministic.
static func drama(e: Dictionary, player_sp: int) -> int:
	var t: String = str(e.get("type", ""))
	if t == "council": return -1                 # our own card log is shown separately
	var s: int = int(WEIGHT.get(t, 8))
	if player_sp >= 0 and int(e.get("sp", -2)) == player_sp: s += 40 if s >= 30 else 10          # your own kind matters, but a routine hut is still routine
	if t == "disaster" and "plague" in str(e.get("text", "")).to_lower(): s += 10
	return s

static func head_of(e: Dictionary, player_sp: int) -> String:
	var t: String = str(e.get("type", ""))
	var h: String = str(HEAD.get(t, "MEANWHILE"))
	if t == "disaster" and "plague" in str(e.get("text", "")).to_lower(): h = "PLAGUE"
	if player_sp >= 0 and int(e.get("sp", -2)) == player_sp: h = "YOUR KIND · " + h
	return h

## The n most dramatic events (deduplicated by text), best first; ties broken by tick then text so the order never depends on anything else.
static func rank(evs: Array, player_sp: int, n: int = 5) -> Array:
	var rows: Array = []
	var seen := {}
	for e in evs:
		var sc := drama(e, player_sp)
		var tx := _clean(str(e.get("text", "")))
		if sc < 0 or tx == "" or seen.has(tx): continue
		seen[tx] = true
		var hd := head_of(e, player_sp)
		var pre := hd.get_slice(" · ", hd.get_slice_count(" · ") - 1).to_lower() + ": "
		if tx.to_lower().begins_with(pre): tx = tx.substr(pre.length()); tx = tx.left(1).to_upper() + tx.substr(1)     # "FIRST CONTACT / First contact: ..." says it once
		rows.append({"head": hd, "text": tx, "score": sc, "tick": int(e.get("tick", 0)), "type": str(e.get("type", ""))})
	rows.sort_custom(func(a, b):
		if a["score"] != b["score"]: return a["score"] > b["score"]
		if a["tick"] != b["tick"]: return a["tick"] < b["tick"]
		return str(a["text"]) < str(b["text"]))
	var out: Array = []
	var per := {}
	for r in rows:          # variety: at most two lines of one kind of event
		if int(per.get(r["type"], 0)) >= 2: continue
		per[r["type"]] = int(per.get(r["type"], 0)) + 1
		out.append(r)
		if out.size() >= n: break
	return out

static func _clean(s: String) -> String:
	s = s.strip_edges()
	if s.length() > 110: s = s.substr(0, 107).strip_edges() + "..."
	if s != "" and not s.ends_with(".") and not s.ends_with("!") and not s.ends_with("...") and not s.ends_with("?"): s += "."
	return s

## Events of this block (robust to the sim trimming its event log): everything after start_tick, newest scanned from the end.
func block_events() -> Array:
	var out: Array = []
	var i := sim.events.size() - 1
	while i >= 0:
		var e: Dictionary = sim.events[i]
		if int(e.get("tick", 0)) <= start_tick: break
		out.push_front(e); i -= 1
	return out

func _collect() -> void:
	var old := {}
	for l in lines: old[l["text"]] = l["t"]
	var ranked := rank(block_events(), psp, 5)
	for l in ranked: l["t"] = old.get(l["text"], Time.get_ticks_msec() / 1000.0)
	lines = ranked

## The lines the montage shows: the ranked events, topped up to three with quiet lines (seasons passed, the nemesis) when the world was calm.
func shown_lines() -> Array:
	var out: Array = lines.duplicate()
	var nem: String = str(info.get("killer_name", ""))
	if out.size() < 3 and nem != "": out.append({"head": "YOUR NEMESIS", "text": "%s still hunts your blood." % nem, "t": 0.0})
	if out.size() < 3 and ticks_done > 0: out.append({"head": "THE SEASONS", "text": "%d seasons turned over the land where you fell." % ticks_done, "t": 0.0})
	return out

# ------------------------------------------------------------------ life's work feeds the people
## Translate the life (food brought home, kills, level, score) into kin added to the player's own deme (its people's home deme when a people exists) plus a little
## lore for the people. Capped (KIN_CAP and a quarter of the deme; LORE_CAP) and applied once per generation (planet_flags["bl_fed_gen"]).
## Returns {kin, before, after, home, lore, applied, line}.
static func feed(s: EcoSim, player_sp: int, inf: Dictionary) -> Dictionary:
	var gen: int = int(inf.get("gen", 1))
	var out := {"kin": 0, "before": 0, "after": 0, "home": "kin", "lore": 0.0, "applied": false, "line": ""}
	if player_sp < 0 or player_sp >= s.species.size(): return out
	var food: float = float(inf.get("food_brought", 0)); var kills: float = float(inf.get("kills", 0))
	var level: float = float(inf.get("level", 1)); var score: float = float(inf.get("score", 0))
	var raw: float = 1.5 * food + 2.0 * kills + level + score / 250.0
	var civ := Doctrine.players_civ(s, player_sp)
	var dm: Dictionary = {}
	if not civ.is_empty():
		for d in s.pops[int(civ.get("home", 0))]:
			if int(d["sp"]) == player_sp and (dm.is_empty() or float(d["n"]) > float(dm["n"])): dm = d
	if dm.is_empty():
		for r in s.pops.size():
			for d in s.pops[r]:
				if int(d["sp"]) == player_sp and (dm.is_empty() or float(d["n"]) > float(dm["n"])): dm = d
	if dm.is_empty():
		out["line"] = "No kin were left to feed. Your line walks alone."
		return out
	var bp: int = int(s.species[player_sp].get("bp", 0))
	out["home"] = home_word(dm["g"], bp, not civ.is_empty())
	var n0: float = float(dm["n"])
	var kin: int = int(clampf(round(raw), 0.0, minf(float(KIN_CAP), maxf(1.0, floor(n0 * KIN_FRAC_CAP)))))
	out["kin"] = kin; out["before"] = int(round(n0))
	var lore := 0.0
	if not civ.is_empty(): lore = clampf(round(level + 0.5 * kills + 0.25 * food), 0.0, LORE_CAP)
	out["lore"] = lore
	var culture := 0.0
	if civ.is_empty(): culture = clampf(round(0.5 * level + 0.5 * kills), 0.0, CULTURE_CAP)
	out["culture"] = culture
	var done: bool = int(s.planet_flags.get("bl_fed_gen", -1)) == gen
	if not done:
		dm["n"] = n0 + float(kin)
		if lore > 0.0: civ["xp"] = float(civ.get("xp", 0.0)) + lore
		if culture > 0.0: dm["ratchet"] = float(dm.get("ratchet", 0.0)) + culture
		s.planet_flags["bl_fed_gen"] = gen
		out["applied"] = true
	out["after"] = int(round(float(dm["n"])))
	if kin <= 0: out["line"] = "Your life brought nothing home; the %s holds at %d." % [out["home"], out["after"]]
	else: out["line"] = "Your life fed %d of your kin; the %s grew to %d." % [kin, out["home"], out["after"]]
	if lore > 0.0: out["line"] += " %s learned from your deeds (+%d lore)." % [_short(str(civ.get("name", "Your people"))), int(lore)]
	if culture > 0.0: out["line"] += " They remember your tricks (+%d culture toward a mind)." % int(culture)
	return out

static func _short(n: String) -> String: return n if n.length() <= 22 else n.split(" ")[0]

static func body_of(g: PackedFloat32Array, bp: int) -> String:
	if bp in [Genome.BP.AVIAN, Genome.BP.BAT] or (bp == Genome.BP.INSECT and g[Genome.I_WING] > 0.3): return "flier"
	if Genome.aquatic_bp(bp): return "swimmer"
	if g[Genome.I_BURROW] > 0.45: return "burrower"
	if g[Genome.I_AQUA] > 0.6: return "swimmer"
	return "walker"

static func home_word(g: PackedFloat32Array, bp: int, people: bool) -> String:
	var b := body_of(g, bp)
	if people: return {"flier": "roost-town", "burrower": "warren-city", "swimmer": "reef-hold", "walker": "home camp"}[b]
	return {"flier": "roost", "burrower": "warren", "swimmer": "shoal", "walker": "herd"}[b]

# ------------------------------------------------------------------ the dawn of mind
## True once per run: when the player's kind has a living people and the awakening has not been shown (info.force_awakening shows it for tests/shots).
static func awakening_due(s: EcoSim, player_sp: int, inf: Dictionary = {}) -> bool:
	if player_sp < 0: return false
	var flag = s.planet_flags.get("bl_awakened", null)
	if bool(inf.get("force_awakening", false)) and (flag == null or str(flag) == "before"): return true
	if flag != null: return false
	return not Doctrine.players_civ(s, player_sp).is_empty()

const AWAKE_BODY := {"flier": "High in the wind, a thousand wings turned the same way at once, and for the first time one of you asked why.",
	"burrower": "Deep in the galleries one digger stopped, and listened, and the others stopped with it.",
	"swimmer": "In the shoal the turning was no longer only fear: someone turned, and meant it.",
	"walker": "Across the grass one of you looked at the far hills and wondered what lay past them."}
const AWAKE_SENSE := {"chirp": "A click went out into the dark and came back carrying a name.",
	"scent": "A trail was laid that meant not food, not danger, but: us.",
	"tremor": "The ground carried a rhythm no animal had drummed before.",
	"glow": "A light pulsed in a pattern, and another answered it.",
	"song": "A song was sung twice, the same, and the second time it was remembered.",
	"sign": "A gesture was made, and copied, and passed on."}

func _build_awakening() -> void:
	var civ := Doctrine.players_civ(sim, psp)
	_awaken_title = "THE DAWN OF MIND"
	var body := "walker"; var sense := "sign"; var name_ := str(sim.species[psp]["name"]) if psp >= 0 else "your kind"
	if not civ.is_empty():
		var lz := Council.lens(sim, civ)
		body = str(lz["body"]); sense = str(lz["sense"]); name_ = str(civ.get("name", name_))
	_awaken_lines = [AWAKE_BODY.get(body, AWAKE_BODY["walker"]), AWAKE_SENSE.get(sense, AWAKE_SENSE["sign"]),
		"Your blood carried this. They call themselves %s now." % name_]

# ------------------------------------------------------------------ input (one thumb: the big button, or tap anywhere once a stage has been read)
func _input(ev: InputEvent) -> void:
	if finished or stage == "card": return
	var pos := Vector2(-1, -1); var down := false; var up := false
	if ev is InputEventScreenTouch: pos = ev.position - global_position; down = ev.pressed; up = not ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not Touch.active: pos = ev.position - global_position; down = ev.pressed; up = not ev.pressed
	elif ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == KEY_SPACE or ev.keycode == KEY_ENTER or ev.keycode == KEY_ESCAPE): tap_button(); get_viewport().set_input_as_handled(); return
	else:
		if ev is InputEventScreenDrag or ev is InputEventMouseMotion: get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	tap_at(pos, down, up)

## Testable tap: the button acts on lift; outside the block, a tap anywhere after 1 s also continues.
func tap_at(pos: Vector2, down: bool, up: bool) -> void:
	if down: _press = pos; return
	if not up: return
	if _btn.grow(10.0).has_point(pos) and _btn.grow(10.0).has_point(_press): tap_button()
	elif stage != "block" and _stage_t > 1.0: tap_button()
	_press = Vector2(-1, -1)

func tap_button() -> void:
	if stage == "block": skip()
	else: _advance()

# ------------------------------------------------------------------ drawing
const INK := Color(0.2, 0.13, 0.08)
const RUST := Color(0.6, 0.24, 0.14)
const PARCH := Color(0.92, 0.86, 0.7)

func _draw() -> void:
	var v := size
	if v.x < 10.0: return
	var f := ThemeDB.fallback_font
	var full := Rect2(-position, get_viewport_rect().size)
	match stage:
		"block", "summary": _draw_montage(f, v, full)
		"awaken": _draw_awaken(f, v, full)
		"card": draw_rect(full, Color(0.05, 0.04, 0.08, 0.9))
		"after_card": _draw_after(f, v, full)

func _parchment(full: Rect2) -> void:
	draw_rect(full, PARCH)
	for k in 6:          # a burnt vignette edge, cheap: nested translucent frames
		var g := float(k) * 9.0
		draw_rect(full.grow(-g), Color(0.45, 0.3, 0.15, 0.10), false, 10.0)
	draw_rect(full.grow(-26.0), Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, 0.5), false, 1.5)

func _center(f: Font, s: String, y: float, fsz: int, col: Color, w: float) -> void:
	draw_string(f, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, w, fsz, col)

func _button(f: Font, v: Vector2, label: String) -> void:
	_btn = Rect2(v.x - 260.0, v.y - 84.0, 228.0, 64.0)
	UiKit.panel(self, _btn, 1.0)
	var ts := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
	draw_string(f, _btn.position + Vector2((_btn.size.x - ts.x) * 0.5, 42.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, INK)

func _draw_montage(f: Font, v: Vector2, full: Rect2) -> void:
	_parchment(full)
	_center(f, "WHILE YOU SLEPT", 66.0, 40, INK, v.x)
	var y0: int = start_tick / 4; var y1: int = (start_tick + ticks_done) / 4
	var cause: String = str(info.get("cause", ""))
	var sub := "Generation %d rests%s  ·  Year %d to %d" % [int(info.get("gen", 1)), (" (" + cause + ")") if cause != "" and cause.length() < 28 else "", y0, y1]
	_center(f, sub, 100.0, 22, RUST, v.x)
	var x := 96.0; var w := v.x - 2.0 * x
	var y := 140.0
	var now := Time.get_ticks_msec() / 1000.0
	var bottom := v.y - 150.0
	for l in shown_lines():
		var a: float = clampf((now - float(l["t"])) / 0.6, 0.0, 1.0) if float(l["t"]) > 0.0 else 1.0
		var tw := f.get_multiline_string_size(str(l["text"]), HORIZONTAL_ALIGNMENT_LEFT, w, 24, 2)
		var h: float = 26.0 + minf(tw.y, 64.0) + 8.0
		if y + h > bottom: break
		draw_string(f, Vector2(x, y + 20.0), str(l["head"]), HORIZONTAL_ALIGNMENT_LEFT, w, 22, Color(RUST.r, RUST.g, RUST.b, a))
		draw_multiline_string(f, Vector2(x, y + 48.0), str(l["text"]), HORIZONTAL_ALIGNMENT_LEFT, w, 24, 2, Color(INK.r, INK.g, INK.b, a))
		y += h
	if lines.is_empty() and stage == "block":
		_center(f, "The seasons turn...", y + 30.0, 24, Color(INK.r, INK.g, INK.b, 0.6), v.x)
	# the life's work line
	var el: String = str(effect.get("line", ""))
	if el != "": draw_multiline_string(f, Vector2(x, v.y - 120.0), el, HORIZONTAL_ALIGNMENT_LEFT, v.x - x - 290.0, 24, 2, Color(0.15, 0.35, 0.12))
	# progress bar
	var bar := Rect2(x, v.y - 62.0, v.x - x - 300.0, 20.0)
	draw_rect(bar, Color(0.3, 0.2, 0.1, 0.25))
	var frac: float = clampf(float(ticks_done) / maxf(1.0, float(ticks_total)), 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), UiKit.GOLD)
	draw_rect(bar, INK, false, 2.0)
	_button(f, v, ("SKIP" if not skipping else "...") if stage == "block" else "CONTINUE")

func _draw_awaken(f: Font, v: Vector2, full: Rect2) -> void:
	var k: float = clampf(_stage_t / 1.2, 0.0, 1.0)
	draw_rect(full, Color(0.03, 0.02, 0.07, 0.82 * k))
	var ta: float = clampf((_stage_t - 0.4) / 1.0, 0.0, 1.0)
	_center(f, _awaken_title, v.y * 0.28, 52, Color(0.97, 0.85, 0.5, ta), v.x)
	draw_line(Vector2(v.x * 0.3, v.y * 0.28 + 22.0), Vector2(v.x * 0.7, v.y * 0.28 + 22.0), Color(UiKit.GOLD.r, UiKit.GOLD.g, UiKit.GOLD.b, ta * 0.8), 2.0)
	var y := v.y * 0.28 + 72.0
	for i in _awaken_lines.size():
		var a: float = clampf((_stage_t - 1.4 - 1.6 * float(i)) / 1.0, 0.0, 1.0)
		var s: String = _awaken_lines[i]
		draw_multiline_string(f, Vector2(v.x * 0.14, y), s, HORIZONTAL_ALIGNMENT_CENTER, v.x * 0.72, 26, 2, Color(0.95, 0.92, 0.85, a))
		y += 30.0 * minf(2.0, ceil(f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x / (v.x * 0.72))) + 22.0
	_button(f, v, "CONTINUE")

func _draw_after(f: Font, v: Vector2, full: Rect2) -> void:
	_parchment(full)
	_center(f, "THE CHRONICLE OF CONSEQUENCES", v.y * 0.3, 32, INK, v.x)
	draw_multiline_string(f, Vector2(96.0, v.y * 0.3 + 60.0), after_line, HORIZONTAL_ALIGNMENT_CENTER, v.x - 192.0, 24, 4, INK)
	_button(f, v, "CONTINUE")
