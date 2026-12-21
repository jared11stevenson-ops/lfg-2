class_name Warmup
extends Node3D
## v1.0.2 shader / pipeline warm-up. On a phone the first time a material, particle or effect is drawn its
## shader variant and pipelines compile, which hitched the first fights of a road. At world load, behind a
## black cover, this draws one of everything the area will use for two frames right in front of the camera
## (so the colour, depth and shadow passes all compile), then removes it all:
##   creature and boss rigs of the area (plus the elite orb, enemy life bar and name plate),
##   every world prop mesh the area loaded (plain and multimesh), every StandardMaterial3D variant
##   Models.mat() makes (toon / GGX x emissive x translucent), loot of every kind, and one call of each
##   transient effect in Fx (bursts, rings, telegraphs, beams, decals, numbers, the companion effects...).
## Hooks: Dungeon.build() -> Warmup.road(self), Refuge.build() -> Warmup.refuge(self).
## Frame-time log: Warmup.frame_log (and "WARMUP ..." lines on stdout); tools/perf_warmup.gd compares on / off.

static var enabled := true
static var frame_log: Array = []
static var verbose := true

const FRAMES := 2          # frames drawn with the warm set on screen
const DIST := 2.4          # metres in front of the camera
const SHRINK := 0.12       # the warm set is scaled down so it all sits inside the view
const LIT_GROUPS := [1, 2, 3, 4, 5]

var _where := ""
var _content: Node3D
var _cover: CanvasLayer
var _spawned: Array = []   # effect nodes Fx added to the world root (freed with us)
var _frames := 0
var _t0 := 0
var _last := 0
var _frame_ms: Array = []
var _pc0 := {}
var _objects := 0
var _lights: Array = []    # [light, group, local offset]: follow their group every frame

## Dungeon: the road's creatures and bosses, everything the hero and companions can throw, loot.
static func road(world: Node3D) -> void:
	if not enabled or world == null: return
	var ids := {}
	var biome: Dictionary = world.get("biome") if world.get("biome") is Dictionary else {}
	for k in biome.get("creatures", {}).keys(): ids[str(k)] = true
	for k in biome.get("bosses", []): ids[str(k)] = true
	for e in world.get_tree().get_nodes_in_group("enemies"):
		var c = e.get("cid")
		if c is String and c != "": ids[c] = true
	_start(world, "road", ids.keys())

## Refuge: the night-siege creatures (a siege can start while you stand there) and the same kit/effects.
static func refuge(world: Node3D) -> void:
	if not enabled or world == null: return
	var ids := {}
	_collect_ids(Siege.data(), ids)
	_start(world, "refuge", ids.keys())

static func _collect_ids(v, out: Dictionary) -> void:
	if v is Dictionary:
		for k in v:
			if k is String and (Data.creatures.has(k) or Data.bosses.has(k)): out[k] = true
			_collect_ids(v[k], out)
	elif v is Array:
		for x in v: _collect_ids(x, out)
	elif v is String and (Data.creatures.has(v) or Data.bosses.has(v)):
		out[v] = true

static func _start(world: Node3D, where: String, creature_ids: Array) -> void:
	var w := Warmup.new()
	w.name = "Warmup"
	w._where = where
	world.add_child(w)
	w._build(world, creature_ids)

func _pipelines() -> Dictionary:
	var out := {}
	for k in ["CANVAS", "MESH", "SURFACE", "DRAW", "SPECIALIZATION"]:
		var id = ClassDB.class_get_integer_constant("RenderingServer", "RENDERING_INFO_PIPELINE_COMPILATIONS_" + k)
		out[k] = RenderingServer.get_rendering_info(id)
	return out

func _build(world: Node3D, creature_ids: Array) -> void:
	_t0 = Time.get_ticks_usec()
	_pc0 = _pipelines()
	# a black cover over everything (HUD included) for the warm frames: the road's own fade comes after
	_cover = CanvasLayer.new(); _cover.layer = 120
	var cr := ColorRect.new(); cr.color = Color(0, 0, 0, 1); cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.add_child(cr)
	add_child(_cover)
	_content = Node3D.new(); _content.name = "Content"
	_content.process_mode = Node.PROCESS_MODE_DISABLED   # loot / rigs must not tick, collect or fall
	_content.scale = Vector3.ONE * SHRINK
	add_child(_content)
	_place()
	var slot := 0
	# creatures and bosses
	var first_rig: Node3D = null
	for id in creature_ids:
		var src: Dictionary = Data.creatures.get(id, Data.bosses.get(id, {}))
		if not src.has("model"): continue
		var r: Node3D = Models.build(src.model)
		if r == null: continue
		_content.add_child(r)
		r.position = _grid(slot); slot += 1
		if first_rig == null: first_rig = r
	# the elite orb, the enemy life bar and an elite name plate
	if first_rig:
		Models.part(first_rig, "sphere", Vector3(0.14, 0.14, 0.14), Vector3(0, 2.3, 0), Color(1, 0.8, 0.2), {"emit": 4.0, "noshadow": true})
	if Enemy._hpbar_mat == null:
		Enemy._hpbar_mat = ShaderMaterial.new(); Enemy._hpbar_mat.shader = Enemy.HPBAR_SHADER
		Enemy._hpbar_mat.render_priority = 10
	var hb := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.04, 0.135); hb.mesh = q
	hb.material_override = Enemy._hpbar_mat; hb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content.add_child(hb); hb.position = _grid(slot) + Vector3(0, 2.0, 0); slot += 1
	var plate := Label3D.new(); plate.text = "Warm"; plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plate.no_depth_test = true; plate.pixel_size = 0.005; plate.font_size = 40; plate.outline_size = 12
	plate.render_priority = 11; plate.outline_render_priority = 10
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content.add_child(plate); plate.position = hb.position + Vector3(0, 0.2, 0)
	# every Models.mat() variant: toon (rough > 0.6) / GGX, emissive or not, opaque or translucent
	var sm := SphereMesh.new(); sm.radius = 0.3; sm.height = 0.6; sm.radial_segments = 8; sm.rings = 4
	for rough in [0.85, 0.4]:
		for emit in [0.0, 2.0]:
			for alpha in [1.0, 0.5]:
				var mi := MeshInstance3D.new(); mi.mesh = sm
				mi.material_override = Models.mat(Color(0.6, 0.5, 0.4), rough, emit, alpha)
				_content.add_child(mi); mi.position = _grid(slot); slot += 1
	# world props this area loaded: one plain instance and one multimesh instance each
	for nm in Props._meshes.keys():
		var m: Mesh = Props._meshes[nm]
		if m == null: continue
		var pi := MeshInstance3D.new(); pi.mesh = m
		_content.add_child(pi); pi.position = _grid(slot); slot += 1
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m; mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D())
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
		_content.add_child(mmi); mmi.position = _grid(slot); slot += 1
	# loot of every kind (built by hand under the frozen content node: never collected, never processed)
	var mats: Dictionary = Data.items.get("materials", {})
	var loot_defs := [["item", {"name": "Warm", "rarity": "magic", "kind": "gear"}], ["item", {"name": "Warm", "rarity": "rare", "kind": "gear"}],
		["silver", 1], ["orb", 1]]
	if not mats.is_empty(): loot_defs.append(["mat", [mats.keys()[0], 1]])
	for ld in loot_defs:
		var l := Loot.new()
		l.kind = ld[0]
		match ld[0]:
			"item": l.item = ld[1]
			"mat": l.mat_id = ld[1][0]; l.amount = 1
			_: l.amount = 1
		_content.add_child(l); l.position = _grid(slot); slot += 1
		l._build()
	# the same shaders again under 1-5 extra short-range lights: the Mobile renderer specialises every pipeline by
	# how many lights touch an object, and fights add spell / zone / loot lights around creatures and effects
	var lit_id := ""
	for id in creature_ids:
		if Data.creatures.get(id, Data.bosses.get(id, {})).has("model"): lit_id = id; break
	for g in LIT_GROUPS:
		var grp := Node3D.new(); grp.name = "Lit%d" % g
		_content.add_child(grp)
		grp.position = Vector3((g - 2) * 2.6, 3.6, 0.0)
		for j in g:
			# unscaled (children of this node, not of the shrunken content): 15 cm reach covers this group only
			var l := OmniLight3D.new(); l.omni_range = 0.15; l.light_energy = 0.6; l.shadow_enabled = false
			add_child(l)
			_lights.append([l, grp, Vector3(cos(j * 1.3), 0.4, sin(j * 1.3)) * 0.3])
		var o := 0
		for rough in [0.85, 0.4]:
			for emit in [0.0, 2.0]:
				for alpha in [1.0, 0.5]:
					var mi := MeshInstance3D.new(); mi.mesh = sm
					mi.material_override = Models.mat(Color(0.6, 0.5, 0.4), rough, emit, alpha)
					grp.add_child(mi); mi.position = Vector3((o % 4 - 1.5) * 0.5, (o / 4) * 0.5, 0.0); o += 1
		if lit_id != "":
			var lr: Node3D = Models.build(Data.creatures.get(lit_id, Data.bosses.get(lit_id, {})).model)
			if lr: grp.add_child(lr); lr.position = Vector3(0, -2.2, 0); lr.scale = Vector3.ONE * 0.5
		var lb := Label3D.new(); lb.text = "12"; lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lb.no_depth_test = true
		lb.outline_size = 12; lb.pixel_size = 0.01
		grp.add_child(lb); lb.position = Vector3(0, 1.2, 0)
		var hb2 := MeshInstance3D.new(); hb2.mesh = q; hb2.material_override = Enemy._hpbar_mat
		grp.add_child(hb2); hb2.position = Vector3(0, 1.5, 0)
		slot += o + 3
	_objects = slot
	_place()
	_effects(world, first_rig)
	_last = Time.get_ticks_usec()

func _grid(i: int) -> Vector3:
	# rows of 12 in the content's local space (scaled by SHRINK): ~1.3 m wide on screen at DIST
	return Vector3((i % 12 - 5.5) * 1.0, -2.6 + float(i / 12) * 1.1, 0.0)

func _place() -> void:
	var vp := get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp else null
	if cam == null: return
	var xf := cam.global_transform
	_content.global_transform = Transform3D(xf.basis.orthonormalized().scaled(Vector3.ONE * SHRINK), xf * Vector3(0, -0.1, -DIST))
	for e in _lights:
		e[0].global_position = e[1].global_transform * e[2]

func _warm_pos() -> Vector3:
	return _content.global_position

## One call of every transient effect, at the warm spot. Whatever an effect adds to the world root is
## collected and freed with us; effects that attach to a target attach to our own dummy node.
func _effects(world: Node3D, rig: Node3D) -> void:
	var before := {}
	for c in world.get_children(): before[c] = true
	var p := _warm_pos()
	var fwd := -get_viewport().get_camera_3d().global_transform.basis.z if get_viewport().get_camera_3d() else Vector3.FORWARD
	var a := p - fwd * 0.3
	var b := p + fwd * 0.3 + Vector3(0.2, 0, 0)
	var dummy := Node3D.new(); dummy.name = "Target"
	_content.add_child(dummy); dummy.position = _grid(40)
	var col := Color(1, 0.6, 0.3)
	Fx.number(p, "12", col)
	Fx.number(p, "34", col, 0.014)
	Fx.spray(p, fwd, Color(0.5, 0.05, 0.05), 4)
	Fx.spray(p, fwd, Color(0.4, 1.0, 0.5), 4, true)
	Fx.decal(p, Color(0.4, 0.05, 0.05), 0.5)
	Fx.ember(p, col)
	Fx.dust(p, 3)
	Fx.burst(p, col, 4)
	Fx.ring(p, 0.5, col)
	Fx.pillar(p, 0.3, col, 0.5, 2.0)
	Fx.telegraph_circle(p, 0.6, 1.0)
	Fx.telegraph_line(p, fwd, 1.0, 0.4, 1.0)
	Fx.beam(a, b, col)
	Fx.light_flash(p, col, 1.0, 2.0)
	Fx.fissure(a, b, col)
	Fx.arc(a, b)
	Fx.fan_trail(p, fwd, 40.0, 3, col, 1.0)
	Fx.rank_up(p)
	Fx.splash(p, 0.5)
	Fx.grasp_patch(p, 0.6, 0.5)
	Fx.orbit(dummy, 2, 0.5, col, 0.5)
	if rig:
		Fx.afterimage(rig, col)
		Fx.echo(rig)
	# companion (Kindred) effects. Left out: kin_whisper, kin_tuning_ring, kin_volley and kin_rank_up schedule
	# follow-up rings/bursts on a world tween that would fire after the cover is gone (their materials are the
	# ring / burst / label ones warmed above).
	Fx.kin_bandage(a, b)
	Fx.kin_salts(dummy)
	Fx.kin_triage(p, 0.6, 0.5)
	Fx.kin_pie(a, b, 0.5)
	Fx.kin_broth(p, 0.6, 0.5)
	Fx.kin_barricade(p, 0.0, 1.0)
	Fx.kin_spike_trap(p)
	Fx.kin_lookout(p)
	Fx.kin_snare(p)
	Fx.kin_hex(dummy, 0.5)
	Fx.kin_salt_circle(p, 0.6, 0.5)
	Fx.kin_field_notes(p)
	Fx.kin_jar(a, b)
	Fx.kin_mark(dummy, 0.5)
	Fx.kin_shield_wall(dummy, 0.5)
	Fx.kin_temper(dummy)
	Fx.kin_hammer_crack(p, fwd, 0.6)
	Fx.kin_revive_beam(dummy, dummy)
	Fx.kin_downed(dummy)
	for c in world.get_children():
		if not before.has(c) and c != self: _spawned.append(c)
	# our effect lights must not use up the fight's light budget (Fx.LIGHT_CAP) while they live
	for l in get_tree().get_nodes_in_group("fx_light"):
		if is_ancestor_of(l) or _spawned.any(func(n): return n == l or n.is_ancestor_of(l)): l.remove_from_group("fx_light")

func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	if _frames > 0: _frame_ms.append((now - _last) / 1000.0)
	_last = now
	if _frames >= FRAMES:
		_finish()
		return
	_place()
	_frames += 1

func _finish() -> void:
	var pc := _pipelines()
	var d := []
	for k in pc: d.append("%s +%d" % [k.to_lower(), int(pc[k]) - int(_pc0.get(k, 0))])
	var line := "WARMUP %s: %d objects + %d effects, %.0f ms (frames %s), pipelines %s" % [_where, _objects, _spawned.size(),
		(Time.get_ticks_usec() - _t0) / 1000.0, ", ".join(_frame_ms.map(func(x): return "%.0f" % x)), ", ".join(d)]
	frame_log.append(line)
	if frame_log.size() > 40: frame_log.pop_front()
	if verbose: print(line)
	for n in _spawned:
		if is_instance_valid(n): n.queue_free()
	_spawned.clear()
	set_process(false)
	queue_free()
