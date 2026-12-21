class_name Models
extends RefCounted
## Procedural model factory: humanoids, creatures, weapons and visible armour built from primitives.

static var _mats := {}

static func mat(c: Color, rough: float = 0.85, emit: float = 0.0, alpha: float = 1.0, metal: float = 0.0) -> StandardMaterial3D:
	var key = "%s|%.2f|%.2f|%.2f|%.2f" % [c.to_html(true), rough, emit, alpha, metal]
	if _mats.has(key): return _mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.rim_enabled = true; m.rim = 0.45; m.rim_tint = 0.6          # cold rim light sells silhouettes in the dark
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON if rough > 0.6 else BaseMaterial3D.SPECULAR_SCHLICK_GGX
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = alpha
	_mats[key] = m
	return m

static func part(parent: Node3D, shape: String, size: Vector3, pos: Vector3, color: Color, opts: Dictionary = {}) -> MeshInstance3D:
	if _suppress: return null
	var mi = MeshInstance3D.new()
	var tall = size.y >= maxf(size.x, size.z) * 1.15 and opts.get("metal", 0.0) < 0.1 and opts.get("emit", 0.0) <= 0.0 and not opts.get("sharp", false)
	if shape == "box" and tall and _find_rig(parent) != null:
		shape = "capsule_xz"
	match shape:
		"capsule_xz":   # soft organic limbs/torsos instead of crates: capsule squashed to the box footprint
			var d = maxf(size.x, size.z)
			var cp2 = CapsuleMesh.new(); cp2.radius = d * 0.5; cp2.height = size.y; cp2.radial_segments = 16; cp2.rings = 6; mi.mesh = cp2
			mi.scale = Vector3(size.x / d, 1.0, size.z / d)
		"box":
			var b = BoxMesh.new(); b.size = size; mi.mesh = b
		"sphere":
			var s = SphereMesh.new(); s.radius = size.x * 0.5; s.height = size.y; s.radial_segments = 20; s.rings = 10; mi.mesh = s
		"cyl":
			var c = CylinderMesh.new(); c.top_radius = size.x * 0.5 * opts.get("top", 1.0); c.bottom_radius = size.x * 0.5; c.height = size.y; c.radial_segments = 16; mi.mesh = c
		"cone":
			var c2 = CylinderMesh.new(); c2.top_radius = 0.0; c2.bottom_radius = size.x * 0.5; c2.height = size.y; c2.radial_segments = 16; mi.mesh = c2
		"capsule":
			var cp = CapsuleMesh.new(); cp.radius = size.x * 0.5; cp.height = maxf(size.y, size.x); cp.radial_segments = 16; cp.rings = 6; mi.mesh = cp
		"prism":
			var pr = PrismMesh.new(); pr.size = size; mi.mesh = pr
	mi.position = pos
	mi.rotation = opts.get("rot", Vector3.ZERO)
	mi.material_override = mat(color, opts.get("rough", 0.85), opts.get("emit", 0.0), opts.get("alpha", 1.0), opts.get("metal", 0.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if opts.get("noshadow", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	var rig = _find_rig(parent)
	if rig:
		rig.meshes.append(mi)
		if not opts.get("noout", false) and opts.get("alpha", 1.0) >= 1.0 and opts.get("emit", 0.0) < 1.0:
			mi.material_override = _outlined(mi.material_override)
	return mi

static var _outline_mat: ShaderMaterial
static var _outlined_cache := {}
## Inverted-hull ink outline chained as next_pass: one extra cheap draw, keeps every creature readable in fog.
static func _outlined(base: StandardMaterial3D) -> StandardMaterial3D:
	var k = base.get_instance_id()
	if _outlined_cache.has(k): return _outlined_cache[k]
	if _outline_mat == null:
		var sh = Shader.new()
		sh.code = "shader_type spatial;\nrender_mode cull_front, unshaded, shadows_disabled;\nvoid vertex(){ VERTEX += NORMAL * 0.022; }\nvoid fragment(){ ALBEDO = vec3(0.01, 0.008, 0.012); }"
		_outline_mat = ShaderMaterial.new(); _outline_mat.shader = sh
	var m = base.duplicate() as StandardMaterial3D
	m.next_pass = _outline_mat
	_outlined_cache[k] = m
	return m

static func _find_rig(n: Node) -> Rig:
	var c = n
	while c:
		if c is Rig: return c
		c = c.get_parent()
	return null

static func pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n = Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

# ------------------------------------------------------------------ creatures
static func build(def: Dictionary) -> Rig:
	var rig = Rig.new()
	var rtype: String = def.get("rig", "humanoid")
	rig.kind = rtype
	var scale: float = def.get("scale", 1.0)
	rig.scale_base = scale
	var mid := resolve_id(def)
	rig.model_id = mid
	rig.gait = str(def.get("gait", ""))      # v1.0.3: a model may name its gait; "" = the rig picks from body type
	var sc: PackedScene = model_scene(mid) if mid != "" and use_authored else null
	_suppress = sc != null
	match rtype:
		"humanoid": _humanoid(rig, def)
		"quad": _quad(rig, def)
		"floater": _floater(rig, def)
		"blob": _blob(rig, def)
		"swarm": _swarm(rig, def)
		"mimic": _mimic(rig, def)
	_suppress = false
	if sc != null:
		attach_authored(rig, sc, def)
		# v0.95 Ashen proportions: stylised head ~1/5.5 of the body (gear on the head pivot scales with it)
		if rtype == "humanoid" and rig.parts.get("head") is Node3D:
			rig.parts.head.scale = Vector3.ONE * HEAD_S
			# creatures: exaggerated silhouettes (bigger heads, long dangling arms) so they read as not-human at a glance
			if Data.creatures.has(mid) or Data.bosses.has(mid):
				rig.parts.head.scale = Vector3.ONE * CREATURE_HEAD_S
				for an in ["armL", "armR"]:
					if rig.parts.get(an) is Node3D: rig.parts[an].scale = CREATURE_ARM_S
		if merge_rigs and rtype != "swarm": _merge_rig(rig, mid, def)
	rig.scale = Vector3.ONE * scale
	return rig

static func _c(def: Dictionary, k: String, d: String) -> Color:
	return Color.html(def.get(k, d))

static func _humanoid(rig: Rig, def: Dictionary) -> void:
	var skin = _c(def, "skin", "#c8a080")
	var cloth = _c(def, "cloth", "#555555")
	var ghost: bool = def.get("ghost", false)
	var shade: bool = def.get("shade", false)
	var stone: bool = def.get("stone", false)
	var alpha = 0.55 if ghost else 1.0
	var emit = 0.6 if ghost else 0.0
	if shade:
		skin = Color(0.02, 0.02, 0.04); cloth = skin
	var fat: float = def.get("fat", 1.0)
	var thin: bool = def.get("thin", false)
	var w = 0.5 * fat * (0.7 if thin else 1.0)
	var hips = pivot(rig, Vector3(0, 0.95, 0)); rig.parts.hips = hips
	var legL = pivot(hips, Vector3(-0.13, 0, 0)); var legR = pivot(hips, Vector3(0.13, 0, 0))
	rig.parts.legL = legL; rig.parts.legR = legR
	for lg in [legL, legR]:
		part(lg, "box", Vector3(0.17, 0.95, 0.19) * (Vector3(0.8, 1, 0.8) if thin else Vector3.ONE), Vector3(0, -0.47, 0), cloth.darkened(0.2), {"emit": emit, "alpha": alpha})
	var torso = pivot(hips, Vector3(0, 0, 0)); rig.parts.torso = torso
	part(torso, "box", Vector3(w, 0.62, 0.3 * fat), Vector3(0, 0.33, 0), cloth, {"emit": emit, "alpha": alpha})
	part(torso, "box", Vector3(w * 0.9, 0.2, 0.28 * fat), Vector3(0, 0.0, 0), cloth.darkened(0.25), {"alpha": alpha})
	var head = pivot(torso, Vector3(0, 0.78, 0)); rig.parts.head = head
	part(head, "sphere", Vector3(0.3, 0.34, 0.3), Vector3(0, 0.12, 0), skin, {"emit": emit, "alpha": alpha, "rough": 0.7})
	if def.get("faceless", false):
		part(head, "sphere", Vector3(0.28, 0.3, 0.1), Vector3(0, 0.12, -0.12), skin.lightened(0.1), {})
	elif def.has("eyes") or true:
		var ec = _c(def, "eyes", "#101010")
		var eg = 3.0 if def.has("eyes") else 0.0
		part(head, "sphere", Vector3(0.06, 0.05, 0.04), Vector3(-0.07, 0.15, -0.13), ec, {"emit": eg, "noshadow": true})
		part(head, "sphere", Vector3(0.06, 0.05, 0.04), Vector3(0.07, 0.15, -0.13), ec, {"emit": eg, "noshadow": true})
	if def.get("snout", false):
		part(head, "box", Vector3(0.14, 0.12, 0.22), Vector3(0, 0.07, -0.2), skin.darkened(0.1), {})
		part(head, "prism", Vector3(0.1, 0.12, 0.08), Vector3(-0.1, 0.34, 0.0), skin.darkened(0.2), {})
		part(head, "prism", Vector3(0.1, 0.12, 0.08), Vector3(0.1, 0.34, 0.0), skin.darkened(0.2), {})
	if def.get("fangs", false):
		part(head, "cone", Vector3(0.03, 0.07, 0.03), Vector3(-0.04, 0.02, -0.14), Color(0.95, 0.95, 0.9), {"top": 1.0, "rot": Vector3(PI, 0, 0)})
		part(head, "cone", Vector3(0.03, 0.07, 0.03), Vector3(0.04, 0.02, -0.14), Color(0.95, 0.95, 0.9), {"rot": Vector3(PI, 0, 0)})
	if def.has("hair"):
		part(head, "sphere", Vector3(0.33, 0.28, 0.33), Vector3(0, 0.2, 0.03), _c(def, "hair", "#222222"), {})
		if def.get("hair_long", false):
			part(head, "box", Vector3(0.28, 0.4, 0.1), Vector3(0, -0.02, 0.15), _c(def, "hair", "#222222"), {})
	if def.get("horns", false):
		var hc = Color(0.85, 0.8, 0.7) if not def.get("antlers", false) else Color(0.7, 0.65, 0.55)
		part(head, "cone", Vector3(0.07, 0.3, 0.07), Vector3(-0.12, 0.38, 0), hc, {"rot": Vector3(0, 0, 0.45)})
		part(head, "cone", Vector3(0.07, 0.3, 0.07), Vector3(0.12, 0.38, 0), hc, {"rot": Vector3(0, 0, -0.45)})
	if def.get("hat", false):
		part(head, "cyl", Vector3(0.5, 0.03, 0.5), Vector3(0, 0.26, 0), Color(0.05, 0.04, 0.04), {})
		part(head, "cyl", Vector3(0.26, 0.26, 0.26), Vector3(0, 0.4, 0), Color(0.05, 0.04, 0.04), {})
	if def.get("helm", false):
		part(head, "sphere", Vector3(0.36, 0.3, 0.36), Vector3(0, 0.2, 0), Color(0.45, 0.5, 0.52), {"metal": 0.5})
	if def.get("visor", false):
		part(head, "box", Vector3(0.3, 0.06, 0.05), Vector3(0, 0.14, -0.15), Color(1, 0.2, 0.2), {"emit": 4.0})
	if def.get("snakes", false):
		for i in 6:
			var a = float(i) / 6.0 * TAU
			part(head, "cyl", Vector3(0.04, 0.4, 0.04), Vector3(cos(a) * 0.17, 0.2, sin(a) * 0.17), Color(0.2, 0.5, 0.25), {"rot": Vector3(sin(a) * 0.9, 0, -cos(a) * 0.9)})
	if def.get("face_hands", false):
		part(head, "box", Vector3(0.08, 0.25, 0.04), Vector3(-0.1, 0.14, -0.16), skin, {})
		part(head, "box", Vector3(0.08, 0.25, 0.04), Vector3(0.1, 0.14, -0.16), skin, {})
	if def.get("wings", false):
		var wl = pivot(torso, Vector3(-0.1, 0.5, 0.15)); var wr = pivot(torso, Vector3(0.1, 0.5, 0.15))
		part(wl, "prism", Vector3(0.7, 0.5, 0.04), Vector3(-0.35, 0.1, 0), cloth.darkened(0.2), {"rot": Vector3(0, 0, PI / 2)})
		part(wr, "prism", Vector3(0.7, 0.5, 0.04), Vector3(0.35, 0.1, 0), cloth.darkened(0.2), {"rot": Vector3(0, 0, -PI / 2)})
		rig.parts.wingL = wl; rig.parts.wingR = wr
	if def.get("tail", false):
		part(torso, "cone", Vector3(0.05, 0.6, 0.05), Vector3(0, 0.0, 0.3), skin, {"rot": Vector3(1.2, 0, 0)})
	if def.has("cape"):
		part(torso, "box", Vector3(w * 1.1, 1.0, 0.04), Vector3(0, 0.1, 0.2 * fat), _c(def, "cape", "#220010"), {"rot": Vector3(0.12, 0, 0)})
	if def.get("fur", false):
		part(torso, "box", Vector3(w * 1.15, 0.3, 0.38 * fat), Vector3(0, 0.55, 0.0), skin.darkened(0.15), {})
	if def.get("stone", false):
		for i in 3:
			part(torso, "box", Vector3(0.03, 0.4, 0.31 * fat), Vector3(-0.2 + i * 0.2, 0.33, 0), Color(0.15, 0.15, 0.15), {})
	var armL = pivot(torso, Vector3(-w * 0.5 - 0.04, 0.58, 0)); var armR = pivot(torso, Vector3(w * 0.5 + 0.04, 0.58, 0))
	rig.parts.armL = armL; rig.parts.armR = armR
	for ar in [armL, armR]:
		part(ar, "box", Vector3(0.14, 0.62, 0.14) * (Vector3(0.8, 1, 0.8) if thin else Vector3.ONE), Vector3(0, -0.3, 0), cloth.lightened(0.05), {"emit": emit, "alpha": alpha})
		part(ar, "box", Vector3(0.13, 0.14, 0.13), Vector3(0, -0.65, 0), skin, {"alpha": alpha})
		if def.get("claws", false):
			for k in 3:
				part(ar, "cone", Vector3(0.025, 0.16, 0.025), Vector3(-0.04 + k * 0.04, -0.78, -0.03), Color(0.9, 0.88, 0.8), {"rot": Vector3(PI, 0, 0)})
	var hand = pivot(armR, Vector3(0, -0.65, 0)); rig.parts.hand_r = hand
	var hand_l = pivot(armL, Vector3(0, -0.65, 0)); rig.parts.hand_l = hand_l
	var wp: String = def.get("weapon", "")
	if wp != "":
		rig.parts.weapon = hand
		weapon(hand, wp, Color(0.55, 0.55, 0.58), Color(0.35, 0.25, 0.15))
	if def.get("lantern", false):
		var lan = part(hand_l, "box", Vector3(0.14, 0.2, 0.14), Vector3(0, -0.15, -0.05), Color(1.0, 0.7, 0.3), {"emit": 4.0})
	rig.stoop = def.get("stoop", 0.0)
	rig.arms_out = def.get("arms_out", false)
	if ghost:
		pass

static func _quad(rig: Rig, def: Dictionary) -> void:
	var skin = _c(def, "skin", "#554433")
	var ghost: bool = def.get("ghost", false)
	var alpha = 0.55 if ghost else 1.0
	var emit = 0.6 if ghost else 0.0
	var body = pivot(rig, Vector3(0, 0.55, 0)); rig.parts.body = body; rig.parts.body_y = 0.55
	part(body, "box", Vector3(0.5, 0.45, 1.0), Vector3(0, 0, 0), skin, {"alpha": alpha, "emit": emit})
	part(body, "box", Vector3(0.52, 0.3, 0.45), Vector3(0, 0.2, -0.25), skin.darkened(0.15), {"alpha": alpha})
	var head = pivot(body, Vector3(0, 0.22, -0.6)); rig.parts.head = head
	part(head, "box", Vector3(0.34, 0.32, 0.36), Vector3(0, 0, 0), skin.lightened(0.05), {"alpha": alpha, "emit": emit})
	if def.get("snout", false):
		part(head, "box", Vector3(0.2, 0.17, 0.3), Vector3(0, -0.05, -0.3), skin.darkened(0.12), {"alpha": alpha})
		part(head, "prism", Vector3(0.1, 0.14, 0.06), Vector3(-0.11, 0.2, 0.05), skin.darkened(0.2), {})
		part(head, "prism", Vector3(0.1, 0.14, 0.06), Vector3(0.11, 0.2, 0.05), skin.darkened(0.2), {})
		part(head, "cone", Vector3(0.03, 0.08, 0.03), Vector3(-0.05, -0.15, -0.38), Color(0.95, 0.95, 0.9), {"rot": Vector3(PI, 0, 0)})
		part(head, "cone", Vector3(0.03, 0.08, 0.03), Vector3(0.05, -0.15, -0.38), Color(0.95, 0.95, 0.9), {"rot": Vector3(PI, 0, 0)})
	var ec = _c(def, "eyes", "#ffd040")
	part(head, "sphere", Vector3(0.06, 0.05, 0.04), Vector3(-0.09, 0.06, -0.19), ec, {"emit": 3.5, "noshadow": true})
	part(head, "sphere", Vector3(0.06, 0.05, 0.04), Vector3(0.09, 0.06, -0.19), ec, {"emit": 3.5, "noshadow": true})
	if def.get("antlers", false):
		var ac = Color(0.75, 0.7, 0.6)
		for sgn in [-1, 1]:
			part(head, "cyl", Vector3(0.06, 0.8, 0.06), Vector3(sgn * 0.15, 0.55, 0.05), ac, {"rot": Vector3(0, 0, -sgn * 0.5)})
			part(head, "cyl", Vector3(0.04, 0.5, 0.04), Vector3(sgn * 0.4, 0.8, 0.0), ac, {"rot": Vector3(0.3, 0, -sgn * 0.1)})
			part(head, "cyl", Vector3(0.04, 0.5, 0.04), Vector3(sgn * 0.55, 0.6, -0.1), ac, {"rot": Vector3(-0.3, 0, -sgn * 0.9)})
	if def.get("moss", false):
		part(body, "box", Vector3(0.55, 0.12, 0.7), Vector3(0, 0.3, 0.1), Color(0.15, 0.3, 0.12), {})
	for n in ["legFL", "legFR", "legBL", "legBR"]:
		var fx = -0.2 if n.ends_with("L") else 0.2
		var fz = -0.35 if n.begins_with("legF") else 0.35
		var lg = pivot(body, Vector3(fx, -0.15, fz)); rig.parts[n] = lg
		part(lg, "box", Vector3(0.13, 0.55, 0.14), Vector3(0, -0.27, 0), skin.darkened(0.2), {"alpha": alpha})
	var tail = pivot(body, Vector3(0, 0.1, 0.5)); rig.parts.tail = tail
	part(tail, "cone", Vector3(0.12, 0.5, 0.12), Vector3(0, -0.05, 0.22), skin.darkened(0.1), {"rot": Vector3(-1.2, 0, 0)})

static func _floater(rig: Rig, def: Dictionary) -> void:
	var skin = _c(def, "skin", "#aabbcc")
	var cloth = _c(def, "cloth", "#667788")
	var ghost: bool = def.get("ghost", false)
	var shade: bool = def.get("shade", false)
	var alpha = 0.6 if ghost else 1.0
	var emit = 0.8 if ghost else 0.0
	var body = pivot(rig, Vector3(0, 1.2, 0)); rig.parts.body = body; rig.parts.body_y = 1.2
	part(body, "cone", Vector3(0.55, 1.2, 0.55), Vector3(0, -0.2, 0), cloth, {"alpha": alpha, "emit": emit, "rot": Vector3(PI, 0, 0)})
	part(body, "sphere", Vector3(0.3, 0.34, 0.3), Vector3(0, 0.55, 0), skin, {"alpha": alpha, "emit": emit})
	var ec = _c(def, "eyes", "#ffffff")
	part(body, "sphere", Vector3(0.06, 0.07, 0.04), Vector3(-0.07, 0.58, -0.13), ec, {"emit": 4.0, "noshadow": true})
	part(body, "sphere", Vector3(0.06, 0.07, 0.04), Vector3(0.07, 0.58, -0.13), ec, {"emit": 4.0, "noshadow": true})
	if def.has("hair"):
		part(body, "box", Vector3(0.36, 0.7, 0.12), Vector3(0, 0.3, 0.12), _c(def, "hair", "#cccccc"), {"alpha": alpha, "emit": emit})
	var armL = pivot(body, Vector3(-0.28, 0.3, 0)); var armR = pivot(body, Vector3(0.28, 0.3, 0))
	rig.parts.armL = armL; rig.parts.armR = armR
	for ar in [armL, armR]:
		part(ar, "box", Vector3(0.1, 0.6, 0.1), Vector3(0, -0.3, 0), skin, {"alpha": alpha, "emit": emit})
	if def.get("wings", false):
		var wl = pivot(body, Vector3(-0.15, 0.3, 0.1)); var wr = pivot(body, Vector3(0.15, 0.3, 0.1))
		part(wl, "prism", Vector3(1.0, 0.7, 0.04), Vector3(-0.5, 0, 0), cloth.darkened(0.3), {"rot": Vector3(0, 0, PI / 2)})
		part(wr, "prism", Vector3(1.0, 0.7, 0.04), Vector3(0.5, 0, 0), cloth.darkened(0.3), {"rot": Vector3(0, 0, -PI / 2)})
		rig.parts.wingL = wl; rig.parts.wingR = wr
	rig.floaty = true

static func _blob(rig: Rig, def: Dictionary) -> void:
	var skin = _c(def, "skin", "#884455")
	var body = pivot(rig, Vector3(0, 0.0, 0)); rig.parts.body = body
	var tall: bool = def.get("tall", false)
	part(body, "sphere", Vector3(1.6, 1.4 if not tall else 2.6, 1.6), Vector3(0, 0.7 if not tall else 1.2, 0), skin, {"rough": 0.4})
	var ec = _c(def, "eyes", "#ffe0a0")
	for i in 3:
		part(body, "sphere", Vector3(0.26, 0.26, 0.2), Vector3(-0.4 + i * 0.4, 1.0 + (i % 2) * 0.25, -0.72), ec, {"emit": 3.0, "noshadow": true})
		part(body, "sphere", Vector3(0.08, 0.1, 0.05), Vector3(-0.4 + i * 0.4, 1.0 + (i % 2) * 0.25, -0.84), Color.BLACK, {})
	for i in 6:
		var a = float(i) / 6.0 * TAU
		var t = pivot(body, Vector3(cos(a) * 0.6, 0.3, sin(a) * 0.6)); rig.parts["tent%d" % i] = t
		part(t, "cone", Vector3(0.22, 1.1, 0.22), Vector3(cos(a) * 0.25, 0.4, sin(a) * 0.25), skin.darkened(0.2), {"rot": Vector3(sin(a) * 0.6, 0, -cos(a) * 0.6)})
	if def.get("maw", false):
		var m = pivot(body, Vector3(0, 0.55, -0.78)); rig.parts.maw = m
		part(m, "box", Vector3(1.0, 0.8, 0.2), Vector3(0, 0, 0), Color(0.15, 0.02, 0.04), {"emit": 0.6})
		for i in 7:
			part(m, "cone", Vector3(0.1, 0.24, 0.1), Vector3(-0.42 + i * 0.14, 0.38, -0.08), Color(0.9, 0.88, 0.8), {"rot": Vector3(PI, 0, 0)})
			part(m, "cone", Vector3(0.1, 0.24, 0.1), Vector3(-0.42 + i * 0.14, -0.38, -0.08), Color(0.9, 0.88, 0.8), {})

static func _swarm(rig: Rig, def: Dictionary) -> void:
	for i in 7:
		var bat = Node3D.new()
		rig.add_child(bat)
		var wl = pivot(bat, Vector3(-0.04, 0, 0)); var wr = pivot(bat, Vector3(0.04, 0, 0))
		part(wl, "prism", Vector3(0.28, 0.14, 0.02), Vector3(-0.14, 0, 0), _c(def, "skin", "#201820"), {"rot": Vector3(0, 0, PI / 2)})
		part(wr, "prism", Vector3(0.28, 0.14, 0.02), Vector3(0.14, 0, 0), _c(def, "skin", "#201820"), {"rot": Vector3(0, 0, -PI / 2)})
		part(bat, "sphere", Vector3(0.1, 0.1, 0.12), Vector3.ZERO, Color(0.12, 0.08, 0.1), {})
		part(bat, "sphere", Vector3(0.025, 0.025, 0.02), Vector3(0, 0.03, -0.06), Color(1, 0.1, 0.1), {"emit": 3.0})
		rig.swarm.append(bat)

static func _mimic(rig: Rig, def: Dictionary) -> void:
	var wood = Color(0.35, 0.22, 0.1)
	var body = pivot(rig, Vector3.ZERO); rig.parts.body = body
	part(body, "box", Vector3(1.0, 0.5, 0.65), Vector3(0, 0.25, 0), wood, {})
	part(body, "box", Vector3(1.04, 0.08, 0.69), Vector3(0, 0.1, 0), Color(0.5, 0.45, 0.2), {"metal": 0.5})
	var lid = pivot(body, Vector3(0, 0.5, 0.32)); rig.parts.lid = lid
	part(lid, "box", Vector3(1.0, 0.18, 0.65), Vector3(0, 0.09, -0.32), wood.lightened(0.05), {})
	part(lid, "box", Vector3(0.12, 0.12, 0.05), Vector3(0, 0.0, -0.66), Color(0.8, 0.7, 0.2), {"emit": 0.5})
	for i in 5:
		part(lid, "cone", Vector3(0.09, 0.2, 0.09), Vector3(-0.4 + i * 0.2, -0.05, -0.55), Color(0.95, 0.93, 0.85), {"rot": Vector3(PI, 0, 0)})
		part(body, "cone", Vector3(0.09, 0.2, 0.09), Vector3(-0.4 + i * 0.2, 0.55, -0.28), Color(0.95, 0.93, 0.85), {})
	part(body, "sphere", Vector3(0.12, 0.12, 0.08), Vector3(-0.2, 0.45, -0.1), Color(1, 0.1, 0.1), {"emit": 3.0})
	part(body, "sphere", Vector3(0.12, 0.12, 0.08), Vector3(0.2, 0.45, -0.1), Color(1, 0.1, 0.1), {"emit": 3.0})
	rig.parts.open = 0.0

# ------------------------------------------------------------------ weapons (hand at origin, blade along +Y)
static func weapon(parent: Node3D, vis: String, metal: Color, wood: Color, glow: Color = Color(0, 0, 0, 0)) -> Node3D:
	var root = Node3D.new()
	root.name = "wp"
	parent.add_child(root)
	root.rotation = Vector3(-PI / 2 + 0.3, 0, 0)  # blade forward-up
	var steel = metal
	var was := _suppress
	var wsc: PackedScene = model_scene("wp_" + vis) if use_authored else null
	_suppress = wsc != null
	match vis_base(vis):
		"club":
			part(root, "cyl", Vector3(0.1, 0.8, 0.1), Vector3(0, 0.25, 0), wood, {"top": 1.8})
			part(root, "sphere", Vector3(0.2, 0.2, 0.2), Vector3(0, 0.7, 0), Color(0.85, 0.82, 0.72), {})
		"maul":
			part(root, "cyl", Vector3(0.07, 1.1, 0.07), Vector3(0, 0.3, 0), wood, {})
			part(root, "box", Vector3(0.28, 0.3, 0.55), Vector3(0, 0.85, 0), Color(0.45, 0.45, 0.5), {})
		"gate":
			part(root, "box", Vector3(0.1, 1.4, 0.1), Vector3(0, 0.4, 0), wood, {})
			part(root, "box", Vector3(0.9, 0.9, 0.12), Vector3(0, 1.15, 0), Color(0.4, 0.34, 0.26), {})
		"sword", "greatsword":
			var L = 0.95 if vis_base(vis) == "sword" else 1.4
			part(root, "box", Vector3(0.08 if vis_base(vis) == "sword" else 0.13, L, 0.02), Vector3(0, 0.15 + L / 2, 0), steel, {"metal": 0.8, "rough": 0.3})
			part(root, "box", Vector3(0.3, 0.05, 0.06), Vector3(0, 0.15, 0), Color(0.4, 0.3, 0.15), {})
			part(root, "cyl", Vector3(0.05, 0.25, 0.05), Vector3(0, 0.0, 0), wood, {})
		"staff", "rod":
			part(root, "cyl", Vector3(0.05, 1.7, 0.05), Vector3(0, 0.4, 0), wood, {})
			part(root, "sphere", Vector3(0.16, 0.16, 0.16), Vector3(0, 1.3, 0), Color(1.0, 0.5, 0.15) if vis_base(vis) == "staff" else Color(0.6, 0.8, 1.0), {"emit": 2.5})
		"cross":
			part(root, "box", Vector3(0.06, 0.55, 0.06), Vector3(0, 0.25, 0), Color(0.6, 0.6, 0.62), {"metal": 0.7})
			part(root, "box", Vector3(0.3, 0.06, 0.06), Vector3(0, 0.42, 0), Color(0.6, 0.6, 0.62), {"metal": 0.7})
		"mace":
			part(root, "cyl", Vector3(0.06, 0.7, 0.06), Vector3(0, 0.2, 0), wood, {})
			part(root, "sphere", Vector3(0.24, 0.24, 0.24), Vector3(0, 0.65, 0), steel, {"metal": 0.7})
		"sling":
			part(root, "cyl", Vector3(0.025, 0.5, 0.025), Vector3(0, 0.1, 0), Color(0.7, 0.6, 0.45), {})
			part(root, "box", Vector3(0.09, 0.06, 0.1), Vector3(0, 0.38, 0), Color(0.5, 0.4, 0.3), {})
			part(root, "sphere", Vector3(0.08, 0.08, 0.08), Vector3(0, 0.45, 0), Color(0.6, 0.6, 0.55), {})
		"crossbow":
			root.rotation = Vector3(-PI / 2, 0, 0)
			part(root, "box", Vector3(0.06, 0.5, 0.08), Vector3(0, 0.2, 0), wood, {})
			part(root, "box", Vector3(0.5, 0.04, 0.05), Vector3(0, 0.42, 0), steel, {})
		"pistol":
			root.rotation = Vector3(-PI / 2, 0, 0)
			part(root, "box", Vector3(0.05, 0.4, 0.06), Vector3(0, 0.2, 0), Color(0.3, 0.3, 0.34), {"metal": 0.7})
			part(root, "box", Vector3(0.06, 0.18, 0.08), Vector3(0, -0.04, 0.05), wood, {"rot": Vector3(0.4, 0, 0)})
		"musket":
			root.rotation = Vector3(-PI / 2, 0, 0)
			part(root, "box", Vector3(0.05, 1.1, 0.05), Vector3(0, 0.5, 0), Color(0.3, 0.3, 0.34), {"metal": 0.7})
			part(root, "box", Vector3(0.08, 0.4, 0.1), Vector3(0, -0.1, 0.03), wood, {})
		"scythe", "sickle":
			var l2 = 1.9 if vis_base(vis) == "scythe" else 0.6
			part(root, "cyl", Vector3(0.05, l2, 0.05), Vector3(0, l2 * 0.3, 0), wood, {})
			var by = l2 * 0.3 + l2 / 2.0
			part(root, "box", Vector3(0.6 if vis_base(vis) == "scythe" else 0.3, 0.05, 0.02), Vector3(-0.3 if vis_base(vis) == "scythe" else -0.15, by, 0), steel, {"metal": 0.8, "rot": Vector3(0, 0, -0.25)})
			part(root, "box", Vector3(0.25, 0.05, 0.02), Vector3(-0.62 if vis_base(vis) == "scythe" else -0.3, by - 0.08, 0), steel, {"metal": 0.8, "rot": Vector3(0, 0, -0.9)})
		"bow":
			root.rotation = Vector3(0, 0, 0)
			part(root, "box", Vector3(0.04, 0.5, 0.04), Vector3(0, 0.1, 0), Color(0.1, 0.1, 0.12), {"rot": Vector3(0, 0, 0.3)})
			part(root, "box", Vector3(0.04, 0.5, 0.04), Vector3(0, 0.55, 0), Color(0.1, 0.1, 0.12), {"rot": Vector3(0, 0, -0.3)})
		"shovel":
			part(root, "cyl", Vector3(0.05, 1.0, 0.05), Vector3(0, 0.3, 0), wood, {})
			part(root, "box", Vector3(0.22, 0.3, 0.03), Vector3(0, 0.88, 0), steel, {})
		"axe":
			part(root, "cyl", Vector3(0.05, 0.9, 0.05), Vector3(0, 0.25, 0), wood, {})
			part(root, "box", Vector3(0.3, 0.3, 0.04), Vector3(0.12, 0.65, 0), steel, {"metal": 0.6})
		_:
			part(root, "box", Vector3(0.06, 0.8, 0.06), Vector3(0, 0.3, 0), wood, {})
	_suppress = was
	if wsc != null:
		_attach_simple(root, wsc)
	return root

static var _vis_base_cache := {}
## v0.6 relic items carry their own mesh id (`vis` = unique id); grip pose and primitive fallback follow the base item's vis.
static func vis_base(vis: String) -> String:
	if _vis_base_cache.is_empty():
		var I: Dictionary = Data.items
		for k in I.get("uniques", {}):
			var u: Dictionary = I.uniques[k]
			if u.has("vis") and I.bases.has(u.get("base", "")): _vis_base_cache[String(u.vis)] = String(I.bases[u.base].vis)
		_vis_base_cache["_"] = "_"
	return _vis_base_cache.get(vis, vis)

## Off-hand items go on the left hand.
static func offhand(parent: Node3D, vis: String) -> Node3D:
	var root = Node3D.new()
	root.name = "oh"
	parent.add_child(root)
	var osc: PackedScene = model_scene("oh_" + vis) if use_authored else null
	_suppress = osc != null
	match vis_base(vis):
		"shield_round":
			root.rotation = Vector3(0, PI / 2, 0)
			part(root, "cyl", Vector3(0.7, 0.08, 0.7), Vector3(0, -0.1, -0.1), Color(0.5, 0.35, 0.2), {"rot": Vector3(PI / 2, 0, 0)})
			part(root, "sphere", Vector3(0.18, 0.18, 0.12), Vector3(0, -0.1, -0.15), Color(0.7, 0.7, 0.72), {"metal": 0.7})
			root.position = Vector3(-0.1, 0, 0)
		"shield_tower":
			root.rotation = Vector3(0, PI / 2, 0)
			part(root, "box", Vector3(0.6, 1.1, 0.08), Vector3(0, -0.1, -0.1), Color(0.4, 0.4, 0.45), {"metal": 0.4})
			part(root, "box", Vector3(0.1, 1.0, 0.1), Vector3(0, -0.1, -0.14), Color(0.8, 0.7, 0.3), {"metal": 0.5})
			root.position = Vector3(-0.1, 0, 0)
		"lantern", "torch":
			part(root, "cyl", Vector3(0.05, 0.5, 0.05), Vector3(0, 0.1, 0), Color(0.3, 0.2, 0.1), {})
			part(root, "sphere", Vector3(0.18, 0.22, 0.18), Vector3(0, 0.4, 0), Color(1.0, 0.6, 0.2), {"emit": 3.5})
		"book":
			part(root, "box", Vector3(0.25, 0.04, 0.32), Vector3(0, -0.05, -0.1), Color(0.3, 0.1, 0.1), {})
		"spyglass":
			part(root, "cyl", Vector3(0.07, 0.4, 0.07), Vector3(0, -0.05, -0.2), Color(0.7, 0.55, 0.2), {"rot": Vector3(PI / 2, 0, 0), "metal": 0.8})
		"rosary":
			for i in 7:
				part(root, "sphere", Vector3(0.05, 0.05, 0.05), Vector3(0, -0.05 - i * 0.045, 0.02 * sin(i)), Color(0.2, 0.2, 0.22), {"metal": 0.6})
			part(root, "box", Vector3(0.04, 0.12, 0.02), Vector3(0, -0.4, 0), Color(0.7, 0.7, 0.7), {})
		"scales":
			part(root, "cyl", Vector3(0.02, 0.4, 0.02), Vector3(0, 0.1, 0), Color(0.6, 0.6, 0.6), {})
			part(root, "box", Vector3(0.4, 0.02, 0.02), Vector3(0, 0.3, 0), Color(0.6, 0.6, 0.6), {})
			part(root, "cyl", Vector3(0.12, 0.01, 0.12), Vector3(-0.2, 0.1, 0), Color(0.8, 0.75, 0.5), {})
			part(root, "cyl", Vector3(0.12, 0.01, 0.12), Vector3(0.2, 0.18, 0), Color(0.8, 0.75, 0.5), {})
		_:
			part(root, "box", Vector3(0.1, 0.1, 0.1), Vector3.ZERO, Color.GRAY, {})
	_suppress = false
	if osc != null:
		_attach_simple(root, osc)
	return root


# ------------------------------------------------------------------ authored meshes (tools/blender/gen_creatures.py -> art/models/<id>.glb)
## Each glb holds one mesh per rig pivot, modelled in that pivot's local space, so a mesh drops straight under its pivot
## and the existing pivot animation drives it. Vertex colours carry the baked albedo/AO; alpha carries gloss.
static var use_authored := true
## v0.95 Ashen proportions: head scale on the head pivot of authored humanoids (hero a touch larger for the chase camera).
const HEAD_S := 1.2
const HERO_HEAD_S := 1.24
const CREATURE_HEAD_S := 1.18
const CREATURE_ARM_S := Vector3(1.1, 1.17, 1.1)
static var _suppress := false
static var _scene_cache := {}
static var _id_by_hash := {}
static var _cmat_cache := {}
const MODEL_DIR := "res://art/models/"
const SH_CHAR := preload("res://shaders/character.gdshader")
const SH_GHOST := preload("res://shaders/character_ghost.gdshader")
const SH_GLOW := preload("res://shaders/character_glow.gdshader")
const SH_OUTLINE := preload("res://shaders/character_outline.gdshader")

static func model_scene(id: String) -> PackedScene:
	if _scene_cache.has(id): return _scene_cache[id]
	var p := MODEL_DIR + id + ".glb"
	var s: PackedScene = null
	if ResourceLoader.exists(p):
		s = load(p) as PackedScene
	_scene_cache[id] = s
	return s

## Which authored model a model-def belongs to. Call sites pass only the def, so creatures/bosses are matched by content.
static func resolve_id(def: Dictionary) -> String:
	if def.has("id"):
		var did := String(def.id)
		# v0.9 kindred: npc_<sid>_road / npc_<sid>_road5 fall back to the refuge model when the glb is missing
		if did.begins_with("npc_") and (did.ends_with("_road") or did.ends_with("_road5")) and model_scene(did) == null:
			var base := did.substr(0, did.rfind("_"))
			if did.ends_with("_road5") and model_scene(base + "_road") != null: return base + "_road"
			return base
		return did
	if _id_by_hash.is_empty():
		for k in Data.creatures:
			if Data.creatures[k].has("model"): _id_by_hash[Data.creatures[k].model.hash()] = k
		for k in Data.bosses:
			if Data.bosses[k].has("model"): _id_by_hash[Data.bosses[k].model.hash()] = k
	var h := def.hash()
	if _id_by_hash.has(h): return _id_by_hash[h]
	if def.get("skin", "") == "#c8a888":
		for sid in Data.survivors:
			if Data.survivors[sid].get("color", "") == def.get("cloth", ""):
				# v0.9 kindred: at bond rank 5 the survivor wears their sash and keepsake at home too
				if not Game.profile.is_empty() and Kindred.rank(sid) >= 5 and model_scene("npc_%s_home5" % sid) != null: return "npc_%s_home5" % sid
				return "npc_" + sid
	if def.get("stone", false) and def.get("skin", "") == "#8a8a86": return "shrine_statue"
	return ""

## Shared materials: "body"/"cloth" (wrap-lit, rim, ink outline), "metal" (glossier), "glow" (emissive eyes, lanterns).
static func char_mat(kind: String, def: Dictionary = {}, tint: Color = Color.WHITE) -> Material:
	var ghost: bool = def.get("ghost", false)
	if kind != "glow": kind = "body"
	var key := "%s|%s|%s|%s" % [kind, ghost, tint.to_html(), def.get("stone", false)]
	if _cmat_cache.has(key): return _cmat_cache[key]
	var m := ShaderMaterial.new()
	if kind == "glow":
		m.shader = SH_GLOW
		m.set_shader_parameter("energy", 3.2)
		m.set_shader_parameter("tint", tint)
	else:
		m.shader = SH_GHOST if ghost else SH_CHAR
		m.set_shader_parameter("tint", tint)
		if kind == "metal":
			m.set_shader_parameter("metal", 0.75); m.set_shader_parameter("rough_base", 0.55); m.set_shader_parameter("gloss_mul", 1.0)
		if def.get("stone", false):
			m.set_shader_parameter("wrap", 0.3); m.set_shader_parameter("rim_strength", 0.18)
		if ghost:
			m.set_shader_parameter("alpha_mul", 0.6); m.set_shader_parameter("ghost_glow", 0.55)
			m.set_shader_parameter("rim_color", Color(0.7, 0.9, 1.0)); m.set_shader_parameter("rim_strength", 1.2)
		else:
			var ol := ShaderMaterial.new(); ol.shader = SH_OUTLINE
			m.next_pass = ol
	_cmat_cache[key] = m
	return m

static func _surface_kind(mesh: Mesh, i: int) -> String:
	var sm := mesh.surface_get_material(i)
	var nm := ""
	if sm: nm = sm.resource_name
	if nm == "": nm = mesh.surface_get_name(i)
	for k in ["glow", "metal", "cloth", "ghost"]:
		if nm.begins_with(k): return k
	return "body"

static func _dress_mesh(mi: MeshInstance3D, def: Dictionary, tint: Color = Color.WHITE) -> void:
	var glow_only := true
	for i in mi.mesh.get_surface_count():
		var k := _surface_kind(mi.mesh, i)
		if k != "glow": glow_only = false
		mi.set_surface_override_material(i, char_mat(k, def, tint if k != "glow" else Color.WHITE))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (glow_only or def.get("ghost", false)) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static func _pivot_for(rig: Rig, nm: String) -> Node3D:
	var t = rig.parts.get(nm)
	if t is Node3D: return t
	if nm.ends_with("_gear"):
		t = rig.parts.get(nm.trim_suffix("_gear"))
		if t is Node3D: return t
	return null

static func attach_authored(rig: Rig, sc: PackedScene, def: Dictionary) -> void:
	var inst := sc.instantiate()
	var found: Array = inst.find_children("*", "MeshInstance3D", true, false)
	if rig.kind == "swarm":
		var proto := {}
		for mi in found: proto[String(mi.name)] = mi
		for bat in rig.swarm:
			for pair in [["bat", bat], ["bat_wl", bat.get_child(0)], ["bat_wr", bat.get_child(1)]]:
				if proto.has(pair[0]):
					var mi2: MeshInstance3D = proto[pair[0]].duplicate()
					pair[1].add_child(mi2); mi2.transform = Transform3D.IDENTITY
					_dress_mesh(mi2, def); rig.meshes.append(mi2)
		inst.free()
		return
	for mi in found:
		var nm := String(mi.name)
		var target := _pivot_for(rig, nm)
		if target == null and nm == "cape" and rig.parts.get("torso") is Node3D:
			# cape gets its own pivot at the shoulders so the rig can swing it
			target = pivot(rig.parts.torso, Vector3(0, 0.57, 0.18))
			rig.parts.cape = target
		if target == null and nm.begins_with("skirt") and rig.parts.get("torso") is Node3D:
			# split skirt flaps hinge at the waist; Rig swings front/back with the leading/trailing leg
			target = pivot(rig.parts.torso, Vector3(0, 0.15, 0))
			rig.parts[nm] = target
		if target == null: target = rig
		mi.get_parent().remove_child(mi)
		mi.owner = null
		target.add_child(mi)
		mi.transform = Transform3D.IDENTITY
		_dress_mesh(mi, def)
		rig.meshes.append(mi)
		if nm.ends_with("_gear"): rig.set_meta(nm, mi)
	rig.set_meta("authored", true)
	inst.free()

## Weapons / off-hands / armour overlays: every mesh of the glb goes under one node.
static func _attach_simple(parent: Node3D, sc: PackedScene, tint: Color = Color.WHITE, tinted := false) -> Array:
	var inst := sc.instantiate()
	var out := []
	var rig := _find_rig(parent)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		mi.get_parent().remove_child(mi); mi.owner = null
		parent.add_child(mi); mi.transform = Transform3D.IDENTITY
		_dress_mesh(mi, {}, tint if tinted else Color.WHITE)
		if rig: rig.meshes.append(mi)
		out.append(mi)
	inst.free()
	return out

## Armour overlay glb (eq_<slot>_<fam>): meshes named after rig pivots, tinted by the item colour.
static func _attach_eq(rig: Rig, sc: PackedScene, tint: Color, holder: Callable) -> void:
	var inst := sc.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var target := _pivot_for(rig, String(mi.name))
		if target == null: continue
		var node: Node3D = holder.call(target)
		mi.get_parent().remove_child(mi); mi.owner = null
		node.add_child(mi); mi.transform = Transform3D.IDENTITY
		_dress_mesh(mi, {}, tint)
		rig.meshes.append(mi)
	inst.free()

# ------------------------------------------------------------------ the player: a humanoid whose equipment is visible
static func player_rig(class_id: String, equip: Dictionary, looks: Dictionary = {}) -> Rig:
	var cl: Dictionary = Data.classes[class_id]
	var o: Dictionary = cl.outfit
	var def = {"rig": "humanoid", "scale": 1.0, "skin": "#c8a080", "cloth": o.chest, "hair": cl.hair, "hair_long": o.get("hair_long", false), "eyes": "#201010", "id": "class_" + class_id}
	var rig = build(def)
	rig.scale = Vector3.ONE
	# heroic proportion: a slightly larger head reads better on a phone from the chase camera (gear scales with it)
	if rig.get_meta("authored", false) and rig.parts.get("head") is Node3D: rig.parts.head.scale = Vector3.ONE * HERO_HEAD_S
	dress(rig, class_id, equip, looks)
	return rig

## v0.6 appearance (Workshop transmog): what an equipped item looks like. `looks[slot]` may be
##  - a String: a base / unique / set-piece id, a set id ("s_judge"), an armour family ("plate") or a raw `vis` id;
##  - a Dictionary: any of {vis, fam, set, color} taken from the remembered item.
## Only the look changes (mesh, family, set overlay, colour); rarity glow and stats stay the equipped item's.
static func look_item(it, look) -> Variant:
	if it == null or look == null: return it
	var o: Dictionary = {}
	if look is Dictionary:
		for k in ["vis", "fam", "set", "color"]:
			if look.has(k): o[k] = look[k]
	elif look is String and String(look) != "":
		var s := String(look)
		var I: Dictionary = Data.items
		if I.sets.has(s): o = {"set": s}
		elif I.set_pieces.has(s): o = {"set": I.set_pieces[s].set, "fam": I.set_pieces[s].fam}
		elif I.uniques.has(s) or I.bases.has(s):
			var u: Dictionary = I.uniques.get(s, {})
			var b: String = u.get("base", s)
			if b.contains(":"):
				o = {"fam": b.split(":")[1], "unique_vis": u.get("vis", s)}
			elif I.bases.has(b):
				o = {"vis": u.get("vis", I.bases[b].vis)}
		elif I.armor.families.has(s): o = {"fam": s, "color": I.armor.families[s].color}
		else: o = {"vis": s}
	if o.is_empty(): return it
	var r: Dictionary = (it as Dictionary).duplicate()
	if not o.has("set"): r.erase("set")
	if o.has("fam") and not o.has("color") and Data.items.armor.families.has(o.fam): r["color"] = Data.items.armor.families[o.fam].color
	for k in o: r[k] = o[k]
	return r

## Relic set / unique armour overlay for a slot: eq_<slot>_<set> (or eq_<slot>_<vis> for a unique armour piece), real colours.
static func _relic_eq(slot: String, it) -> PackedScene:
	if it == null: return null
	if it.has("set"):
		var sc := model_scene("eq_%s_%s" % [slot, it.set])
		if sc != null: return sc
	var v := String(it.get("unique_vis", it.get("vis", "")))
	if v != "" and not v.begins_with("armor_"): return model_scene("eq_%s_%s" % [slot, v])
	return null

static func dress(rig: Rig, class_id: String, equip: Dictionary, looks: Dictionary = {}) -> void:
	if not looks.is_empty():
		var e2 := equip.duplicate()
		for slot in looks:
			if e2.get(slot) != null: e2[slot] = look_item(e2[slot], looks[slot])
		equip = e2
	# remove old equipment nodes
	for n in rig.get_meta("eq", []):
		if is_instance_valid(n):
			rig.meshes = rig.meshes.filter(func(m): return is_instance_valid(m) and not n.is_ancestor_of(m))
			n.get_parent().remove_child(n)
			n.queue_free()
	rig.set_meta("eq", [])
	var cl: Dictionary = Data.classes[class_id]
	var o: Dictionary = cl.outfit
	var torso: Node3D = rig.parts.torso; var head: Node3D = rig.parts.head
	var armL: Node3D = rig.parts.armL; var armR: Node3D = rig.parts.armR
	var legL: Node3D = rig.parts.legL; var legR: Node3D = rig.parts.legR
	var eq = func(parent: Node3D) -> Node3D:
		var n = Node3D.new(); parent.add_child(n)
		var lst: Array = rig.get_meta("eq"); lst.append(n); return n
	var authored: bool = rig.get_meta("authored", false)
	var glow = func(it) -> float:
		if it == null: return 0.0
		return {"normal": 0.0, "magic": 0.0, "rare": 0.15, "unique": 0.5, "set": 0.4}[it.rarity]
	# chest
	var ch = equip.get("chest")
	if ch != null:
		var node: Node3D = eq.call(torso)
		var col = Color.html(ch.get("color", "#666666")) if ch.has("color") else Color(0.5, 0.5, 0.5)
		col = col.lerp(Items.rarity_color(ch.rarity), 0.18 if ch.rarity != "normal" else 0.0)
		var fam: String = ch.get("fam", "cloth")
		var rsc: PackedScene = _relic_eq("chest", ch) if authored else null
		var csc: PackedScene = model_scene("eq_chest_" + fam) if (authored and rsc == null) else null
		if rsc != null:
			_attach_eq(rig, rsc, Color.WHITE, eq)
			fam = "_relic"
		elif csc != null:
			_attach_eq(rig, csc, col, eq)
			fam = "_authored"
		match fam:
			"cloth":
				part(node, "box", Vector3(0.54, 0.7, 0.34), Vector3(0, 0.3, 0), col, {})
				part(node, "box", Vector3(0.56, 0.5, 0.36), Vector3(0, -0.2, 0), col.darkened(0.15), {"rot": Vector3(0, 0, 0)})
			"hide":
				part(node, "box", Vector3(0.54, 0.62, 0.34), Vector3(0, 0.33, 0), col, {})
				part(node, "box", Vector3(0.6, 0.12, 0.34), Vector3(0, 0.02, 0), col.darkened(0.3), {})
				part(node, "box", Vector3(0.18, 0.14, 0.2), Vector3(-0.32, 0.6, 0), col.darkened(0.1), {})
			"mail":
				part(node, "box", Vector3(0.56, 0.66, 0.35), Vector3(0, 0.32, 0), col, {"metal": 0.6, "rough": 0.4})
				part(node, "sphere", Vector3(0.22, 0.2, 0.26), Vector3(-0.34, 0.6, 0), col.lightened(0.1), {"metal": 0.6})
				part(node, "sphere", Vector3(0.22, 0.2, 0.26), Vector3(0.34, 0.6, 0), col.lightened(0.1), {"metal": 0.6})
			"plate":
				part(node, "box", Vector3(0.6, 0.7, 0.38), Vector3(0, 0.33, 0), col, {"metal": 0.8, "rough": 0.3})
				part(node, "sphere", Vector3(0.3, 0.26, 0.32), Vector3(-0.38, 0.62, 0), col.lightened(0.1), {"metal": 0.8})
				part(node, "sphere", Vector3(0.3, 0.26, 0.32), Vector3(0.38, 0.62, 0), col.lightened(0.1), {"metal": 0.8})
				part(node, "box", Vector3(0.08, 0.5, 0.02), Vector3(0, 0.35, -0.2), col.lightened(0.25), {"metal": 0.8})
		if glow.call(ch) > 0.0 and fam != "_relic":
			part(node, "box", Vector3(0.05, 0.4, 0.02), Vector3(0, 0.35, -0.2), Items.rarity_color(ch.rarity), {"emit": 2.5 * glow.call(ch) * 4.0, "noshadow": true})
		if ch.rarity == "unique" and fam in ["cloth", "_authored"] and ch.get("fam", "cloth") == "cloth":
			part(node, "box", Vector3(0.5, 0.9, 0.04), Vector3(0, 0.1, 0.22), col.darkened(0.2), {"rot": Vector3(0.1, 0, 0)})
	# head
	var hd = equip.get("head")
	if hd != null:
		var node2: Node3D = eq.call(head)
		var hc = Color.html(hd.get("color", "#666666")).lerp(Items.rarity_color(hd.rarity), 0.15 if hd.rarity != "normal" else 0.0)
		var hfam: String = hd.get("fam", "cloth")
		var rhs: PackedScene = _relic_eq("head", hd) if authored else null
		var hsc: PackedScene = model_scene("eq_head_" + hfam) if (authored and rhs == null) else null
		if rhs != null:
			_attach_eq(rig, rhs, Color.WHITE, eq)
			hfam = "_relic"
		elif hsc != null:
			_attach_eq(rig, hsc, hc, eq)
			hfam = "_authored"
		if rig.has_meta("head_gear"): rig.get_meta("head_gear").visible = false
		match hfam:
			"cloth":
				part(node2, "cone", Vector3(0.42, 0.5, 0.42), Vector3(0, 0.3, 0.05), hc, {})
				part(node2, "box", Vector3(0.36, 0.3, 0.2), Vector3(0, 0.0, 0.12), hc.darkened(0.2), {})
			"hide":
				part(node2, "sphere", Vector3(0.38, 0.28, 0.38), Vector3(0, 0.22, 0.02), hc, {})
				part(node2, "cone", Vector3(0.06, 0.2, 0.06), Vector3(-0.15, 0.4, 0), Color(0.85, 0.8, 0.7), {"rot": Vector3(0, 0, 0.4)})
				part(node2, "cone", Vector3(0.06, 0.2, 0.06), Vector3(0.15, 0.4, 0), Color(0.85, 0.8, 0.7), {"rot": Vector3(0, 0, -0.4)})
			"mail":
				part(node2, "sphere", Vector3(0.38, 0.4, 0.38), Vector3(0, 0.15, 0.02), hc, {"metal": 0.6, "rough": 0.4})
				part(node2, "box", Vector3(0.06, 0.18, 0.03), Vector3(0, 0.1, -0.18), Color(0.05, 0.05, 0.05), {})
			"plate":
				part(node2, "box", Vector3(0.38, 0.44, 0.38), Vector3(0, 0.14, 0.02), hc, {"metal": 0.8, "rough": 0.3})
				part(node2, "box", Vector3(0.28, 0.05, 0.03), Vector3(0, 0.14, -0.2), Color(0.02, 0.02, 0.02), {})
				part(node2, "box", Vector3(0.05, 0.3, 0.3), Vector3(0, 0.42, 0.0), hc.lightened(0.2), {"metal": 0.8})
		if hd.rarity != "normal" and hd.rarity != "magic" and hfam != "_relic":
			part(node2, "sphere", Vector3(0.05, 0.05, 0.05), Vector3(0, 0.34, -0.12), Items.rarity_color(hd.rarity), {"emit": 4.0, "noshadow": true})
	elif authored:
		if rig.has_meta("head_gear"): rig.get_meta("head_gear").visible = true
	else:
		var oh: String = o.get("head", "none")
		var node3: Node3D = eq.call(head)
		var ocol = Color.html(o.chest).darkened(0.2)
		if oh == "hood":
			part(node3, "cone", Vector3(0.42, 0.46, 0.42), Vector3(0, 0.28, 0.05), ocol, {})
		elif oh == "helm":
			part(node3, "sphere", Vector3(0.36, 0.34, 0.36), Vector3(0, 0.2, 0.0), Color(0.45, 0.47, 0.5), {"metal": 0.6})
		elif oh == "hat":
			part(node3, "cyl", Vector3(0.5, 0.03, 0.5), Vector3(0, 0.28, 0), Color(0.22, 0.17, 0.12), {})
			part(node3, "cyl", Vector3(0.28, 0.2, 0.28), Vector3(0, 0.37, 0), Color(0.22, 0.17, 0.12), {})
	# hands
	var hn = equip.get("hands")
	if hn != null:
		var hcol = Color.html(hn.get("color", "#555555"))
		var rgs: PackedScene = _relic_eq("hands", hn) if authored else null
		var gsc: PackedScene = rgs if rgs != null else (model_scene("eq_hands_" + String(hn.fam)) if authored else null)
		if gsc != null:
			_attach_eq(rig, gsc, Color.WHITE if rgs != null else hcol, eq)
		for ar in ([] if gsc != null else [armL, armR]):
			var n4: Node3D = eq.call(ar)
			part(n4, "box", Vector3(0.18, 0.2, 0.18), Vector3(0, -0.62, 0), hcol, {"metal": 0.5 if hn.fam in ["mail", "plate"] else 0.0})
			if hn.fam in ["mail", "plate"]:
				part(n4, "box", Vector3(0.17, 0.28, 0.17), Vector3(0, -0.45, 0), hcol.darkened(0.1), {"metal": 0.5})
	# feet
	var ft = equip.get("feet")
	var fcol = Color.html(ft.get("color", "#444444")) if ft != null else Color.html(o.legs)
	var rfs: PackedScene = _relic_eq("feet", ft) if authored else null
	var fsc: PackedScene = rfs if rfs != null else (model_scene("eq_feet_" + String(ft.fam)) if (authored and ft != null) else null)
	if fsc != null:
		_attach_eq(rig, fsc, Color.WHITE if rfs != null else fcol, eq)
	for lg in ([] if authored else [legL, legR]):
		var n5: Node3D = eq.call(lg)
		part(n5, "box", Vector3(0.2, 0.3, 0.24), Vector3(0, -0.8, -0.02), fcol.darkened(0.1), {"metal": 0.5 if (ft != null and ft.fam in ["mail", "plate"]) else 0.0})
		if ft == null:
			part(n5, "box", Vector3(0.19, 0.55, 0.21), Vector3(0, -0.3, 0), Color.html(o.legs), {})
	# amulet
	var am = equip.get("amulet")
	if am != null:
		var n6: Node3D = eq.call(torso)
		part(n6, "sphere", Vector3(0.09, 0.09, 0.05), Vector3(0, 0.62, -0.17), Items.rarity_color(am.rarity), {"emit": 3.0, "noshadow": true})
	# weapons
	var wp = equip.get("weapon")
	if wp != null:
		var n7: Node3D = eq.call(rig.parts.hand_r)
		var wc = Color(0.7, 0.7, 0.75)
		weapon(n7, wp.vis, wc, Color(0.38, 0.26, 0.14))
		if wp.rarity in ["rare", "unique", "set"]:
			part(n7, "sphere", Vector3(0.06, 0.06, 0.06), Vector3(0, 0.0, -0.05), Items.rarity_color(wp.rarity), {"emit": 4.0, "noshadow": true})
		rig.parts.weapon = n7
	var oh2 = equip.get("offhand")
	if oh2 != null:
		var n8: Node3D = eq.call(rig.parts.hand_l)
		offhand(n8, oh2.vis)
	_heroize(rig)

# ------------------------------------------------------------------ hero readability (the player is on screen 100% of the time)
## Visual layer for the player's meshes: the player's own lantern skips them as shadow casters (no giant self-shadow wedge).
const HERO_LAYER := 1 << 19
static var _hero_cache := {}

## Player meshes get a stronger cool rim + camera-side fill so the silhouette reads against dark woods from the back camera.
static func _heroize(rig: Rig) -> void:
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		mi.layers = HERO_LAYER
		for i in (mi.mesh.get_surface_count() if mi.mesh else 0):
			var m: Material = mi.get_surface_override_material(i)
			if m == null: m = mi.material_override
			if m is ShaderMaterial and (m as ShaderMaterial).shader == SH_CHAR:
				if not _hero_cache.has(m):
					var h: ShaderMaterial = m.duplicate()
					h.set_shader_parameter("moon_rim_strength", 1.0)
					h.set_shader_parameter("rim_width", 2.4)
					h.set_shader_parameter("rim_strength", 0.7)
					h.set_shader_parameter("cam_fill", 0.22)
					h.set_shader_parameter("lift", Color(0.06, 0.078, 0.09))
					h.set_shader_parameter("back_light", 0.9)
					_hero_cache[m] = h
				if mi.get_surface_override_material(i) != null: mi.set_surface_override_material(i, _hero_cache[m])
				else: mi.material_override = _hero_cache[m]


# ------------------------------------------------------------------ round 4: one skinned draw per rig
## Collapse every authored mesh of a rig (all pivots, enemy weapons) into ONE skinned MeshInstance3D:
## surface 0 = all body/cloth/metal parts (one shared material, zones in UV.x), surface 1 = glow (eyes, lanterns) if any.
## A Skeleton3D mirrors the pivot hierarchy (one rigid bone per pivot); Rig._process copies pivot transforms into
## bone poses, so every existing pivot animation keeps working. Head gear stays a separate mesh (it is toggled).
## CUSTOM0 carries the rest-pose position so procedural surface detail does not swim when limbs move.
static var merge_rigs := true
## 0..1 procedural surface detail in the character shader (graphics quality can lower it).
static var detail_level := 1.0
## Far creatures stop drawing past this (fog hides them long before on phone).
const VIS_RANGE := 70.0
static var _merge_cache := {}

## Optional: build (and drop) one rig per creature/boss id so the first spawn of each type does not pay the
## one-time merge + LOD cost (~10-20 ms per model on desktop). Call while a loading screen / fade is up.
static func prewarm(ids: Array) -> void:
	for id in ids:
		var src: Dictionary = Data.creatures.get(id, Data.bosses.get(id, {}))
		if src.has("model"):
			var r := build(src.model)
			r.free()

## Graphics quality hook: 0 = flat shading (cheapest), 1 = full procedural surface detail. Updates live materials.
static func set_detail(v: float) -> void:
	detail_level = clampf(v, 0.0, 1.0)
	for m in _cmat_cache.values():
		if m is ShaderMaterial and (m as ShaderMaterial).shader == SH_CHAR: m.set_shader_parameter("detail", detail_level)
	for m in _hero_cache.values():
		if m is ShaderMaterial: m.set_shader_parameter("detail", detail_level)

static func _bone_paths(rig: Node, nodes: Array) -> Array:
	var out := []
	for n in nodes:
		var path := PackedInt32Array()
		var c: Node = n
		while c != rig:
			path.insert(0, c.get_index()); c = c.get_parent()
		out.append(path)
	return out

static func _resolve(rig: Node, path: PackedInt32Array) -> Node:
	var c: Node = rig
	for i in path:
		if i >= c.get_child_count(): return null
		c = c.get_child(i)
	return c

static func _mergeable(mi: Node) -> bool:
	if not (mi is MeshInstance3D) or mi.mesh == null: return false
	if String(mi.name).ends_with("_gear"): return false
	for i in mi.mesh.get_surface_count():
		if not (mi.get_surface_override_material(i) is ShaderMaterial): return false
	return true

static func _merge_rig(rig: Rig, mid: String, def: Dictionary) -> void:
	var mis: Array = []
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		if _mergeable(mi): mis.append(mi)
	if mis.size() < 2: return
	var key := "%s|%d" % [mid, def.hash()]
	var entry: Dictionary = _merge_cache.get(key, {})
	var bone_nodes: Array = []
	if entry.is_empty():
		entry = _build_merged(rig, mis)
		if entry.is_empty(): return
		_merge_cache[key] = entry
		bone_nodes = entry.nodes_tmp
		entry.erase("nodes_tmp")
	else:
		for path in entry.paths:
			var n := _resolve(rig, path)
			if n == null or not (n is Node3D): return
			bone_nodes.append(n)
	# drop the per-pivot meshes
	for mi in mis:
		rig.meshes.erase(mi)
		mi.get_parent().remove_child(mi)
		mi.queue_free()
	var skel := Skeleton3D.new()
	skel.name = "skel"
	for i in bone_nodes.size():
		skel.add_bone("b%d" % i)
		skel.set_bone_parent(i, entry.parents[i])
		skel.set_bone_rest(i, entry.rests[i])
	rig.add_child(skel)
	var body := MeshInstance3D.new()
	body.name = "body_merged"
	body.mesh = entry.mesh
	body.skin = entry.skin
	skel.add_child(body)
	body.skeleton = NodePath("..")
	for i in entry.kinds.size():
		var k: String = entry.kinds[i]
		body.set_surface_override_material(i, char_mat(k, def, Color.WHITE))
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if def.get("ghost", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.visibility_range_end = VIS_RANGE * maxf(1.0, def.get("scale", 1.0))
	body.visibility_range_end_margin = 4.0
	# one merged AABB is closer to the camera than its per-limb parts were: bias LOD so far rigs still simplify
	body.lod_bias = 0.5 if not String(def.get("id", "")).begins_with("class_") else 1.0
	rig.meshes.append(body)
	rig.skel = skel
	rig.skel_nodes = bone_nodes
	rig.sync_skeleton()

static func _build_merged(rig: Rig, mis: Array) -> Dictionary:
	var nodes: Array = []; var parents := PackedInt32Array(); var rests: Array = []; var globals: Array = []
	var idx := {}
	var add_bone := func(n: Node, self_ref: Callable) -> int:
		if n == rig or n == null: return -1
		if idx.has(n): return idx[n]
		var pi: int = self_ref.call(n.get_parent(), self_ref)
		var i := nodes.size()
		nodes.append(n); parents.append(pi); rests.append((n as Node3D).transform)
		globals.append((globals[pi] if pi >= 0 else Transform3D.IDENTITY) * (n as Node3D).transform)
		idx[n] = i
		return i
	# per kind accumulators
	var acc := {}
	for mi in mis:
		var b: int = add_bone.call(mi.get_parent(), add_bone)
		var xf: Transform3D = (globals[b] if b >= 0 else Transform3D.IDENTITY) * (mi as MeshInstance3D).transform
		var bi: int = maxi(b, 0)
		for s in mi.mesh.get_surface_count():
			var mat: ShaderMaterial = mi.get_surface_override_material(s)
			var kind := "glow" if mat.shader == SH_GLOW else "body"
			var a: Array = mi.mesh.surface_get_arrays(s)
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if V.is_empty(): continue
			if not acc.has(kind):
				acc[kind] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(),
					"cu": PackedFloat32Array(), "bo": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
			var A: Dictionary = acc[kind]
			var base: int = A.v.size()
			var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var Cc = a[Mesh.ARRAY_COLOR]
			var U = a[Mesh.ARRAY_TEX_UV]
			var I = a[Mesh.ARRAY_INDEX]
			var nb := xf.basis.inverse().transposed()
			var nv := V.size()
			for k in nv:
				var p: Vector3 = xf * V[k]
				A.v.append(p)
				A.n.append((nb * N[k]).normalized() if k < N.size() else Vector3.UP)
				A.cu.append(p.x); A.cu.append(p.y); A.cu.append(p.z); A.cu.append(1.0)
			if Cc is PackedColorArray and Cc.size() == nv: A.c.append_array(Cc)
			else:
				for k in nv: A.c.append(Color(0.6, 0.6, 0.6, 0.0))
			if U is PackedVector2Array and U.size() == nv: A.uv.append_array(U)
			else:
				for k in nv: A.uv.append(Vector2(0.5 / 8.0 if kind != "glow" else 6.5 / 8.0, 0.5))
			for k in nv:
				A.bo.append(bi); A.bo.append(0); A.bo.append(0); A.bo.append(0)
				A.w.append(1.0); A.w.append(0.0); A.w.append(0.0); A.w.append(0.0)
			if I is PackedInt32Array and I.size() > 0:
				for t in I: A.i.append(t + base)
			else:
				for k in nv: A.i.append(base + k)
	if nodes.is_empty() or acc.is_empty(): return {}
	var im := ImporterMesh.new()
	var kinds: Array = []
	var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	for kind in ["body", "glow"]:
		if not acc.has(kind): continue
		var A: Dictionary = acc[kind]
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = A.v; arr[Mesh.ARRAY_NORMAL] = A.n; arr[Mesh.ARRAY_COLOR] = A.c; arr[Mesh.ARRAY_TEX_UV] = A.uv
		arr[Mesh.ARRAY_CUSTOM0] = A.cu; arr[Mesh.ARRAY_BONES] = A.bo; arr[Mesh.ARRAY_WEIGHTS] = A.w; arr[Mesh.ARRAY_INDEX] = A.i
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, kind, flags)
		kinds.append(kind)
	if merge_lods:
		var bxf: Array = []
		for g in globals: bxf.append(g)
		im.generate_lods(25.0, 60.0, bxf)
	var mesh: ArrayMesh = im.get_mesh()
	var skin := Skin.new()
	for i in nodes.size(): skin.add_bind(i, (globals[i] as Transform3D).affine_inverse())
	return {"mesh": mesh, "skin": skin, "parents": parents, "rests": rests, "kinds": kinds, "paths": _bone_paths(rig, nodes), "nodes_tmp": nodes}

## Mesh LODs for the merged rigs (meshoptimizer, once per model): far creatures draw ~1/4 of the triangles.
static var merge_lods := true

# ------------------------------------------------------------------ v0.95 "Ashen" global colour grade (style)
## Lift-gamma-gain as per-channel curves in the tonemap pass (no extra pass): slightly lifted blacks pushed
## blue-green, neutral mids, warm highlights; a gentle vignette on a canvas layer under the HUD.
## Called by Refuge/Dungeon right after Atmos builds the environment. `grade_on = false` turns it off (A/B).
static var grade_on := true
static var _grade_tex: GradientTexture1D

static func ashen_grade(env: Environment, parent: Node) -> void:
	if not grade_on or env == null: return
	if _grade_tex == null:
		# per-channel curve: x = input level, colour = output (r, g, b) for that level
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 0.82, 1.0])
		g.colors = PackedColorArray([Color(0.022, 0.036, 0.042), Color(0.105, 0.128, 0.13), Color(0.5, 0.5, 0.49),
			Color(0.835, 0.818, 0.79), Color(1.0, 0.97, 0.9)])
		_grade_tex = GradientTexture1D.new(); _grade_tex.gradient = g; _grade_tex.width = 256
	env.adjustment_enabled = true
	env.adjustment_color_correction = _grade_tex
	env.adjustment_saturation *= 0.94
	env.adjustment_contrast *= 1.04
	if parent == null or parent.has_node("AshenVignette"): return
	var cl := CanvasLayer.new(); cl.name = "AshenVignette"; cl.layer = -10
	var tr := TextureRect.new()
	var vg := Gradient.new()
	vg.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	vg.colors = PackedColorArray([Color(0.01, 0.02, 0.025, 0.0), Color(0.01, 0.02, 0.025, 0.08), Color(0.01, 0.02, 0.025, 0.5)])
	var gt := GradientTexture2D.new(); gt.gradient = vg; gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.08, 1.08); gt.width = 128; gt.height = 64
	tr.texture = gt
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(tr)
	parent.add_child(cl)
