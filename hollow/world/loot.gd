class_name Loot
extends Node3D
## Ground loot: items, silver, materials, healing orbs. Auto-collected when the player walks over it.

var kind := "silver"          # item | silver | mat | orb
var item: Dictionary = {}
var amount := 0
var mat_id := ""
var color := Color.WHITE
var _t := 0.0
var _label: Label3D
var _mesh: MeshInstance3D
var delay := 0.5
var vel_y := 4.0
var landed := false
var fail_msg_t := 0.0
var _label_y := 1.0           # target height of the name label (raised when labels would overlap)
static var _labeled: Array = []
static var _layout_frame := -1

static func drop(pos: Vector3, k: String, data) -> Loot:
	var l := Loot.new()
	l.kind = k
	match k:
		"item": l.item = data
		"silver": l.amount = int(data)
		"mat": l.mat_id = data[0]; l.amount = int(data[1])
		"orb": l.amount = int(data)
	Game.world.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.6, 0.6), 0.8, randf_range(-0.6, 0.6))
	l._build()
	return l

func _build() -> void:
	_mesh = MeshInstance3D.new()
	var rare := false
	match kind:
		"item":
			color = Items.rarity_color(item.rarity) if item.get("kind", "gear") == "gear" else Color(0.5, 0.7, 1.0) if item.kind == "verse" else Color(1.0, 0.85, 0.3)
			_mesh.mesh = Props.mesh("loot_sack")
			rare = item.rarity in ["rare", "unique", "set"]
			if item.get("kind", "") == "shard":
				_shard_look()
		"silver":
			color = Color(0.85, 0.85, 0.9)
			_mesh.mesh = Props.mesh("coins")
		"mat":
			color = Color.html(Data.items.materials[mat_id].color)
			_mesh.mesh = Props.mesh("crystal")
			_mesh.material_override = Models.mat(color, 0.3, 1.6)
		"orb":
			color = Color(0.9, 0.2, 0.3)
			var o := SphereMesh.new(); o.radius = 0.16; o.height = 0.32; o.radial_segments = 12; o.rings = 6
			_mesh.mesh = o
			_mesh.material_override = Models.mat(color, 0.3, 2.0)
	if _mesh.mesh == null:
		var b := BoxMesh.new(); b.size = Vector3(0.3, 0.3, 0.3); _mesh.mesh = b
		_mesh.material_override = Models.mat(color, 0.3, 2.0)
	# rarity halo on the ground so drops read at a glance in the dark
	if kind in ["item", "silver"]:
		var halo := MeshInstance3D.new()
		var hq := QuadMesh.new(); hq.size = Vector2(1.1, 1.1) if kind == "item" else Vector2(0.7, 0.7)
		halo.mesh = hq
		halo.rotation.x = -PI / 2
		halo.position.y = -0.42
		var hm := StandardMaterial3D.new()
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var gt := GradientTexture2D.new(); var gg := Gradient.new()
		gg.set_color(0, Color(1, 1, 1, 0.9)); gg.set_color(1, Color(1, 1, 1, 0)); gt.gradient = gg
		gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 64; gt.height = 64
		hm.albedo_texture = gt
		hm.albedo_color = Color(color.r, color.g, color.b) * (1.6 if kind == "item" else 0.7)
		halo.material_override = hm
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(halo)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	if kind == "item" and item.rarity != "normal":
		var beam := MeshInstance3D.new()
		var c := CylinderMesh.new(); c.radial_segments = 8; c.rings = 1; c.top_radius = 0.04; c.bottom_radius = 0.07; c.height = 9.0 if rare else 4.0
		beam.mesh = c
		beam.position.y = (9.0 if rare else 4.0) * 0.5
		beam.material_override = Models.mat(Color(color, 0.5), 0.5, 2.5, 0.5)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
		if rare:
			var l := Fx.fx_light(self, color, 1.2, 5.0)
			if l: l.position.y = 0.6
		_label = Label3D.new()
		_label.text = item.name
		_label.font_size = 40
		_label.pixel_size = 0.008
		_label.modulate = color
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.no_depth_test = true
		_label.outline_size = 12
		_label.position.y = 1.0
		add_child(_label)
		_labeled.append(self)
		if item.rarity == "unique" or item.rarity == "set":
			Sfx.play("loot_rare")
	elif kind == "orb":
		var l2 := Fx.fx_light(self, color, 0.5, 2.5)

## v1.0.3: a relic shard is its own small glowing splinter (in its shard colour), held in a broken iron cap,
## hovering a little lower and tilted, instead of the generic loot sack.
func _shard_look() -> void:
	var sm: Mesh = Props.mesh("shard")
	if sm == null: return
	color = Forge.shard_color(str(item.get("id", "")))
	_mesh.mesh = sm
	_mesh.scale = Vector3.ONE * 1.35
	_mesh.rotation.z = 0.28
	var emit_m: Material = Props.mat("emit")
	for i in sm.get_surface_count():
		if sm.surface_get_material(i) == emit_m:
			_mesh.set_surface_override_material(i, Models.mat(color, 0.3, 1.5))

func _exit_tree() -> void:
	_labeled.erase(self)

## Labels of drops that land together would print on top of each other: stack them in screen space,
## nearest drop lowest, each overlapping label lifted one row (checked a few times a second).
static func _layout(cam: Camera3D) -> void:
	var live: Array = []
	for l in _labeled:
		if is_instance_valid(l) and l._label: live.append(l)
	_labeled = live
	if live.size() < 2 or cam == null: return
	var cp = cam.global_position
	live.sort_custom(func(a, b): return a.global_position.distance_squared_to(cp) < b.global_position.distance_squared_to(cp))
	var placed: Array = []   # Rect2 in screen px
	var right = cam.global_transform.basis.x
	for l in live:
		var lab: Label3D = l._label
		var h = lab.font_size * lab.pixel_size
		var w = lab.text.length() * h * 0.56 + h
		var slot = 0
		var rect := Rect2()
		while slot < 8:
			var c = l.global_position + Vector3(0, 1.0 + slot * h * 1.2, 0)
			if cam.is_position_behind(c): break
			var sc = cam.unproject_position(c)
			var sr = cam.unproject_position(c + right * w * 0.5)
			var su = cam.unproject_position(c + Vector3(0, h * 0.5, 0))
			var hw = absf(sr.x - sc.x); var hh = absf(sc.y - su.y)
			rect = Rect2(sc - Vector2(hw, hh), Vector2(hw, hh) * 2.0)
			var hit = false
			for r in placed:
				if r.intersects(rect): hit = true; break
			if not hit: break
			slot += 1
		placed.append(rect)
		l._label_y = 1.0 + slot * h * 1.2

func _physics_process(dt: float) -> void:
	_t += dt
	if _label:
		var f = Engine.get_physics_frames()
		if f % 6 == 0 and _layout_frame != f:
			_layout_frame = f
			_layout(get_viewport().get_camera_3d())
		_label.position.y = lerpf(_label.position.y, _label_y, clampf(dt * 10.0, 0, 1))
	if not landed:
		vel_y -= 14.0 * dt
		global_position.y += vel_y * dt
		if global_position.y <= 0.45:
			global_position.y = 0.45
			landed = true
		return
	if _mesh:
		_mesh.position.y = sin(_t * 3.0) * 0.08
		_mesh.rotation.y = _t * 1.5
	delay -= dt
	fail_msg_t = maxf(0.0, fail_msg_t - dt)
	var p: Player = Game.player
	if p == null or not p.alive or delay > 0.0: return
	var d: float = Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
	var pick_r := 2.2 if kind != "item" else 1.9
	if d < 6.0 and kind in ["silver", "mat", "orb"]:
		global_position = global_position.move_toward(p.global_position + Vector3(0, 0.8, 0), 9.0 * dt) if d < 3.5 else global_position
	if d < pick_r:
		_collect(p)

func _collect(p: Player) -> void:
	match kind:
		"silver":
			Game.run.silver += amount
			Fx.number(global_position + Vector3(0, 0.8, 0), "+%d silver" % amount, Color(0.9, 0.9, 1.0), 0.008)
			Sfx.play("pickup", -8)
		"mat":
			Game.run.mats[mat_id] = Game.run.mats.get(mat_id, 0) + amount
			Fx.number(global_position + Vector3(0, 0.8, 0), "+%d %s" % [amount, Data.items.materials[mat_id].name], color, 0.008)
			Sfx.play("pickup", -6, 0.8)
		"orb":
			p.heal(p.max_hp * 0.1)
			Sfx.play("pickup", -6, 1.4)
		"item":
			if not Game.add_item(item):
				if fail_msg_t <= 0.0:
					Game.msg("Bag full — free a slot to pick up " + item.name, Color.ORANGE)
					fail_msg_t = 2.0
				return
			Game.run.items += 1
			Sfx.play("pickup" if item.rarity == "normal" else "loot_rare", -4)
			Game.msg("Picked up: " + item.name, Items.rarity_color(item.rarity) if item.get("kind", "gear") == "gear" else Color(0.6, 0.8, 1))
	queue_free()
