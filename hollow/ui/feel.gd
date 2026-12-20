class_name FeelDirector
extends Node
## Game-feel layer that watches the world instead of being called by it (so actor code stays
## untouched): hit-stop + camera shake scaled by damage, blood/ichor sprays by creature family,
## death dissolve with ember edges, dodge afterimages, footstep dust. Created by the HUD.

var _hp := {}        # instance_id -> last hp
var _dead := {}      # instance_id -> seconds since death (dissolve driver)
var _diss := {}      # instance_id -> {mats:[[mesh, old_override]], shader_mats:[]}
var _step_t := 0.0
var _was_dodging := false
var _ghost_t := 0.0
var _scan_t := 0.0
var last_target = null
var last_target_t := 0.0

const FAMILY_BLOOD := {
	"zombie": Color(0.33, 0.38, 0.12), "vampire": Color(0.45, 0.0, 0.05), "werewolf": Color(0.55, 0.04, 0.04),
	"beast": Color(0.55, 0.05, 0.04), "demon": Color(1.0, 0.42, 0.1), "anomaly": Color(0.3, 1.0, 0.88),
	"myth": Color(0.95, 0.85, 0.55), "ally": Color(0.6, 0.6, 0.6),
}
const GLOW_FAMILIES := ["demon", "anomaly", "myth"]

const DISSOLVE := """
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
uniform vec4 albedo : source_color = vec4(0.5);
uniform sampler2D tex : source_color, hint_default_white;
uniform float progress = 0.0;
uniform vec4 edge : source_color = vec4(1.0, 0.45, 0.1, 1.0);
varying vec3 lp;
float h(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { lp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = vn(lp * 5.0) * 0.65 + vn(lp * 13.0) * 0.35;
	n = n * 0.85 + clamp(lp.y * 0.08, 0.0, 0.15);
	if (n < progress) discard;
	ALBEDO = albedo.rgb * texture(tex, UV).rgb * (1.0 - progress * 0.6);
	ROUGHNESS = 0.9;
	float e = 1.0 - smoothstep(0.0, 0.07, n - progress);
	EMISSION = edge.rgb * e * 3.5 * step(0.01, progress);
}
"""
static var _dshader: Shader

func _ready() -> void:
	if Game.world is Dungeon: Fx._splat()

func _physics_process(dt: float) -> void:
	var w = Game.world
	if w == null or not is_instance_valid(w): return
	var p = Game.player
	last_target_t = maxf(0.0, last_target_t - dt)
	_scan_enemies(dt, p)
	if p != null and is_instance_valid(p):
		_player_fx(dt, p)

func _scan_enemies(dt: float, p) -> void:
	var seen := {}
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Actor): continue
		var id = e.get_instance_id()
		seen[id] = true
		var hp: float = e.hp
		if _hp.has(id):
			var lost = _hp[id] - hp
			if lost > 0.5 and e.team != "player":
				_on_hit(e, lost, p)
		_hp[id] = hp
		if not e.alive:
			if not _dead.has(id):
				_dead[id] = 0.0
				_on_death(e, p)
			else:
				_dead[id] += dt
				_tick_dissolve(e, id, _dead[id])
		elif _dead.has(id):
			_restore(e, id)  # revived
	# forget freed actors
	for id in _hp.keys():
		if not seen.has(id): _hp.erase(id); _dead.erase(id); _diss.erase(id)

func _family(e) -> String:
	var d = e.get("def")
	if d is Dictionary and d.has("family"): return d.family
	var bd = e.get("bdef")
	if bd is Dictionary and bd.has("family"): return bd.family
	return "beast"

func _on_hit(e, lost: float, p) -> void:
	var frac = clampf(lost / maxf(1.0, e.max_hp), 0.0, 1.0)
	if not e.is_boss: last_target = e; last_target_t = 4.0
	var fam = _family(e)
	var col: Color = FAMILY_BLOOD.get(fam, Color(0.55, 0.05, 0.04))
	var dir = Vector3.UP
	if p != null and is_instance_valid(p):
		dir = (e.global_position - p.global_position); dir.y = 0
		dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var hpos = e.global_position + Vector3(0, 1.0 * (e.rig.scale_base if e.rig else 1.0), 0)
	var cnt = int(clampf(4 + frac * 40, 4, 22))
	Fx.spray(hpos, dir, col, cnt, fam in GLOW_FAMILIES)
	# heavy hits stop time a moment and kick the camera
	var heavy = frac >= 0.2 or (e.is_boss and frac >= 0.035) or lost >= 60.0
	if heavy:
		Fx.hitstop(clampf(0.035 + frac * 0.12, 0.04, 0.09))
		Fx.shake(clampf(frac * 0.9, 0.08, 0.35))

func _on_death(e, p) -> void:
	var fam = _family(e)
	var col: Color = FAMILY_BLOOD.get(fam, Color(0.55, 0.05, 0.04))
	var c = e.global_position + Vector3(0, 0.8, 0)
	Fx.burst(c, col, 18 if not e.is_boss else 48, 5.5, 0.6, 0.09, -9.0)
	Fx.decal(e.global_position, col.darkened(0.3), 0.6 + (e.radius if "radius" in e else 0.5) * 0.9)
	if fam in GLOW_FAMILIES: Fx.light_flash(c, col, 2.5, 6.0, 0.35)
	Fx.hitstop(0.06 if not e.is_boss else 0.18)
	Fx.shake(0.12 if not e.is_boss else 0.6)

func _tick_dissolve(e, id, t: float) -> void:
	if e.get("reviving") == true: return
	var start = 1.1
	if t < start or e.rig == null: return
	if not _diss.has(id):
		_begin_dissolve(e, id)
	var k = clampf((t - start) / 1.6, 0.0, 1.0)
	for sm in _diss[id].shader_mats: sm.set_shader_parameter("progress", k)
	if k >= 1.0 and not _diss[id].get("hidden", false):
		_diss[id].hidden = true
		e.rig.visible = false
	if randf() < 0.35 and k < 0.95:
		Fx.ember(e.global_position + Vector3(randf_range(-0.4, 0.4), randf_range(0.2, 1.2), randf_range(-0.4, 0.4)), FAMILY_BLOOD.get(_family(e), Color(1, 0.5, 0.2)).lerp(Color(1, 0.55, 0.2), 0.5))

func _begin_dissolve(e, id) -> void:
	if _dshader == null:
		_dshader = Shader.new(); _dshader.code = DISSOLVE
	var rec = {"mats": [], "shader_mats": []}
	var fam = _family(e)
	var edge: Color = FAMILY_BLOOD.get(fam, Color(1, 0.45, 0.1)) if fam in GLOW_FAMILIES else Color(1, 0.45, 0.12)
	for mi in e.rig.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible: continue
		var base: Material = mi.material_override
		if base == null and mi.mesh and mi.mesh.get_surface_count() > 0:
			base = mi.get_active_material(0)
		var col = Color(0.5, 0.5, 0.5)
		var tex: Texture2D = null
		if base is BaseMaterial3D:
			col = base.albedo_color; tex = base.albedo_texture
			if col.a < 0.99: continue
		var sm = ShaderMaterial.new(); sm.shader = _dshader
		sm.set_shader_parameter("albedo", col)
		if tex: sm.set_shader_parameter("tex", tex)
		sm.set_shader_parameter("edge", edge)
		rec.mats.append([mi, mi.material_override])
		rec.shader_mats.append(sm)
		mi.material_override = sm
	_diss[id] = rec

func _restore(e, id) -> void:
	_dead.erase(id)
	if _diss.has(id):
		for pr in _diss[id].mats:
			if is_instance_valid(pr[0]): pr[0].material_override = pr[1]
		if e.rig: e.rig.visible = true
		_diss.erase(id)

func _player_fx(dt: float, p) -> void:
	# dodge afterimages
	var dodging = p.dodge_t > 0.0
	if dodging:
		_ghost_t -= dt
		if not _was_dodging or _ghost_t <= 0.0:
			_ghost_t = 0.07
			Fx.afterimage(p.rig, Color(0.4, 0.95, 0.9))
			if not _was_dodging: Fx.dust(p.global_position, 10, 1.4)
	_was_dodging = dodging
	# footstep dust
	var v = Vector2(p.velocity.x, p.velocity.z).length()
	if p.alive and v > 2.2 and p.is_on_floor():
		_step_t -= dt * (v / 5.6)
		if _step_t <= 0.0:
			_step_t = 0.33
			var side = p.global_transform.basis.x * (0.14 if randf() < 0.5 else -0.14)
			Fx.dust(p.global_position + side, 4, 0.55)
	else:
		_step_t = 0.0
