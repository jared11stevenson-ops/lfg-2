class_name SiegeTarget
extends Actor
## Something the night attacks: a palisade segment, a survivor at their post, or the hearth.
## On the player's team so wave creatures find and hit it with their normal attacks (melee, slams, projectiles,
## zones). It never moves or acts; damage feeds back to the Siege and to the world look (palisade cracks,
## survivor rig flinches). No statuses: a wall does not bleed.

var siege
var kind := "palisade"      # palisade | survivor | hearth
var node: Node3D = null     # palisade segment node from Refuge (hp_frac / set_damage)
var sid := ""
var gate := -1
var broken := false
var rig_ref: Node3D = null  # survivor's refuge rig
var _num_t := 0.0
var _acc := 0.0

func setup(s, k: String, pos: Vector3, hp_: float, r: float) -> void:
	siege = s
	kind = k
	team = "player"
	max_hp = hp_; hp = hp_
	radius = r
	_ready_actor()
	name_str_set()
	remove_from_group("actors")
	add_to_group("siege_targets")
	collision_layer = 0
	collision_mask = 0
	global_position = Vector3(pos.x, 0.0, pos.z)
	tags = ["structure"] if kind != "survivor" else ["survivor"]
	if kind == "ward": remove_from_group("team_player")

func name_str_set() -> void:
	set_meta("label", {"palisade": "Palisade", "survivor": "Survivor", "hearth": "Hearth"}.get(kind, kind))

func apply_status(_id: String, _dur: float, _power: float = 0.0, _src: Actor = null) -> void:
	pass

func _modify_incoming(total: float, hit: Dictionary) -> float:
	# walls shrug off part of every blow; the hearth is stone and fire
	match kind:
		"palisade": return total * 0.8
		"hearth": return total * 0.9
	return total

## Same as Actor._apply_loss but quiet: a summed number every half second instead of one per hit,
## and no "death" dissolve for survivors (they are knocked down, not killed).
func _apply_loss(a: float, src: Actor, color: Color, label: String = "", crit: bool = false) -> void:
	if not alive: return
	hp -= a
	last_hit_by = src if src else last_hit_by
	_acc += a
	if Time.get_ticks_msec() * 0.001 - _num_t > 0.5 and _acc >= 1.0:
		_num_t = Time.get_ticks_msec() * 0.001
		Fx.number(global_position + Vector3(0, 2.4 if kind != "survivor" else 2.0, 0), str(int(_acc)), Color(1, 0.6, 0.45), 0.009)
		_acc = 0.0
	if rig_ref and is_instance_valid(rig_ref) and rig_ref.has_method("flash"): rig_ref.flash(Color(1, 0.4, 0.3))
	_sync()
	if hp <= 0.0: _down(src)

func heal(n: float) -> void:
	if not alive: return
	hp = minf(max_hp, hp + n)
	_sync()

func _sync() -> void:
	if kind == "palisade" and node and is_instance_valid(node) and node.has_method("set_damage"):
		node.set_damage(clampf(1.0 - hp / maxf(1.0, max_hp), 0.0, 1.0))

func _down(src: Actor) -> void:
	if not alive: return
	alive = false
	hp = 0.0
	broken = true
	remove_from_group("team_player")
	died.emit(self)
	if rig_ref and is_instance_valid(rig_ref):
		rig_ref.rotation.x = -1.35
		var n = siege.npc_of(rig_ref) if siege and is_instance_valid(siege) else null
		if n: n.dir = Vector3.ZERO; n.t = 1e9; n["_down_home"] = n.home; n.home = rig_ref.position
	Fx.burst(global_position + Vector3(0, 1.0, 0), Color(0.6, 0.45, 0.3) if kind == "palisade" else Color(1, 0.5, 0.3), 16, 4)
	if siege and is_instance_valid(siege): siege.on_target_down(self)

## Infirmary: a downed survivor gets back up at a share of life. Workshop: a broken gate is patched.
func revive(frac: float) -> void:
	if alive or not (kind in ["survivor", "palisade"]): return
	alive = true
	broken = false
	hp = max_hp * clampf(frac, 0.05, 1.0)
	add_to_group("team_player")
	_sync()
	if rig_ref and is_instance_valid(rig_ref):
		rig_ref.rotation.x = 0.0
		var n = siege.npc_of(rig_ref) if siege and is_instance_valid(siege) else null
		if n and n.has("_down_home"): n.home = n._down_home; n.t = 0.0; n.erase("_down_home")

func _physics_process(_dt: float) -> void:
	knock = Vector3.ZERO
	if kind == "survivor" and rig_ref and is_instance_valid(rig_ref) and alive:
		global_position = Vector3(rig_ref.global_position.x, 0.0, rig_ref.global_position.z)
