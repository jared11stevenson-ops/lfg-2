class_name Places extends RefCounted
## The named places of each forest: what stands there, the name that comes up when you walk in, and the one thing that happens if you put your hand on it. Text in tools/place_text.py.
const WET := ["ferry", "school", "steeple", "nursery", "mill", "shoes"]
static func ids(b: Dictionary) -> Array: ## the places this forest has
	return Db.t.places.keys().filter(func(k): return Db.t.biomes[Db.t.places[k].forest].name == b.name)
static func pick(b: Dictionary, rng: RandomNumberGenerator) -> Array: ## five of its places, somewhere people lived, water, and one more
	var L := ids(b); L.sort(); shuffle(L, rng); if L.has("cut"): L.erase("cut"); if not OS.has_environment("NOHILL"): L.push_front("cut") # the hill is on trial: it stands in every pine forest for now
	var o: Array = L.slice(0, 5) + ["cabins", "water", ["ruins", "camp", "graves", "stones"][rng.randi() % 4]]
	while o.size() < 8: o.append(["camp", "deep"][o.size() % 2])
	shuffle(o, rng); var want := OS.get_environment("PLACE") # for looking at one: it goes where the road begins
	if want != "": var i := o.find(want); if i >= 0: o[i] = o[6]
	if want != "": o[6] = want
	return o
static func shuffle(a: Array, rng: RandomNumberGenerator) -> void: for i in range(a.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var x = a[i]; a[i] = a[j]; a[j] = x
static func glow(on: Node3D, p: Vector3, c: String, e: float, r: float) -> OmniLight3D:
	var l := OmniLight3D.new(); l.light_color = Color(c); l.light_energy = e; l.omni_range = r; l.position = p; l.distance_fade_enabled = true; l.distance_fade_begin = 36; l.distance_fade_length = 10; on.add_child(l); l.set_meta("e", e); return l
static func build(f: Forest, z: Dictionary) -> void:
	var c: Vector3 = z.c; var r := f.rng; var id: String = z.kind; var parts: Array = []; var lamps: Array = []; var at := c + Vector3(0, 0, 1.6)
	var put := func(n: String, x: float, y: float, a := 0.0, rad := 0.0, s := 1.0) -> Node3D: var o := f.prop(n, c + Vector3(x, 0, y), a, rad, s); parts.append(o); return o
	var w: Vector3 = z.get("w", c) - c
	match id:
		"pews":
			var o: Node3D = put.call("organ", 0, -6.5, 0.0, 0.9); lamps.append(glow(o, Vector3(0, 1.9, 0.9), "ffb060", 2.4, 6)); at = c + Vector3(0, 0, -4.4)
			for i in 4: for k in 2: put.call("pew", -2.7 + 5.4 * k, -1.6 + i * 2.5, PI + r.randf_range(-0.07, 0.07), 0.0)
			for i in 4: var l := f.prop("lantern", c + Vector3(-5.2 + 10.4 * (i % 2), 0, -1.4 + 4.6 * (i / 2))); parts.append(l); lamps.append(_lamp(l))
			f.block(c.x - 2.7, c.z + 1.0, 0.8); f.block(c.x + 2.7, c.z + 1.0, 0.8)
		"supper":
			var o: Node3D = put.call("supper", 0, 0, 0.12); for i in 5: f.block(c.x - 4.4 + i * 2.2, c.z - (i - 2) * 0.26, 0.9)
			for i in 3: lamps.append(glow(o, Vector3(-3.4 + 3.4 * i, 1.9, 0), "ffb060", 1.7, 5.5))
			for i in 7: var a := i * TAU / 7; f.prop("lamp", c + Vector3(cos(a) * 8.6, 0, sin(a) * 6.4), a, 0.2, 0.9)
			at = c + Vector3(0.4, 0, 2.3)
		"fold":
			for i in 12: if not i in [3, 9]: var a := i * TAU / 12; put.call("fold", sin(a) * 6.2, cos(a) * 6.2, a, 0.5, 1.15)
			for i in 9: var a := r.randf() * TAU; var q := 1.4 + 3.2 * sqrt(r.randf()); var s := Actor.new(); f.add_child(s); s.setup("sheep", 0.9); s.position = c + Vector3(cos(a), 0, sin(a)) * q; s.rotation.y = PI + r.randf_range(-0.5, 0.5); parts.append(s); for m: MeshInstance3D in s.parts: m.visibility_range_end = 60
			f.prop("lantern", c + Vector3(6.4, 0, 2.2)); f.prop("stump", c + Vector3(7.6, 0, 1.0), 0, 0.7)
		"ribbons":
			put.call("ribbons", 0, 0, r.randf() * TAU, 0.9, 1.75); at = c + Vector3(0, 0, 2.6); lamps.append(glow(parts[0], Vector3(0, 1.4, 1.4), "c8d0ff", 1.8, 7))
			for i in 8: var a := i * TAU / 8 + 0.2; f.prop("lantern" if i % 2 else "rock1", c + Vector3(cos(a), 0, sin(a)) * (4.4 + (i % 3) * 0.5), a, 0.0, 0.8)
		"beds":
			for i in 9: put.call("ironbed", (i % 3 - 1) * 3.4, (i / 3 - 1) * 3.7, PI if i / 3 == 2 else 0.0, 0.6)
			for i in 4: f.prop("lamp", c + Vector3(-6.6 if i % 2 else 6.6, 0, -4.5 if i < 2 else 4.5), 0.0 if i % 2 else PI, 0.2)
			at = c + Vector3(1.7, 0, 1.9)
		"cross":
			for i in 5: var a := i * TAU / 5 + 0.3; put.call("sign", cos(a) * 5.0 * float(i > 0), sin(a) * 5.0 * float(i > 0), a * 2.0, 0.35, 1.25 if i == 0 else 1.0)
			f.litter(c, ["cart", "crate", "lantern", "barrel", "rock1"], 7, 10); lamps.append(glow(parts[0], Vector3(0, 2.4, 0.6), "ffc080", 2.0, 6)); at = c + Vector3(0, 0, 1.7)
		"cut":
			var h := f.hill; var o := MeshInstance3D.new(); o.mesh = Models.mesh("hillstone"); o.material_override = h.surface(true); o.transform = Transform3D(Basis(Vector3.UP, 0.5) * Basis.from_scale(Vector3(1.0, 2.5, 1.15)) * Basis(Vector3.RIGHT, PI / 2), c + Vector3(0, 2.2, -2.6)); f.add_child(o); h.stone = o; parts.append(o); f.block(c.x, c.z - 2.6, 1.25); at = c + Vector3(0, 0, -0.6)
			put.call("tripod", 2.7, -0.9, 0.5, 0.45); put.call("sign", -3.4, -3.0, 0.4, 0.35, 0.8); var l := f.prop("lantern", c + Vector3(1.7, 0, -2.1)); parts.append(l); lamps.append(_lamp(l)); lamps.append(glow(l, Vector3(-0.6, 1.5, 0.9), "ffc080", 2.6, 7)); f.litter(c, ["crate", "bucket"], 4, 6)
		"ferry":
			var y := w.z - 6.2; put.call("pier", 0, y, 0.0); put.call("boat", 2.6, y + 2.6, 0.25, 0.0, 1.25); lamps.append(glow(parts[0], Vector3(-1.0, 1.7, 3.3), "ffb060", 3.2, 8)); at = c + Vector3(0.6, 0, y + 1.0)
			put.call("board", -3.2, y - 3.6, 0.3, 0.7); f.litter(c + Vector3(0, 0, -3), ["barrel", "crate", "bucket", "crate", "lantern"], 4, 8)
			for i in 6: f.prop("pillar" if i == 5 else "stump", c + Vector3(-7.5 + i * 3, 0, y + 4.6 + (i % 2)), i, 0.4, 0.7)
		"yard":
			f.prop("cabin", c + Vector3(-6.5, 0, -5.5), 0.75, 2.3); for i in 4: put.call("shirts", 1.8 + (i % 2) * 0.5, -3.6 + i * 2.6, 0.06 * (i - 1.5))
			f.litter(c, ["bucket", "barrel", "stump", "bucket", "fence", "fence"], 7, 10); f.prop("lantern", c + Vector3(-3.4, 0, -2.4)); at = c + Vector3(1.8, 0, 0.4)
		"school":
			put.call("pegs", 0, -6.4, 0.0); for i in 5: f.block(c.x - 2.8 + i * 1.4, c.z - 6.4, 0.5)
			for i in 12: put.call("desk", (i % 4 - 1.5) * 2.3 + r.randf_range(-0.15, 0.15), -2.6 + (i / 4) * 2.5, PI + r.randf_range(-0.14, 0.14), 0.0)
			lamps.append(glow(parts[0], Vector3(0, 1.9, 1.4), "ffd090", 2.6, 8)); at = c + Vector3(0.0, 0, -4.4); f.prop("lantern", c + Vector3(3.6, 0, -5.6))
		"steeple":
			put.call("steeple", w.x * 0.75, w.z * 0.75 - 1.0, 0.5, 2.0, 1.35); lamps.append(glow(parts[0], Vector3(0, 0.9, 0), "a8d8ff", 3.6, 9)); at = c + Vector3(w.x * 0.75, 0, w.z * 0.75 + 2.6)
			for i in 9: f.prop("grave", c + Vector3((i % 3 - 1) * 3.0, 0, 0.5 + (i / 3) * 2.7), r.randf_range(-0.3, 0.3), 0.4, 0.8); parts[0].rotation.z = 0.13
		"nursery":
			for i in 11: var a := i * 2.4; var q := 1.9 + 0.62 * i; var o: Node3D = put.call("cradle", cos(a) * q, sin(a) * q, a, 0.0, 1.15); if i % 2 == 0: lamps.append(glow(o, Vector3(0, 0.8, -0.2), "ffc890", 1.3, 3.6))
			f.litter(c, ["roots", "log", "stump", "lantern"], 8, 10); at = c + Vector3(1.9, 0, 1.3)
		"mill":
			f.prop("mill", c + Vector3(-1.5, 0, -3.5), 0, 3.0); put.call("millwheel", 1.75, -3.5, 0.0, 1.3, 1.1); parts[0].position.y = 1.25; at = c + Vector3(2.6, 0, -0.4)
			f.litter(c + Vector3(0, 0, 3), ["cart", "crate", "barrel", "barrel", "crate"], 4, 8); f.prop("lamp", c + Vector3(1.6, 0, 1.6), 0.6, 0.2)
		"shoes":
			for i in 13: put.call("shoes", (i - 6) * 1.35, w.z - 6.6 + absf(i - 6) * 0.16, r.randf_range(-0.12, 0.12)); if i % 4 == 2: f.prop("lantern", c + Vector3((i - 6) * 1.35 + 0.7, 0, w.z - 7.4), 0, 0.0, 0.7)
			for i in 14: put.call("shoes", (i - 6.5) * 1.3, w.z - 8.3 + absf(i - 6.5) * 0.12, r.randf_range(-0.12, 0.12))
			for i in 13: put.call("shoes", (i - 6) * 1.32, w.z - 10.0, r.randf_range(-0.12, 0.12))
			lamps.append(glow(parts[6], Vector3(0, 1.4, 1.6), "a8c8ff", 2.6, 8)); at = c + Vector3(0, 0, w.z - 11.0)
		"foundry":
			put.call("furnace", 0, -5.5, 0.0, 2.1, 1.15); lamps.append(glow(parts[0], Vector3(0, 1.2, 3.0), "ff7a28", 5.0, 11)); for q in [[-5, 0, 0.5], [4.6, -1.2, -0.7], [2.2, 4.8, 2.4], [-3.4, 5.4, 1.2]]: put.call("bigbell", q[0], q[1], q[2], 1.25, r.randf_range(0.75, 1.0))
			f.litter(c, ["crate", "barrel", "bucket", "rock1", "cart"], 7, 10); at = c + Vector3(-3.4, 0, 1.6)
		"row":
			for i in 8: var o: Node3D = put.call("chimney", -3.8 if i % 2 else 3.8, -7.5 + (i / 2) * 4.8, PI / 2 if i % 2 else -PI / 2, 1.1); var l := glow(o, Vector3(0, 0.8, 0.9), "ff8a3a", 0.0, 6.5); lamps.append(l)
			for i in 4: f.prop("lamp", c + Vector3(-1.9 if i % 2 else 1.9, 0, -6 + i * 4), PI if i % 2 else 0.0, 0.2)
			at = c + Vector3(1.9, 0, -2.7)
		"burners":
			for q in [[0, -1.2, 1.25], [-6, 4, 0.95], [6.2, 3.4, 0.9]]: put.call("kiln", q[0], q[1], r.randf_range(-0.3, 0.3), 1.8 * q[2], q[2]); lamps.append(glow(parts[-1], Vector3(0, 0.6, 2.2), "ff6a20", 2.6, 6))
			for i in 4: var a := -0.9 + i * 0.72 + PI / 2; put.call("ashman", cos(a) * 4.0, -1.2 + sin(a) * 4.0, atan2(-cos(a), -sin(a)), 0.4, 1.1)
			at = c + Vector3(0.3, 0, 4.2); f.litter(c, ["log", "log", "stump", "cart"], 8, 10)
		"king":
			put.call("ribs", 0, 0, 0.35, 0.0, 1.35); for i in 6: f.block(c.x + sin(0.35) * (i * 1.3 - 3.6), c.z + cos(0.35) * (i * 1.3 - 3.6), 0.7)
			for q in [[1.2, 2.6], [-1.3, -1.6]]: lamps.append(glow(parts[0], Vector3(q[0], 0.7, q[1]), "ff7a30", 1.6, 6)); f.litter(c, ["rock2", "rock3", "roots", "rock0"], 8, 10); at = c + Vector3(3.4, 0, 4.4)
		"ring":
			for i in 8: var a := i * TAU / 8; put.call("highseat", cos(a) * 9.4, sin(a) * 9.4, atan2(-cos(a), -sin(a)), 0.9)
			for i in 12: var a := i * TAU / 12; f.prop("pebbles", c + Vector3(cos(a), 0, sin(a)) * 1.9, a, 0.0, 0.9)
			var o: Node3D = put.call("lantern", 0.9, -0.5); lamps.append(_lamp(o)); lamps.append(glow(o, Vector3(-0.9, 3.0, 0.5), "ffd0a0", 1.6, 9)); at = c + Vector3(0, 0, 0.6)
		"hands":
			for i in 26: var a := i * 2.4; var q := 2.0 + 1.5 * sqrt(float(i)); put.call("hand", cos(a) * q, sin(a) * q, r.randf_range(-0.6, 0.6), 0.0, r.randf_range(0.65, 0.95) if i != 7 else 0.45); if i % 5 == 0: f.block(parts[-1].position.x, parts[-1].position.z, 0.35)
			lamps.append(glow(parts[7], Vector3(0, 2.2, 0.8), "ffc080", 2.4, 6)); at = c + Vector3(0, 0, 0.2)
	z.parts = parts; z.lamps = lamps; f.clear.append(Vector3(c.x, c.z, 11.0)); f.clear.append(Vector3(at.x, at.z, 2.0)); f.nodes.append({"k": "place", "id": id, "p": at, "done": false, "node": null, "z": z})
static func _lamp(n: Node3D) -> Node3D: return n # snuffed by hiding what burns in it
var run: Run; var here := ""; var name_ := ""; var show_t := 0.0; var been := {}; var spin := 1.0; var chat := 9.0
const NIGHT := {"pines": ["owl", "creak", "caw", "gust", "farbell", "owl"], "marsh": ["frog", "drip", "frog", "gust", "children", "creak"], "ashen": ["crackle", "caw", "gust", "crackle", "farbell", "creak"]}
func tick(d: float) -> void:
	show_t -= d; if run.mode != "forest" or run.dv.inside(): return
	var now := ""
	for z in run.forest.zones:
		if not z.has("parts") or z.c.distance_squared_to(run.hero.pos) > 900: continue
		if z.kind == "mill" and is_instance_valid(z.parts[0]): z.parts[0].rotation.x += d * 0.55 * spin; if absf(spin) > 0.3 and int(run.time / 2.9) != int((run.time - d) / 2.9): Sfx.play("wheel", -9)
		if z.kind == "nursery": for i in z.parts.size(): z.parts[i].rotation.z = 0.07 * sin(run.time * 1.3 + i) * (3.0 if z.has("hush") else 1.0)
		if z.kind == "ferry" and is_instance_valid(z.parts[1]) and not z.has("hush"): z.parts[1].position.y = 0.05 * sin(run.time * 1.2); z.parts[1].rotation.z = 0.03 * sin(run.time * 0.9)
		if z.kind == "yard": for i in z.parts.size(): z.parts[i].rotation.x = (0.05 * sin(run.time * 1.6 + i)) if not z.has("hush") else 0.0
		if z.c.distance_to(run.hero.pos) < 13.5: now = z.kind
	if now != here:
		here = now
		if now != "" and not been.has(now) and not run.phase in [Run.P.BOSS, Run.P.DEAD]: been[now] = 1; name_ = Db.t.places[now].name; show_t = 4.2; Sfx.play("farbell", -14)
	if not run.phase in [Run.P.LOOT, Run.P.DONE]: return
	chat -= d; if chat <= 0: chat = randf_range(6, 15); Sfx.play((NIGHT.get(run.bid, NIGHT.pines) as Array).pick_random(), randf_range(-17, -9), 0.2)
func take(n: Dictionary) -> void:
	var z: Dictionary = n.z; var e: Dictionary = Db.t.places[n.id]; var k := "p_" + str(n.id); n.done = true; run.act_node = {}; run.act_new = false; z.hush = true; _stir(n.id, z); run.say(e.stir)
	if n.id == "ribbons": run.say("There is already one that says %s" % Game.cls().name)
	for q in e.spoils: var c := int(e.spoils[q] * (1.0 + 0.05 * run.lvl)); run.got(q, c); run.hud.toast("+%d %s" % [c, Db.t.resources[q].name], Color(Db.t.resources[q].col))
	if not Game.s.codex.has(k): Game.s.codex[k] = int(Game.s.town.day); run.loot.lore.append(k); run.xp(30.0 + 14.0 * run.lvl); run.later(1.5, func(): run.hud.toast("Codex: " + e.title, Color("9fc8ff")))
func _snuff(z: Dictionary, gap := 0.28, to := 0.0) -> void: ## the lights, one at a time
	for i in z.lamps.size():
		var l: Node3D = z.lamps[i]
		run.later(gap * (i + 1), func():
			if not is_instance_valid(l): return
			if l is OmniLight3D: l.create_tween().tween_property(l, "light_energy", to, 0.5)
			else: for q in l.find_children("*", "OmniLight3D", true, false): q.visible = false
			Sfx.play("ui", -8))
func _sway(n: Node3D, prop: String, to, t: float, wait := 0.0) -> void: var tw := n.create_tween(); tw.tween_interval(maxf(wait, 0.01)); tw.tween_property(n, prop, to, t).set_trans(Tween.TRANS_SINE)
func _stir(id: String, z: Dictionary) -> void:
	var h := run.hero.pos; var P: Array = z.parts; Game.buzz(90, 0.6)
	match id:
		"pews": Sfx.play("organ", 0, 0.0); _snuff(z, 0.72)
		"supper": Sfx.play("scrape", 0); for l in z.lamps: _sway(l, "light_energy", 5.0, 0.6); _sway(l, "light_energy", 0.5, 1.5, 1.6)
		"fold":
			Sfx.play("gust", -4); for i in range(10, P.size()): var s: Node3D = P[i]; var to := atan2(h.x - s.position.x, h.z - s.position.z); _sway(s, "rotation:y", s.rotation.y + angle_difference(s.rotation.y, to), 0.45, 0.5 + 0.03 * (i - 10))
		"ribbons": Sfx.play("gust", 0); run.fx.ring(z.c, 6, Color(0.75, 0.8, 1.0), 1.0); _sway(P[0], "rotation:y", P[0].rotation.y + 0.35, 2.2)
		"beds": Sfx.play("creak", 0); run.later(0.9, func(): Sfx.play("creak", -5)); run.fx.ring(P[8].position, 1.6, Color(0.7, 0.8, 1.0), 1.4)
		"cross": Sfx.play("creak", 0); for i in P.size(): var to := atan2(-(h.z - P[i].position.z), h.x - P[i].position.x); _sway(P[i], "rotation:y", P[i].rotation.y + angle_difference(P[i].rotation.y, to), 1.1, 0.15 * i)
		"cut": # the whole hill, at once
			Sfx.play("scrape", 3, 0.0); run.fx.add_shake(0.5); var hl := run.forest.hill; hl.create_tween().tween_method(hl.rumble, 1.0, 0.0, 2.4); run.later(1.0, func(): run.fx.burst(z.c + Vector3(0, 1.4, -2.6), Color(0.5, 0.47, 0.42), 40, 6); Sfx.play("thud0", 3); P[0].transform.basis = Basis(Vector3.UP, 0.5) * Basis.from_scale(Vector3(1.15, 2.5, 1.0)) * Basis(Vector3.BACK, PI / 2) * Basis(Vector3.RIGHT, -PI / 2))
		"ferry": Sfx.play("creak", -2); run.later(1.0, func(): Sfx.play("drip", 0)); _sway(P[1], "position", P[1].position + Vector3(3, 0, 17), 8.0, 0.4)
		"yard": Sfx.play("whoosh", 0); for i in P.size(): _sway(P[i], "scale:x", 1.06, 0.12, 0.05 * i)
		"school": Sfx.play("children", 2, 0.0); _snuff(z, 3.0, 0.4)
		"steeple": run.later(0.4, func(): Sfx.play("farbell", 4, 0.0); run.fx.add_shake(0.35)); run.later(1.6, func(): Sfx.play("children", -5, 0.0)); for i in 3: run.later(0.5 + 0.6 * i, func(): run.fx.ring(P[0].position, 5 + 2 * i, Color(0.55, 0.75, 0.9), 1.4))
		"nursery": Sfx.play("creak", -4); _snuff(z, 0.5, 0.15)
		"mill": Sfx.play("wheel", 2); spin = 0.0; run.later(2.2, func(): Sfx.play("creak", 0); spin = -1.6)
		"shoes": Sfx.play("scrape", -5); for i in P.size(): var to := atan2(h.x - P[i].position.x, h.z - P[i].position.z); _sway(P[i], "rotation:y", P[i].rotation.y + angle_difference(P[i].rotation.y, to), 0.25, 0.4 + 0.035 * i)
		"foundry": Sfx.play("farbell", 5, 0.0); run.fx.add_shake(0.3); _sway(z.lamps[0], "light_energy", 10.0, 0.7); _sway(z.lamps[0], "light_energy", 5.0, 2.0, 1.2); for i in range(1, P.size()): run.later(0.35 * i, func(): run.fx.ring(P[i].position, 3, Color(1, 0.75, 0.4), 0.9))
		"row":
			for i in P.size(): var o: Node3D = P[i]; var l: OmniLight3D = z.lamps[i]; run.later(0.45 * (i + 1), func(): if is_instance_valid(o): o.add_child(Models.flame(Vector3(0, 0.1, 0.75), 1.5)); l.create_tween().tween_property(l, "light_energy", 2.8, 0.4); Sfx.play("fire", -10))
		"burners":
			Sfx.play("crackle", 0); for i in range(3, P.size()): var o: Node3D = P[i]; run.later(0.8 + 0.5 * (i - 3), func(): if is_instance_valid(o): run.fx.burst(o.position + Vector3.UP * 0.7, Color(0.62, 0.58, 0.55), 18, 3); o.create_tween().tween_property(o, "scale", Vector3(1.5, 0.05, 1.5), 0.5); Sfx.play("gore", -14))
		"king": Sfx.play("roar", -9, 0.02); run.fx.add_shake(0.25); for l in z.lamps: _sway(l, "light_energy", 5.0, 0.8); _sway(P[0], "scale", P[0].scale * 1.05, 1.4); _sway(P[0], "scale", P[0].scale, 1.8, 1.5)
		"ring": Sfx.play("horn", -8); run.later(1.2, func(): for i in 6: var a := i * TAU / 6; run.fx.beam(z.c + Vector3(cos(a), 0, sin(a)) * 2.6, 0.08, 3, Color(1, 0.85, 0.6), 0.5)); run.later(1.2, func(): Sfx.play("arrow", 2); Sfx.play("thud0", -4))
		"hands": Sfx.play("scrape", -2); for i in P.size(): if i != 7: _sway(P[i], "position:y", -3.0, 1.3, 0.05 * i)
