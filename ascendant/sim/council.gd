class_name Council
extends RefCounted
## THE COUNCIL (overhaul prototype, scout COUNCIL-AGE). The age layer as something the player DOES: when an age turns or the simulation raises a crisis or an
## opportunity, a card is dealt to the player's people. It is written from the real state (the people's body and senses, its rivals' names and moods, the doctrine on
## offer, a drought, a plague, a wonder race), offers 2-3 choices whose effects are previewed as numbers, and the world answers: some effects land at once, some
## ticks later (the chronicle of consequences), and some choices deal a follow-up card.
## State lives in civ["council"] = {cur, cd, next_ok, pending, follow, log, dealt}. Nothing here runs unless sim.planet_flags["council"] is true (the play scene and
## the A/B tool set it), so every existing test and AI-only run is untouched. Council-only randomness uses its own RNG (seeded from world seed + tick) so the
## world's own random stream is never consumed by the deck.
##
## Effect keys (fx): wealth (delta), unrest (delta), xp (delta: age progress), wp (wonder labour), space (space programme progress), pop (fraction of the people's
## numbers), rel {civ id: delta}, rival_wp {civ id: delta}, meme (norm id), doctrine (id), pact (civ id), later [{in, fx, text}], follow {type, in, ...}.

const GAP := 18                 # ticks between two cards (an age turning ignores it)
const RIDE_TICKS := 30          # an unanswered card resolves to its "let it ride" choice after this many world ticks (the phone UI does it after 5 s)
const LOG_MAX := 40
const COOLDOWN := {"age_turn": 0, "drought": 160, "plague": 200, "ultimatum": 180, "heretics": 200, "wonder_race": 150, "tongue_split": 400, "trade_overture": 160,
	"space_race": 220, "succession": 100, "bounty": 180, "refugees": 220, "inventor": 140, "fouling": 260, "omen": 300, "border_clash": 160, "ally_call": 220,
	"reckoning": 0, "new_tongue": 0, "heretic_return": 0}
const TITLES := {"age_turn": "The age turns", "drought": "The rains fail", "plague": "Sickness in the nests", "ultimatum": "An ultimatum", "heretics": "A heresy spreads",
	"wonder_race": "A wonder race", "tongue_split": "The tongue splits", "trade_overture": "Envoys at the border", "space_race": "The sky is open", "succession": "A new voice leads",
	"bounty": "A year of plenty", "refugees": "Strangers at the edge", "inventor": "An inventor's petition", "fouling": "The works foul the land", "omen": "An omen",
	"border_clash": "Blood at the border", "ally_call": "An ally calls", "reckoning": "The reckoning", "new_tongue": "A new tongue is born", "heretic_return": "The exiles return"}
const TYPES := ["age_turn", "drought", "plague", "ultimatum", "heretics", "wonder_race", "tongue_split", "trade_overture", "space_race", "succession", "bounty",
	"refugees", "inventor", "fouling", "omen", "border_clash", "ally_call", "reckoning", "new_tongue", "heretic_return"]

static func enabled(sim: EcoSim) -> bool: return bool(sim.planet_flags.get("council", false))

static func state(civ: Dictionary) -> Dictionary:
	if not civ.has("council"): civ["council"] = {"cur": {}, "cd": {}, "next_ok": 0, "pending": [], "follow": [], "log": [], "dealt": {}}
	return civ["council"]

## The people the council speaks for (the player's strongest living culture), or {}.
static func people(sim: EcoSim) -> Dictionary:
	if sim.player_sp < 0: return {}
	return Doctrine.players_civ(sim, sim.player_sp)

# ------------------------------------------------------------------ who the people are
## Body and senses, as the council's voice uses them: body = flier / burrower / swimmer / walker; sense = the speech channel (Tongue).
static func lens(sim: EcoSim, civ: Dictionary) -> Dictionary:
	var g: PackedFloat32Array = civ["g"]
	var bp: int = int(civ.get("bp", 0))
	var body := "walker"
	if bp in [Genome.BP.AVIAN, Genome.BP.BAT] or (bp == Genome.BP.INSECT and g[Genome.I_WING] > 0.3): body = "flier"
	elif Genome.aquatic_bp(bp): body = "swimmer"
	elif g[Genome.I_BURROW] > 0.45: body = "burrower"          # a digger that also swims (the mole) is a digger first
	elif g[Genome.I_AQUA] > 0.6: body = "swimmer"
	var sp: int = int(civ["sp"])
	var kind: String = str(sim.species[sp]["name"]) if sp < sim.species.size() else "folk"
	return {"body": body, "sense": Tongue.channel_of(civ), "kind": kind, "arch": str(sim.species[sp]["arch"]) if sp < sim.species.size() else "", "blind": g[Genome.I_VISION] < 0.25}

const GATHER := {"chirp": "In the roost-dark the elders click, and listen to the problem's echo.", "scent": "The council lays its scent-trails across the floor; the strongest trail will lead.",
	"tremor": "Through the ground the elders drum their counsel, slow and deep.", "glow": "Lights pulse in the council chamber, slow and then quick.",
	"song": "The council sings it over, voice against voice.", "sign": "The elders gather where every one can see the others' hands."}
const BODY_WORD := {"flier": "on the wing", "burrower": "in the deep galleries", "swimmer": "in the shoals", "walker": "across the ground"}

static func _pick(d: Dictionary, lz: Dictionary, default_key: String = "walker") -> Variant:
	if d.has(lz["body"] + "|" + lz["sense"]): return d[lz["body"] + "|" + lz["sense"]]
	if d.has(lz["sense"]): return d[lz["sense"]]
	if d.has(lz["body"]): return d[lz["body"]]
	return d[default_key]

static func mood(r: float) -> String:
	if r > 0.8: return "devoted"
	if r > 0.3: return "warm"
	if r > -0.2: return "wary"
	if r > -0.8: return "cold"
	return "hostile"

# ------------------------------------------------------------------ the deck
## One world tick for the council: dealing, riding, the slow consequences.
static func step(sim: EcoSim) -> void:
	if not enabled(sim): return
	var civ := people(sim)
	if civ.is_empty(): return
	var st := state(civ)
	_run_pending(sim, civ, st)
	var cur: Dictionary = st["cur"]
	if not cur.is_empty():
		if not _still_valid(sim, civ, cur): st["cur"] = {}
		elif sim.tick - int(cur["tick"]) >= RIDE_TICKS: choose(sim, civ, int(cur["ride"]), "rode")
		return
	if bool(sim.planet_flags.get("council_between_lives_only", false)): return          # BLOODLINE: cards come only through deal_between_lives
	var card := deal(sim, civ)
	if not card.is_empty(): st["cur"] = card

static func _rng(sim: EcoSim, salt: int = 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = int(sim.seed_) * 7919 + sim.tick * 104729 + salt
	return r

## Which card types the state calls for right now (each with an urgency weight). Pure: reads the world, changes nothing.
static func eligible(sim: EcoSim, civ: Dictionary) -> Array:
	var st := state(civ)
	var out: Array = []
	var t := sim.tick
	var ok := func(tp: String) -> bool: return t >= int((st["cd"] as Dictionary).get(tp, -1))
	if not (civ.get("offer", []) as Array).is_empty(): out.append(["age_turn", 100.0])
	for f in st["follow"]:
		if t >= int(f["at"]): out.append([str(f["type"]), 90.0])
	var famished: bool = int(civ.get("famine_t", 0)) >= 2
	var dry := false
	for r in civ["regions"]:
		if r < sim.shock.size() and sim.shock[r] < 0.85: dry = true; break
	if (famished or dry) and ok.call("drought"): out.append(["drought", 40.0])
	if not sim.plague.is_empty() and int(sim.plague.get("sp", -1)) == int(civ["sp"]) and ok.call("plague"): out.append(["plague", 45.0])
	var cs: Array = Diplomacy.contacts(sim, civ)
	if not cs.is_empty():
		var worst: Dictionary = _worst(civ, cs)
		if not worst.is_empty() and Diplomacy.relation(civ, worst) < -0.35 and float(worst["pop"]) >= 0.7 * float(civ["pop"]) and ok.call("ultimatum"): out.append(["ultimatum", 30.0])
		if not worst.is_empty() and Diplomacy.relation(civ, worst) < -0.15 and ok.call("border_clash"): out.append(["border_clash", 18.0])
		var best: Dictionary = _best(civ, cs)
		if not best.is_empty() and Diplomacy.relation(civ, best) > 0.1 and not Diplomacy.has_pact(civ, best, t) and ok.call("trade_overture"): out.append(["trade_overture", 15.0])
	if not (civ.get("allies", []) as Array).is_empty() and ok.call("ally_call"): out.append(["ally_call", 10.0])
	if float(civ.get("unrest", 0.0)) > 0.35 and ok.call("heretics"): out.append(["heretics", 30.0])
	if str(civ.get("wonder_goal", "")) != "" and not _wonder_rival(sim, civ).is_empty() and ok.call("wonder_race"): out.append(["wonder_race", 28.0])
	if (civ["regions"] as Array).size() >= 6 and ok.call("tongue_split"): out.append(["tongue_split", 12.0])
	if int(civ["era"]) >= 4 and int(civ.get("orbit_t", -1)) < 0 and ok.call("space_race"): out.append(["space_race", 35.0])
	if Society.profile(civ)["gov"] != "none" and t - int(civ.get("leader_born", -999)) <= 12 and ok.call("succession"): out.append(["succession", 20.0])
	if int(civ.get("famine_t", 0)) == 0 and float(civ.get("wealth", 0.0)) > 40.0 and ok.call("bounty"): out.append(["bounty", 8.0])
	var fallen := false
	for o in sim.civs:
		if int(o["collapsed"]) >= 0 and t - int(o["collapsed"]) < 40: fallen = true; break
	if fallen and ok.call("refugees"): out.append(["refugees", 16.0])
	if float(civ.get("wealth", 0.0)) > 12.0 and int(civ["era"]) >= 1 and ok.call("inventor"): out.append(["inventor", 6.0])
	var foul := 0.0
	for r in civ["regions"]: if r < sim.pollution.size(): foul += sim.pollution[r]
	if foul > 0.6 and ok.call("fouling"): out.append(["fouling", 14.0])
	if ok.call("omen") and int(civ["era"]) >= 1: out.append(["omen", 3.0])
	return out

## Deal at most one card (or none: the deck is resting). Weighted by urgency, never the same type twice running.
static func deal(sim: EcoSim, civ: Dictionary) -> Dictionary:
	var st := state(civ)
	var el := eligible(sim, civ)
	if el.is_empty(): return {}
	var urgent: Array = el.filter(func(e): return str(e[0]) == "age_turn" or float(e[1]) >= 90.0)
	if urgent.is_empty() and sim.tick < int(st["next_ok"]): return {}
	var pool: Array = urgent if not urgent.is_empty() else el
	var last: String = str(st.get("last", ""))
	if pool.size() > 1: pool = pool.filter(func(e): return str(e[0]) != last)
	var tot := 0.0
	for e in pool: tot += float(e[1])
	var x := _rng(sim, 1).randf() * tot
	var tp: String = pool[0][0]
	for e in pool:
		x -= float(e[1])
		if x <= 0.0: tp = e[0]; break
	var card := build(sim, civ, tp)
	if card.is_empty(): st["cd"][tp] = sim.tick + 40; return {}
	st["last"] = tp
	st["cd"][tp] = sim.tick + int(COOLDOWN.get(tp, 150))
	st["next_ok"] = sim.tick + GAP
	st["dealt"][tp] = int((st["dealt"] as Dictionary).get(tp, 0)) + 1
	for f in (st["follow"] as Array).duplicate():
		if str(f["type"]) == tp: (st["follow"] as Array).erase(f)
	return card

static func _still_valid(sim: EcoSim, civ: Dictionary, card: Dictionary) -> bool:
	if str(card["type"]) == "age_turn": return not (civ.get("offer", []) as Array).is_empty()        # chosen elsewhere (keys 1-3, the people panel) or by the elders
	for id in card.get("needs_civ", []):
		if int(id) >= sim.civs.size() or int(sim.civs[int(id)]["collapsed"]) >= 0: return false
	return true

static func _worst(civ: Dictionary, cs: Array) -> Dictionary:
	var w: Dictionary = {}; var wv := 99.0
	for c in cs:
		var r := Diplomacy.relation(civ, c)
		if r < wv: wv = r; w = c
	return w

static func _best(civ: Dictionary, cs: Array) -> Dictionary:
	var w: Dictionary = {}; var wv := -99.0
	for c in cs:
		var r := Diplomacy.relation(civ, c)
		if r > wv: wv = r; w = c
	return w

static func _wonder_rival(sim: EcoSim, civ: Dictionary) -> Dictionary:
	var goal: String = str(civ.get("wonder_goal", ""))
	if goal == "": return {}
	for o in sim.civs:
		if int(o["collapsed"]) < 0 and o["id"] != civ["id"] and str(o.get("wonder_goal", "")) == goal: return o
	return {}

static func _span(civ: Dictionary) -> float:
	var e: int = mini(int(civ["era"]), Civ.ERA_XP.size() - 2)
	return float(Civ.ERA_XP[e + 1]) - float(Civ.ERA_XP[e])

static func _pname(o: Dictionary) -> String: return str(o.get("name", "?"))

static func _kind_of(sim: EcoSim, o: Dictionary) -> String:
	var sp: int = int(o["sp"])
	return str(sim.species[sp]["name"]) if sp < sim.species.size() else "folk"

# ------------------------------------------------------------------ the cards
## Build a card of a type from the live state. A card: {type, title, text, gather, choices: [{label, fx, why}], ride, tick, needs_civ}.
static func build(sim: EcoSim, civ: Dictionary, tp: String) -> Dictionary:
	var lz := lens(sim, civ)
	var W: float = maxf(float(civ.get("wealth", 0.0)), 0.0)
	var span := _span(civ)
	var cs: Array = Diplomacy.contacts(sim, civ)
	var me: String = _pname(civ)
	var text := ""; var ch: Array = []; var ride := 0; var needs: Array = []
	match tp:
		"age_turn":
			var off: Array = civ.get("offer", [])
			if off.is_empty(): return {}
			text = "%s enter the %s age. Three ways of living are put before the council; the one it takes will shape what your inventors chase." % [me, Civ.ERA_NAMES[int(civ["era"])]]
			var best_i := 0; var bv := -99.0
			for i in off.size():
				var d: Dictionary = Doctrine.POOL[off[i]]
				ch.append({"label": str(d["name"]), "fx": {"doctrine": off[i]}, "why": str(d["text"])})
				var v := Doctrine.appeal(civ, off[i])
				if v > bv: bv = v; best_i = i
			ride = best_i
		"drought":
			text = "%s %s The %s lands are parched and the young go hungry %s." % [_pick({"flier": "From the high roosts the fields look brown to the horizon.", "burrower": "The galleries are dry; the worms have gone down out of reach.", "swimmer": "The shallows shrink back from the reed-beds, warm and thin.", "walker": "The grazing is gone to dust."}, lz), "" if lz["blind"] else "", lz["kind"], BODY_WORD[lz["body"]]]
			text = text.replace("  ", " ")
			ch.append({"label": "Ration the stores", "fx": {"unrest": 0.12, "pop": -0.03, "life": {"food": -0.2}}, "why": "Everyone eats less. Grumbling, but few die."})
			ch.append(_pick({"flier": {"label": "Send flights to far water", "fx": {"wealth": -minf(12.0, W), "later": [{"in": 15, "fx": {"pop": 0.05}, "text": "the flights come back heavy with seed from far valleys"}]}, "why": "Wings carry what feet cannot."},
				"burrower": {"label": "Dig for the deep water", "fx": {"wealth": -minf(15.0, W), "later": [{"in": 20, "fx": {"pop": 0.06, "unrest": -0.05}, "text": "the deep wells fill: the galleries drink"}]}, "why": "Below the dust the ground is still wet."},
				"swimmer": {"label": "Follow the cold current out", "fx": {"pop": -0.02, "later": [{"in": 15, "fx": {"pop": 0.05, "xp": 0.03 * span}, "text": "the shoals return fat from the cold current, with tales of new waters"}]}, "why": "Some are lost on the way; the rest feed well."},
				"walker": {"label": "Drive the herds to the hills", "fx": {"unrest": 0.05, "later": [{"in": 15, "fx": {"pop": 0.04}, "text": "the hill pastures hold: the herds survive the dry year"}]}, "why": "A hard march for greener grass."}}, lz))
			if not cs.is_empty():
				var weak: Dictionary = cs[0]
				for c in cs: if float(c["pop"]) < float(weak["pop"]): weak = c
				needs.append(weak["id"])
				ch.append({"label": "Take grain from %s" % _short(_pname(weak)), "fx": {"wealth": 10.0, "pop": 0.02, "rel": {weak["id"]: -0.5}, "life": {"raiders": 1}}, "why": "They have stores. They will not forget."})
			ride = 0
		"plague":
			text = "A sickness moves through the %s. %s" % [lz["kind"], _pick({"chirp": "The echoes in the roosts come back thin and coughing.", "scent": "The sick smell of it is everywhere; the trails are fouled.", "tremor": "Fewer feet drum on the gallery floors each night.", "glow": "Lights gutter out one by one across the colony.", "song": "The evening chorus has holes in it.", "sign": "The sick sit apart, hands still."}, lz)]
			ch.append({"label": "Close the borders", "fx": {"wealth": -minf(10.0, W), "unrest": 0.1, "pop": -0.02, "life": {"heir_vigor": -0.05}}, "why": "Trade stops. The sickness stops with it."})
			ch.append({"label": "Raise the healers", "fx": {"wealth": -minf(18.0, W), "meme": "healer_lines", "later": [{"in": 20, "fx": {"pop": 0.03}, "text": "the healers' lines keep the sick alive"}]}, "why": "A craft of healing, kept in families."})
			ch.append({"label": "Scatter the nests", "fx": {"pop": -0.06, "unrest": -0.05, "life": {"heir_vigor": -0.12}, "later": [{"in": 30, "fx": {"pop": 0.05}, "text": "the scattered nests regather, cleaner"}]}, "why": "Lose many now, recover later."})
			ride = 0
		"ultimatum":
			var foe := _worst(civ, cs)
			if foe.is_empty(): return {}
			needs.append(foe["id"])
			var fr := Diplomacy.relation(civ, foe)
			var demand: float = minf(roundf(10.0 + 0.25 * W), W)
			text = "Envoys of %s (%s, %s toward you) stand at the border: pay %d in tribute, or answer for it. %s" % [_pname(foe), _kind_of(sim, foe), mood(fr), int(demand), GATHER[lz["sense"]]]
			ch.append({"label": "Pay the tribute", "fx": {"wealth": -demand, "rel": {foe["id"]: 0.4}, "unrest": 0.06}, "why": "Peace, at a price your own people resent."})
			ch.append({"label": "Defy them", "fx": {"rel": {foe["id"]: -0.3}, "unrest": -0.08, "life": {"raiders": 2}, "follow": {"type": "reckoning", "in": 25, "foe": foe["id"]}}, "why": "Pride at home. They will come."})
			ch.append(_pick({"chirp": {"label": "Listen at their walls", "fx": {"xp": 0.05 * span, "rel": {foe["id"]: -0.15}}, "why": "Echo-spies learn what they know."},
				"scent": {"label": "Mark the border with warning scent", "fx": {"wealth": -minf(4.0, W), "rel": {foe["id"]: 0.1}, "unrest": -0.03}, "why": "A threat they can smell, not a war."},
				"flier": {"label": "Fly over their councils", "fx": {"xp": 0.04 * span, "rel": {foe["id"]: -0.1}}, "why": "See their numbers from above."},
				"burrower": {"label": "Undermine their walls", "fx": {"wealth": -minf(6.0, W), "rel": {foe["id"]: -0.4}, "rival_wp": {foe["id"]: -20.0}}, "why": "Their works sink into the ground."},
				"walker": {"label": "Send the elders to parley", "fx": {"wealth": -minf(6.0, W), "rel": {foe["id"]: 0.2}}, "why": "Half the tribute, half the peace."}}, lz))
			ride = 0
		"reckoning":
			var f2 := _follow_arg(civ, "reckoning", "foe")
			if f2 < 0 or f2 >= sim.civs.size() or int(sim.civs[f2]["collapsed"]) >= 0: return {}
			var foe2: Dictionary = sim.civs[f2]
			needs.append(f2)
			text = "%s have come, as they said they would. Their bands are in your %s." % [_pname(foe2), _pick({"flier": "roost-trees", "burrower": "outer galleries", "swimmer": "reed-beds", "walker": "outer fields"}, lz)]
			ch.append({"label": "Stand and fight", "fx": {"pop": -0.05, "unrest": -0.1, "rel": {f2: -0.2}, "life": {"raiders": 3}}, "why": "Blood for blood; pride holds."})
			ch.append({"label": "Pay now, double", "fx": {"wealth": -minf(roundf(20.0 + 0.3 * W), W), "rel": {f2: 0.5}}, "why": "Late tribute costs more."})
			ride = 0
		"heretics":
			var rv := _heresy(civ)
			var mname: String = rv[1]
			text = "A movement among the young: they call it %s and say the old ways are dead. Unrest stands at %d%%." % [mname, int(float(civ.get("unrest", 0.0)) * 50.0)]
			ch.append({"label": "Suppress them", "fx": {"unrest": -0.3, "pop": -0.02, "wealth": -minf(8.0, W)}, "why": "Order, bought with blood."})
			ch.append({"label": "Embrace the new way", "fx": {"unrest": -0.15, "xp": 0.06 * span, "meme": rv[0]}, "why": "The young bring ideas."})
			ch.append({"label": "Exile the leaders", "fx": {"unrest": -0.2, "pop": -0.04, "follow": {"type": "heretic_return", "in": 60}}, "why": "Gone, for now."})
			ride = 1
		"heretic_return":
			text = "The exiles you drove out have prospered %s, and now ask to come home with what they learned." % BODY_WORD[lz["body"]]
			ch.append({"label": "Welcome them back", "fx": {"pop": 0.04, "xp": 0.05 * span, "unrest": 0.08}, "why": "New ideas, old quarrels."})
			ch.append({"label": "Keep the door shut", "fx": {"unrest": -0.05}, "why": "Peace, and nothing gained."})
			ride = 0
		"wonder_race":
			var riv := _wonder_rival(sim, civ)
			if riv.is_empty(): return {}
			needs.append(riv["id"])
			var goal: String = str(civ["wonder_goal"])
			var wn: String = str(Wonders.CATALOG[goal]["name"])
			var price: float = float(Wonders.CATALOG[goal]["cost"]) * (1.0 + 0.5 * float((civ.get("wonders", []) as Array).size()))
			text = "%s also race for %s. Your builders are %d%% of the way; theirs %d%%. Whoever finishes first holds it for ever." % [_pname(riv), wn, int(100.0 * float(civ.get("wp", 0.0)) / price), int(100.0 * float(riv.get("wp", 0.0)) / price)]
			ch.append({"label": "Rush the work", "fx": {"wealth": -minf(roundf(0.3 * W), W), "wp": roundf(0.25 * price), "unrest": 0.08}, "why": "Pay and drive the builders."})
			ch.append(_pick({"burrower": {"label": "Tunnel under their site", "fx": {"rival_wp": {riv["id"]: -roundf(0.25 * price)}, "rel": {riv["id"]: -0.4}}, "why": "Their foundations sink."},
				"flier": {"label": "Steal their plans from above", "fx": {"wp": roundf(0.12 * price), "rel": {riv["id"]: -0.25}}, "why": "What they draw, you build."},
				"walker": {"label": "Sabotage their quarries", "fx": {"rival_wp": {riv["id"]: -roundf(0.2 * price)}, "rel": {riv["id"]: -0.4}}, "why": "They lose a season."}}, lz))
			ch.append({"label": "Let them have it", "fx": {"rel": {riv["id"]: 0.3}, "wealth": 8.0}, "why": "Goodwill, and the labour back."})
			ride = 2
		"tongue_split":
			text = "Your realm spans %d lands, and the far ones no longer %s quite as the home lands do. A dialect is becoming a language." % [(civ["regions"] as Array).size(), {"chirp": "click", "scent": "smell", "tremor": "drum", "glow": "flash", "song": "sing", "sign": "sign"}[lz["sense"]]]
			ch.append({"label": "One tongue for all", "fx": {"wealth": -minf(12.0, W), "unrest": -0.12}, "why": "Teachers sent to every edge."})
			ch.append({"label": "Let it split", "fx": {"unrest": 0.1, "xp": 0.05 * span, "follow": {"type": "new_tongue", "in": 50}}, "why": "Two tongues think two ways."})
			ride = 1
		"new_tongue":
			text = "The far lands now speak their own tongue. Their poets have something to say about the home lands."
			ch.append({"label": "Honour it", "fx": {"xp": 0.05 * span, "unrest": -0.05}, "why": "A second literature."})
			ch.append({"label": "Forbid it", "fx": {"unrest": 0.15}, "why": "One people, one voice."})
			ride = 0
		"trade_overture":
			var fr2 := _best(civ, cs)
			if fr2.is_empty(): return {}
			needs.append(fr2["id"])
			text = "Envoys of %s (%s, %s toward you) bring goods and an offer: a trade pact. Your peoples %s." % [_pname(fr2), _kind_of(sim, fr2), mood(Diplomacy.relation(civ, fr2)), "speak alike" if Tongue.channel_of(fr2) == lz["sense"] else "barely understand each other"]
			ch.append({"label": "Accept the pact", "fx": {"pact": fr2["id"], "rel": {fr2["id"]: 0.2}}, "why": "Both peoples earn more for 300 ticks."})
			ch.append({"label": "Haggle hard", "fx": {"wealth": 8.0, "rel": {fr2["id"]: -0.1}}, "why": "A better deal today, a cooler friend."})
			ch.append({"label": "Send them home", "fx": {"unrest": -0.03}, "why": "Nothing changes."})
			ride = 0
		"space_race":
			var prog: float = float(civ.get("space_prog", 0.0))
			text = "The %s look up. %s Your programme stands at %d%%. %s" % [lz["kind"], _pick({"flier": "You were made for the sky; now the sky goes higher.", "burrower": "You who live in the dark have built eyes for the stars.", "swimmer": "From under the water the sky is a bright, rippled roof.", "walker": "The sky has always been out of reach."}, lz), int(prog * 100.0), _space_line(sim, civ)]
			ch.append({"label": "Everything to the sky", "fx": {"wealth": -minf(roundf(0.4 * W), W), "xp": 0.08 * span, "space": 0.06, "unrest": 0.12}, "why": "Schools and foundries for the launch."})
			ch.append({"label": "A steady programme", "fx": {"wealth": -minf(6.0, W), "xp": 0.03 * span}, "why": "Slow and safe."})
			if not (civ.get("allies", []) as Array).is_empty():
				var al: int = int(civ["allies"][0])
				if al < sim.civs.size():
					needs.append(al)
					ch.append({"label": "Share the work with %s" % _pname(sim.civs[al]), "fx": {"xp": 0.05 * span, "rel": {al: 0.3}, "space": 0.03}, "why": "A joint launch."})
			ride = 1
		"succession":
			text = "%s now leads %s. The council asks which way the new %s will lean." % [str(civ.get("leader", "?")), me, str(civ.get("leader_title", "leader")) if str(civ.get("leader_title", "")) != "" else "leader"]
			ch.append({"label": "Keep the old ways", "fx": {"unrest": -0.1}, "why": "Continuity calms."})
			ch.append({"label": "A reformer", "fx": {"xp": 0.05 * span, "unrest": 0.08}, "why": "New ideas, ruffled feathers."})
			if not cs.is_empty():
				var weakest: Dictionary = cs[0]
				for c in cs: if float(c["pop"]) < float(weakest["pop"]): weakest = c
				needs.append(weakest["id"])
				ch.append({"label": "A warlord", "fx": {"wealth": 10.0, "rel": {weakest["id"]: -0.5}, "unrest": -0.05}, "why": "Glory, taken from %s." % _pname(weakest)})
			ride = 0
		"bounty":
			text = "A year of plenty %s: stores full, treasury at %d. %s" % [BODY_WORD[lz["body"]], int(W), GATHER[lz["sense"]]]
			ch.append({"label": "A great feast", "fx": {"wealth": -minf(15.0, W), "unrest": -0.15, "pop": 0.03, "life": {"food": 0.25}}, "why": "Joy, and many young next spring."})
			ch.append({"label": "Store it", "fx": {"later": [{"in": 30, "fx": {"wealth": 18.0}, "text": "the stored plenty is sold in a lean year"}]}, "why": "Patience pays later."})
			if not cs.is_empty():
				var g2: Dictionary = cs[0]
				needs.append(g2["id"])
				ch.append({"label": "Gift %s" % _pname(g2), "fx": {"wealth": -minf(15.0, W), "rel": {g2["id"]: 0.4}}, "why": "Goodwill with your nearest neighbour."})
			ride = 1
		"refugees":
			text = "A fallen people's survivors reach your %s. They are hungry, and they bring their crafts." % _pick({"flier": "roost-cliffs", "burrower": "gallery mouths", "swimmer": "reef edge", "walker": "border"}, lz)
			ch.append({"label": "Take them in", "fx": {"pop": 0.05, "unrest": 0.1, "life": {"helpers": 2}}, "why": "More hands, more mouths, more tension."})
			ch.append({"label": "Take only the crafters", "fx": {"xp": 0.05 * span, "wealth": -minf(6.0, W)}, "why": "Their knowledge, not their hunger."})
			ch.append({"label": "Turn them away", "fx": {"unrest": -0.03}, "why": "Nothing gained, nothing risked."})
			ride = 2
		"inventor":
			text = "%s %s" % [_pick({"chirp": "An inventor clicks out a plan in the dark: a way to map sound into stone.", "scent": "An inventor has made a scent that lasts a season; she asks for a workshop.", "tremor": "An inventor drums a new rhythm that carries orders twice as far.", "glow": "An inventor has learned to hold a light steady for a whole night.", "song": "An inventor sings of a machine no one has seen.", "sign": "An inventor shows a drawing to the council: a tool for many hands."}, lz), "Funding will cost %d." % int(minf(12.0, W))]
			ch.append({"label": "Fund the workshop", "fx": {"wealth": -minf(12.0, W), "xp": 0.07 * span}, "why": "Knowledge, bought."})
			ch.append({"label": "Forbid it", "fx": {"unrest": -0.04}, "why": "Strange ideas unsettle."})
			if not cs.is_empty():
				var adv: Dictionary = cs[0]
				for c in cs: if int(c["era"]) > int(adv["era"]): adv = c
				needs.append(adv["id"])
				ch.append({"label": "Copy %s's workshops" % _pname(adv), "fx": {"xp": 0.1 * span, "rel": {adv["id"]: -0.3}}, "why": "Faster, and they will know."})
			ride = 1
		"fouling":
			text = "The works foul the %s: %s" % [_pick({"flier": "air above the roosts", "burrower": "deep galleries", "swimmer": "water itself", "walker": "fields"}, lz), "the young sicken and the plants wilt."]
			ch.append({"label": "Clean works", "fx": {"wealth": -minf(20.0, W), "later": [{"in": 25, "fx": {"pop": 0.04}, "text": "the cleaned lands recover"}]}, "why": "Filters and flues."})
			ch.append({"label": "Burn on", "fx": {"wealth": 12.0, "pop": -0.03, "unrest": 0.06, "life": {"food": -0.15, "heir_vigor": -0.05}}, "why": "Profit now, sickness now."})
			ride = 0
		"omen":
			text = "%s The seers argue what it means." % _pick({"flier": "A comet crosses the roost-sky; every wing goes still.", "burrower": "The ground shudders all night, a long low tremor from the deep.", "swimmer": "The tide comes in wrong, cold and bright with glowing things.", "walker": "The moon rises red three nights running.", "blind": "The ground hums with a note nobody has felt before."}, lz) if not lz["blind"] or lz["body"] == "burrower" else "The ground hums with a note nobody has felt before. The seers argue what it means."
			ch.append({"label": "A sign to look further", "fx": {"xp": 0.04 * span, "wealth": -minf(5.0, W)}, "why": "Watchers and records."})
			ch.append({"label": "A sign to hold fast", "fx": {"unrest": -0.08}, "why": "The old ways comfort."})
			ride = 1
		"border_clash":
			var foe3 := _worst(civ, cs)
			if foe3.is_empty(): return {}
			needs.append(foe3["id"])
			text = "Blood at the border with %s (%s, %s toward you). Your %s want an answer." % [_pname(foe3), _kind_of(sim, foe3), mood(Diplomacy.relation(civ, foe3)), {"flier": "flights", "burrower": "diggers", "swimmer": "shoals", "walker": "bands"}[lz["body"]]]
			ch.append({"label": "Strike back", "fx": {"rel": {foe3["id"]: -0.35}, "unrest": -0.06, "wealth": 6.0, "life": {"raiders": 1}}, "why": "Their stores are yours."})
			ch.append({"label": "Build the walls", "fx": {"wealth": -minf(10.0, W), "unrest": -0.03, "life": {"shelter": 1}}, "why": "Safer, poorer."})
			ch.append({"label": "Parley", "fx": {"wealth": -minf(5.0, W), "rel": {foe3["id"]: 0.25}}, "why": "Talk costs less than war."})
			ride = 1
		"ally_call":
			var al2: int = int((civ["allies"] as Array)[0])
			if al2 >= sim.civs.size() or int(sim.civs[al2]["collapsed"]) >= 0: return {}
			needs.append(al2)
			var ally: Dictionary = sim.civs[al2]
			text = "%s, your sworn allies, ask for help: their granaries are short and their borders thin." % _pname(ally)
			ch.append({"label": "Send aid", "fx": {"wealth": -minf(12.0, W), "rel": {al2: 0.35}}, "why": "Allies remember."})
			ch.append({"label": "Send words only", "fx": {"rel": {al2: -0.2}}, "why": "Cheap, and noticed."})
			ride = 0
		_:
			return {}
	if ch.size() < 2: return {}
	return {"type": tp, "title": TITLES.get(tp, tp), "text": text, "gather": GATHER[lz["sense"]], "body": lz["body"], "sense": lz["sense"], "choices": ch, "ride": clampi(ride, 0, ch.size() - 1), "tick": sim.tick, "needs_civ": needs}

static func _space_line(sim: EcoSim, civ: Dictionary) -> String:
	var best: Dictionary = {}
	for o in sim.civs:
		if int(o["collapsed"]) < 0 and o["id"] != civ["id"] and (best.is_empty() or float(o.get("space_prog", 0.0)) > float(best.get("space_prog", 0.0))): best = o
	if best.is_empty() or float(best.get("space_prog", 0.0)) <= 0.0: return "No rival has begun."
	return "%s stand at %d%%." % [_pname(best), int(100.0 * float(best.get("space_prog", 0.0)))]

static func _heresy(civ: Dictionary) -> Array:
	var held: Array = civ.get("memes", [])
	var opts := ["youth_voice", "open_workshops", "wanderers_welcome", "inquiry", "story_circles"]
	for id in opts:
		var i := Memes.index_of(id)
		if i >= 0 and not held.has(id) and Memes.can_carry(civ, Memes.POOL[i]): return [id, str(Memes.POOL[i]["name"])]
	return ["", "the New Way"]

static func _follow_arg(civ: Dictionary, tp: String, key: String) -> int:
	for f in state(civ)["follow"]:
		if str(f["type"]) == tp: return int(f.get(key, -1))
	return int(state(civ).get("arg_" + tp, -1))

# ------------------------------------------------------------------ effects: one function both previews and applies, so the preview is the truth
## Returns the effect each key would have (or had) as numbers: {wealth, unrest, xp, wp, space, pop, rel {id: d}, rival_wp {id: d}, meme, doctrine, pact, later [..], follow}.
static func resolve(sim: EcoSim, civ: Dictionary, fx: Dictionary, commit: bool) -> Dictionary:
	var out := {}
	if fx.has("wealth"):
		var w0: float = float(civ.get("wealth", 0.0)); var d: float = float(fx["wealth"])
		if d < 0.0: d = -minf(-d, maxf(w0, 0.0))
		out["wealth"] = d
		if commit: civ["wealth"] = w0 + d
	if fx.has("unrest"):
		var u0: float = float(civ.get("unrest", 0.0))
		var du: float = clampf(u0 + float(fx["unrest"]), 0.0, 2.0) - u0
		out["unrest"] = du
		if commit: civ["unrest"] = u0 + du
	if fx.has("xp"):
		var x0: float = float(civ["xp"]); var floor_: float = float(Civ.ERA_XP[int(civ["era"])])
		var dx: float = maxf(x0 + float(fx["xp"]), floor_) - x0
		out["xp"] = dx
		if commit: civ["xp"] = x0 + dx
	if fx.has("wp"):
		var dw: float = float(fx["wp"]) if str(civ.get("wonder_goal", "")) != "" else 0.0
		out["wp"] = dw
		if commit: civ["wp"] = float(civ.get("wp", 0.0)) + dw
	if fx.has("space"):
		var s0: float = float(civ.get("space_prog", 0.0))
		var ds: float = clampf(s0 + float(fx["space"]), 0.0, 0.99) - s0
		out["space"] = ds
		if commit: civ["space_prog"] = s0 + ds
	if fx.has("pop"):
		var f: float = float(fx["pop"]); var tot := 0.0
		for r in civ["regions"]:
			for dm in sim.pops[r]:
				if int(dm["sp"]) == int(civ["sp"]):
					tot += float(dm["n"]) * f
					if commit: dm["n"] = float(dm["n"]) * (1.0 + f)
		out["pop"] = tot
	if fx.has("rel"):
		var rd := {}
		for id in fx["rel"]:
			if int(id) >= sim.civs.size(): continue
			var o: Dictionary = sim.civs[int(id)]
			var r0 := Diplomacy.relation(civ, o); var b0: float = float(o["rel"].get(civ["id"], r0))
			var dr: float = clampf(r0 + float(fx["rel"][id]), -2.0, 2.0) - r0
			rd[int(id)] = dr
			if commit: civ["rel"][o["id"]] = r0 + dr; o["rel"][civ["id"]] = clampf(b0 + float(fx["rel"][id]), -2.0, 2.0)
		out["rel"] = rd
	if fx.has("rival_wp"):
		var rw := {}
		for id in fx["rival_wp"]:
			if int(id) >= sim.civs.size(): continue
			var o2: Dictionary = sim.civs[int(id)]
			var w2: float = float(o2.get("wp", 0.0))
			var dd: float = maxf(w2 + float(fx["rival_wp"][id]), 0.0) - w2
			rw[int(id)] = dd
			if commit: o2["wp"] = w2 + dd
		out["rival_wp"] = rw
	if fx.has("meme") and str(fx["meme"]) != "":
		var mi := Memes.index_of(str(fx["meme"]))
		var can: bool = mi >= 0 and not (civ.get("memes", []) as Array).has(fx["meme"]) and Memes.can_carry(civ, Memes.POOL[mi])
		out["meme"] = str(Memes.POOL[mi]["name"]) if can else ""
		if commit and can:
			var m: Array = Memes.held(civ)
			if m.size() >= Memes.MAX_HELD: m.remove_at(0)
			m.append(str(fx["meme"]))
			if not civ.has("meme_src"): civ["meme_src"] = {}
			civ["meme_src"][fx["meme"]] = {"how": "chosen in council", "tick": sim.tick}
	if fx.has("doctrine"):
		out["doctrine"] = str(Doctrine.POOL[fx["doctrine"]]["name"])
		out["doctrine_bonus"] = Doctrine.POOL[fx["doctrine"]]["bonus"]
		if commit: Doctrine.adopt(sim, civ, str(fx["doctrine"]))
	if fx.has("pact"):
		var pid: int = int(fx["pact"])
		out["pact"] = _pname(sim.civs[pid]) if pid < sim.civs.size() else ""
		if commit and pid < sim.civs.size():
			var o3: Dictionary = sim.civs[pid]
			if not civ.has("pacts"): civ["pacts"] = {}
			if not o3.has("pacts"): o3["pacts"] = {}
			civ["pacts"][pid] = sim.tick; o3["pacts"][civ["id"]] = sim.tick
	if fx.has("life"):
		out["life"] = (fx["life"] as Dictionary).duplicate()
		if commit:
			var lm: Dictionary = life_modifiers_of(civ)
			for k in fx["life"]: lm[k] = float(lm.get(k, 0.0)) + float(fx["life"][k])
	if fx.has("later"):
		out["later"] = fx["later"]
		if commit:
			for l in fx["later"]: (state(civ)["pending"] as Array).append({"at": sim.tick + int(l["in"]), "fx": l["fx"], "text": l["text"]})
	if fx.has("follow"):
		out["follow"] = fx["follow"]
		if commit:
			var fw: Dictionary = (fx["follow"] as Dictionary).duplicate()
			fw["at"] = sim.tick + int(fw["in"])
			(state(civ)["follow"] as Array).append(fw)
			state(civ)["cd"][fw["type"]] = 0
	return out

static func preview(sim: EcoSim, civ: Dictionary, choice: Dictionary) -> Dictionary: return resolve(sim, civ, choice["fx"], false)

## Short chips for a preview: [[key, text, sign]] with sign +1 good / -1 bad / 0 neutral. The UI draws these as icons with numbers.
static func chips(sim: EcoSim, pv: Dictionary) -> Array:
	var out: Array = []
	if pv.has("doctrine"):
		out.append(["doctrine", str(pv["doctrine"]), 1])
		for k in pv["doctrine_bonus"]:
			var v: float = float(pv["doctrine_bonus"][k])
			out.append([k, "%s%d%% %s" % ["+" if v >= 0 else "-", int(roundf(absf(v) * 100.0)), k], 1 if v >= 0 else -1])
	if pv.has("wealth") and absf(float(pv["wealth"])) >= 0.5: out.append(["wealth", "%+d wealth" % int(roundf(float(pv["wealth"]))), 1 if float(pv["wealth"]) > 0 else -1])
	if pv.has("pop") and absf(float(pv["pop"])) >= 0.5: out.append(["pop", "%+d folk" % int(roundf(float(pv["pop"]))), 1 if float(pv["pop"]) > 0 else -1])
	if pv.has("unrest") and absf(float(pv["unrest"])) >= 0.005: out.append(["unrest", "%+d%% unrest" % int(roundf(float(pv["unrest"]) * 50.0)), -1 if float(pv["unrest"]) > 0 else 1])
	if pv.has("xp") and float(pv["xp"]) >= 0.05: out.append(["xp", "+%d lore" % int(roundf(float(pv["xp"]))), 1])
	if pv.has("wp") and float(pv["wp"]) > 0.0: out.append(["wp", "+%d wonder" % int(roundf(float(pv["wp"]))), 1])
	if pv.has("space") and float(pv["space"]) > 0.0: out.append(["space", "+%d%% sky" % int(roundf(float(pv["space"]) * 100.0)), 1])
	for id in pv.get("rel", {}):
		var dv: float = float(pv["rel"][id])
		out.append(["rel", "%s %+.1f" % [_short(sim.civs[int(id)]["name"]), dv], 1 if dv > 0 else -1])
	for id in pv.get("rival_wp", {}):
		out.append(["rival_wp", "%s wonder %+d" % [_short(sim.civs[int(id)]["name"]), int(roundf(float(pv["rival_wp"][id])))], 1])
	if str(pv.get("meme", "")) != "": out.append(["meme", "norm: " + str(pv["meme"]), 1])
	if str(pv.get("pact", "")) != "": out.append(["pact", "pact with " + _short(str(pv["pact"])), 1])
	for l in pv.get("later", []):
		var lc := resolve_chip_hint(l["fx"])
		out.append(["later", "in %d: %s" % [int(l["in"]), lc], 0])
	if pv.has("follow"): out.append(["follow", "they will answer", 0])
	for k in pv.get("life", {}):
		var lv: float = float(pv["life"][k])
		var good: bool = (lv > 0.0) != (k == "raiders")
		var shown: float = lv * 100.0 if k in ["food", "heir_vigor"] else lv
		out.append(["life", "next life: " + (str(LIFE_WORDS.get(k, k + " %+.2f")) % shown), 1 if good else -1])
	return out

const LIFE_WORDS := {"food": "food %+.0f%%", "raiders": "%+.0f raiders", "heir_vigor": "heir vigour %+.0f%%", "helpers": "%+.0f kin helpers", "shelter": "%+.0f safe den"}

static func resolve_chip_hint(fx: Dictionary) -> String:
	var parts: Array = []
	if fx.has("pop"): parts.append("%+d%% folk" % int(roundf(float(fx["pop"]) * 100.0)))
	if fx.has("wealth"): parts.append("%+d wealth" % int(fx["wealth"]))
	if fx.has("unrest"): parts.append("%+d%% unrest" % int(roundf(float(fx["unrest"]) * 50.0)))
	if fx.has("xp"): parts.append("+lore")
	return ", ".join(parts)

static func _short(n: String) -> String: return n.split(" ")[0] if n.length() > 12 else n

## Take a choice on the current card. how: "chose" (the player), "rode" (let it ride). Returns the applied effects (same shape as the preview).
static func choose(sim: EcoSim, civ: Dictionary, idx: int, how: String = "chose") -> Dictionary:
	var st := state(civ)
	var card: Dictionary = st["cur"]
	if card.is_empty() or idx < 0 or idx >= (card["choices"] as Array).size(): return {}
	var c: Dictionary = card["choices"][idx]
	if c["fx"].has("follow"): st["arg_" + str(c["fx"]["follow"]["type"])] = int(c["fx"]["follow"].get("foe", -1))
	var applied := resolve(sim, civ, c["fx"], true)
	st["cur"] = {}
	var line := "%s: %s%s" % [card["title"], c["label"], " (let it ride)" if how == "rode" else ""]
	_log(sim, civ, line, chips(sim, applied))
	return applied

static func _log(sim: EcoSim, civ: Dictionary, text: String, ch: Array) -> void:
	var lg: Array = state(civ)["log"]
	lg.append({"tick": sim.tick, "text": text, "chips": ch.map(func(c): return c[1])})
	if lg.size() > LOG_MAX: lg.pop_front()
	sim.events.append({"tick": sim.tick, "type": "council", "text": "%s: %s" % [civ.get("name", "?"), text], "sp": civ.get("sp", 0), "region": civ.get("home", 0)})

static func _run_pending(sim: EcoSim, civ: Dictionary, st: Dictionary) -> void:
	var keep: Array = []
	for p in st["pending"]:
		if sim.tick >= int(p["at"]):
			var applied := resolve(sim, civ, p["fx"], true)
			_log(sim, civ, "Consequence: " + str(p["text"]), chips(sim, applied))
		else: keep.append(p)
	st["pending"] = keep

## The newest chronicle entries (consequences included) for the UI.
static func chronicle(civ: Dictionary, n: int = 3) -> Array:
	var lg: Array = state(civ)["log"]
	return lg.slice(maxi(lg.size() - n, 0))


# ------------------------------------------------------------------ BLOODLINE: the between-lives entry points
## Modifiers the NEXT LIFE reads (the life loop consumes them when the heir starts): food (fraction, e.g. -0.2 = 20% scarcer forage), raiders (extra hostile
## bands sent at the heir), heir_vigor (fraction of the heir's health/energy), helpers (friendly kin that follow the heir), shelter (safe dens near the start).
static func life_modifiers_of(civ: Dictionary) -> Dictionary:
	var st := state(civ)
	if not st.has("life"): st["life"] = {}
	return st["life"]

## What the next life will feel (a copy; {} when nothing is pending or the player has no people).
static func life_modifiers(sim: EcoSim) -> Dictionary:
	var civ := people(sim)
	return {} if civ.is_empty() else life_modifiers_of(civ).duplicate()

## The life loop calls this when the heir begins: returns the modifiers and clears them (each card's next-life effect is felt by exactly one life).
static func consume_life_modifiers(sim: EcoSim) -> Dictionary:
	var civ := people(sim)
	if civ.is_empty(): return {}
	var lm := life_modifiers_of(civ).duplicate()
	state(civ)["life"] = {}
	return lm

## Between lives: deal one card now (cooldowns respected, the gap between cards ignored: a death is a natural pause). {} if nothing calls for one.
static func deal_between_lives(sim: EcoSim) -> Dictionary:
	var civ := people(sim)
	if civ.is_empty(): return {}
	var st := state(civ)
	if not (st["cur"] as Dictionary).is_empty(): return st["cur"]
	st["next_ok"] = 0
	var c := deal(sim, civ)
	if not c.is_empty(): st["cur"] = c
	return c

## Apply choice i of the dealt card (or ride it: i = -1). Returns the applied effects, which equal Council.preview of that choice made just before.
static func apply(sim: EcoSim, card: Dictionary, i: int) -> Dictionary:
	var civ := people(sim)
	if civ.is_empty() or card.is_empty(): return {}
	state(civ)["cur"] = card
	return choose(sim, civ, int(card["ride"]) if i < 0 else i, "rode" if i < 0 else "chose")
