class_name Actor extends Node3D
## Animated character. Upper and lower body play on separate AnimationPlayers so heroes can run while attacking.
const LOW := ["root", "hips", "body", "tail", "thigh", "shin", "FL", "F2", "FR", "BL", "B2", "BR"]
var model: Node3D; var up: AnimationPlayer; var low: AnimationPlayer; var skel: Skeleton3D; var hand: BoneAttachment3D; var parts: Array[Node]; var busy := 0.0; var moving := false; var flash := 0.0; var flash_col := Color.WHITE
static var _libs := {}
func setup(n: String, sc := 1.0) -> Actor:
	model = Models.inst(n); add_child(model); model.scale = Vector3.ONE * sc; parts = Models.meshes(model)
	up = model.find_children("*", "AnimationPlayer", true, false)[0]; skel = model.find_children("*", "Skeleton3D", true, false)[0]
	if not _libs.has(n): _libs[n] = [_split(up, false), _split(up, true)]
	low = AnimationPlayer.new(); model.add_child(low); low.root_node = low.get_path_to(up.get_node(up.root_node))
	up.remove_animation_library(up.get_animation_library_list()[0]); up.add_animation_library("", _libs[n][0]); low.add_animation_library("", _libs[n][1])
	if skel.find_bone("handR") >= 0: hand = BoneAttachment3D.new(); hand.bone_name = "handR"; skel.add_child(hand)
	play("idle"); return self
static func _split(ap: AnimationPlayer, lower: bool) -> AnimationLibrary:
	var l := AnimationLibrary.new()
	for a in ap.get_animation_list():
		var an: Animation = ap.get_animation(a).duplicate()
		if a in ["idle", "run", "work"]: an.loop_mode = Animation.LOOP_LINEAR
		for t in range(an.get_track_count() - 1, -1, -1):
			var b := String(an.track_get_path(t).get_concatenated_subnames()); var is_low := false
			for k in LOW: if b.begins_with(k): is_low = true
			if is_low != lower: an.remove_track(t)
		l.add_animation(a, an)
	return l
func weapon(n: String) -> void:
	if hand == null: return
	for c in hand.get_children(): c.queue_free()
	if n != "": hand.add_child(Models.inst(n))
func has(a: String) -> bool: return up.has_animation(a)
var seated := false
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
	if busy > 0.0:
		if m and not moving and not seated: low.play("run", 0.1, spd)
	elif m: play("run", spd)
	else: play("idle")
	moving = m
func tick(d: float) -> void:
	if seated: _sit()
	if busy > 0.0: busy -= d; if busy <= 0.0: play("run" if moving else "idle")
	if flash > 0.0: flash = maxf(0.0, flash - d * 6.0); param("flash", Color(flash_col, flash * 0.38))
func hit_flash(c := Color.WHITE) -> void: flash = 1.0; flash_col = c
func param(k: String, v: Variant) -> void: for p: MeshInstance3D in parts: p.set_instance_shader_parameter(k, v)
