class_name Hub extends Node3D
## Walkable town. Buildings, lights and people appear as Ashwick grows.
signal open(what: String)
const SLOTS := {"well": [0, 0], "farm": [-20, 11], "kitchen": [-10, -6], "bunkhouse": [-19, -4], "infirmary": [10, -6], "smithy": [11, 5], "workshop": [20, 9], "storehouse": [20, -4], "walls": [0, 24], "watchtower": [-9, 21], "chapel": [0, -17], "tavern": [-11, 5], "graveyard": [15, -18], "stage": [10, 14], "archive": [-14, -18]}
var hero: Actor; var pos := Vector3(0, 0, 4.5); var mv := Vector2.ZERO; var cam: Camera3D; var folk: Array = []; var near := ""; var blds := {}; var t := 0.0; var yaw := 0.0; var beside := {}; var says := 6.0; var brawl: Array = []; var forest: Forest; var cp := Vector3.ZERO
func _ready() -> void:
	forest = Forest.new(); add_child(forest); var b: Dictionary = Db.t.biomes.pines.duplicate(); var night: bool = Game.s.town.day % 2 == 0; b.fogd = 0.011; b.sun_e = 1.0 if night else 1.5; b.sun = "8fb0f0" if night else "ffc890"; b.amb = "6a78a8" if night else "a08a80"; b.fog = "2c3850" if night else "6a5450"; b.path = "57493a"; b.ember = 0; b.c0 = "20241e"; b.c1 = "39402f"
	forest.b = b; forest.rng.seed = 77; forest.mask = Image.create(260, 260, false, Image.FORMAT_RGB8); forest._blob(Vector3.ZERO, 11, 0); for k in SLOTS: forest._path(Vector3.ZERO, Vector3(SLOTS[k][0], 0, SLOTS[k][1]))
	forest._path(Vector3.ZERO, Vector3(0, 0, 70)); forest._blob(Vector3.ZERO, 40, 2); forest._ground(); forest._atmos(); rebuild(); forest._scatter()
	hero = Actor.new(); add_child(hero); hero.setup(Game.cls().model, 1.1); hero.weapon(Game.hero().equip.weapon.base); cam = Camera3D.new(); cam.fov = 46; cam.far = 140; add_child(cam); cam.make_current(); cp = pos; people(); Sfx.music("m_night" if night else "m_town")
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
			for i in range(-7, 8): if i != 0: var w := Models.inst("b_walls"); root.add_child(w); w.position = Vector3(i * 4.6, 0, 0); w.scale.y = 0.8 + 0.2 * l; forest.block(p.x + i * 4.6, p.z, 1.6)
			var g := Models.inst("gate"); root.add_child(g); continue
		var m := Models.inst(Db.t.buildings[k].model); root.add_child(m); m.rotation.y = face if k != "farm" else 0.0; m.scale = Vector3.ONE * (0.9 + 0.12 * l); if k in ["farm", "graveyard"]: pass
		else: forest.block(p.x, p.z, {"well": 1.4, "stage": 2.6, "watchtower": 1.7}.get(k, 3.1))
		for i in l: var lp := Models.inst("lamp"); root.add_child(lp); lp.position = (Vector3(sin(face), 0, cos(face)) * 4.6 + Vector3(cos(face), 0, -sin(face)) * (i * 3.4 - (l - 1) * 1.7)) if k != "well" else Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 3.2
		if k in ["tavern", "smithy", "chapel", "well", "kitchen"]: var li := OmniLight3D.new(); li.light_color = Color("ffb060"); li.omni_range = 9; li.light_energy = 1.6; li.position = Vector3(sin(face), 0.6, cos(face)) * 4 + Vector3.UP; root.add_child(li)
	_mood()
	if TownSim.lvl("walls") == 0: var g := Models.inst("gate"); blds.walls.add_child(g)
func _mood() -> void: ## what the town looks like when it is losing its mind
	if blds.has("mood"): blds.mood.queue_free()
	var root := Node3D.new(); add_child(root); blds.mood = root; var T: Dictionary = Game.s.town; var S: float = T.sanity; seed(int(T.day))
	var put := func(n: String, p: Vector3, r := Vector3.ZERO, s := Vector3.ONE) -> Node3D: var o := Models.inst(n); root.add_child(o); o.position = p; o.rotation = r; o.scale = s; return o
	for i in mini(int(T.bodies), 8): # the unburied, wrapped, in the square
		var m := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = 0.24; cm.height = 1.75; m.mesh = cm; var mt := StandardMaterial3D.new(); mt.albedo_color = Color("8d8674"); m.material_override = mt; m.rotation = Vector3(PI / 2, 0.12 * (i % 3 - 1), 0); m.position = Vector3(3.6 + i % 4 * 0.75, 0.2, 7.6 + i / 4 * 2.1); root.add_child(m)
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
	var l := Label3D.new(); l.text = s; l.font = Kit.body; l.font_size = 44; l.pixel_size = 0.0145; l.outline_size = 14; l.outline_modulate = Color(0.02, 0.02, 0.04, 0.9); l.modulate = Color("f0e6cc"); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.width = 480; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.position.y = 2.7; l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; f.a.add_child(l); f.say = l
	f.w = maxf(f.w, dur); f.goal = f.a.position; var tw := l.create_tween(); tw.tween_interval(dur); tw.tween_property(l, "modulate:a", 0.0, 0.3); tw.tween_callback(l.queue_free)
func people() -> void:
	for f in folk: f.a.queue_free()
	folk.clear(); beside = {}; brawl.clear(); var P := TownSim.ppl(); for i in mini(P.size(), 28):
		var v: Dictionary = P[i]; var a := Actor.new(); add_child(a); a.setup("villager%d" % (int(v.look) % 4), 0.98); a.param("tint", Color.from_hsv(v.tint, 0.12, 1.0)); var w: String = {"farmer": "farm", "water": "well", "cook": "kitchen", "healer": "infirmary", "smith": "smithy", "crafter": "workshop", "guard": "watchtower", "preacher": "chapel", "brewer": "tavern", "gravedigger": "graveyard", "musician": "stage", "scholar": "archive"}.get(v.job, "")
		var home := Vector3(randf_range(-9, 9), 0, randf_range(-3, 9)); if w != "" and TownSim.lvl(w) > 0: home = Vector3(SLOTS[w][0], 0, SLOTS[w][1]) * 0.78 + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
		a.position = home; folk.append({"a": a, "home": home, "goal": home, "w": randf() * 5, "v": v})
	if Game.s.town.sanity < 30 and folk.size() > 4: brawl = [folk[1], folk[3]]
func _process(d: float) -> void:
	d = minf(d, 0.05); t += d; RenderingServer.global_shader_parameter_set("fx_time", t); hero.tick(d); var v := Vector3(mv.x, 0, mv.y); pos += v * 6.2 * d; pos = pos.limit_length(34); var c := forest.push(pos.x, pos.z, 0.5); pos = Vector3(c.x, 0, c.y); hero.position = pos; hero.move(v.length() > 0.1, v.length()); if v.length() > 0.1: yaw = lerp_angle(yaw, atan2(v.x, v.z), d * 12)
	hero.rotation.y = yaw; RenderingServer.global_shader_parameter_set("player_pos", pos); cp = cp.lerp(pos, minf(1, d * 5)); cam.position = cp + Vector3(0, 17.5, 13.6); cam.rotation_degrees = Vector3(-49, 0, 0)
	for f in folk:
		f.a.tick(d); var to: Vector3 = f.goal - f.a.position; to.y = 0
		if to.length() > 0.3: var q := forest.push(f.a.position.x + to.normalized().x * 1.7 * d, f.a.position.z + to.normalized().z * 1.7 * d, 0.3); f.a.position = Vector3(q.x, 0, q.y); f.a.rotation.y = lerp_angle(f.a.rotation.y, atan2(to.x, to.z), d * 6); f.a.move(true, 0.42); f.w -= d * 0.3
		else: f.w -= d; if f.a.moving: f.a.moving = false; f.a.play("work" if f.v.job != "idle" and f.goal == f.home else "idle")
		if f.w <= 0: f.w = randf_range(4, 9); f.goal = f.home if randf() < 0.55 else Vector3(randf_range(-10, 10), 0, randf_range(-4, 12))
	if brawl.size() == 2: # two of them, going at it in the square
		for i in 2: var f: Dictionary = brawl[i]; var c2 := Vector3(-3, 0, 9); f.goal = c2 + Vector3(0.65 * (1 - 2 * i), 0, 0); f.w = 3; if f.a.position.distance_to(f.goal) < 0.5 and f.a.busy <= 0: f.a.rotation.y = -PI / 2 if i == 0 else PI / 2; f.a.act(["atk1", "atk2", "hit"].pick_random(), randf_range(0.45, 0.9))
	says -= d; if says <= 0 and folk.size() > 0: says = randf_range(4, 8); var f: Dictionary = folk.pick_random(); if f.a.position.distance_to(pos) < 16: speak(f, TownEvents.bark(f.v))
	beside = {}; var fd := 2.1
	for f in folk: var q: float = f.a.position.distance_to(pos); if q < fd: fd = q; beside = f
	near = ""; var bd := 6.0
	for k in blds: var p: Vector3 = blds[k].position; var l := Vector2(p.x - pos.x, p.z - pos.z).length() - (1.0 if TownSim.lvl(k) > 0 else 0.0); if l < bd and (TownSim.lvl(k) > 0 or blds[k].get_child_count() > 0): bd = l; near = k
	if pos.z > 20 and absf(pos.x) < 5: near = "gate"
