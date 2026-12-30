class_name Craft extends RefCounted
## What the hero has learned, turned into play. Forms rewrite a skill's data; rules answer to things that happen.
var h: Hero; var run: Run; var sk: Array = []; var form: Array = ["", "", "", ""]; var rules: Array = []; var aura := {}; var extra := {}; var t := 0.0; var fired := 0; var was_low := false; var base := {}; var style := {}; var again := [false, false, false]
var all: Array = []; var kit: Array = [1, 2, 3, 4]; var part := {}
func setup(hero: Hero) -> Craft: h = hero; run = h.run; build(); return self
func build() -> void: ## again whenever a form is learned or lent
	var T: Dictionary = Db.t.trees[Game.s.cls]; var own := {}; form = ["", "", "", "", "", "", "", ""]; rules = []; kit = Game.kit()
	for n in Game.hero().nodes: own[n] = 1
	own.merge(extra); all = []; for id in Game.pool(): all.append(Db.t.skills[id].duplicate(true))
	for n: String in own.keys(): if n[0] == "s" and n[2] == "_" and not int(n[1]) in kit: own.erase(n) # a skill left at home does nothing
	var ks := own.keys(); ks.sort(); var worn: int = Game.hero().get("stance", -1); style = {}; base = {}
	for k: String in ks: # sN_4/5 sort before their deeper sN_6/7
		var nd: Dictionary = T.get(k, Db.t.trees.mastery.get(k, {})); if nd.is_empty(): continue
		if nd.get("what", "") == "grow": continue
		if nd.has("stance") and int(nd.stance) - 1 != worn: continue
		if nd.has("style") and int(k[1]) == worn: style = nd.style; base = style.get("stats", {}); if style.has("rule"): rules.append({"r": style.rule, "cd": 0.0, "n": 0})
		if nd.has("mod"): var j := int(k[1]) - 1; all[j] = bend(all[j], nd.mod); if form[j] == "": form[j] = k
		if nd.has("rule"): rules.append({"r": nd.rule, "cd": 0.0, "n": 0})
	for j in all.size(): # ranks come last, so they add to whatever form the skill has taken
		var k := "s%d_1" % (j + 1); for i in int(Game.hero().nodes.get(k, 0)): if T.has(k) and T[k].has("mod"): all[j] = bend(all[j], T[k].mod)
	sk = kit.map(func(q): return all[int(q) - 1]); arm()
func ready(k: int, t_: float) -> void: var i := kit.find(k); if i >= 0 and i < 3: h.cds[i] = minf(h.cds[i], t_) ## track number in, button out
func arm() -> void: ## the weapon in hand, held the way this stance holds it
	var w: Dictionary = Db.t.weapons[Game.hero().equip.weapon.base].duplicate(true); h.weapon = w; if style.is_empty(): return
	for i in w.combo.size():
		w.combo[i] = bend(w.combo[i], style.get("all", {})); if i == w.combo.size() - 1: w.combo[i] = bend(w.combo[i], style.get("last", {}))
		if w.combo[i].has("shot"): w.combo[i].shot = bend(w.combo[i].shot, style.get("shot", {}))
static func bend(s: Dictionary, m: Dictionary) -> Dictionary:
	var o := s.duplicate(true)
	for k in m.get("x", {}): if o.has(k): o[k] = o[k] * m.x[k]
	for k in m.get("p", {}): o[k] = o.get(k, 0) + m.p[k]
	var st: Dictionary = m.get("s", {})
	for k in st:
		if k == "_": for q in st[k]: o.erase(q)
		elif k == "st": o.merge(st[k], true)
		else: o[k] = st[k]
	return o
func fire(ev: String, at := Vector3.INF) -> void:
	for q in rules:
		if q.r.get("on", "") != ev or q.cd > 0 or h.res < q.r.get("need", 0.0): continue
		q.n += 1; if q.n < int(q.r.get("every", 1)): continue
		h.res -= q.r.get("need", 0.0); q.n = 0; q.cd = float(q.r.get("cd", 0.0)); fired += 1; Skills.sub(h, q.r.do, 0, at)
func tick(d: float) -> void:
	for q in rules: q.cd -= d
	var low: bool = h.hp < h.st.max_hp * 0.4; if low and not was_low and not h.dead: fire("low")
	was_low = low; t -= d; if t > 0: return
	t = 0.15; aura = base.duplicate()
	for q in rules:
		var r: Dictionary = q.r; var m := 0.0
		if r.has("when"): m = 1.0 if holds(r.when) else 0.0
		elif r.has("per"): m = minf(count(r.per), float(r.max))
		if m > 0: add(r.s, m)
	for z in run.zones: if z.has("aura") and z.p.distance_to(h.pos) < z.r + 0.5: add(z.aura, 1.0)
func add(s: Dictionary, m: float) -> void: for k in s: aura[k] = aura.get(k, 0.0) + s[k] * m
func holds(c: String) -> bool:
	var f: float = h.hp / h.st.max_hp; var r: float = h.res / maxf(1, h.st.res_cap)
	match c:
		"full": return r > 0.97
		"half": return r > 0.5
		"empty": return h.res < 35
		"low": return f < 0.4
		"half_hp": return f < 0.5
		"hale": return f > 0.8
		"still": return h.still > 1
		"moving": return h.vel.length() > 2
		"flock": return run.allies.count() >= 4
		"seal": return h.on_seal
	return false
func count(c: String) -> float:
	match c:
		"near": return run.near_n
		"allies": return run.allies.count()
		"posts": return run.allies.count("turret")
		"bound": return run.allies.count("bound") + run.allies.count("call")
		"marks", "turned":
			var n := 0; for i in run.crowd.n: if run.crowd.st[i] == 1 and (run.crowd.mark[i] if c == "marks" else run.crowd.poss[i] > 0): n += 1
			for f in run.foes: if not f.dead and (f.mark if c == "marks" else f.poss > 0): n += 1
			return n * 0.1 if c == "marks" else float(n)
	return 0.0
func slain(o: Dictionary, p: Vector3) -> void: ## something died to a skill that cares
	var k: Dictionary = o.kill
	if k.has("heal"): h.hp = minf(h.st.max_hp, h.hp + h.st.max_hp * k.heal)
	if k.has("res"): h.gain(k.res)
	if k.has("cut"): var i := kit.find(int(o.get("skill", 0))); if i >= 0 and i < 3: h.cds[i] -= k.cut
	if k.has("spin") and not h.spin.is_empty() and h.spin.get("more", 0.0) < h.spin.dur: h.spin.t += k.spin; h.spin.more = h.spin.get("more", 0.0) + k.spin
	if k.has("pop") and randf() < float(k.get("p", 1.0)): run.later(0.08, func(): run.fx.burst(p + Vector3.UP * 0.6, Color(1, 0.55, 0.25), 8, 8, 0.4); run.hit_area(p, k.pop[0], h.power() * k.pop[1], {"kb": 4, "proc": true, "quiet": true}))
static func vs(o: Dictionary, burn: float, frz: float) -> float: var q: Dictionary = o.vs; return (q.get("burn", 1.0) if burn > 0 else 1.0) * (q.get("freeze", 1.0) if frz > 0 else 1.0)
