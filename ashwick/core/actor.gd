class_name Actor extends Node3D
## Animated character. Upper and lower body play on separate AnimationPlayers so heroes can run while attacking.
const LOW := ["root", "hips", "body", "tail", "thigh", "shin", "foot", "toe", "FL", "F2", "F3", "FR", "BL", "B2", "B3", "BR"]
var model: Node3D; var up: AnimationPlayer; var low: AnimationPlayer; var skel: Skeleton3D; var hand: BoneAttachment3D; var parts: Array[Node]; var busy := 0.0; var moving := false; var flash := 0.0; var flash_col := Color.WHITE
static var _libs := {}
func setup(n: String, sc := 1.0) -> Actor:
	model = Models.inst(n); add_child(model); model.scale = Vector3.ONE * sc; parts = Models.meshes(model)
	up = model.find_children("*", "AnimationPlayer", true, false)[0]; skel = model.find_children("*", "Skeleton3D", true, false)[0]
	if not _libs.has(n): _libs[n] = [_split(up, false), _split(up, true)]
	low = AnimationPlayer.new(); model.add_child(low); low.root_node = low.get_path_to(up.get_node(up.root_node))
	up.remove_animation_library(up.get_animation_library_list()[0]); up.add_animation_library("", _libs[n][0]); low.add_animation_library("", _libs[n][1])
	if skel.find_bone("handR") >= 0: hand = BoneAttachment3D.new(); hand.bone_name = "gripR" if skel.find_bone("gripR") >= 0 else "handR"; skel.add_child(hand)
	for q in LOOSE: var i := skel.find_bone(q); if i >= 0 and skel.find_bone("cape1") >= 0: loose.append([i, LOOSE[q]])
	play("idle")
	if n == "horseman": # never seen on foot
		steed = Actor.new(); add_child(steed); steed.setup("horse" if ResourceLoader.exists("res://assets/models/horse.glb") else "elk", sc); lift = STEED * sc; model.position.y = lift; seat(true)
	return self
const STEED := 0.42 ## how far the saddle raises the rider
var steed: Actor; var lift := 0.0
static func _split(ap: AnimationPlayer, lower: bool) -> AnimationLibrary:
	var l := AnimationLibrary.new()
	for a in ap.get_animation_list():
		var an: Animation = ap.get_animation(a).duplicate()
		if a in ["idle", "run", "work", "walk", "talk"]: an.loop_mode = Animation.LOOP_LINEAR
		for t in range(an.get_track_count() - 1, -1, -1):
			var b := String(an.track_get_path(t).get_concatenated_subnames()); var is_low := false
			for k in LOW: if b.begins_with(k): is_low = true
			if is_low != lower: an.remove_track(t)
		l.add_animation(a, an)
	return l
func weapon(n: String) -> void:
	if hand == null: return
	for c in hand.get_children(): c.queue_free()
	if n == "": return
	var w := Models.inst(n); hand.add_child(w); if spirit != null: _wear(Models.meshes(w), spirit)
var spirit: ShaderMaterial = null; static var _spirit: ShaderMaterial
func _wear(L: Array, m: Material) -> void: ## a ghost carries a ghost of a sword
	for p in L:
		if not p is MeshInstance3D: continue
		if not p.has_meta("own"): p.set_meta("own", p.material_override)
		p.material_override = m if m else p.get_meta("own"); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if m else GeometryInstance3D.SHADOW_CASTING_SETTING_ON; if m: p.set_instance_shader_parameter("tint", tint_); p.set_instance_shader_parameter("ghost", ghost_)
var tint_ := Color.WHITE; var ghost_ := 0.0
func has(a: String) -> bool: return up.has_animation(a)
var seated := false
## hair and cloth hang back when the body moves: bone -> [drag, sway, only backwards]
const LOOSE := {"hair1": [3.2, 1.5], "hair2": [5.0, 3.0], "cape1": [3.0, 1.2], "cape2": [4.6, 2.4], "cape3": [6.0, 3.6], "skirtF": [1.2, 1.0], "skirtB": [3.4, 1.4]}
var loose: Array = []; var lag := Vector3.ZERO; var lagv := Vector3.ZERO; var was := Vector3.INF; var wt := randf() * 9.0
func _trail(d: float) -> void:
	if d <= 0.0: return
	var p := skel.global_position; if was == Vector3.INF or p.distance_to(was) > 2.0: was = p
	var v := skel.global_basis.orthonormalized().inverse() * ((p - was) / d); was = p; v = v.limit_length(11.0); lagv += ((v - lag) * 90.0 - lagv * 11.0) * minf(d, 0.033); lag += lagv * minf(d, 0.033); wt += d
	for q in loose: var s: float = sin(wt * 1.7 + q[0]) * q[1][1]; skel.set_bone_pose_rotation(q[0], Quaternion.from_euler(Vector3(clampf(lag.z * q[1][0], -8.0, 34.0) + s, 0, clampf(-lag.x * q[1][0] * 0.7, -22.0, 22.0) + s * 0.6) * PI / 180.0))
func seat(on: bool) -> void: ## ride something: the legs are held, the rest of the body carries on
	seated = on; low.pause(); if on: return
	for k in ["thighL", "thighR", "shinL", "shinR"]: skel.reset_bone_pose(skel.find_bone(k))
	low.play("idle")
func _sit() -> void:
	for q in [["hips", Vector3.ZERO], ["thighL", Vector3(-78, 0, 34)], ["thighR", Vector3(-78, 0, -34)], ["shinL", Vector3(82, 0, 0)], ["shinR", Vector3(82, 0, 0)]]: var i := skel.find_bone(q[0]); if i >= 0: skel.set_bone_pose_rotation(i, Quaternion.from_euler(q[1] * PI / 180.0)); skel.set_bone_pose_position(i, skel.get_bone_rest(i).origin)
func play(a: String, spd := 1.0, blend := 0.1) -> void:
	if up.has_animation(a): up.play(a, blend, spd)
	if low.has_animation(a) and not seated: low.play(a, blend, spd)
func act(a: String, dur: float) -> void: ## one-shot over the locomotion
	if not has(a): a = "atk1"
	up.stop(true); play(a, up.get_animation(a).length / maxf(dur, 0.05), 0.06); busy = dur
	if moving and not seated: low.play("run", 0.1, 1.3)
func move(m: bool, spd := 1.0) -> void:
	if steed: steed.move(m, spd)
	if busy > 0.0:
		if m and not moving and not seated: low.play("run", 0.1, spd)
	elif m: play("run", spd)
	else: play("idle")
	moving = m
func tick(d: float) -> void:
	if not loose.is_empty(): _trail(d)
	if seated: _sit()
	if steed: steed.tick(d); model.position.y = lift + (absf(sin(wt * 9.0)) * 0.05 if steed.moving else 0.0)
	if busy > 0.0: busy -= d; if busy <= 0.0: play("run" if moving else "idle")
	if flash > 0.0: flash = maxf(0.0, flash - d * 6.0); param("flash", Color(flash_col, flash * 0.38))
func hit_flash(c := Color.WHITE) -> void: flash = 1.0; flash_col = c
func param(k: String, v: Variant) -> void:
	if steed: steed.param(k, v)
	if k == "tint": tint_ = v
	if k == "ghost":
		ghost_ = v; if _spirit == null: _spirit = ShaderMaterial.new(); _spirit.shader = load("res://shaders/ghost.gdshader")
		var want: ShaderMaterial = _spirit if ghost_ >= 0.5 else null
		if want != spirit: spirit = want; _wear(parts, want); if hand: for c in hand.get_children(): _wear(Models.meshes(c), want)
	for p: MeshInstance3D in parts: p.set_instance_shader_parameter(k, v)
