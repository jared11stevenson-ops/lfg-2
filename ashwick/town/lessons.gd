class_name Lessons
## Who teaches what. The first three people in Ashwick each hold one part of the hero's skills; if one is lost, somebody else takes the lessons up.
const ROLES := {"arms": {"name": "Arms", "title": "teaches arms", "line": "Show me how you hold it. No. Again.", "what": "Your four skills"}, "body": {"name": "Body", "title": "teaches endurance", "line": "The road takes the tired ones first. Stand up straight.", "what": "Health, strength and the road"}, "calling": {"name": "Calling", "title": "teaches the calling", "line": "You already know what you are. We are only saying it out loud.", "what": "Your gift, keystones and Path"}}
const SPOT := {"arms": [5.6, 2.2], "body": [-6.2, -1.6], "calling": [2.4, -7.0]}
static func teacher(role: String) -> Dictionary: ## empty only in an empty town
	var T: Dictionary = TownSim.t().teach; var P := TownSim.ppl(); var id := int(T.get(role, 0))
	for v in P: if int(v.id) == id: return v
	if P.is_empty(): return {}
	var busy: Array = T.values().map(func(x): return int(x)); var free: Array = P.filter(func(v): return not int(v.id) in busy); if free.is_empty(): free = P
	var n: Dictionary = free.reduce(func(a, b): return b if b.since < a.since else a); T[role] = int(n.id); if id != 0: TownSim.log_("%s has taken up the lessons: %s." % [n.name, ROLES[role].name.to_lower()])
	return n
static func role_of(v: Dictionary) -> String:
	for r in ROLES: var q := teacher(r); if not q.is_empty() and q.id == v.id: return r
	return ""
static func tracks(role: String) -> Array: ## [{name, icon, col, tree, ids}], each a short road of upgrades
	var c := Game.cls(); var cl: String = Game.s.cls; var T: Dictionary = Db.t.trees[cl]; var M: Dictionary = Db.t.trees.mastery; var o := []
	var grab := func(tr: Dictionary, f: Callable) -> Array: var ks: Array = tr.keys().filter(f); ks.sort_custom(func(a, b): return tr[a].y * 10 + tr[a].x < tr[b].y * 10 + tr[b].x); return ks
	match role:
		"arms":
			var S: Array = c.skills + [c.ult]
			for j in 4: o.append({"name": Db.t.skills[S[j]].name, "icon": "sk_" + S[j], "col": Db.t.skills[S[j]].col, "tree": cl, "ids": grab.call(T, func(k): return k.begins_with("s%d_" % (j + 1)))})
		"body":
			o.append({"name": "Endurance", "icon": "hp", "col": "c8505a", "tree": cl, "ids": grab.call(T, func(k): return k.begins_with("a_") and int(k.substr(2)) % 2 == 0)}); o.append({"name": "Edge", "icon": "dmg", "col": "d8a24a", "tree": cl, "ids": grab.call(T, func(k): return k.begins_with("a_") and int(k.substr(2)) % 2 == 1)})
			for i in 3: o.append({"name": ["The Road", "The Camp", "The Hunt"][i], "icon": ["speed", "regen", "loot"][i], "col": ["7fb0f0", "7fc070", "c79c4a"][i], "tree": "mastery", "ids": grab.call(M, func(k): return int(M[k].x) % 3 == i)})
		"calling":
			o.append({"name": c.res.name, "icon": "res", "col": c.res.col, "tree": cl, "ids": grab.call(T, func(k): return k.begins_with("m_") or k.begins_with("p_"))})
			for i in 2: o.append({"name": ["First Keystone", "Last Keystone"][i], "icon": "key", "col": "ffc04a", "tree": cl, "ids": ["k_%d" % (i * 2), "k_%d" % (i * 2 + 1)]})
			var extra: Array = T.keys().filter(func(k): return not (k.length() > 3 and k[0] == "s" and k[1] in "1234" and k[2] == "_") and not k.begins_with("a_") and not k.begins_with("m_") and not k.begins_with("p_") and not k in ["k_0", "k_1", "k_2", "k_3"]); if not extra.is_empty(): o.append({"name": "More", "icon": "key", "col": "8ab4ff", "tree": cl, "ids": extra}) # whatever updates have added
	return o
static func next(tr: Dictionary) -> Array: ## at most two upgrades worth showing now: a choice first, then what is open, then what opens soonest
	var T: Dictionary = Db.t.trees[tr.tree]; var L := []
	for i in tr.ids.size():
		var k: String = tr.ids[i]; var w := Game.why_not(tr.tree, k); if w == "Mastered" or w.begins_with("Shut") or w.begins_with("Needs"): continue
		if T[k].no != "" and L.any(func(q): return q[1] == T[k].no): continue # a fork is one lesson
		var open := w == "" or w == "No points left"; L.append([(0 if T[k].no != "" and open else (1 if open else 2)) * 1000 + (int(T[k].lv) + int(T[k].get("step", 0)) * Game.rank(k)) * 10 + i * 0.1, k])
	L.sort_custom(func(a, b): return a[0] < b[0]); return L.slice(0, 2).map(func(q): return q[1])
static func held(tr: Dictionary) -> String: ## the side of a fork this road has taken, if any
	var T: Dictionary = Db.t.trees[tr.tree]
	for k in tr.ids: if T[k].no != "" and Game.rank(k) > 0: return k
	return ""
static func ready(role: String) -> bool: ## is there a lesson to take right now?
	if Game.s.cls == "": return false
	if role == "calling" and Game.hero().level >= 12 and Game.hero().path < 0: return true
	return Game.points() > 0 and tracks(role).any(func(tr): return tr.ids.any(func(k): return Game.why_not(tr.tree, k) == ""))
