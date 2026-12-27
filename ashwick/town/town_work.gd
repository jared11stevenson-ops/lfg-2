class_name TownWork
## What the day asks of the player: duties worth an hour each, three hours a day, and a price for what is left undone (data/duties.json).
const HOURS := 3
static func t() -> Dictionary: return Game.s.town
static func def(c: Dictionary) -> Dictionary: return Db.t.duties.get(c.get("id", ""), {})
static func roll() -> void:
	var old: Array = t().duties.map(func(c): return c.id); t().hours = HOURS; t().duties = []; var ks: Array = Db.t.duties.keys(); ks.shuffle()
	ks.sort_custom(func(a, b): return Db.t.duties[a].prio - (3 if a in old and Db.t.duties[a].prio < 2 else 0) > Db.t.duties[b].prio - (3 if b in old and Db.t.duties[b].prio < 2 else 0))
	for k in ks:
		if t().duties.size() >= (4 if Leaders.all().size() < 3 else 3): return
		var d: Dictionary = Db.t.duties[k]; var c := TownEvents.fits(d); if c.is_empty(): continue
		if d.where in ["infirmary", "storehouse", "kitchen", "tavern", "chapel", "bunkhouse", "graveyard", "watchtower"] and TownSim.lvl(d.where) == 0 and d.prio == 0: continue
		c.id = k; t().duties.append(c)
static func open() -> Array: return t().duties.filter(func(c): return not c.get("done", false) and alive(c))
static func alive(c: Dictionary) -> bool: return not def(c).is_empty() and not TownEvents.who(c.get("a")).is_empty() and not TownEvents.who(c.get("b")).is_empty()
static func title(c: Dictionary) -> String: return TownEvents.fill(def(c).name, c)
static func why(c: Dictionary) -> String: return "No hours left today" if t().hours <= 0 else ("" if Game.can(def(c).need) else "Needs %s" % Game.cost_str(def(c).need))
static func perform(c: Dictionary) -> String: ## spend an hour; returns what came of it
	if why(c) != "" or c.get("done", false) or not alive(c): return ""
	Game.pay(def(c).need); c.done = true; t().hours -= 1; Game.gain_xp(25 + 8 * t().level); var line := TownEvents._fx(def(c).done, c); Game.save(); return line
static func close() -> void: ## nightfall: whatever was left
	var left := -1
	for c in open():
		if Leaders.see_to(c): continue
		left += 1; if not def(c).miss.is_empty() and alive(c): TownEvents._fx(def(c).miss, c)
	if left > 0: TownSim.mood(-0.4 * left) # one is always out of reach; ignoring the rest is noticed
	t().duties = []
static func hand(b: String) -> String: ## what an hour of your own work does at a building, in words, or "" where there is nothing to do
	return {"farm": "Tend the farm", "well": "Draw water", "kitchen": "Help the cook", "infirmary": "Tend the sick", "smithy": "Work the bellows", "workshop": "Grind medicine", "chapel": "Ring for prayers", "tavern": "Pour the drinks", "graveyard": "Dig graves", "stage": "Start a song", "walls": "Mend the field", "watchtower": "Take a watch", "storehouse": "Split wood", "bunkhouse": "Let them sleep in", "archive": "Read by candle"}.get(b, "") if TownSim.lvl(b) > 0 else ""
static func lend(b: String) -> String:
	if t().hours <= 0 or hand(b) == "": return ""
	t().hours -= 1; var l := TownSim.lvl(b); var got := {}; var m := 0.0; var line := "An hour well spent."
	match b:
		"farm": got = {"food": 5 + 2 * l}
		"well": got = {"water": 8 + 3 * l}
		"kitchen": got = {"food": 4 + l}; m = 1.0
		"smithy": got = {"iron": 1 + l}
		"workshop": got = {"medicine": 1}
		"storehouse": got = {"wood": 5 + 2 * l}
		"infirmary": for v in TownSim.ppl(): if v.sick: v.health = minf(100, v.health + 10 + 5 * l)
		"chapel", "tavern", "stage": m = 1.5 + 0.5 * l
		"graveyard": var n := mini(2, int(t().bodies)); t().bodies -= n; m = n * 1.5; line = "%d laid to rest." % n if n > 0 else "The ground is ready. Nobody said for whom."
		"walls": for k in t().defs: t().defs[k].hp = minf(1.0, t().defs[k].hp + 0.25)
		"watchtower": t().safe_bonus = t().get("safe_bonus", 0) + 10; TownSim.scare(-5)
		"bunkhouse": for v in TownSim.ppl(): v.tired = maxf(0, v.tired - 14)
		"archive": Game.gain_xp(60 * l)
	for k in got: Game.add(k, got[k])
	if m > 0: TownSim.mood(m)
	Game.gain_xp(20 + 6 * t().level); Game.save(); return line if got.is_empty() else "%s  +%s" % [line, Game.cost_str(got)]
