class_name Hub extends Node3D
## Walkable town. Buildings, lights and people appear as Ashwick grows.
signal open(what: String)
const SLOTS := {"well": [0, 0], "farm": [-20, 11], "kitchen": [-10, -6], "bunkhouse": [-19, -4], "infirmary": [10, -6], "smithy": [11, 5], "workshop": [20, 9], "storehouse": [20, -4], "walls": [0, 24], "watchtower": [-9, 21], "chapel": [0, -17], "tavern": [-11, 5], "graveyard": [15, -18], "stage": [10, 14], "archive": [-14, -18], "house": [26, -13], "kennel": [-28, 3]}
var hero: Actor; var pos := Vector3(0, 0, 4.5); var mv := Vector2.ZERO; var cam: Camera3D; var folk: Array = []; var near := ""; var blds := {}; var t := 0.0; var yaw := 0.0; var beside := {}; var says := 6.0; var brawl: Array = []; var forest: Forest; var cp := Vector3.ZERO; var marks: Array = []; var duty := {}; var night := false; var pack: Array = []; var nw: Night = null; var chair := {}; var chairs: Array = []
func _ready() -> void:
	forest = Forest.new(); add_child(forest); var b: Dictionary = Db.t.biomes.pines.duplicate(); night = int(Game.s.town.day) % 2 == 0; b.fogd = 0.011; b.sun_e = 1.0 if night else 1.5; b.sun = "8fb0f0" if night else "ffc890"; b.amb = "6a78a8" if night else "a08a80"; b.fog = "2c3850" if night else "6a5450"; b.path = "57493a"; b.ember = 0; b.c0 = "20241e"; b.c1 = "39402f"; b.ground = "town"
	forest.b = b; forest.rng.seed = 77; forest.mask = Image.create(260, 260, false, Image.FORMAT_RGB8); forest._blob(Vector3.ZERO, 11, 0); for k in SLOTS: forest._path(Vector3.ZERO, Vector3(SLOTS[k][0], 0, SLOTS[k][1]))
	forest._path(Vector3.ZERO, Vector3(0, 0, 70)); forest._blob(Vector3.ZERO, 40, 2); forest._ground(); forest._atmos(); rebuild(); forest._scatter()
	hero = Actor.new(); add_child(hero); hero.setup(Game.cls().model, 1.1); hero.weapon(Game.hero().equip.weapon.base); Boons.dress(hero); cam = Camera3D.new(); cam.fov = 46; cam.far = 140; add_child(cam); forest.motes(cam); _dress(); cam.make_current(); cp = pos; people(); Sfx.music("m_night" if night else "m_town")
func rebuild() -> void:
	for k in blds: blds[k].queue_free()
	blds.clear(); forest.grid.clear()
	for k: String in Db.t.buildings:
		var s: Array = SLOTS.get(k, []); if s.is_empty(): s = [26 + blds.size() * 2, 16]
		var p := Vector3(s[0], 0, s[1]); var l := TownSim.lvl(k); var root := Node3D.new(); add_child(root); root.position = p; blds[k] = root; var face := atan2(-p.x, -p.z) if p.length() > 3 else 0.0
		if l == 0: # vacant plot
			if Db.t.buildings[k].town > Game.s.town.level: continue
			for i in 4: var f := Models.inst("fence"); root.add_child(f); f.rotation.y = i * PI / 2; f.position = Vector3(sin(i * PI / 2), 0, cos(i * PI / 2)) * 1.5; f.scale = Vector3(1, 0.5, 1)
			continue
		if k == "walls":
			for i in range(-7, 8): if i != 0: var w := Models.inst(Models.tier("b_walls", l)); root.add_child(w); w.position = Vector3(i * 4.6, 0, 0); w.scale.y = 0.9 + 0.1 * l; forest.block(p.x + i * 4.6, p.z, 1.6)
			var g := Models.inst("gate"); root.add_child(g); continue
		var m := Models.inst(Models.tier(Db.t.buildings[k].model, l)); root.add_child(m); m.rotation.y = face if k != "farm" else 0.0; m.scale = Vector3.ONE * 1.06; smoke(m, k); if k in ["farm", "graveyard"]: pass
		else: forest.block(p.x, p.z, {"well": 1.4, "stage": 2.6, "watchtower": 1.7}.get(k, 3.1))
		for i in l: var lp := Models.inst("lamp"); root.add_child(lp); if i % 2 == 1: Flicker.off(lp)
		for i in l: var lp: Node3D = root.get_child(root.get_child_count() - l + i); lp.position = (Vector3(sin(face), 0, cos(face)) * 4.6 + Vector3(cos(face), 0, -sin(face)) * (i * 3.4 - (l - 1) * 1.7)) if k != "well" else Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 3.2
	var hp := Vector3(SLOTS.house[0], 0, SLOTS.house[1]); var hr := Node3D.new(); add_child(hr); hr.position = hp; blds.house = hr; var hm := Models.inst(Models.tier("b_house", mini(House.lv(), 3)) if House.lv() > 0 else "b_ruin"); hr.add_child(hm); hm.rotation.y = atan2(-hp.x, -hp.z); hm.scale = Vector3.ONE * 1.06; forest.block(hp.x, hp.z, 3.0)
	if House.lv() > 0: smoke(hm, "kitchen"); var wl := OmniLight3D.new(); wl.light_color = Color("ffb060"); wl.omni_range = 9; wl.light_energy = 1.2 + 0.4 * House.lv(); wl.position = Vector3(-hp.x, 0, -hp.z).normalized() * 4 + Vector3.UP * 1.6; hr.add_child(wl)
	var br := Node3D.new(); add_child(br); br.position = Vector3(-4.6, 0, 4.0); br.add_child(Models.inst("board")); br.rotation.y = 0.35; forest.block(-4.6, 4.0, 0.9); blds.board = br
	for r in Lessons.SPOT: # each teacher keeps a corner of the square
		var sp: Array = Lessons.SPOT[r]; var o := Models.inst({"arms": "dummy", "body": "log", "calling": "f_altar"}[r]); br.add_child(o); o.top_level = true; o.global_position = Vector3(sp[0], 0, sp[1]) + ({"arms": Vector3(1.7, 0, -0.4), "body": Vector3(-1.6, 0, -0.6), "calling": Vector3(1.6, 0, -1.0)}[r] as Vector3); forest.block(o.global_position.x, o.global_position.z, 0.6)
	for k: String in Game.s.town.defs: # the field beyond the gate
		var d: Dictionary = Game.s.town.defs[k]; var sp := Siege.spot(k); var o := Models.inst(Db.t.defenses[d.k].model); blds.walls.add_child(o); o.position = Vector3(sp.x, 0, 3.4 + int(k.split(",")[1]) * 2.9); if d.hp < 0.35: o.rotation.z = 0.25
	_mood(); mark(); _life()
	if TownSim.lvl("walls") == 0: var g := Models.inst("gate"); blds.walls.add_child(g)
func _dress() -> void: ## small things that make it lived in; they stay whatever is built
	var r := RandomNumberGenerator.new(); r.seed = 41
	for q in [["barrel", 4.2, -2.6], ["barrel", 5.0, -2.1], ["crate", 4.7, -3.3], ["bucket", 1.9, 1.6], ["crate", -5.2, 8.6], ["barrel", -5.9, 7.9], ["log", -14.5, 17.5], ["stump", -13, 16], ["stump", 26, 3], ["log", 27, 0], ["rock2", -27, 3], ["rock3", 28, -13], ["roots", -27, -13], ["statue", 0, -8.5], ["cart", 6.5, 9.5], ["wood", 14.5, 9.8], ["wood", 24.5, 9], ["crate", 16, -1], ["barrel", 16.2, -7.5], ["rock0", 25, 17], ["rock1", -25, 18], ["bucket", -15.4, 8], ["fence", -25.6, 8], ["fence", -25.6, 11.2], ["fence", -25.6, 14.4]]:
		var n: String = q[0]; var o := Models.inst(n); add_child(o); o.position = Vector3(q[1], 0, q[2]); o.rotation.y = PI / 2 if n == "fence" else (0.0 if n == "statue" else r.randf() * TAU)
	for i in 46: # ring of firs beyond the wall, and tufts where nobody walks
		var a := r.randf() * TAU; var p := Vector3(cos(a), 0, sin(a)) * r.randf_range(27, 36); if absf(p.x) < 7 and p.z > 0 or p.z > 20: continue
		if i % 2 == 0: var o := Models.inst(["pine0", "pine1", "pine2"][i % 3]); add_child(o); o.position = p; o.rotation.y = a * 3; o.scale = Vector3.ONE * r.randf_range(0.7, 1.05)
	for i in 90:
		var a := r.randf() * TAU; var p := Vector3(cos(a), 0, sin(a)) * r.randf_range(9, 30); if forest.at(p.x, p.z).r > 0.25 or forest.push(p.x, p.z, 0.4).distance_to(Vector2(p.x, p.z)) > 0.01: continue
		var o := Models.inst("fern" if i % 5 == 0 else ("bush" if i % 9 == 0 else ("flowers" if i % 13 == 0 else ("flags" if i % 7 == 0 else "grass")))); add_child(o); o.position = p; o.rotation.y = a * 7; o.scale = Vector3.ONE * r.randf_range(0.6, 1.0)
const CHIMNEY := {"kitchen": [2.1, 2.2, 2.2], "bunkhouse": [2.3, 3.6, 2.5], "infirmary": [2.1, 2.6, 2.4], "smithy": [2.1, 2.0, 2.3], "workshop": [2.3, 2.2, 2.2], "tavern": [2.6, 2.8, 2.4]}
static var _smoke: ParticleProcessMaterial; static var _puff: QuadMesh ## unlit, so painted as dark as the night it is in
func smoke(on: Node3D, k: String) -> void:
	if not CHIMNEY.has(k) or Game.setting("gfx", 1) < 1: return
	if _smoke == null:
		_smoke = ParticleProcessMaterial.new(); _smoke.direction = Vector3.UP; _smoke.spread = 8; _smoke.gravity = Vector3(0.35, 0.25, 0.1); _smoke.initial_velocity_min = 0.7; _smoke.initial_velocity_max = 1.1; _smoke.angle_max = 360; var cu := Curve.new(); cu.add_point(Vector2(0, 0.25)); cu.add_point(Vector2(1, 1)); var ct := CurveTexture.new(); ct.curve = cu; _smoke.scale_curve = ct
		var gr := Gradient.new(); gr.offsets = [0.0, 0.15, 1.0]; gr.colors = [Color(0.20, 0.21, 0.26, 0), Color(0.20, 0.21, 0.27, 0.17), Color(0.26, 0.29, 0.38, 0)]; var gt := GradientTexture1D.new(); gt.gradient = gr; _smoke.color_ramp = gt
		_puff = QuadMesh.new(); _puff.size = Vector2(1.7, 1.7); var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.vertex_color_use_as_albedo = true
		var rt := GradientTexture2D.new(); rt.width = 64; rt.height = 64; rt.fill = GradientTexture2D.FILL_RADIAL; rt.fill_from = Vector2(0.5, 0.5); rt.fill_to = Vector2(0.5, 0.0); var g2 := Gradient.new(); g2.offsets = [0.0, 0.45, 1.0]; g2.colors = [Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)]; rt.gradient = g2; mt.albedo_texture = rt; _puff.material = mt
	var g := GPUParticles3D.new(); g.amount = 14; g.lifetime = 5; g.preprocess = 5; g.process_material = _smoke; g.draw_pass_1 = _puff; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var c: Array = CHIMNEY[k]; on.add_child(g); g.position = Vector3(c[0] * 0.55, c[1] + 2.95, -c[2] * 0.5)
var hens: Array = []; var birds: Array = []; const HENS := ["Hat", "Mrs Pike", "Sunday", "The Other One", "Governor", "Soup"]
func _life() -> void: ## what goes on whether or not you are looking: hens, washing, a stall, and what you have brought home and nailed up
	for q in [["laundry", -14.6, 0.4, 0.5, "bunkhouse"], ["laundry", -23.5, -7.5, 1.4, "bunkhouse"], ["stall", 9.4, -0.4, -1.45, "kitchen"], ["scarecrow", -21.5, 9.0, 0.7, "farm"], ["pew", -3.4, -12.2, 2.2, "chapel"], ["pew", 3.6, -12.4, -2.2, "chapel"], ["fold", -26.4, -0.2, 0.2, "kennel"], ["highseat", 13.5, 21.0, 3.1, "watchtower"]]:
		if TownSim.lvl(q[4]) == 0: continue
		var o := Models.inst(q[0]); blds.walls.add_child(o); o.top_level = true; o.position = Vector3(q[1], 0, q[2]); o.rotation.y = q[3]; if q[0] != "laundry": forest.block(q[1], q[2], 0.8)
	var sl: Dictionary = Game.s.stats.get("slain", {}); var gx := {"pale": ["crook", -2.32, 3.0], "mire": ["wreath", 2.32, 3.3], "stag": ["stagskull", 0.0, 5.25]}
	for k in gx: if sl.get(k, 0) > 0: var o := Models.inst(gx[k][0]); blds.walls.add_child(o); o.position = Vector3(gx[k][1], gx[k][2], -0.66); o.rotation.y = PI; o.scale = Vector3.ONE * 1.25
	var sg := Models.inst("sign"); blds.walls.add_child(sg); sg.position = Vector3(4.6, 0, 4.2); sg.rotation.y = 0.4
func _fowl(d: float) -> void:
	if hens.is_empty() and TownSim.lvl("kitchen") > 0 or hens.is_empty() and TownSim.lvl("farm") > 0:
		for i in 6: var o := Models.inst("hen"); add_child(o); o.scale = Vector3.ONE * (1.15 if i != 4 else 1.4); o.position = Vector3(-14.5 + randf_range(-3, 3), 0, 9 + randf_range(-3, 3)); hens.append({"n": o, "to": o.position, "w": randf() * 4, "fast": 0.0})
	for k in hens:
		var o: Node3D = k.n; var away := o.position - pos; away.y = 0
		if away.length() < 1.9 and k.fast <= 0 and mv.length() > 0.1: k.fast = 1.3; k.to = o.position + away.normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8)) * 5.0; Sfx.play("cluck", -9, 0.2, 260)
		var to: Vector3 = k.to - o.position; to.y = 0; k.fast -= d; k.w -= d
		if to.length() > 0.25: var v := to.normalized() * (5.2 if k.fast > 0 else 0.75) * d; var q := forest.push(o.position.x + v.x, o.position.z + v.z, 0.25); o.position = Vector3(q.x, absf(sin(t * (22 if k.fast > 0 else 9))) * (0.13 if k.fast > 0 else 0.03), q.y); o.rotation.y = lerp_angle(o.rotation.y, atan2(to.x, to.z), minf(1, d * 9)); o.rotation.x = 0.0
		else: o.rotation.x = maxf(0.0, sin(t * 5.0 + float(o.get_instance_id() % 7))) * 0.5
		if k.w <= 0: k.w = randf_range(2, 7); k.to = Vector3(-13.5 + randf_range(-6, 5), 0, 8 + randf_range(-5, 6))
func _mood() -> void: ## what the town looks like when it is losing its mind
	if blds.has("mood"): blds.mood.queue_free()
	var root := Node3D.new(); add_child(root); blds.mood = root; var T: Dictionary = Game.s.town; var S: float = T.sanity; seed(int(T.day))
	var put := func(n: String, p: Vector3, r := Vector3.ZERO, s := Vector3.ONE) -> Node3D: var o := Models.inst(n); root.add_child(o); o.position = p; o.rotation = r; o.scale = s; return o
	for i in mini(int(T.bodies), 8): # the unburied, wrapped, in the square
		put.call("shroud", Vector3(3.6 + i % 4 * 0.75, 0, 7.6 + i / 4 * 2.1), Vector3(0, 0.12 * (i % 3 - 1), 0))
	if S < 50: # boarded doors and things left in the street
		for k: String in SLOTS: if TownSim.lvl(k) > 0 and not k in ["well", "farm", "walls", "watchtower", "graveyard", "stage"] and (S < 30 or randf() < 0.6): var p := Vector3(SLOTS[k][0], 0, SLOTS[k][1]); var f := atan2(-p.x, -p.z); var d := Vector3(sin(f), 0, cos(f)); for j in 3: put.call("fence", p + d * 3.0 + Vector3(0, 0.35 + 0.55 * j, 0), Vector3(0, f, 0.22 * (1 if j % 2 else -1)), Vector3(0.6, 0.35, 1))
		for i in 5: put.call(["cart", "wood", "cloth", "bone", "stone"][i], Vector3(randf_range(-9, 9), 0, randf_range(5, 13)), Vector3(0, randf() * TAU, 0.25 if i == 0 else 0.0))
	if S < 30: for q in [Vector3(-6.5, 0, 1.5), Vector3(7.5, 0, 12)]: put.call("bonfire", q); var l := OmniLight3D.new(); l.light_color = Color(1, 0.35, 0.12); l.light_energy = 4; l.omni_range = 11; l.position = q + Vector3.UP; root.add_child(l)
	if T.cult.on: # candles in the well-house, more of them each day
		for i in 3 + int(T.cult.power / 8): var a := i * 2.4; put.call("lamp", Vector3(cos(a), 0, sin(a)) * (2.2 + 0.05 * i), Vector3(0, a, 0), Vector3.ONE * 0.16)
		var l := OmniLight3D.new(); l.light_color = Color("b06aff"); l.light_energy = 1.0 + T.cult.power * 0.03; l.omni_range = 7; l.position.y = 1; root.add_child(l)
	randomize()
func speak(f: Dictionary, s: String, dur := 3.6) -> void:
	if f.get("say") and is_instance_valid(f.say): f.say.queue_free()
	var l := Label3D.new(); l.text = s; l.font = Kit.body; l.font_size = 44; l.pixel_size = 0.0145; l.outline_size = 14; l.outline_modulate = Color(0.02, 0.02, 0.04, 0.9); l.modulate = Color("f0e6cc"); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.width = 480; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.position.y = 2.7 if Leaders.seat_of(f.v) == "" else 3.3; l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; f.a.add_child(l); f.say = l
	f.w = maxf(f.w, dur); f.goal = f.a.position; var tw := l.create_tween(); tw.tween_interval(dur); tw.tween_property(l, "modulate:a", 0.0, 0.3); tw.tween_callback(l.queue_free)
func at(k: String) -> Vector3: ## somewhere to stand near a building, or a named spot
	if k == "gate": return Vector3(randf_range(-3, 3), 0, 20)
	if k == "walls": return Vector3(randf_range(-20, 20), 0, 21)
	if not SLOTS.has(k) or TownSim.lvl(k) == 0: return Vector3(randf_range(-7, 7), 0, randf_range(2, 9))
	var p := Vector3(SLOTS[k][0], 0, SLOTS[k][1]); return (p + Vector3(randf_range(-3, 3), 0, randf_range(-2.4, 2.4))) if k in ["farm", "graveyard"] else (p * 0.74 + Vector3(randf_range(-1.8, 1.8), 0, randf_range(-1.8, 1.8)) if k != "well" else Vector3([-2.3, 2.3].pick_random(), 0, randf_range(-1, 1.6)))
const ROUTE := {"farmer": ["farm", "farm", "storehouse"], "water": ["well", "kitchen", "well", "farm"], "cook": ["kitchen", "storehouse", "kitchen"], "hunter": ["gate", "kitchen"], "healer": ["infirmary"], "smith": ["smithy", "storehouse", "smithy"], "crafter": ["workshop", "walls", "storehouse"], "guard": ["walls", "watchtower", "gate", "walls"], "preacher": ["chapel", "graveyard"], "brewer": ["tavern", "well"], "gravedigger": ["graveyard"], "musician": ["stage", "tavern"], "scholar": ["archive", "chapel"], "scout": ["gate", "watchtower"]}
func next_spot(f: Dictionary) -> Array: ## [where, what they do there]: work, a meal, company, bed
	var v: Dictionary = f.v; f.leg = int(f.get("leg", randi() % 4)) + 1; var on: bool = v.job != "idle" and v.shift == ("night" if night else "day")
	if v.post != "" and TownSim.nights() >= 0 and f.leg % 2 == 0: return [at("walls"), "work"] # the drums are close: they look over their post
	if v.sick: return [at("infirmary"), "idle"]
	var st := Leaders.seat_of(v); if st != "" and f.leg % 3 == 0: return [at(Leaders.def(st).at), "work"]
	if not on: return [[at("bunkhouse"), "idle"], [at("tavern"), "idle"], [at("square"), "idle"], [at("chapel"), "idle"]][f.leg % (2 if v.shift == "rest" or v.tired > 65 else 4)]
	if f.leg % 5 == 4: return [at("kitchen" if TownSim.lvl("kitchen") > 0 else "square"), "idle"]
	var R: Array = ROUTE.get(v.job, ["square"]); return [at(R[f.leg % R.size()]), "work"]
func mark() -> void: ## a floating sign over every duty still open
	for m in marks: m.n.queue_free()
	marks.clear(); duty = {}; var used := {}
	for c in TownWork.open():
		var d: Dictionary = TownWork.def(c); var p := Vector3(3.4, 0, 6.5); if SLOTS.has(d.where): p = Vector3(SLOTS[d.where][0], 0, SLOTS[d.where][1]) * (0.68 if not d.where in ["walls", "well"] else 0.86); if d.where == "well": p = Vector3(-3.4, 0, 1.6)
		if d.where == "gate": p = Vector3(-4, 0, 18.5)
		var pk := Vector2i(p.x, p.z); if used.has(pk): p += Vector3(3.2, 0, 1.6)
		used[pk] = 1; var n := Node3D.new(); add_child(n); n.position = p
		for q in [["glow", 0.022, 0], ["medal", 0.0068, 1], [d.pic, 0.0072, 2]]:
			var sp := Sprite3D.new(); sp.texture = Kit.tex(q[0]); sp.pixel_size = q[1]; sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED; sp.no_depth_test = true; sp.render_priority = 10 + q[2]; sp.position.y = 3.1; n.add_child(sp); if q[0] == "glow": sp.modulate = Color(1, 0.72, 0.35, 0.7)
		marks.append({"n": n, "c": c, "p": p})
func people() -> void:
	for f in folk: f.a.queue_free()
	for s in signs: s.queue_free()
	signs.clear(); folk.clear(); row.clear(); beside = {}; brawl.clear(); var TT := {}; for r in Lessons.ROLES: var q := Lessons.teacher(r); if not q.is_empty() and not TT.has(q.id): TT[q.id] = r
	var P := TownSim.ppl().duplicate(); P.sort_custom(func(a, b): return int(TT.has(a.id) or Leaders.seat_of(a) != "") > int(TT.has(b.id) or Leaders.seat_of(b) != "")); for i in mini(P.size(), 28):
		var v: Dictionary = P[i]; var a := Actor.new(); add_child(a); a.setup("villager%d" % (int(v.look) % 4), 0.98 if v.get("soul", "") != "osie" else 0.7); a.param("tint", Color.from_hsv(v.tint, 0.12, 1.0))
		var f := {"a": a, "home": Vector3.ZERO, "goal": Vector3.ZERO, "w": randf_range(3, 14), "v": v, "do": "idle"}; var n := next_spot(f); f.home = n[0]; f.goal = n[0]; f.do = n[1]; a.position = n[0]; folk.append(f)
		for m in marks: if m.c.get("a") == v.id and "{a}" in TownWork.def(m.c).text: f.home = m.p + Vector3(0.9, 0, -0.6); f.goal = f.home; a.position = f.home; f.do = "idle"; f.w = 1e9
		if TT.has(v.id): _teach(f, TT[v.id])
		elif Leaders.seat_of(v) != "": _badge(f, Leaders.def(Leaders.seat_of(v)).icon)
		var pq := Promises.of(v); if not pq.is_empty(): _asks(f, pq)
	_row_sign(); _chairs()
	for a in pack: a.queue_free()
	pack.clear(); for q in Game.s.town.beasts.slice(0, 6): var a := Actor.new(); add_child(a); a.setup(Db.t.beasts[q.kind].model); Company.dress(a, Db.t.beasts[q.kind], 0.95); a.position = (Vector3(-25.2, 0, 4.5) if int(q.id) != int(Game.s.town.beast) else Vector3(-1.6, 0, 6.2)) + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-2, 2)); a.rotation.y = randf() * TAU; a.set_meta("me", int(q.id) == int(Game.s.town.beast)); pack.append(a)
	if Game.s.town.sanity < 30 and folk.size() > 5: brawl = [folk[3], folk[5]]
var signs: Array = []; var row: Array = []; var arguing := false; var turn := 0; var heat := 1.0
func _badge(f: Dictionary, k: String) -> void: ## whoever runs something wears its mark
	for s in [["medal", 0.005, 1], [k, 0.0048, 2]]: var sp := Sprite3D.new(); sp.texture = Kit.tex(s[0]) if s[2] < 2 else Kit.glyph(s[0]); sp.pixel_size = s[1]; sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED; sp.no_depth_test = true; sp.render_priority = 9 + s[2]; sp.position.y = 2.6; f.a.add_child(sp); if s[2] == 2: sp.modulate = Color("e8c46a")
func _row_sign() -> void: ## two of them in the square, not keeping their voices down
	var q := Leaders.quarrel(); if q.is_empty(): return
	for f in folk: if int(f.v.id) in [int(q.a), int(q.b)]: row.append(f)
	if row.size() < 2: row.clear(); return
	if int(row[0].v.id) != int(q.a): row.reverse()
	for i in 2: var f: Dictionary = row[i]; f.home = ROW + Vector3(-0.95 + 1.9 * i, 0, 0); f.goal = f.home; f.a.position = f.home; f.do = "idle"; f.w = 1e9; f.a.rotation.y = PI / 2 if i == 0 else -PI / 2
	var n := Node3D.new(); add_child(n); n.position = ROW; signs.append(n); shout = n
	for s in [["glow", 0.022, 0], ["medal", 0.0066, 1], ["quarrel", 0.0066, 2]]: var sp := Sprite3D.new(); sp.texture = Kit.tex(s[0]) if s[2] < 2 else Kit.glyph(s[0]); sp.pixel_size = s[1]; sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED; sp.no_depth_test = true; sp.render_priority = 10 + s[2]; sp.position.y = 4.6; n.add_child(sp); sp.modulate = Color(1, 0.4, 0.25, 0.7) if s[2] == 0 else (Color("ffb08a") if s[2] == 2 else Color.WHITE)
func _chairs() -> void: ## the ones who are gone left a place each. Nobody has the heart to move them
	for c in chairs: c.n.queue_free()
	chairs.clear(); var i := 0
	for g in Game.s.town.graves:
		var w: String = Db.t.souls.get(g.id, {}).get("at", "square"); var p := Vector3(-3.2, 0, 17.2) if w == "gate" else (Vector3(SLOTS[w][0], 0, SLOTS[w][1]) * 0.7 if SLOTS.has(w) and w != "well" else Vector3(-7, 0, 9)); p += Vector3(2.0 + 1.5 * (i % 2), 0, 1.4); i += 1; var c := forest.push(p.x, p.z, 0.8); p = Vector3(c.x, 0, c.y); var n := Node3D.new(); add_child(n); n.position = p; n.add_child(Models.inst("stump")); var l := Models.inst("lantern"); n.add_child(l); l.position = Vector3(0.55, 0, 0.35); l.scale = Vector3.ONE * 0.6
		var o := OmniLight3D.new(); o.light_color = Color("ffc070"); o.light_energy = 0.9; o.omni_range = 3.2; o.position = Vector3(0.4, 0.9, 0.4); n.add_child(o); chairs.append({"n": n, "g": g, "p": p})
func welcome() -> void: ## whoever loves you best has been watching the road
	var L: Array = folk.filter(func(f): return f.v.has("soul") and not f.has("teach") and Leaders.seat_of(f.v) == "" or f.v.get("close", 0) >= 50); L.sort_custom(func(a, b): return a.v.get("close", 0) > b.v.get("close", 0))
	for i in mini(2, L.size()): var f: Dictionary = L[i]; f.a.position = pos + Vector3(-2.6 + 5.2 * i, 0, 2.6); f.goal = pos + Vector3(-1.5 + 3.0 * i, 0, 1.0); f.do = "idle"; f.w = 9.0; get_tree().create_timer(1.0 + 1.9 * i).timeout.connect(func(): if is_instance_valid(f.a) and nw == null: speak(f, Souls.hi(f.v) if f.v.has("soul") else ["You came back.", "There you are.", "I'd started to count."].pick_random(), 3.6))
const ROW := Vector3(-0.8, 0, 12.4); var shout: Node3D
func _teach(f: Dictionary, role: String) -> void: ## a teacher stays put, with a sign over them that lights when there is something to learn
	var p := Vector3(Lessons.SPOT[role][0], 0, Lessons.SPOT[role][1]); f.teach = role; f.home = p; f.goal = p; f.a.position = p; f.do = "idle"; f.w = 1e9; f.a.rotation.y = atan2(-p.x, 6 - p.z); var on := Lessons.ready(role); var n := Node3D.new(); add_child(n); n.position = p; signs.append(n)
	for q in [["glow", 0.022, 0], ["medal", 0.0062, 1], [role, 0.0062, 2]]:
		if q[0] == "glow" and not on: continue
		var sp := Sprite3D.new(); sp.texture = Kit.tex(q[0]) if q[2] < 2 else Kit.glyph(role); sp.pixel_size = q[1]; sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED; sp.no_depth_test = true; sp.render_priority = 10 + q[2]; sp.position.y = 3.0; n.add_child(sp); if q[0] == "glow": sp.modulate = Color(0.5, 1, 0.5, 0.7)
		if q[2] == 2: sp.modulate = Color("9ff08a") if on else Color("d8b060")
func _asks(f: Dictionary, q: Dictionary) -> void: ## a sign that follows whoever is waiting on you: bright if they have yet to be heard
	for s in [["medal", 0.0056, 1], ["quest", 0.0052, 2]]: var sp := Sprite3D.new(); sp.texture = Kit.tex(s[0]) if s[2] < 2 else Kit.glyph(s[0]); sp.pixel_size = s[1]; sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED; sp.no_depth_test = true; sp.render_priority = 13 + s[2]; sp.position.y = 2.9 if not f.has("teach") else 4.0; f.a.add_child(sp); sp.modulate = (Color("ffe070") if not q.on else Color("9a8a58")) if s[2] == 2 else Color.WHITE
func door(k: String) -> Vector3: ## where to stand to go in
	if k == "gate": return Vector3(0, 0, 21)
	if k == "walls": return Vector3(7, 0, 19)
	if k == "board": return Vector3(-3.9, 0, 6.2)
	if Lessons.SPOT.has(k): return Vector3(Lessons.SPOT[k][0], 0, Lessons.SPOT[k][1] + 1.8)
	if k == "well": return Vector3(1.8, 0, 2.6)
	var p := Vector3(SLOTS[k][0], 0, SLOTS[k][1]) if SLOTS.has(k) else (blds[k].position as Vector3); var c := forest.push(p.x * 0.78, p.z * 0.78, 0.5); return Vector3(c.x, 0, c.y)
func _process(d: float) -> void:
	d = minf(d, 0.05); t += d; RenderingServer.global_shader_parameter_set("fx_time", t); forest.air.tick(d); hero.tick(d); var v := Vector3(mv.x, 0, mv.y); pos += v * 6.2 * d; pos = pos.limit_length(34); var c := forest.push(pos.x, pos.z, 0.5); pos = Vector3(c.x, 0, c.y); hero.position = pos; hero.move(v.length() > 0.1, v.length()); if v.length() > 0.1: yaw = lerp_angle(yaw, atan2(v.x, v.z), d * 12)
	hero.rotation.y = yaw; RenderingServer.global_shader_parameter_set("player_pos", pos); cp = cp.lerp(pos, minf(1, d * 5)); cam.position = cp + Vector3(0, 17.5, 13.6); cam.rotation_degrees = Vector3(-49, 0, 0)
	_fowl(d)
	for a in pack:
		a.tick(d); if a.get_meta("me"): var to: Vector3 = pos - a.position; to.y = 0; if to.length() > 2.6: a.position += to.normalized() * minf(6.0, to.length() * 2.2) * d; a.rotation.y = lerp_angle(a.rotation.y, atan2(to.x, to.z), d * 7); a.move(true, 1.0)
		if a.get_meta("me") and pos.distance_to(a.position) <= 2.6: a.move(false)
	if nw: for f in folk: if f.a.visible: f.a.tick(d)
	if nw: nw.tick(d); near = ""; beside = {}; duty = {}; arguing = false; return
	for f in folk:
		f.a.tick(d); var to: Vector3 = f.goal - f.a.position; to.y = 0
		if to.length() > 0.3: var q := forest.push(f.a.position.x + to.normalized().x * 1.7 * d, f.a.position.z + to.normalized().z * 1.7 * d, 0.3); f.a.position = Vector3(q.x, 0, q.y); f.a.rotation.y = lerp_angle(f.a.rotation.y, atan2(to.x, to.z), d * 6); f.a.move(true, 0.42); f.w -= d * 0.3
		else: f.w -= d; if f.a.moving: f.a.moving = false; f.a.play(f.do)
		if f.w <= 0: var n := next_spot(f); f.w = randf_range(9, 20); f.goal = n[0]; f.do = n[1]
	if brawl.size() == 2: # two of them, going at it in the square
		for i in 2: var f: Dictionary = brawl[i]; var c2 := Vector3(-3, 0, 9); f.goal = c2 + Vector3(0.65 * (1 - 2 * i), 0, 0); f.w = 3; if f.a.position.distance_to(f.goal) < 0.5 and f.a.busy <= 0: f.a.rotation.y = -PI / 2 if i == 0 else PI / 2; f.a.act(["atk1", "atk2", "hit"].pick_random(), randf_range(0.45, 0.9))
	says -= d; if says <= 0 and folk.size() > 0: says = randf_range(4, 8); var f: Dictionary = folk.pick_random(); if f.a.position.distance_to(pos) < 16: speak(f, TownEvents.bark(f.v))
	arguing = row.size() == 2 and pos.distance_to(ROW) < 3.4
	if row.size() == 2: shout.visible = pos.distance_to(ROW) >= 9
	if row.size() == 2 and pos.distance_to(ROW) < 9:
		heat -= d; if heat <= 0: var qq := Leaders.quarrel(); heat = 4.4; if not qq.is_empty(): speak(row[turn], TownEvents.fill(Db.t.council[qq.id][["say_a", "say_b"][turn]], qq), 4.0); row[turn].w = 1e9; turn = 1 - turn
	beside = {}; var fd := 2.1
	for f in folk: var q: float = f.a.position.distance_to(pos) - (1.0 if f.has("teach") else 0.0); if q < fd: fd = q; beside = f
	duty = {}; var dd := 3.4
	for m in marks: m.n.position.y = sin(t * 2.2 + m.p.x) * 0.12; var q: float = m.p.distance_to(pos); if q < dd: dd = q; duty = m.c
	near = ""; var bd := 6.0
	for k in blds: var p: Vector3 = blds[k].position; var l := Vector2(p.x - pos.x, p.z - pos.z).length() - (1.0 if TownSim.lvl(k) > 0 or k == "house" else 0.0); if l < bd and (k == "house" or TownSim.lvl(k) > 0 or blds[k].get_child_count() > 0): bd = l; near = k
	if pos.z > 20 and absf(pos.x) < 5: near = "gate"
	chair = {}; for ch in chairs: if ch.p.distance_to(pos) < 2.4: chair = ch.g
