class_name NemesisLayer
extends Node2D
## Binds core/nemesis.gd rivals to living Critters: promotes killers and maulers, steers them (hunt the heir, ambush at the nest, call kin, bluff, flee and
## return), offers the spare / maim / slay / recruit choice when one is beaten, hands the prose to the journal, and draws the HUD (game/nemesis_layer.gd Hud).
## Driven from PlayScene._process via step(dt) so headless bots that call ps._process work too. Additive: play.gd and critter.gd only call in.
var play: PlayScene
var reg := Nemesis.new()
var bodies := {}                 # nid -> Critter (not saved: bodies are re-made from the species' living demes)
var hud: NemesisHud
var wound := {}                  # critter id -> damage dealt to the player this life
var _prev_hp := -1.0
var _poll_t := 0.0
var _war_seen := 0
var pending := -1                # nid of a beaten rival waiting for the player's choice
var pending_t := 0.0
var ticker: Array = []           # [{text, t}] recent feud lines for the on-screen chronicle ticker
var nest := Vector2.ZERO         # where the current heir took up the line (ambushers wait here)
var engaged_kin := {}            # nid -> true once it has called kin this encounter
var bluffed := {}                # nid -> seconds of the current bluff, or -1 once done
var heir_hunts := 0              # bodies sent after an heir (reports)
var clock := 0.0                 # seconds of play this layer has seen (for rates)

static func attach(p: PlayScene, layer: CanvasLayer) -> NemesisLayer:
	var n := NemesisLayer.new(); n.play = p; n.z_index = 30
	p.world.add_child(n); p.world.set_meta("nemesis_layer", n)
	n._war_seen = p.sim.events.size()          # wars of the prehistory are not the player's
	n.hud = NemesisHud.new(); n.hud.nl = n; n.hud.set_anchors_preset(Control.PRESET_FULL_RECT); n.hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(n.hud)
	return n

## Resume the feuds of a saved game: bodies are not saved, so every living rival comes back after its timer.
func adopt(d: Dictionary) -> void:
	if not d.has("rivals"): return
	reg = Nemesis.from_dict(d); reg.lines.clear()
	for n in reg.rivals:
		n["critter_id"] = -1
		if str(n["state"]) == "engaged": n["state"] = "lurking"
		n["hunt_t"] = maxf(float(n["hunt_t"]), 30.0)
	_war_seen = play.sim.events.size()

func _player() -> Critter:
	return play.player if is_instance_valid(play.player) and not play.player.is_queued_for_deletion() else null

func body(nid: int) -> Critter:
	var c = bodies.get(nid, null)
	if c == null or not is_instance_valid(c) or (c as Critter).is_queued_for_deletion(): bodies.erase(nid); return null
	return c

func _info(c: Critter) -> Dictionary:
	var civ_name := ""
	if c.civ_id >= 0 and c.civ_id < play.sim.civs.size(): civ_name = str(play.sim.civs[c.civ_id]["name"])
	var arch := str(play.sim.species[c.sp].get("arch", "")) if c.sp < play.sim.species.size() else ""
	return {"critter_id": c.id, "sp": c.sp, "sp_name": c.sp_name, "arch": arch, "civ_id": c.civ_id, "civ_name": civ_name, "seed": c.id * 31 + c.sp * 7 + play.sim.seed_, "tongue": c.kind, "is_rook": arch == "rook", "home": c.position}

func _bind(n: Dictionary, c: Critter) -> void:
	bodies[int(n["nid"])] = c; n["critter_id"] = c.id
	if c.has_meta("nemesis"): return
	c.set_meta("nemesis", int(n["nid"]))
	var m := Nemesis.body_mult(int(n["rank"]))
	c.hp_max *= float(m["hp"]); c.hp = c.hp_max
	c.ph["bite"] = float(c.ph["bite"]) * float(m["bite"]); c.ph["speed"] = float(c.ph["speed"]) * float(m["speed"])
	c.given_name = str(n["name"])
	c.age_s = maxf(c.age_s, c.life_s * 0.2); c.age_s = minf(c.age_s, c.life_s * 0.5)   # a rival is in its prime and does not die of age mid-feud
	c.think_t = 1.0e9                     # the layer steers it (critter._think only acts)
	engaged_kin.erase(int(n["nid"])); bluffed.erase(int(n["nid"]))

func promote(c: Critter, cause: String) -> Dictionary:
	if not reg.can_promote(c.id, cause): return {}
	if Genome.aquatic_bp(c.bp) and cause != "killed": return {}
	var n := reg.promote(_info(c), cause, play.sim.tick, play.bloodline_id)
	_bind(n, c)
	if cause != "killed": n["state"] = "lurking"; n["hunt_t"] = 70.0
	_flush()
	return n

# ------------------------------------------------------------------ hooks called by play.gd / critter.gd
func on_died(c: Critter, killer) -> void:
	var p := play.player
	if c == p:
		on_player_death("killed" if killer is Critter else "other", killer, {"name": c.display_name(), "sp_name": c.sp_name, "gen": play.generation})
		return
	if c.has_meta("nemesis"):
		var n2 := reg.get_n(int(c.get_meta("nemesis")))
		bodies.erase(int(c.get_meta("nemesis")))
		if n2.is_empty() or not (str(n2["state"]) in ["lurking", "hunting", "engaged", "fled", "maimed", "recruited"]): return
		if killer is Critter and (killer as Critter).has_meta("nemesis"):
			var w := reg.get_n(int((killer as Critter).get_meta("nemesis")))
			if not w.is_empty() and w != n2: reg.on_rival_kills_rival(w, n2, play.sim.tick); _flush(); return
		if killer == null: n2["hunt_t"] = 40.0     # old age or starvation of this body: the name lives on in its kin
		_flush()

## A hit would kill a rival. The player's blow leaves it broken at their feet and asks what to do; returns true when the death is held back.
func on_lethal(c: Critter, from) -> bool:
	var nid := int(c.get_meta("nemesis", -1))
	var n := reg.get_n(nid)
	if n.is_empty() or not (from is Critter and (from as Critter).is_player): return false
	if str(n["state"]) == "recruited": return false
	c.hp = maxf(1.0, c.hp_max * 0.05); c.stun = 99.0; c.state = "wander"; c.move_dir = Vector2.ZERO; c.aggro_to = null
	pending = nid; pending_t = 12.0
	n["state"] = "engaged"
	return true

## The player chose what to do with a beaten rival (HUD buttons, or a bot).
func choose(choice: String) -> void:
	var n := reg.get_n(pending)
	pending = -1
	if n.is_empty(): return
	if choice == "recruit" and not Nemesis.recruitable(n): choice = "spare"
	var c := body(int(n["nid"]))
	reg.on_player_beats(n, choice, play.generation, play.sim.tick, int(n["nid"]) + int(n["losses"]))
	if c:
		c.stun = 0.0
		match choice:
			"slay": c.remove_meta("nemesis"); c.die(play.player)
			"recruit": c.think_t = 1.0e9; c.stun = 0.0
			_:
				c.remove_meta("nemesis"); c.think_t = 0.0; c.state = "flee"; c.target = play.player; bodies.erase(int(n["nid"]))
	if choice == "slay" and int(n["rank"]) >= 2 and int(n["sp"]) >= 0:
		# its kin avenge it: a new rival of the same kind remembers who did this
		var kin := {"critter_id": -1, "sp": n["sp"], "sp_name": n["sp_name"], "arch": n["arch"], "civ_id": n["civ_id"], "civ_name": n["civ_name"], "seed": int(n["nid"]) * 97 + play.sim.tick}
		if reg.can_promote(-1, "avenge"):
			var a := reg.promote(kin, "wounded", play.sim.tick, play.bloodline_id)
			a["grudge"] = 0.7; a["hunt_t"] = 60.0; a["title"] = "Avenger of %s" % n["name"]
			reg.say(play.sim.tick, "%s's kin will not let it lie. %s comes to avenge it." % [n["name"], a["name"]])
	if play.sfx: play.sfx.play_stinger("era", 0.5)
	_flush()

## ENTRY POINT 1 (a life ends). cause: "killed" | "old_age" | "starved" | "other"; killer: the Critter that dealt the blow (or null); run_info: {name, sp_name, gen}
## (defaults from the dying player). When an animal of another species killed you it becomes (or stays) a named nemesis: rank +1, a grown title, a learned
## behaviour, the feud recorded on the bloodline. Returns the card {nid, name, title, full, sp_name, rank, line, prose} or {} when no nemesis is involved.
func on_player_death(cause: String, killer, run_info: Dictionary = {}) -> Dictionary:
	var p := play.player
	if cause != "killed" or not (killer is Critter) or not is_instance_valid(killer): return {}
	var k: Critter = killer
	if is_instance_valid(p) and k.sp == p.sp: return {}
	var n := reg.by_critter(k.id)
	if n.is_empty(): n = promote(k, "killed")
	if n.is_empty(): return {}
	var vname := str(run_info.get("name", p.display_name() if is_instance_valid(p) else "your ancestor"))
	var vsp := str(run_info.get("sp_name", p.sp_name if is_instance_valid(p) else "beast"))
	reg.on_beat_player(n, vname, vsp, int(run_info.get("gen", play.generation)), play.sim.tick, int(n["nid"]) + int(n["wins"]))
	var b := body(int(n["nid"]))
	bodies.erase(int(n["nid"]))     # it leaves the kill: its next body comes for the heir
	n["hunt_t"] = 45.0
	if b and b != p: b.remove_meta("nemesis"); b.think_t = 0.0
	play.set_meta("nem_killer", int(n["nid"]))
	_flush()
	return card(n)

## What the death card shows about a rival.
func card(n: Dictionary) -> Dictionary:
	return {"nid": n["nid"], "name": n["name"], "title": n["title"], "full": Nemesis.full_name(n), "sp_name": n["sp_name"], "rank": n["rank"],
		"line": "You were killed by %s, a %s (rank %d)." % [Nemesis.full_name(n), n["sp_name"], int(n["rank"])], "prose": NemesisProse.death_card(n)}

## play.gd hook after the death card is built: the card names the killer and gives one line of feud prose (drawn by the existing hud.gd death card).
func on_player_died(_killer) -> void:
	if not play.has_meta("nem_killer"): return
	var n := reg.get_n(int(play.get_meta("nem_killer"))); play.remove_meta("nem_killer")
	if n.is_empty() or play.death_card.is_empty(): return
	var cd := card(n)
	play.death_card["line"] = cd["line"]; play.death_card["epitaph"] = cd["prose"]
	play.death_card["nemesis"] = cd

func on_heir(new_line: bool) -> void:
	if _player(): on_heir_spawn(_player(), new_line)

## ENTRY POINT 2 (the heir wakes). Every feud against the line passes to the heir; rivals that hunt heirs set out at once and arrive within the first
## minute (45 s at rank 1, sooner per rank), waiting in ambush just off screen from where the heir woke. Returns the hunting records.
func on_heir_spawn(heir: Critter, new_line: bool = false) -> Array:
	nest = heir.position
	wound.clear(); _prev_hp = -1.0
	var hunters := reg.on_heir(play.bloodline_id, play.generation, play.sim.tick, new_line)
	for n in hunters: bodies.erase(int(n["nid"]))
	_flush()
	return hunters

# ------------------------------------------------------------------ per frame
func step(dt: float) -> void:
	clock += dt
	var p := _player()
	for t in ticker: t["t"] = float(t["t"]) - dt
	ticker = ticker.filter(func(t): return float(t["t"]) > 0.0)
	if pending >= 0:
		pending_t -= dt
		if pending_t <= 0.0: choose("spare")
	if p == null: queue_redraw(); return
	_track_wounds(p)
	_poll_t -= dt
	if _poll_t <= 0.0: _poll_t = 2.0; _poll_peoples()
	for n in reg.active():
		var nid := int(n["nid"])
		var c := body(nid)
		if c == null:
			n["hunt_t"] = float(n["hunt_t"]) - dt
			if float(n["hunt_t"]) <= 0.0 and play.critters.size() < 110: c = _spawn_body(n, p)
			if c == null: continue
		_steer(n, c, p, dt)
	for n in reg.rivals:
		if str(n["state"]) == "recruited":
			var c2 := body(int(n["nid"]))
			if c2:
				c2.state = "wander"; c2.wander_to = p.position + Vector2(60, 40); c2.target = null
				if c2.position.distance_to(p.position) > 1400.0: c2.position = p.position + Vector2(90, 0)
	_flush()
	queue_redraw()

func _track_wounds(p: Critter) -> void:
	if _prev_hp < 0.0: _prev_hp = p.hp
	if p.hp < _prev_hp and p.aggro_to and is_instance_valid(p.aggro_to) and p.aggro_to.sp != p.sp:
		var k: Critter = p.aggro_to
		wound[k.id] = float(wound.get(k.id, 0.0)) + (_prev_hp - p.hp)
	_prev_hp = p.hp
	for kid in wound.keys():
		if float(wound[kid]) < p.hp_max * Nemesis.WOUND_PROMOTE: continue
		var k2: Critter = null
		for c in play.critters: if is_instance_valid(c) and c.id == kid: k2 = c; break
		if k2 == null: wound.erase(kid); continue
		if k2.position.distance_to(p.position) > 420.0 and p.hp > 0.0:      # you got away: it remembers
			wound.erase(kid)
			if k2.carniv >= 0.35 or k2.civ_id >= 0: promote(k2, "wounded")

## A people the line wronged (standing -2) or that won a battle against the player's people sends a champion.
func _poll_peoples() -> void:
	var p := _player()
	for cid in play.rep.keys():
		if float(play.rep[cid]) > -2.0: continue
		var has := false
		for n in reg.rivals: if int(n["civ_id"]) == int(cid) and str(n["state"]) != "dead": has = true
		if has: continue
		var best: Critter = null; var bd := 1.0e9
		for c in play.critters:
			if is_instance_valid(c) and c.civ_id == int(cid) and c != p and not c.has_meta("nemesis"):
				var d: float = c.position.distance_to(p.position)
				if d < bd: bd = d; best = c
		if best: promote(best, "provoked")
	while _war_seen < play.sim.events.size():
		var e: Dictionary = play.sim.events[_war_seen]; _war_seen += 1
		if str(e.get("type", "")) != "war": continue
		var mc := Doctrine.players_civ(play.sim, play.player_sp) if play.player_sp >= 0 else {}
		if mc.is_empty() or not (str(mc["name"]) in str(e["text"])) or int(e.get("sp", -1)) == play.player_sp: continue
		for c in play.critters:
			if is_instance_valid(c) and int(c.sp) == int(e.get("sp", -2)) and c.civ_id >= 0 and not c.has_meta("nemesis"):
				var n := promote(c, "war")
				if not n.is_empty(): n["state"] = "hunting"; n["hunt_t"] = 30.0; bodies.erase(int(n["nid"])); c.remove_meta("nemesis"); c.think_t = 0.0
				break

func _spawn_body(n: Dictionary, p: Critter) -> Critter:
	var sp := int(n["sp"])
	if sp < 0 or sp >= play.sim.species.size(): n["state"] = "forgotten"; return null
	var best: Dictionary = {}; var bn := 0.0; var pr := play.world.region_of(p.position)
	for r in EcoSim.RW * EcoSim.RH:
		for d in play.sim.pops[r]:
			if int(d["sp"]) == sp and float(d["n"]) > 0.5:
				var score: float = float(d["n"]) / (1.0 + absf(float(r % EcoSim.RW - pr % EcoSim.RW)) + absf(float(r / EcoSim.RW - pr / EcoSim.RW)))
				if score > bn: bn = score; best = d
	if best.is_empty():
		n["state"] = "dead"; reg.say(play.sim.tick, "%s's kind is gone from the world, and the feud dies with it." % Nemesis.full_name(n)); return null
	var bp: int = play.sim.species[sp]["bp"]
	var ambush: bool = "ambush" in (n["behaviours"] as Array) and nest != Vector2.ZERO and str(n["state"]) != "hunting"
	var at: Vector2 = nest if ambush else p.position + Vector2.RIGHT.rotated(play.rng.randf() * TAU) * 560.0
	if str(n["state"]) == "hunting" and nest != Vector2.ZERO and p.position.distance_to(nest) < 900.0: at = nest + Vector2.RIGHT.rotated(play.rng.randf() * TAU) * 420.0   # ambush near where the heir woke
	var c := play._make_critter((best["g"] as PackedFloat32Array).duplicate(), bp, sp, at, 0.35)
	if not ambush: c.position = play.world.random_land_near(at, 60.0, play.rng, Genome.aquatic_bp(bp))
	c.civ_id = int(n["civ_id"])
	_bind(n, c)
	if str(n["state"]) == "hunting": heir_hunts += 1
	if str(n["state"]) in ["fled", "maimed"]: n["state"] = "lurking"
	n["hunt_t"] = 0.0
	reg.say(play.sim.tick, ("%s is waiting at your nest." if ambush else "%s has your scent. It is coming.") % Nemesis.full_name(n))
	return c

func _steer(n: Dictionary, c: Critter, p: Critter, dt: float) -> void:
	var nid := int(n["nid"])
	c.think_t = 1.0e9
	if pending == nid: c.stun = maxf(c.stun, 1.0); c.move_dir = Vector2.ZERO; return
	var d := c.position.distance_to(p.position)
	var beh: Array = n["behaviours"]
	# rivals that meet fight each other
	for rid in n["rivals"]:
		var o := body(int(rid))
		if o and o.position.distance_to(c.position) < 220.0 and d > 300.0:
			c.state = "hunt"; c.target = o; c.aggro_to = o; return
	if "flees_returns" in beh and c.hp < c.hp_max * 0.35 and str(n["state"]) != "fled":
		n["state"] = "fled"
	if str(n["state"]) == "fled":
		c.state = "flee"; c.target = p
		if d > 700.0:
			reg.on_player_beats(n, "fled", play.generation, play.sim.tick, nid)
			bodies.erase(nid); c.remove_meta("nemesis"); c.queue_free()
		return
	if "ambush" in beh and nest != Vector2.ZERO and c.position.distance_to(nest) < 200.0 and d > 300.0 and str(n["state"]) != "hunting":
		c.state = "wander"; c.wander_to = c.position; c.move_dir = Vector2.ZERO; return     # waits in the grass by the nest
	if "bluff" in beh and d < 160.0 and float(bluffed.get(nid, 0.0)) >= 0.0:
		var bt: float = float(bluffed.get(nid, 0.0)) + dt
		bluffed[nid] = bt if bt < 1.4 else -1.0
		if bt <= dt * 1.5: play.world.fx_text(c.position, "%s rears up!" % n["name"], Color(1.0, 0.4, 0.3))
		c.state = "wander"; c.move_dir = (c.position - p.position).normalized() * 0.3; c.heading = (p.position - c.position).angle(); return
	if "calls_kin" in beh and d < 320.0 and not engaged_kin.has(nid):
		engaged_kin[nid] = true
		for i in 2:
			var k := play._make_critter(c.genome.duplicate(), c.bp, c.sp, c.position, 0.5)
			k.aggro_to = p; k.state = "hunt"; k.target = p
		play.world.fx_text(c.position, "%s calls its kin!" % n["name"], Color(1.0, 0.55, 0.3))
		reg.say(play.sim.tick, "%s howls, and its kin answer." % Nemesis.full_name(n))
	if d < 900.0 or str(n["state"]) == "hunting":
		n["state"] = "hunting" if d >= 340.0 else "engaged"
		c.state = "hunt"; c.target = p; c.aggro_to = p
	else:
		c.state = "wander"
		if c.position.distance_to(c.wander_to) < 30.0: c.wander_to = play.world.random_land_near(p.position, 500.0, play.rng, Genome.aquatic_bp(c.bp))

func _flush() -> void:
	for l in reg.lines:
		play.journal.append({"tick": int(l["tick"]), "text": str(l["text"]), "scope": "life"})
		play.chronicle.append(str(l["text"]))
		ticker.append({"text": str(l["text"]), "t": 7.0})
	if ticker.size() > 3: ticker = ticker.slice(ticker.size() - 3)
	reg.lines.clear()

## The rival to show on the HUD: the tensest living one. {} when none.
func focus_rival() -> Dictionary:
	var p := _player(); var best: Dictionary = {}; var bt := -1.0
	for n in reg.active():
		var c := body(int(n["nid"]))
		var t := Nemesis.tension(n, c.position.distance_to(p.position) if (c and p) else -1.0)
		if t > bt: bt = t; best = n
	return best

func is_hunting_player() -> bool:
	var p := _player()
	if p == null: return false
	for n in reg.active():
		var c := body(int(n["nid"]))
		if str(n["state"]) in ["hunting", "engaged"] and (c == null or c.position.distance_to(p.position) < 1100.0): return true
	return false

func _draw() -> void:
	# a dark red ring and a name tag over every living rival body (world space)
	var f := ThemeDB.fallback_font
	for nid in bodies.keys():
		var c := body(int(nid))
		if c == null: continue
		var n := reg.get_n(int(nid))
		if n.is_empty(): continue
		var col := Color(0.55, 0.95, 0.6) if str(n["state"]) == "recruited" else Color(0.9, 0.15, 0.2)
		var r := c.radius() + 14.0
		var pulse := 0.5 + 0.5 * sin(clock * 5.0)
		draw_arc(c.position, r, 0.0, TAU, 40, Color(col, 0.55 + 0.35 * pulse), 3.0)
		draw_arc(c.position, r + 6.0, 0.0, TAU, 40, Color(col, 0.25), 2.0)
		var s := "%s  %s" % [n["name"], "★".repeat(int(n["rank"]))]
		draw_string_outline(f, c.position + Vector2(-80, -r - 12.0), s, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, 5, Color(0, 0, 0, 0.8))
		draw_string(f, c.position + Vector2(-80, -r - 12.0), s, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, col.lightened(0.3))
