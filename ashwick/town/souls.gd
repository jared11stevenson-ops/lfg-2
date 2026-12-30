class_name Souls
## The people the town is about (data/souls.json), what comes for them in the night (data/things.json), and what losing them does to you.
## A soul is an ordinary survivor with v.soul set. They arrive once, have scenes of their own, and stay dead. Osie is a child: she cannot be killed, only silenced.
static func t() -> Dictionary: return Game.s.town
static func d(id: String) -> Dictionary: return Db.t.souls[id]
static func of(v: Dictionary) -> Dictionary: return Db.t.souls.get(v.get("soul", ""), {})
static func who(id: String) -> Dictionary: ## empty if they are not here
	if id == "": return {}
	for v in TownSim.ppl(): if v.get("soul", "") == id: return v
	return {}
static func here() -> Array: return TownSim.ppl().filter(func(v): return v.has("soul"))
static func dead(id: String) -> bool: return t().graves.any(func(g): return g.id == id)
static func flag(k: String) -> bool: return t().flags.has(k)
static func push(q: Dictionary) -> void: t().queue.append(q)
static func toll(n: float) -> void: t().toll = clampf(float(t().toll) + n, 0, 100)
static func hold(v: Dictionary) -> float: return v.get("hold", 0.0)
static func first(v: Dictionary) -> String: return {"Dr Lenora Vey": "Dr Vey", "Isaac Thorne": "Thorne"}.get(v.name, v.name.split(" ")[0])
static func fill(s: String, v: Dictionary) -> String: return s.replace("{a}", first(v))
static func join(id: String) -> Dictionary: ## they come in
	var q := d(id); var v := TownSim.make(q.skill); v.merge({"soul": id, "name": q.name, "flaw": q.flaw, "secret": "", "known": true, "look": int(q.look), "tint": q.tint, "sanity": 72.0, "hold": 0.0, "scene": 0, "next": int(t().day) + int(q.scenes[0].gap)}, true); t().met.append(id); TownSim.ppl().append(v); TownSim.log_("%s has come to Ashwick." % q.name); TownSim.level(); return v
# --- a day passes
static func day() -> void:
	var T := t(); var D := int(T.day); toll(-1.2 if TownSim.lvl("chapel") > 0 else -0.8)
	if T.flags.has("told") and not "tam" in T.met and D >= int(T.flags.told) + 3 and not who("maud").is_empty(): join("tam"); push({"k": "come", "id": "tam"}); push({"k": "cut", "id": "told"})
	else:
		for id in Db.t.souls: if not id in T.met and D >= int(d(id).day) and D >= int(T.get("last_come", 0)) + (1 if id == "ansel" else 2): join(id); push({"k": "come", "id": id}); T.last_come = D; break
	for g in T.graves: # grief keeps its own calendar
		var a: Dictionary = d(g.id).get("after", {}); var k := str(D - int(g.day)); if a.has(k): TownSim.log_(a[k])
	if D >= 5: _thing(); _scene()
	if flag("quiet") and not who("maud").is_empty() and D >= int(T.flags.quiet) + 10: TownSim.kill(who("maud"), "died in her chair by the gate, very late, with the lamp trimmed. She had only put her head back for a minute. She never knew.")
	if D >= int(T.night_day) and not T.siege and TownSim.nights() != 0 and TownSim.ppl().size() >= 4: T.night_day = D + 4 + Game.rng.randi() % 3; push({"k": "walk"})
	if D - int(T.get("last_loss", 0)) >= 9 and D - int(T.get("hope", 0)) >= 9 and here().size() >= 3: T.hope = D; toll(-8); TownSim.mood(3); TownSim.log_("Nine days, and nobody has died. No one will say it out loud. Everyone has put on a clean shirt.")
static func _scene() -> void: ## one a day at most, and never on top of a decision already waiting
	if t().queue.size() > 1: return
	for v in here():
		var L: Array = of(v).scenes; var i := int(v.get("scene", 0)); if i >= L.size() or int(t().day) < int(v.next) or v.has("mute"): continue
		if L[i].has("need") and who(L[i].need).is_empty(): v.scene = i + 1; v.next = int(t().day) + 2; continue
		push({"k": "scene", "id": v.soul, "i": i}); return
	if flag("dug") and flag("box") and not flag("told") and not flag("quiet") and not who("maud").is_empty(): push({"k": "tell"})
static func options(q: Dictionary) -> Array: return d(q.id).scenes[int(q.i)].opts
static func choose(q: Dictionary, i: int) -> String: ## a scene decided: what followed
	var v := who(q.id); var o: Dictionary = options(q)[i]; if v.is_empty(): return ""
	v.scene = int(q.i) + 1; var L: Array = of(v).scenes; if v.scene < L.size(): v.next = int(t().day) + int(L[v.scene].gap)
	if o.fx.get("wed", 0): _wed()
	fx(o.fx, v); Game.save(); return o.text
static func fx(f: Dictionary, v: Dictionary) -> void:
	if f.has("warm") and not v.is_empty(): House.warm(v, f.warm)
	if f.has("hold") and not v.is_empty(): grip(v, f.hold)
	if f.has("toll"): toll(f.toll)
	if f.has("flag"): t().flags[f.flag] = int(t().day)
	if f.has("way"): Way.start()
	var m: float = f.get("mood", 0.0); if m != 0: TownSim.mood(m)
	for k in f.get("res", {}): Game.add(k, int(f.res[k]))
	if f.has("safe"): t().safe_bonus = t().get("safe_bonus", 0) + f.safe
	if f.has("fear"): TownSim.scare(f.fear)
	if f.has("a") and not v.is_empty(): v.sanity = clampf(v.sanity + f.a.get("sanity", 0), 0, 100)
static func _wed() -> void:
	var a := who("bess"); var b := who("dov"); if a.is_empty() or b.is_empty(): return
	t().flags.wed = int(t().day); a.bond[str(int(b.id))] = 5; b.bond[str(int(a.id))] = 5; for v in TownSim.ppl(): v.sanity = minf(100, v.sanity + 12); v.fear = maxf(0, v.fear - 25)
	push({"k": "cut", "id": "wedding"}); TownSim.log_("Bess Orrin and Dov Harker were married in the kitchen, by you, more or less.")
static func sit(v: Dictionary) -> String: ## an hour of doing nothing with somebody. The only cure there is
	if t().hours <= 0 or v.is_empty(): return ""
	var L: Array = of(v).sit; var i := int(v.get("sat", 0)); v.sat = i + 1; t().hours -= 1; House.warm(v, 9); v.sanity = minf(100, v.sanity + 9); toll(-5); grip(v, -10); Game.save()
	return L[i % L.size()] if not v.has("mute") else "She doesn't draw. She doesn't look round. After a long while you notice that she has moved, not much, so that her shoulder is against your arm."
# --- what comes for them
static func thing() -> Dictionary: return Db.t.things.get(t().thing.get("k", ""), {})
static func prey() -> Dictionary: return who(t().thing.get("who", ""))
static func grip(v: Dictionary, n: float) -> void: v.hold = clampf(hold(v) + n, 0, 100)
static func _thing() -> void:
	var T := t(); var D := int(T.day); var v := prey()
	if not T.thing.is_empty() and v.is_empty(): T.thing = {}; T.thing_day = D + 2
	if T.thing.is_empty():
		if D < int(T.get("thing_day", 8)) or Game.rng.randf() > (0.4 if T.sanity > 45 else 0.7): return
		var L := here().filter(func(x): return of(x).thing != "" and not x.has("mute") and not (x.soul == "maud" and flag("told"))); if L.is_empty(): return
		L.sort_custom(func(a, b): return a.sanity < b.sanity); v = L[Game.rng.randi() % mini(3, L.size())]; T.thing = {"k": of(v).thing, "who": v.soul, "since": D}; v.hold = maxf(hold(v), 12.0); return
	var was := hold(v); var up := Game.rng.randf_range(12, 19) * (1.3 if T.sanity < 40 else (0.85 if T.sanity > 70 else 1.0)) * (0.75 if House.close(v) >= 50 else 1.0) * (0.8 if not Leaders.who("spirits").is_empty() else 1.0) * (1.0 - 0.05 * TownSim.lvl("chapel")); grip(v, up)
	if was < 30 and hold(v) >= 30: TownSim.log_(fill(thing().seen, v), true); push({"k": "cut", "id": {"caller": "caller", "grey": "grey", "counter": "counter"}[T.thing.k], "once": true})
	if hold(v) >= 100: _ruin(v)
	elif hold(v) >= 45 and D - int(T.thing.get("asked", 0)) >= 2: T.thing.asked = D; push({"k": "visit"})
static func sit_up(v: Dictionary) -> String: ## all night, instead of sleeping
	t().hours = maxi(0, int(t().hours) - 1); var s: String = fill(thing().sit, v); grip(v, -45); House.warm(v, 8); v.sanity = minf(100, v.sanity + 6)
	if hold(v) <= 10: v.hold = 0.0; t().thing = {}; t().thing_day = int(t().day) + 3 + Game.rng.randi() % 4; toll(-6); s += "\n\nIt has gone. It has gone to look for somebody more tired."
	Game.save(); return s
static func listen(v: Dictionary) -> String: ## it knows things. It charges for them
	var k: String = t().thing.k; Way.hear(k); grip(v, 22); toll(6); var s := fill(thing().ask, v); if hold(v) >= 100: _ruin(v)
	Game.save(); return s
static func _ruin(v: Dictionary) -> void:
	var T := t(); var k: String = T.thing.get("k", of(v).thing)
	if House.close(v) >= 70 and not v.has("saved") and Game.rng.randf() < 0.6: v.saved = true; v.hold = 55.0; TownSim.log_("You woke at two, for no reason, and went out, and %s was standing at the gate with one hand on the bar. You did not say anything. You just stood there with them until it was light." % first(v)); return
	T.thing = {}; T.thing_day = int(T.day) + 5; Way.hear(k)
	if v.soul == "osie": silence(v); return
	match k:
		"caller": TownSim.scare(18); TownSim.call_siege("", 2)
		"grey": var S := TownSim.ppl().filter(func(x): return not x.has("soul") and (x.sick or x.tired > 55)); for x in S.slice(0, 2): if TownSim.ppl().size() > 5: TownSim.kill(x, "died in their sleep. They were smiling a little.")
		"counter": TownSim.mood(-6); TownSim.scare(12)
	TownSim.kill(v, "is dead.")
static func silence(v: Dictionary) -> void: v.mute = true; v.hold = 0.0; v.health = maxf(v.health, 40.0); v.sick = false; v.job = "idle"; toll(18); TownSim.mood(-6); TownSim.log_("Osie Crane has stopped speaking.", true); push({"k": "mute", "id": "osie"}); if not t().thing.is_empty() and t().thing.who == "osie": t().thing = {}
static func lost(v: Dictionary, why: String) -> void: ## called for everyone who dies
	t().last_loss = int(t().day)
	if not v.has("soul"): toll(4); return
	t().graves.append({"id": v.soul, "name": v.name, "day": int(t().day), "why": why, "said": ""}); toll(20); push({"k": "gone", "id": v.soul, "why": why}); if t().thing.get("who", "") == v.soul: t().thing = {}
	Game.s.codex["s_" + str(v.soul)] = int(t().day)
	for o in here(): o.sanity = maxf(0, o.sanity - 10)
	var near: Dictionary = {"dov": "bess", "bess": "dov", "ansel": "osie", "tam": "maud", "maud": "tam"}; var w := who(near.get(v.soul, "")); if not w.is_empty(): w.sanity = maxf(0, w.sanity - 35); if flag("wed") or v.soul in ["ansel", "tam", "maud"]: grip(w, 25)
	if v.soul == "ansel" and not who("osie").is_empty(): House.warm(who("osie"), 40)
static func bury(id: String, i: int) -> String:
	for g in t().graves: if g.id == id: g.said = d(id).bury[i].label
	var o: Dictionary = d(id).bury[i]; t().bodies = maxi(0, int(t().bodies) - 1); fx(o.fx, {}); Game.save(); return o.text
static func silent(id: String) -> void: ## you could not find anything
	for g in t().graves: if g.id == id: g.said = "Nothing was said."
	t().bodies = maxi(0, int(t().bodies) - 1); toll(5)
static func tell(yes: bool) -> String:
	t().flags["told" if yes else "quiet"] = int(t().day); var v := who("maud"); if v.is_empty(): return ""
	if yes: v.sanity = 100.0; v.hold = 0.0; House.warm(v, 40); TownSim.mood(6); TownSim.log_("Maud Pell sang at the washing."); return "You tell her. The box was empty. There was a chain in it, and a stake cut with his letter on every road, and all of them going the other way.\n\nShe does not make a sound. She puts one hand on the table, and then she laughs. It goes up like a bird. It is the best sound you have ever heard in this town, and it goes out through the shutters and over the wall, and on, and on, down the east road, in the dusk."
	House.warm(v, 10); toll(14); return "\"You've something on your face,\" says Maud.\n\nYou say it's only the cold. You sit down. You drink the second cup. She is telling you about how he used to carry two buckets, and you ask her which arm he spilled with, as if you did not know, and somewhere it is evening, and a man is bringing in the sign from over a shop door, and nothing at all makes him turn round."
# --- how they are with you
static func hi(v: Dictionary) -> String: return "..." if v.has("mute") else TownSim.pick(of(v).hi)
static func bark(v: Dictionary) -> String: ## "" when they have nothing of their own to say
	if v.has("mute"): return "..."
	if hold(v) >= 30 and not t().thing.is_empty() and Game.rng.randf() < 0.75: return of(v).held[clampi(int((hold(v) - 30) / 24.0), 0, 2)]
	return TownSim.pick(of(v).bark) if Game.rng.randf() < 0.6 else ""
static func gossip() -> String: ## what is said about the ones who are gone
	if t().graves.is_empty() or Game.rng.randf() > 0.16: return ""
	if flag("chose") and int(t().day) - int(t().flags.chose) < 8 and Game.rng.randf() < 0.4: return TownSim.pick(Db.t.banter.chosen)
	var g: Dictionary = TownSim.pick(t().graves); return TownSim.pick(Db.t.banter.lost).replace("{d}", first(g)) if int(t().day) - int(g.day) < 25 else ""
static func names() -> Array: ## who you see in the crowd
	return t().graves.map(func(g): return g.name)
static func state() -> String:
	var x: float = t().toll; return "" if x < 20 else ("You are not sleeping" if x < 40 else ("You keep seeing people you buried" if x < 60 else ("Your hands shake" if x < 80 else "You cannot remember their voices, only that they called you")))
static func bonus() -> Array:
	var o := []; if not Game.s.has("town"): return o
	if float(t().get("toll", 0)) >= 60: o.append({"dmg": -0.06, "crit": 0.03})
	if Game.s.codex.has("w12"): o.append({"hp": 0.05, "speed": 0.03})
	return o
