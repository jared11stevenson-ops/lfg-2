class_name Hunt
extends Node3D
## The capture field: turn-based tiles in the open, then the link lane.
signal finished(caught: Array)
const T := 2.0; const BUG := .96
var sim := HuntSim.new(); var region: Dictionary; var arena: ArenaSet; var cam: Camera3D; var rigs := {}; var fx: Fx; var sel: Dictionary = {}; var busy := false; var layer: CanvasLayer; var ui: Control; var marks: Array = []; var bar: HBoxContainer; var info: Label; var turn_l: Label; var tip_l: Label; var plates: Control; var look := Vector3.ZERO; var want := Vector3.ZERO; var drag := -1; var drag_o := Vector2.ZERO; var clock := 0.0; var close := 0.0; var first := false; var finished_ := false; var auto := false; var from := Vector2i(-1, -1); var peek: Dictionary = {}; var pan := Vector3.ZERO; var press_p := Vector2.INF; var dragged := false; var card: PanelContainer; var end_b: Button; var lane: LinkLane; var baiting := false; var lure: MeshInstance3D
func start(r: Dictionary, team: Array, sd: int, first_ := false, luck := 0.0, extra_bait := 0) -> void:
	region = r; first = first_; sim.setup(r, team, sd, first, luck); sim.baits += 0 if first else extra_bait; arena = ArenaSet.new(); add_child(arena); arena.light(r); arena.ground(120); arena.env.fog_density *= .8; arena.sun.directional_shadow_max_distance = 34
	fx = Fx.new(); add_child(fx); _board(); for u in sim.units: var b := BugRig.new(); add_child(b); b.build(u.bug); b.scale = Vector3.ONE * BUG * b.scale_base; b.position = world(u.pos); b.rotation.y = PI * .5 if u.side == 0 else -PI * .5; b.prev_pos = b.global_position; b.clock = randf() * 9; rigs[u.id] = b
	cam = Camera3D.new(); cam.fov = 41; cam.position = Vector3(0, 14.2, 11.6); add_child(cam); cam.current = true; look = Vector3(0, 0, .4); want = look; _ui(); Sfx.play_music("mus_hunt"); _next()
func world(p: Vector2i) -> Vector3: return Vector3((p.x - (HuntSim.W - 1) * .5) * T, sim.ht(p) * .55, (p.y - (HuntSim.H - 1) * .5) * T)
func _board() -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var bx := BoxMesh.new(); bx.size = Vector3(T * .965, 1, T * .965); mm.mesh = bx; mm.instance_count = HuntSim.W * HuntSim.H; var rocks := []; var grass := []; var tall := []; var rng := RandomNumberGenerator.new(); rng.seed = 5
	for y in HuntSim.H: for x in HuntSim.W:
		var p := Vector2i(x, y); var w := world(p); var h := w.y + .45; mm.set_instance_transform(y * HuntSim.W + x, Transform3D(Basis.from_scale(Vector3(1, h, 1)), Vector3(w.x, w.y - h * .5, w.z)))
		if sim.block[y * HuntSim.W + x]: rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(.8, 1.05)), w))
		elif sim.cover[y * HuntSim.W + x]: for k in 5: var o := Vector3((k % 3 - 1) * .58 + rng.randf_range(-.15, .15), 0, (.42 if k < 3 else -.42) + rng.randf_range(-.18, .18)); tall.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(.52, rng.randf_range(.38, .56), .52)), w + o))
		elif rng.randf() < .28: var o := Vector3(rng.randf_range(-.7, .7), 0, rng.randf_range(.5, .8) * (1 if rng.randf() < .5 else -1)); grass.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(.10, .24)), w + o))
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; var m := ShaderMaterial.new(); m.shader = load("res://shaders/ground.gdshader"); m.set_shader_parameter("g_nrm", load("res://assets/tex/ground_nrm.png")); m.set_shader_parameter("g_mask", load("res://assets/tex/ground_mask.png")); m.set_shader_parameter("col_a", (region.ground_a as Color).lerp(region.flora, .35)); m.set_shader_parameter("col_b", (region.ground_b as Color).lerp(region.flora, .30)); m.set_shader_parameter("ring", 60.0); m.set_shader_parameter("tile", T); n.material_override = m; add_child(n)
	var fl := ArenaSet.env_mat("flora", region.flora, region.ember, .35); var st := ArenaSet.env_mat("stone", region.stone, region.ember); arena.many("boulder", st, rocks); arena.grass(grass, (region.flora as Color).darkened(.25), .05); arena.grass(tall, (region.flora as Color).lerp(Color("c8d060"), .30), .12)
	var big := []
	for i in 34:
		var a := TAU * i / 34.0 + rng.randf() * .15; var r := rng.randf_range(12.5, 19)
		if cos(a) * r < 8.5: big.append(ArenaSet.at(a, r, rng.randf_range(.7, 2.3), 0, false, rng.randf() * TAU))
	var far := []; for i in 7: far.append(ArenaSet.at(PI + (i - 3) * .42, 20 + rng.randf() * 5, rng.randf_range(2.0, 3.6), 0, false, rng.randf() * TAU))
	arena.many("grass_blades" if region.key in ["rotwood", "ossuary"] else ("giant_mushroom" if region.key == "gloamcap" else "amber_cluster"), fl, big); arena.many({"rotwood": "root_arch", "ossuary": "rib_bones", "gloamcap": "giant_mushroom", "amber": "amber_cluster"}[region.key], ArenaSet.env_mat("flora", Color("8a6a4a") if region.key == "rotwood" else (Color("e9dcc0") if region.key == "ossuary" else region.flora), region.ember, .7 if region.key == "rotwood" else .1), far, false); arena._motes(region)
	for i in 64: var q := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(T * .94, T * .94); q.mesh = pm; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/mark.gdshader"); q.material_override = sm; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visible = false; add_child(q); marks.append(q)
func _ui() -> void:
	layer = CanvasLayer.new(); add_child(layer); ui = Control.new(); Ui.full(ui); ui.theme = Ui.theme(); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(ui); await get_tree().process_frame; var s := Ui.safe(ui)
	Ui.scrim(ui, Vector2(0, .24), .82)
	plates = Control.new(); Ui.full(plates); plates.mouse_filter = Control.MOUSE_FILTER_IGNORE; plates.draw.connect(_plates); ui.add_child(plates)
	var top := HBoxContainer.new(); top.position = Vector2(s.x, s.y); ui.add_child(top); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); top.add_child(v); v.add_child(Ui.label(region.name, 44, Ui.BONE, true)); turn_l = Ui.label("", 24, Ui.DIM); v.add_child(turn_l)
	tip_l = Ui.label("", 25, Ui.BONE); tip_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tip_l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); tip_l.grow_horizontal = Control.GROW_DIRECTION_BOTH; tip_l.position.y = s.y + 10; tip_l.add_theme_constant_override("outline_size", 8); tip_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .7)); ui.add_child(tip_l)
	bar = HBoxContainer.new(); bar.alignment = BoxContainer.ALIGNMENT_CENTER; bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); bar.offset_top = -s.w - 76; bar.offset_bottom = -s.w; bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(bar)
	end_b = Ui.button("End turn", _end_turn); end_b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT); end_b.offset_left = -s.z - 170; end_b.offset_right = -s.z; end_b.offset_top = -s.w - 72; end_b.offset_bottom = -s.w; ui.add_child(end_b)
	var lv := Ui.button("Leave", _leave); lv.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); lv.offset_left = -s.z - 126; lv.offset_right = -s.z; lv.offset_top = s.y; lv.offset_bottom = s.y + 64; ui.add_child(lv); _refresh()
var going := false   # Leave tapped while something was still playing out
func _leave() -> void:
	if busy: going = true; tip("Leaving after this.")
	else: _finish()
func _finish() -> void: if not finished_: finished_ = true; busy = true; finished.emit(sim.caught)
func tip(t: String) -> void: if tip_l: tip_l.text = t
func _next() -> void:
	if sim.over(): tip("Nothing left to catch." if sim.turn <= HuntSim.TURNS else "Night falls."); await get_tree().create_timer(1.0).timeout; _finish(); return
	baiting = false; sel = {}; peek = {}; from = Vector2i(-1, -1); pan = Vector3.ZERO; for u in sim.units: if u.side == 0 and not u.out and not u.done: sel = u; break
	if sel.is_empty(): _end_turn(); return
	want = world(sel.pos) * .30; _refresh()
func _refresh() -> void:
	for m in marks: m.visible = false
	if bar == null: return
	turn_l.text = "Turn %d of %d   Caught %d" % [mini(sim.turn, HuntSim.TURNS), HuntSim.TURNS, sim.caught.size()]; for c in bar.get_children(): bar.remove_child(c); c.queue_free()
	end_b.disabled = busy; if sel.is_empty() or busy: return
	if baiting:
		var j := 0; for y in HuntSim.H: for x in HuntSim.W: if j < 62 and sim.can_bait(sel, Vector2i(x, y)): _mark(j, Vector2i(x, y), Color(Ui.LEAF, 1.0)); j += 1
		_mark(63, sel.pos, Color(Ui.AMBER, 1.0), 1.0); bar.add_child(Ui.button("Keep the bait", func(): baiting = false; _refresh(), false, 72)); tip("Tap a tile. Wild bugs nearby come to eat, and eat calm."); return
	var i := 0; if not sel.moved and peek.is_empty(): for p in sim.reach(sel): if p != sel.pos and i < 62: _mark(i, p, Color(Ui.ICE, .9)); i += 1
	_mark(63, sel.pos, Color(Ui.AMBER, 1.0), 1.0); var adj := sim.adjacent(sel)
	if not peek.is_empty(): for p in sim.reach(peek, -1 if peek.mood == "calm" else 0): if p != sel.pos and i < 62: _mark(i, p, Color(Ui.BLOOD.lightened(.1), .95)); i += 1
	for o in adj: if i < 62: _mark(i, o.pos, Color(Ui.AMBER.lerp(Ui.BLOOD, .45), 1.0), 1.0); i += 1
	for o in adj:
		var n: String = Data.SPECIES[o.bug.species].name; bar.add_child(Ui.button("Link with %s  +%d%%" % [n, int(sim.link_power(sel, o))], _link.bind(o), true, 72)); if not first or sim.turn > 1: bar.add_child(Ui.button("Strike %s" % n, _strike.bind(o), false, 72))
	if sel.moved and from.x >= 0: bar.add_child(Ui.button("Step back", _undo, false, 72))
	if sim.baits > 0 and sim.bait.x < 0: bar.add_child(Ui.button("Bait (%d)" % sim.baits, func(): baiting = true; peek = {}; _card(); _refresh(), false, 72))
	bar.add_child(Ui.button("Wait", func(): sel.done = true; _next(), false, 72))
	if adj.is_empty(): tip("Move next to a wild bug." if not sel.moved else "No bug in reach. Wait, or pick another.")
	elif sim.hidden(sel): tip("It has not seen you. A link from tall grass adds a fifth more.")
	else: tip("Link to start catching it. Strike first and a wounded bug listens better.")
func _mark(i: int, p: Vector2i, c: Color, strong := 0.0) -> void: var m: MeshInstance3D = marks[i]; m.visible = true; m.position = world(p) + Vector3(0, .03, 0); m.material_override.set_shader_parameter("col", c); m.material_override.set_shader_parameter("strong", strong)
func _undo() -> void:
	if busy or not sim.undo(sel, from): return
	rigs[sel.id].position = world(sel.pos); rigs[sel.id].prev_pos = rigs[sel.id].global_position; from = Vector2i(-1, -1); Sfx.play("dodge", -14); want = world(sel.pos) * .30; _refresh()
const MOODS := {"calm": ["Calm", "Wanders. Links 15% better."], "bold": ["Bold", "Charges whoever is closest."], "skittish": ["Skittish", "Keeps away. Corner it."]}
func _card() -> void:   # tap a wild bug: what it is, how it moves, what a link would add
	if card: card.queue_free(); card = null
	if peek.is_empty(): return
	var sp: Dictionary = Data.SPECIES[peek.bug.species]; var s := Ui.safe(ui); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 2); v.add_child(Ui.label("%s, level %d" % [sp.name, peek.bug.level], 32, Ui.AMBER, true)); if peek.bug.has("morph"): v.add_child(Ui.label("%s. One in sixteen" % Data.MORPHS[peek.bug.morph].name, 22, (Data.MORPHS[peek.bug.morph].col as Color).lerp(Ui.BONE, .4))); v.add_child(Ui.label("%s. %s" % [sp.role, sp.trait], 21, Ui.BONE)); v.add_child(Ui.wrap("%s. %s" % MOODS[peek.mood], 21, Ui.DIM, 280)); if not sel.is_empty(): v.add_child(Ui.label("A perfect link adds %d%%" % int(sim.link_power(sel, peek)), 21, Ui.BONE)); v.add_child(Ui.label("Red tiles: where it can go", 19, Ui.BLOOD.lightened(.25)))
	card = PanelContainer.new(); card.add_child(v); card.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(card); card.position = Vector2(s.x, s.y + 118)
func _unhandled_input(e: InputEvent) -> void:   # tap to act, drag to look around
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: press_p = e.position; dragged = false
		else:
			if press_p != Vector2.INF and not dragged and not busy: _tap(e.position)
			press_p = Vector2.INF
	elif e is InputEventMouseMotion and press_p != Vector2.INF:
		if e.position.distance_to(press_p) > 22: dragged = true
		if dragged and close == 0: pan = (pan - Vector3(e.relative.x, 0, e.relative.y * 1.3) * .014).clamp(Vector3(-7, 0, -5), Vector3(7, 0, 5))
func _tap(p: Vector2) -> void:
	var best := Vector2i(-1, -1); var bd := 60.0   # nearest tile centre on screen: forgiving for thumbs
	for y in HuntSim.H: for x in HuntSim.W: var c := Vector2i(x, y); var w := world(c); if not cam.is_position_behind(w): var d := cam.unproject_position(w + Vector3(0, .25 if not sim.at(c).is_empty() else 0.0, 0)).distance_to(p); if d < bd: bd = d; best = c
	if best.x < 0: return
	if baiting:
		if sim.throw_bait(sel, best): baiting = false; Sfx.play("grab", -6); Sfx.haptic(20); _lure(best); _refresh()
		else: Sfx.play("deny", -8)
		return
	var u := sim.at(best)
	if not u.is_empty() and u.side == 1: peek = {} if peek.get("id", -1) == u.id else u; Sfx.play("tick"); _refresh(); _card(); return
	peek = {}; _card()
	if not u.is_empty() and u.side == 0 and not u.done: if u != sel: from = Vector2i(-1, -1)
	if not u.is_empty() and u.side == 0 and not u.done: sel = u; Sfx.play("tick"); _refresh(); return
	if not sel.is_empty() and u.is_empty() and not sel.moved: var path := sim.path(sel, best); var was: Vector2i = sel.pos; if path.size() and sim.move(sel, best): from = was; pan = Vector3.ZERO; busy = true; _refresh(); await _walk(sel, path); busy = false; want = world(sel.pos) * .30; _refresh()
func _lure(c: Vector2i) -> void:   # a lump of amber resin, steaming
	lure = MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = .24; sm.height = .34; sm.radial_segments = 16; sm.rings = 8; lure.mesh = sm; var m := StandardMaterial3D.new(); m.albedo_color = Color("ffb23c"); m.emission_enabled = true; m.emission = Color("ff8a1f"); m.emission_energy_multiplier = 1.4; m.roughness = .15; lure.material_override = m; add_child(lure); lure.position = world(c) + Vector3(0, .16, 0); fx.burst("petal", lure.position, Color("ffb23c", .6), Vector3.UP, .6)
func _walk(u: Dictionary, path: Array) -> void:
	var r: BugRig = rigs[u.id]
	for p in path: var w := world(p); var d := w - r.position; r.rotation.y = atan2(d.x, d.z); var tw := create_tween(); tw.tween_property(r, "position", w, .24); Sfx.play("dodge", -20); await tw.finished
func _face(a: Dictionary, b: Dictionary) -> void: var d: Vector3 = rigs[b.id].position - rigs[a.id].position; rigs[a.id].rotation.y = atan2(d.x, d.z); rigs[b.id].rotation.y = atan2(-d.x, -d.z)
func _bash(u: Dictionary, o: Dictionary, res: Dictionary) -> void:
	_face(u, o); var r: BugRig = rigs[u.id]; var q := r.position; var tw := create_tween(); tw.tween_property(r, "position", q.lerp(rigs[o.id].position, .45), .13).set_ease(Tween.EASE_IN); tw.tween_property(r, "position", q, .25); Sfx.play("swing_heavy", -8); await get_tree().create_timer(.13).timeout; var h: Vector3 = rigs[o.id].position + Vector3(0, .8, 0); fx.burst("star", h, Color(1, .85, .6)); fx.burst("spark", h, Color(1, .8, .4)); rigs[o.id].hit_flash(Color.WHITE); Sfx.play("hit_heavy", -2); Sfx.haptic(40); pops.append({"p": h, "t": str(res.dmg), "a": 0.0}); await get_tree().create_timer(.5).timeout
	if res.out: await _gone(o, false)
func _gone(o: Dictionary, caught: bool) -> void: var tw := create_tween(); var r: BugRig = rigs[o.id]; tw.tween_method(func(v): r.dissolve(v, Color("ffb23c") if caught else Color(.6, .6, .6)), 0.0, 1.0, .7); await tw.finished; r.visible = false
func _strike(o: Dictionary) -> void:
	if busy: return
	busy = true; _refresh(); await _bash(sel, o, sim.strike(sel, o)); busy = false; if o.out: tip("Too hard. It fled.")
	_next()
func _link(o: Dictionary) -> void:
	if busy: return
	busy = true; _refresh(); tip(""); _face(sel, o); want = (rigs[sel.id].position + rigs[o.id].position) * .5; close = 1.0; var sp: Dictionary = Data.SPECIES[o.bug.species]; Sfx.play("voice_" + str(o.bug.species), -6); end_b.visible = false; lane = LinkLane.new(); lane.auto = auto; lane.start(o.bug.level, o.link, sim.link_power(sel, o), "%s, level %d" % [sp.name, o.bug.level], (sp.glow as Color).lerp(Ui.AMBER, .3), sim.rng.randi(), first); ui.add_child(lane)
	var score: float = await lane.done; lane.queue_free(); lane = null; end_b.visible = true; var ok := sim.link(sel, o, score)
	if ok: Sfx.play("link_done"); fx.ring(rigs[o.id].position + Vector3(0, .1, 0), sp.glow, 7, .9); fx.burst("petal", rigs[o.id].position + Vector3(0, .8, 0), Color(sp.glow, .8)); Sfx.haptic(120); tip("%s is yours. %s link." % [sp.name, ["Bronze", "Silver", "Gold"][o.grade]]); await get_tree().create_timer(.5).timeout; await _gone(o, true); await get_tree().create_timer(.8).timeout
	else: Sfx.play("deny", -4); tip("The link holds at %d%%. Try again next turn." % int(o.link)); await get_tree().create_timer(1.1).timeout
	close = 0.0; busy = false; _next()
func _end_turn() -> void:
	if busy: return
	busy = true; sel = {}; _refresh(); tip("The wild ones move.")
	for a in sim.wild_turn():
		if a.path.size(): await _walk(a.u, a.path)
		if a.get("ate", false): Sfx.play("chirp"); pops.append({"p": rigs[a.u.id].position + Vector3(0, 1, 0), "t": "Calm", "a": 0.0}); fx.burst("petal", rigs[a.u.id].position + Vector3(0, .8, 0), Color(Ui.LEAF, .7), Vector3.UP, .6); await get_tree().create_timer(.35).timeout
		if not a.target.is_empty(): await _bash(a.u, a.target, a.res)
	if lure: lure.queue_free(); lure = null
	busy = false; _next()
var pops: Array = []
func _plates() -> void:
	if lane: return
	for u in sim.units:
		if u.out or not rigs.has(u.id): continue
		var p := cam.unproject_position(rigs[u.id].position + Vector3(0, 2.05, 0)); p.y = maxf(p.y, 84.0); var w := 92.0; var x := p.x - w * .5; plates.draw_rect(Rect2(x - 2, p.y - 2, w + 4, 11), Color(0, 0, 0, .7)); plates.draw_rect(Rect2(x, p.y, w * u.hp / u.max, 7), Ui.LEAF if u.side == 0 else Ui.BLOOD)
		if u.side == 1: plates.draw_rect(Rect2(x - 2, p.y + 9, w + 4, 9), Color(0, 0, 0, .7)); plates.draw_rect(Rect2(x, p.y + 10, w * u.link / 100.0, 6), Ui.AMBER); _mood(Vector2(x + w + 18, p.y + 3), u.mood)
		var t: String = ("Lv %d" % u.bug.level if not u.bug.has("morph") else "%s %d" % [Data.MORPHS[u.bug.morph].name, u.bug.level]) if u.side == 1 else u.bug.get("name", ""); plates.draw_string_outline(Ui.bold, Vector2(x - 40, p.y - 9), t, HORIZONTAL_ALIGNMENT_CENTER, w + 80, 21, 6, Color(0, 0, 0, .7)); plates.draw_string(Ui.bold, Vector2(x - 40, p.y - 9), t, HORIZONTAL_ALIGNMENT_CENTER, w + 80, 21, Ui.DIM if u.done else Ui.BONE)
	for q in pops: var p := cam.unproject_position(q.p + Vector3(0, q.a, 0)); plates.draw_string_outline(Ui.display, p, q.t, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 8, Color(0, 0, 0, .7)); plates.draw_string(Ui.display, p, q.t, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(Ui.AMBER, 1.0 - q.a))
func _mood(c: Vector2, m: String) -> void:
	plates.draw_circle(c, 13, Color(0, 0, 0, .7))
	match m:
		"calm": plates.draw_arc(c + Vector2(0, -3), 6, .3, PI - .3, 10, Ui.LEAF, 3, true)
		"bold": plates.draw_line(c + Vector2(0, -8), c + Vector2(0, 2), Ui.BLOOD.lightened(.2), 4); plates.draw_circle(c + Vector2(0, 7), 2.4, Ui.BLOOD.lightened(.2))
		"skittish": plates.draw_polyline(PackedVector2Array([c + Vector2(-7, 2), c + Vector2(-3, -4), c + Vector2(1, 3), c + Vector2(6, -4)]), Ui.ICE, 3, true)
func _process(d: float) -> void:
	if going and not busy: _finish(); return
	clock += d
	for u in rigs:
		if not rigs[u].visible: continue
		var r: BugRig = rigs[u]
		if r.speed.length() > .6: r.P({"chest": Vector3(16, 0, 0), "head": Vector3(-14, 0, 0), "uarm": Vector3(-10, 0, 8), "farm": Vector3(-50, 0, 0)})
		else: r.idle(false)
	for u in rigs: if rigs[u].visible: rigs[u].animate(d)
	for q in pops: q.a += d
	pops = pops.filter(func(q): return q.a < 1.0)
	look = look.lerp(want + pan * (1.0 - close), 1 - exp(-d * 4)); var k := smoothstep(0, 1, close); var tgt := look + Vector3(0, lerpf(0, -.15, k), lerpf(.1, .5, k)); var pos := look * 1.0 + Vector3(0, lerpf(15.2, 3.5, k), lerpf(11.2, 6.8, k)); cam.position = cam.position.lerp(pos, 1 - exp(-d * 5)); cam.look_at(tgt); if plates: plates.queue_redraw()
