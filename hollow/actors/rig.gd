class_name Rig
extends Node3D
## Procedural skeleton-less rig animated by rotating pivot nodes. Shared by player, enemies, NPCs.
## v1.0.3 motion pass: gaits by body type (walk / shamble / lope / heavy; trot / gallop / skitter / slither / heavy;
## drift / glide; flutter), attack shapes read from the skill and weapon (slash, backslash, thrust, overhead, sweep,
## claw, slam, grapple, throw, draw, aim, hurl, invoke, point, nova, plant, lunge), flinches away from the hit,
## a tucked dodge roll around the hips and weighted deaths (buckle, then fall back / forward / aside).
## Pivot math only: no new bones, nothing per-vertex. Low quality (Props.quality 0) skips secondary motion.
## Timing is never changed here: play() keeps dur / windup_frac exactly as the caller gave them.

var kind = "humanoid"
var parts := {}
var meshes: Array = []
var t := 0.0
var phase := 0.0
var anim := ""
var anim_t := 0.0
var anim_dur := 0.4
var anim_wind := 0.4
var anim_kind := "swing"
var dead := false
var dead_t := 0.0
var roll_t := -1.0
var roll_dur := 0.34
var flash_t := 0.0
var scale_base := 1.0
var stoop := 0.0
var arms_out := false
var floaty := false
var flash_mat: StandardMaterial3D
var weapon_hand := "armR"
var lean := 0.0
var rise_t := -1.0
var swarm: Array = []
var phase_seed := randf() * TAU
var _dt := 0.0
## Round 4: authored rigs draw as one skinned mesh (Models._merge_rig); bones mirror the pivots.
var skel: Skeleton3D
var skel_nodes: Array = []

## --- v1.0.3 motion state
var model_id := ""          # set by Models.build (authored model id, "" for primitive rigs)
var gait := ""              # "" = picked on the first tick from body type, size and speed
var heavy := false          # bosses and big bodies: slow, weighty wind-ups and strides
var shape := ""             # the attack shape picked by play()
var shape_hint := ""        # force a shape (tools / callers); "" = pick from the skill and weapon
var secondary := true       # wrists, turn lean, pulses, flinch flail (off on Low)
var _styled := false
var _swing_n := 0           # alternates forehand / backhand, left / right claw
var _yaw_prev := 0.0
var _turn := 0.0
var flinch_t := -1.0
var flinch_v := Vector2.ZERO   # local push: x = toward the rig's right (+X), y = backward (+Z)
var fall := ""              # death variant: back / fwd / side
var fall_sign := 1.0
var _rise_from := {}
var _P := {}                # the current attack's pose table (built on its first frame)

func _ready() -> void:
	process_priority = 100     # after the owner (enemy/player/npc) has ticked the pivots this frame
	set_process(skel != null)

func _process(_delta: float) -> void:
	if is_visible_in_tree(): sync_skeleton()

## Copy pivot transforms into the skeleton (bone pose == pivot local transform).
func sync_skeleton() -> void:
	if skel == null: return
	for i in skel_nodes.size():
		var n: Node3D = skel_nodes[i]
		if is_instance_valid(n): skel.set_bone_pose(i, n.transform)

func _init() -> void:
	flash_mat = StandardMaterial3D.new()
	flash_mat.albedo_color = Color(1, 1, 1)
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# translucent overlay: the hit flash tints the body instead of turning it into a white cut-out
	# (on big bosses that are hit several times a second the opaque flash read as a flickering white blob)
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

var flash_alpha := 0.38
func flash(c: Color = Color(1, 0.5, 0.4)) -> void:
	flash_mat.albedo_color = Color(c, flash_alpha)
	flash_t = 0.09
	for m in meshes:
		if is_instance_valid(m): m.material_overlay = flash_mat
	_flinch_from_owner()

func play(kind_: String, dur: float, windup_frac: float = 0.5) -> void:
	anim = kind_
	anim_kind = kind_
	anim_dur = maxf(dur, 0.05)
	anim_wind = windup_frac
	anim_t = 0.0
	if not _styled: _resolve_style()
	_swing_n += 1
	shape = _pick_shape(kind_)
	_P = {}

func roll(dur: float) -> void:
	roll_t = 0.0
	roll_dur = maxf(dur, 0.1)
	anim_dur = dur
	anim = ""

func die() -> void:
	dead = true
	dead_t = 0.0
	anim = ""
	if roll_t >= 0.0:
		roll_t = -1.0; rotation.x = 0.0; position = Vector3.ZERO
	_pick_fall()

## Push the body away from a hit (world direction). Without a direction it shudders in place.
func flinch(push_world: Vector3, power: float = 1.0) -> void:
	if dead or roll_t >= 0.0 or not is_inside_tree(): return
	var l := global_transform.basis.orthonormalized().inverse() * push_world
	var v := Vector2(l.x, l.z)
	if v.length() < 0.01: v = Vector2(randf_range(-0.4, 0.4), 1.0)
	flinch_v = v.normalized() * clampf(power, 0.0, 1.5)
	flinch_t = 0.0

func _flinch_from_owner() -> void:
	if dead: return
	var o = get_parent()
	if o == null or not (o is Node3D): return
	var src = o.get("last_hit_by")
	var push := Vector3.ZERO
	if src != null and is_instance_valid(src) and src is Node3D and src != o:
		push = (o as Node3D).global_position - (src as Node3D).global_position
	var far := push.length() > 6.0
	var kn = o.get("knock")
	if kn is Vector3 and (kn as Vector3).length() > 0.2: push += kn
	push.y = 0.0
	flinch(push, 0.6 if far else 1.0)    # a bolt from afar still twitches, but less

## ------------------------------------------------------------------ style (gait / heaviness)
func _resolve_style() -> void:
	var o = get_parent()
	var spd := 3.0
	var boss := false
	if o != null:
		var sb = o.get("speed_base")
		if sb != null: spd = float(sb)
		var ib = o.get("is_boss")
		if ib != null: boss = bool(ib)
	configure(spd, boss, o is Enemy)

## Pick gait and heaviness (also used by tools that pose a rig without an owner).
func configure(spd: float, boss: bool, creature: bool) -> void:
	_styled = true
	_yaw_prev = rotation.y
	secondary = Props.quality > 0
	heavy = creature and (boss or scale_base >= 1.6)
	if gait != "": return
	match kind:
		"humanoid":
			if not creature: gait = "walk"
			elif stoop >= 0.3 and spd >= 3.5: gait = "lope"
			elif stoop >= 0.25 or (arms_out and spd < 3.0): gait = "shamble"
			elif heavy or (scale_base >= 1.3 and spd <= 2.6): gait = "heavy"
			else: gait = "walk"
		"quad":
			if model_id.contains("eel"): gait = "slither"
			elif scale_base <= 0.7: gait = "skitter"
			elif spd >= 5.0 and not boss: gait = "gallop"
			elif heavy: gait = "heavy"
			else: gait = "trot"
		"floater": gait = "glide" if parts.has("wingL") else "drift"
		"swarm": gait = "flutter"
		_: gait = str(kind)

## Attack shape from the skill (the owner's slot being cast), the weapon and the body.
func _pick_shape(k: String) -> String:
	if shape_hint != "": return shape_hint
	if kind != "humanoid": return k
	var o = get_parent()
	var wt: Array = []
	var sdef: Dictionary = {}
	var is_player: bool = o is Player
	var ally: bool = is_player or o is Companion
	if is_player:
		wt = o.weapon_tags()
		var cs = o.get("cast_slot")
		if cs != null and int(cs) >= 0 and Game.ch() != null:
			var slots = Game.ch().get("slots", [])
			if int(cs) < slots.size() and Data.skills.has(str(slots[int(cs)])): sdef = Data.skills[str(slots[int(cs)])]
	var skind: String = str(sdef.get("kind", ""))
	var stags: Array = sdef.get("tags", [])
	match k:
		"swing":
			if not ally:
				if arms_out or not parts.has("weapon"): return "claw"
				if heavy: return "overhead" if _swing_n % 2 == 0 else "slash"
				return "slash" if _swing_n % 2 == 0 else "backslash"
			var arc: float = float(sdef.get("arc", 100.0))
			var hv: bool = "heavy" in wt or "mace" in wt or "maul" in wt or "club" in wt or "cross" in wt
			if "scythe" in wt or "sickle" in wt or arc >= 150.0: return "sweep"
			if arc <= 70.0: return "overhead" if hv else "thrust"
			if arc <= 85.0: return "overhead"
			if hv and _swing_n % 3 == 0: return "overhead"
			return "slash" if _swing_n % 2 == 0 else "backslash"
		"slam":
			return "grapple" if skind == "grapple" else "slam"
		"shoot":
			if is_player:
				if "spell" in stags: return "hurl"
				if "bow" in wt: return "draw"
				if "firearm" in wt: return "aim_heavy" if "twohand" in wt else "aim"
				if "crossbow" in wt: return "aim"
				return "throw"
			return "aim" if parts.has("weapon") else "throw"
		"cast":
			if skind in ["buff", "summon", "zone", "totem"]: return "invoke"
			if skind == "nova": return "nova"
			if ally: return "point"
			return "invoke" if (heavy or anim_wind >= 0.6) else "point"
		"stab":
			return "plant" if skind == "trap" else "thrust"
		"bite", "leap":
			return "lunge"
	return k

## ------------------------------------------------------------------ tick
func tick(dt: float, speed: float, grounded_speed_ref: float = 5.0) -> void:
	_dt = dt
	t += dt
	if not _styled: _resolve_style()
	if flash_t > 0.0:
		flash_t -= dt
		if flash_t <= 0.0:
			for m in meshes:
				if is_instance_valid(m): m.material_overlay = null
	if flinch_t >= 0.0:
		flinch_t += dt
		if flinch_t > 0.4: flinch_t = -1.0
	if dead:
		dead_t += dt
		_tick_death(dt)
		return
	if rise_t >= 0.0:
		_tick_rise(dt)
		return
	if roll_t >= 0.0:
		roll_t += dt
		_tick_roll()
		return
	var moving = clampf(speed / maxf(grounded_speed_ref, 0.01), 0.0, 1.6)
	# turn lean: how fast the owner is turning the rig, smoothed
	if dt > 0.0 and secondary:
		var dy := wrapf(rotation.y - _yaw_prev, -PI, PI)
		_turn = lerpf(_turn, clampf(dy / dt * 0.05, -0.28, 0.28), 1.0 - exp(-dt * 7.0))
	else:
		_turn = 0.0
	_yaw_prev = rotation.y
	var freq: float = 5.0 + moving * 6.0
	match gait:
		"shamble": freq *= 0.85
		"heavy": freq *= 0.8
		"skitter": freq *= 1.8
		"gallop": freq *= 0.9
		"slither": freq *= 0.7
	freq /= sqrt(maxf(scale_base, 0.5))     # big bodies stride slower (less foot slide)
	phase += dt * freq * (1.0 if moving > 0.05 else 0.0)
	match kind:
		"humanoid": _tick_humanoid(dt, moving)
		"quad": _tick_quad(dt, moving)
		"floater": _tick_floater(dt, moving)
		"blob": _tick_blob(dt, moving)
		"swarm": _tick_swarm(dt)
		"mimic": _tick_mimic(dt, moving)

func _anim_p() -> float:
	if anim == "": return -1.0
	anim_t += _dt
	if anim_t >= anim_dur:
		anim = ""
		return -1.0
	return anim_t / anim_dur

## flinch envelope: snaps in over 50 ms, eases out by ~0.34 s
func _flinch_e() -> float:
	if flinch_t < 0.0: return 0.0
	if flinch_t < 0.05: return flinch_t / 0.05
	return 1.0 - smoothstep(0.05, 0.34, flinch_t)

## ------------------------------------------------------------------ humanoid
func _tick_humanoid(dt: float, mv: float) -> void:
	var legL: Node3D = parts.get("legL"); var legR: Node3D = parts.get("legR")
	var armL: Node3D = parts.get("armL"); var armR: Node3D = parts.get("armR")
	var torso: Node3D = parts.get("torso"); var head: Node3D = parts.get("head")
	var hips: Node3D = parts.get("hips")
	var handR: Node3D = parts.get("hand_r"); var handL: Node3D = parts.get("hand_l")
	var mvc := clampf(mv, 0.0, 1.0)
	var run := clampf(mv - 0.7, 0.0, 0.9)
	var idle := 1.0 - mvc
	var s := sin(phase); var c := cos(phase)
	var breath := sin(t * (2.0 + 1.4 * mvc) + phase_seed)
	var shift := sin(t * 0.41 + phase_seed) + 0.35 * sin(t * 0.93 + phase_seed * 2.0)   # slow weight shift
	# gait parameters
	var amp := 0.62 + 0.28 * run
	var bob := 0.045 + 0.03 * run
	var hip_yaw := 0.13
	var hip_roll := 0.05
	var arm_amp := 0.7 + 0.25 * run
	var fwd_lean := 0.05 + 0.16 * run
	var limp := 0.0
	var arm_rest := -0.15
	var head_loll := 0.0
	match gait:
		"shamble":
			amp = 0.42; bob = 0.05; hip_roll = 0.11; hip_yaw = 0.07; arm_amp = 0.2; fwd_lean = 0.04; limp = 0.6; head_loll = 0.2
		"lope":
			amp = 0.8 + 0.15 * run; bob = 0.08; hip_roll = 0.04; arm_amp = 0.55; fwd_lean = 0.22 + 0.1 * run
		"heavy":
			amp = 0.48; bob = 0.06; hip_roll = 0.1; hip_yaw = 0.07; arm_amp = 0.4; fwd_lean = 0.04
	if arms_out: arm_rest = 1.35
	if gait == "lope" and arms_out: arm_rest = lerpf(1.35, -0.45, mvc)   # reaching when still, swept back at a run
	# legs: the shambler drags its right leg (a short, scuffing swing)
	var swL := s * amp * mvc
	var swR := -s * amp * mvc * (1.0 - limp * 0.55)
	if legL: legL.rotation = Vector3(swL + 0.03 * idle * shift, 0.0, 0.03 * mvc + 0.035 * idle * maxf(shift, 0.0))
	if legR: legR.rotation = Vector3(swR - 0.03 * idle * shift, limp * 0.25 * mvc, -0.03 * mvc - 0.035 * idle * maxf(-shift, 0.0) - limp * 0.12 * mvc)
	# hips: bob twice a stride (lowest at foot plant), yaw with the leading leg, roll with the step
	var hy: float = parts.get("hips_y", 0.95)
	var plant := 1.0 - absf(c)     # 1 at foot plant (legs spread), 0 passing
	var b := 0.0
	if gait == "heavy": b = -bob * pow(plant, 4.0) * 1.6 + bob * 0.4        # holds high, drops hard on the stomp
	else: b = bob * (1.0 - plant) - bob * 0.5
	b -= limp * 0.07 * pow(maxf(-s, 0.0), 3.0)                                # the lurch onto the bad leg
	if hips:
		hips.position = Vector3(c * 0.022 * mvc + shift * 0.022 * idle, hy + b * mvc - 0.02 * mvc - 0.015 * run, 0.0)
		hips.rotation = Vector3(0.0, -s * hip_yaw * mvc, s * hip_roll * mvc + shift * 0.028 * idle + _turn * mvc * 0.9)
	var hip_rz: float = hips.rotation.z if hips else 0.0
	var hip_ry: float = hips.rotation.y if hips else 0.0
	# torso: forward lean with speed, shoulders counter the hips, breathing
	var tx := -stoop - fwd_lean * mvc - absf(s) * 0.03 * mvc + breath * 0.016 * (0.6 + idle)
	var ty := -hip_ry + s * 0.1 * mvc
	var tz := -hip_rz * 0.8 + _turn * 0.35 * mvc
	if gait == "shamble": tz = hip_rz * 1.1 + sin(phase + 0.6) * 0.05 * mvc   # the lurch goes all the way up
	if gait == "heavy": tz = hip_rz * 0.5 + s * 0.04 * mvc                    # big shoulders roll with the stride
	var e := _flinch_e()
	var fa := (0.13 if heavy else 0.34) * e
	tx += flinch_v.y * fa
	tz -= flinch_v.x * fa * 1.3
	ty += flinch_v.x * fa * 0.8         # a side hit also twists the shoulders away
	if torso:
		torso.rotation = Vector3(tx, ty, tz)
		torso.position.y = parts["torso_y"] if parts.has("torso_y") else torso.position.y
	# arms: counter-swing to the legs, breath lifts the shoulders, a little flail on a flinch
	var bl := 0.08 + breath * 0.025 + 0.05 * run
	var flail := 0.35 * e * (1.0 if secondary else 0.0)
	var sway := sin(t * 1.3 + phase_seed) * 0.05 * (1.0 if arms_out else 0.0) * idle
	var dangle := sin(phase * 2.0 - 0.7) * 0.09 * mvc if gait == "shamble" else 0.0
	var carry := 0.22 if not arms_out and parts.has("weapon") else 0.0
	var wamp := 0.62 if carry > 0.0 else 1.0          # a held weapon / shield swings less (it has weight)
	if armL: armL.rotation = Vector3(-s * arm_amp * wamp * mvc + arm_rest + sin(t * 1.7) * 0.02 + sway + dangle - flail, 0.0, bl - flail * 0.6)
	if armR: armR.rotation = Vector3(s * arm_amp * wamp * mvc + arm_rest + sin(t * 1.7) * 0.02 - sway - dangle + carry - flail * 0.7, 0.0, -bl - 0.02 + flail * 0.6)
	# wrists lag the swing a touch (secondary)
	var wr := -s * 0.18 * mvc if secondary and carry == 0.0 else 0.0
	if handR: handR.rotation = Vector3(wr, 0.0, 0.0)
	if handL: handL.rotation = Vector3(s * 0.18 * mvc if secondary else 0.0, 0.0, 0.0)
	# head: steadies against the shoulders, looks around when idle, nods with the step
	if head:
		var hx := -breath * 0.02 + sin(phase * 2.0) * 0.03 * mvc + stoop * 0.55 + fwd_lean * mvc * 0.7 + flinch_v.y * fa * 0.9
		var hyaw := sin(t * 0.8 + phase_seed) * 0.16 * (1.0 - mvc * 0.7) - (ty * 0.7 if secondary else 0.0)
		var hz := sin(t * 0.55 + phase_seed) * 0.03 - tz * 0.5 - flinch_v.x * fa * 0.5 + sin(phase * 0.5 + 1.0) * head_loll * mvc
		head.rotation = Vector3(hx, hyaw, hz)
	if parts.has("cape"):
		var cl := -0.04 - 0.38 * mvc - absf(s) * 0.06 * mvc + sin(t * 1.9 + phase_seed) * 0.025 + stoop * 0.6
		parts.cape.rotation = Vector3(cl - (0.12 * e if secondary else 0.0), 0, s * 0.05 * mvc - _turn * 0.4)
	var p = _anim_p()
	if p >= 0.0:
		_humanoid_attack(p, armR, armL, torso, head, hips, legL, legR, handR)
	_tick_skirt()

## Split skirt flaps (authored models): the front flap follows the leading thigh, the back flap the trailing one,
## compensating the torso's own stoop/twist so a striding leg never pokes through the cloth.
func _tick_skirt() -> void:
	var f: Node3D = parts.get("skirtF"); var b: Node3D = parts.get("skirtB")
	if f == null and b == null: return
	var lx := 0.0; var rx := 0.0
	if parts.has("legL"): lx = parts.legL.rotation.x
	if parts.has("legR"): rx = parts.legR.rotation.x
	var tr: Vector3 = parts.torso.rotation if parts.has("torso") else Vector3.ZERO
	var fwd := maxf(maxf(lx, rx), 0.0); var bwd := minf(minf(lx, rx), 0.0)
	if f: f.rotation = Vector3(fwd * 1.1 + 0.015 - tr.x, -tr.y * 0.8, 0)
	if b: b.rotation = Vector3(bwd * 1.1 - 0.015 - tr.x, -tr.y * 0.8, 0)

## Attack phase curve: [wind k, strike k, recover k]. Wind-up (anticipation) fills [0, windup_frac];
## the strike is fast with overshoot; then follow-through and recovery. Bosses coil slower and hit harder.
func _phases(p: float) -> Array:
	var w := clampf(anim_wind, 0.0, 0.95)
	if w > 0.001 and p < w:
		var q := p / w
		return [smoothstep(0.0, 0.8, q) if heavy else _ease_out(q), 0.0, 0.0]
	var q2 := (p - w) / maxf(1.0 - w, 0.001)
	var strike_len := 0.22 if heavy else 0.32
	var ks := _ease_back(minf(q2 / strike_len, 1.0))
	var kr := smoothstep(0.6 if heavy else 0.45, 1.0, q2)
	return [1.0, ks, kr]

## Blend weight that eases the attack pose in (when there is no wind-up) and back out into locomotion at the end.
func _attack_blend(p: float) -> float:
	var bin := 1.0
	if anim_wind < 0.05: bin = clampf(p / 0.12, 0.0, 1.0)
	else: bin = clampf(p / minf(0.08, anim_wind * 0.5 + 0.001), 0.0, 1.0)
	return bin * (1.0 - smoothstep(0.86, 1.0, p))

func _put(n: Node3D, r: Vector3, bl: float) -> void:
	if n: n.rotation = n.rotation.lerp(r, bl)

## Shape table: wind-up pose and strike pose for armR, armL, torso, head (rotations), plus how the legs/hips take part.
func _shape_poses(st: float) -> Dictionary:
	var hs := stoop * 0.5
	match shape:
		"slash":
			return {"armR": [Vector3(-1.7, 0, 1.05), Vector3(1.05, 0, -0.95)], "armL": [Vector3(0.25, 0, -0.35), Vector3(-0.35, 0, 0.45)],
				"torso": [Vector3(st + 0.08, -0.75, 0.06), Vector3(st - 0.2, 0.85, -0.05)], "head": [Vector3(hs, 0.45, 0), Vector3(hs + 0.1, -0.55, 0)],
				"step": 1.0, "drop": 0.05, "wrist": Vector2(0.5, -0.8), "twist": Vector2(0.4, -1.2)}
		"backslash":
			return {"armR": [Vector3(0.95, 0, -1.25), Vector3(0.55, 0, 1.25)], "armL": [Vector3(-0.2, 0, 0.3), Vector3(0.3, 0, -0.5)],
				"torso": [Vector3(st + 0.05, 0.65, 0), Vector3(st - 0.15, -0.8, 0.05)], "head": [Vector3(hs, -0.45, 0), Vector3(hs + 0.08, 0.5, 0)],
				"step": 0.7, "drop": 0.04, "wrist": Vector2(0.4, -0.7), "twist": Vector2(0.6, -1.3)}
		"thrust":
			return {"armR": [Vector3(0.15, 0, 0.3), Vector3(1.58, 0, -0.12)], "armL": [Vector3(0.6, 0, 0.2), Vector3(-0.45, 0, -0.25)],
				"torso": [Vector3(st + 0.05, -0.55, 0), Vector3(st - 0.22, 0.45, 0)], "head": [Vector3(hs, 0.4, 0), Vector3(hs + 0.15, -0.35, 0)],
				"step": 1.3, "drop": 0.08, "lunge": 0.16, "wrist": Vector2(-0.5, -1.45)}
		"overhead":
			return {"armR": [Vector3(-2.85, 0, -0.12), Vector3(0.7, 0, -0.18)], "armL": [Vector3(-2.6, 0, 0.15), Vector3(0.65, 0, 0.22)],
				"torso": [Vector3(st + 0.28, -0.12, 0), Vector3(st - 0.55, 0.05, 0)], "head": [Vector3(-0.2, 0, 0), Vector3(hs + 0.3, 0, 0)],
				"step": 1.0, "drop": 0.12, "rise": 0.05, "wrist": Vector2(0.6, -1.2)}
		"sweep":
			return {"armR": [Vector3(0.35, 0, 1.35), Vector3(0.85, 0, -1.3)], "armL": [Vector3(0.75, 0, 0.95), Vector3(0.6, 0, -0.9)],
				"torso": [Vector3(st - 0.12, -1.05, 0.08), Vector3(st - 0.2, 1.15, -0.08)], "head": [Vector3(hs + 0.1, 0.7, 0), Vector3(hs + 0.1, -0.75, 0)],
				"step": 0.6, "drop": 0.13, "wrist": Vector2(-0.4, -0.9), "twist": Vector2(1.0, -1.0)}
		"claw":
			var first := _swing_n % 2 == 0
			return {"armR": [Vector3(-2.3, 0, 0.55), Vector3(1.15 if first else 0.7, 0, -0.55)], "armL": [Vector3(-2.0, 0, -0.55), Vector3(0.7 if first else 1.15, 0, 0.55)],
				"torso": [Vector3(st + 0.32, 0, 0), Vector3(st - 0.5, 0.25 if first else -0.25, 0)], "head": [Vector3(-0.25 + stoop * 0.3, 0, 0), Vector3(hs + 0.35, 0, 0)],
				"step": 0.9, "drop": 0.08, "rise": 0.04, "lunge": 0.1}
		"slam":
			return {"armR": [Vector3(-3.0, 0, -0.2), Vector3(0.95, 0, -0.25)], "armL": [Vector3(-3.0, 0, 0.2), Vector3(0.95, 0, 0.25)],
				"torso": [Vector3(st + 0.32, 0, 0), Vector3(st - 0.72, 0, 0)], "head": [Vector3(-0.3, 0, 0), Vector3(hs + 0.35, 0, 0)],
				"step": 0.8, "drop": 0.2, "rise": 0.1, "wrist": Vector2(0.6, -1.3)}
		"grapple":
			return {"armR": [Vector3(1.55, 0, -0.45), Vector3(-2.6, 0, 0.2)], "armL": [Vector3(1.55, 0, 0.45), Vector3(-2.3, 0, -0.1)],
				"torso": [Vector3(st - 0.3, 0, 0), Vector3(st + 0.42, 0.85, 0)], "head": [Vector3(hs + 0.1, 0, 0), Vector3(-0.3, -0.4, 0)],
				"step": -0.5, "drop": 0.12, "lunge": 0.1}
		"throw":
			return {"armR": [Vector3(-2.4, 0, 0.5), Vector3(1.3, 0, -0.35)], "armL": [Vector3(1.2, 0, -0.15), Vector3(-0.5, 0, 0.3)],
				"torso": [Vector3(st + 0.14, -0.6, 0), Vector3(st - 0.3, 0.6, 0)], "head": [Vector3(0, 0.5, 0), Vector3(hs + 0.1, -0.45, 0)],
				"step": 1.0, "drop": 0.04, "wrist": Vector2(-0.7, 0.6)}
		"draw":
			return {"armR": [Vector3(1.25, 0, -0.6), Vector3(0.55, 0, 0.85)], "armL": [Vector3(1.55, 0, 0.08), Vector3(1.5, 0, 0.05)],
				"torso": [Vector3(st + 0.04, -0.55, 0), Vector3(st + 0.08, -0.45, 0)], "head": [Vector3(hs, 0.5, 0.05), Vector3(hs, 0.45, 0)],
				"step": 0.3}
		"aim", "aim_heavy":
			var hv := 1.6 if shape == "aim_heavy" else 1.0
			return {"armR": [Vector3(1.55, 0, -0.12), Vector3(1.55 + 0.2 * hv, 0, -0.1)], "armL": [Vector3(1.45, 0, 0.32), Vector3(1.45 + 0.15 * hv, 0, 0.3)],
				"torso": [Vector3(st - 0.05, -0.2, 0), Vector3(st + 0.14 * hv, -0.22, 0)], "head": [Vector3(hs + 0.05, 0.18, 0), Vector3(hs - 0.1 * hv, 0.2, 0)],
				"step": -0.4 * hv}
		"hurl":
			return {"armR": [Vector3(0.2, 0, -0.9), Vector3(1.65, 0, 0.05)], "armL": [Vector3(0.4, 0, 0.5), Vector3(-0.45, 0, -0.35)],
				"torso": [Vector3(st + 0.1, -0.45, 0), Vector3(st - 0.22, 0.4, 0)], "head": [Vector3(hs + 0.05, 0.35, 0), Vector3(hs + 0.12, -0.3, 0)],
				"step": 0.8, "drop": 0.03, "wrist": Vector2(0.4, -0.3)}
		"invoke":
			return {"armR": [Vector3(-2.75, 0, 0.4), Vector3(1.15, 0, 0.55)], "armL": [Vector3(-2.75, 0, -0.4), Vector3(1.15, 0, -0.55)],
				"torso": [Vector3(st + 0.2, 0, 0), Vector3(st - 0.28, 0, 0)], "head": [Vector3(-0.38, 0, 0), Vector3(hs + 0.2, 0, 0)],
				"rise": 0.05, "drop": 0.05}
		"point":
			return {"armR": [Vector3(0.45, 0, -0.7), Vector3(1.62, 0, 0.02)], "armL": [Vector3(0.7, 0, 0.55), Vector3(-0.35, 0, -0.3)],
				"torso": [Vector3(st + 0.05, -0.4, 0), Vector3(st - 0.12, 0.3, 0)], "head": [Vector3(hs + 0.08, 0.3, 0), Vector3(hs + 0.1, -0.25, 0)],
				"step": 0.5, "wrist": Vector2(0.3, -0.4)}
		"nova":
			return {"armR": [Vector3(1.0, 0, -1.0), Vector3(0.35, 0, 1.35)], "armL": [Vector3(1.0, 0, 1.0), Vector3(0.35, 0, -1.35)],
				"torso": [Vector3(st - 0.35, 0, 0), Vector3(st + 0.22, 0, 0)], "head": [Vector3(hs + 0.35, 0, 0), Vector3(-0.3, 0, 0)],
				"drop": -0.06, "rise": -0.1}
		"plant":
			return {"armR": [Vector3(0.4, 0, 0), Vector3(1.1, 0, -0.1)], "armL": [Vector3(0.2, 0, 0.2), Vector3(0.5, 0, 0.3)],
				"torso": [Vector3(st - 0.25, 0, 0), Vector3(st - 0.7, 0.1, 0)], "head": [Vector3(hs + 0.3, 0, 0), Vector3(hs + 0.45, 0, 0)],
				"step": 1.4, "drop": 0.22, "rise": -0.08}
		"lunge":
			return {"armR": [Vector3(-0.8, 0, 0.5), Vector3(1.6, 0, -0.4)], "armL": [Vector3(-0.8, 0, -0.5), Vector3(1.6, 0, 0.4)],
				"torso": [Vector3(st + 0.25, 0, 0), Vector3(st - 0.65, 0, 0)], "head": [Vector3(-0.2 + stoop * 0.3, 0, 0), Vector3(hs + 0.35, 0, 0)],
				"step": 1.1, "drop": 0.1, "rise": -0.06, "lunge": 0.18}
		"hurt":
			return {"torso": [Vector3(st + 0.35, 0, 0), Vector3(st + 0.1, 0, 0)], "head": [Vector3(0.35, 0, 0), Vector3(0.1, 0, 0)]}
	return {}

func _humanoid_attack(p: float, armR: Node3D, armL: Node3D, torso: Node3D, head: Node3D, hips: Node3D, legL: Node3D, legR: Node3D, handR: Node3D) -> void:
	if _P.is_empty(): _P = _shape_poses(-stoop)
	var P := _P
	if P.is_empty(): return
	var ph := _phases(p)
	var kw: float = ph[0]; var ks: float = ph[1]; var kr: float = ph[2]
	var bl := _attack_blend(p)
	var amp := 1.25 if heavy else 1.0
	var trem := 0.0
	if heavy and ks == 0.0 and anim_wind > 0.05:   # a boss holds the wind-up and shakes with it: readable, same timing
		trem = sin(t * 47.0) * 0.035 * smoothstep(0.55, 1.0, p / anim_wind)
	var nodes := {"armR": armR, "armL": armL, "torso": torso, "head": head}
	for nm in nodes:
		var n: Node3D = nodes[nm]
		if n == null or not P.has(nm): continue
		var rest: Vector3 = n.rotation
		var wv: Vector3 = P[nm][0]; var sv: Vector3 = P[nm][1]
		if heavy and nm == "torso": wv = rest + (wv - rest) * amp
		var cur := rest.lerp(wv, kw)
		cur = cur.lerp(sv, ks)
		cur = cur.lerp(rest, kr)
		if nm == "armR" or nm == "armL": cur.x += trem
		_put(n, cur, bl)
	# legs and hips: weight back in the wind-up, step and sink into the blow, recover
	var step: float = P.get("step", 0.0); var drop: float = P.get("drop", 0.0)
	var rise: float = P.get("rise", 0.0); var lunge: float = P.get("lunge", 0.0)
	var kstep := (ks - kw * 0.35) * (1.0 - kr)
	var ksink := ks * (1.0 - kr)
	var krise := kw * (1.0 - ks)
	if legL: _put(legL, legL.rotation + Vector3(0.42 * step * kstep, 0.0, 0.05 * absf(step) * ksink), bl)
	if legR: _put(legR, legR.rotation + Vector3(-0.32 * step * kstep, 0.0, -0.05 * absf(step) * ksink), bl)
	if hips:
		var hp: Vector3 = hips.position
		hips.position = hp.lerp(Vector3(hp.x, hp.y - drop * ksink * amp + rise * krise, hp.z - lunge * ksink), bl)
	if handR and (P.has("wrist") or P.has("twist")):
		# the wrist lays the weapon along the swing: cocked back in the wind-up, in line with the arm at the strike
		var wv2: Vector2 = P.get("wrist", Vector2.ZERO)
		var tw2: Vector2 = P.get("twist", Vector2.ZERO)
		var wx := lerpf(lerpf(lerpf(0.0, wv2.x, kw), wv2.y, ks), 0.0, kr)
		var wy := lerpf(lerpf(lerpf(0.0, tw2.x, kw), tw2.y, ks), 0.0, kr)
		_put(handR, Vector3(wx, wy, 0.0), bl)

static func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)

static func _ease_back(x: float) -> float:
	var c1 := 1.9
	var c3 := c1 + 1.0
	x = clampf(x, 0.0, 1.0)
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)

## ------------------------------------------------------------------ dodge roll
## A tucked forward roll around the hips (not a flip around the feet): tuck, roll, open out into a low landing.
func _tick_roll() -> void:
	var rp := clampf(roll_t / roll_dur, 0.0, 1.0)
	var spin := smoothstep(0.08, 0.82, rp)
	var th := -spin * TAU
	var tuck := smoothstep(0.0, 0.18, rp) * (1.0 - smoothstep(0.7, 0.95, rp))
	var land := sin(clampf((rp - 0.72) / 0.28, 0.0, 1.0) * PI)
	var h := 0.8                                   # roll around the body's middle, and dip low through it
	rotation.x = th
	var dip := 0.32 * sin(spin * PI)
	var off := Vector3(0.0, h - h * cos(th) - dip, -h * sin(th)) * scale_base
	position = Basis(Vector3.UP, rotation.y) * off + Vector3(0, -0.06 * land * scale_base, 0)
	if kind == "humanoid":
		var legL: Node3D = parts.get("legL"); var legR: Node3D = parts.get("legR")
		var armL: Node3D = parts.get("armL"); var armR: Node3D = parts.get("armR")
		var torso: Node3D = parts.get("torso"); var head: Node3D = parts.get("head"); var hips: Node3D = parts.get("hips")
		if legL: legL.rotation = Vector3(1.05 * tuck + 0.35 * land, 0, 0.04)
		if legR: legR.rotation = Vector3(0.9 * tuck - 0.3 * land, 0, -0.04)
		if torso: torso.rotation = Vector3(-stoop - 0.6 * tuck - 0.25 * land, 0, 0)
		if head: head.rotation = Vector3(0.5 * tuck + 0.1 * land, 0, 0)
		if armL: armL.rotation = Vector3(0.95 * tuck + 0.2 * land, 0, 0.45 * tuck)
		if armR: armR.rotation = Vector3(0.8 * tuck + 0.4 * land, 0, -0.45 * tuck)
		if hips: hips.position = Vector3(0.0, parts.get("hips_y", 0.95) - 0.08 * land, 0.0)
		_tick_skirt()
	if rp >= 1.0:
		roll_t = -1.0; rotation.x = 0.0; position = Vector3.ZERO

## ------------------------------------------------------------------ death
func _pick_fall() -> void:
	fall_sign = 1.0 if phase_seed > PI else -1.0
	var o = get_parent()
	var push := Vector3.ZERO
	if o != null and o is Node3D and is_inside_tree():
		var src = o.get("last_hit_by")
		if src != null and is_instance_valid(src) and src is Node3D and src != o:
			push = (o as Node3D).global_position - (src as Node3D).global_position
	push.y = 0.0
	if push.length() < 0.05:
		fall = ["back", "fwd", "side"][int(phase_seed * 10.0) % 3]
		return
	var l := global_transform.basis.orthonormalized().inverse() * push
	if absf(l.x) > absf(l.z) * 1.3:
		fall = "side"; fall_sign = signf(l.x)          # pushed toward +X -> topples that way
	elif l.z > 0.0: fall = "back"                     # hit from the front: thrown back
	else: fall = "fwd"

## Death: the body takes the blow, the knees go, and it drops with weight (accelerating, a small bounce, settle).
func _tick_death(dt: float) -> void:
	var tt := dead_t
	var keep_y := position.y      # once the body has settled the owner may sink the corpse (enemy.gd): leave y to it
	_tick_death_pose(dt, tt)
	if tt > 1.8: position.y = keep_y

func _tick_death_pose(dt: float, tt: float) -> void:
	match kind:
		"humanoid": _death_humanoid(tt)
		"quad":
			var stumble := smoothstep(0.0, 0.25, tt)
			var f2 := clampf((tt - 0.15) / 0.45, 0.0, 1.0); f2 = f2 * f2
			var bnc := sin(clampf((tt - 0.6) / 0.22, 0.0, 1.0) * PI) * 0.1
			rotation.z = (PI / 2.0 * f2 - bnc * f2) * fall_sign * 0.95
			position.y = 0.0
			var body: Node3D = parts.get("body")
			if body:
				body.rotation = Vector3(-0.35 * stumble * (1.0 - f2 * 0.6), 0.0, 0.0)   # front legs go first: nose dips
				body.position = Vector3(0.0, parts.get("body_y", 0.55) - 0.15 * stumble, 0.0)
			for n in ["legFL", "legFR", "legBL", "legBR"]:
				if parts.has(n):
					var front: bool = n.begins_with("legF")
					var kick := sin(tt * 26.0 + (1.0 if front else 0.0)) * 0.45 * smoothstep(0.6, 0.9, tt) * (1.0 - smoothstep(0.9, 1.8, tt))
					parts[n].rotation = Vector3((0.9 if front else -0.3) * stumble * (1.0 - f2) + 0.35 * f2 + kick, 0, 0)
			if parts.has("head"): parts.head.rotation = Vector3(0.5 * stumble + 0.2 * f2, 0.0, 0.3 * f2 * fall_sign)
			if parts.has("tail"): parts.tail.rotation = Vector3(0.0, sin(tt * 8.0) * 0.3 * (1.0 - smoothstep(0.3, 1.2, tt)), 0.0)
		"floater":
			var f3 := clampf(tt / 0.9, 0.0, 1.0)
			var b: Node3D = parts.get("body")
			position.y = -0.7 * f3 * f3
			rotation.x = 0.7 * f3
			rotation.y += dt * 2.5 * (1.0 - f3)
			if b: b.scale = Vector3.ONE * (1.0 + 0.25 * sin(minf(tt * 4.0, PI))) * (1.0 - 0.3 * f3)
			if parts.has("armL"):
				parts.armL.rotation = Vector3(-2.4 * (1.0 - f3), 0, 0.7)
				parts.armR.rotation = Vector3(-2.4 * (1.0 - f3), 0, -0.7)
		"blob":
			var f4 := smoothstep(0.0, 0.7, tt)
			var wob := sin(tt * 18.0) * 0.12 * (1.0 - f4)
			if parts.has("body"): parts.body.scale = Vector3(1.0 + 0.35 * f4 + wob, 1.0 - 0.62 * f4 - wob, 1.0 + 0.35 * f4 + wob)
			for i in range(8):
				var n4 = "tent%d" % i
				if parts.has(n4): parts[n4].rotation.x = lerpf(parts[n4].rotation.x, 1.1, f4)
		"swarm":
			var f5 := clampf(tt / 0.7, 0.0, 1.0)
			for i in swarm.size():
				var bat: Node3D = swarm[i]
				bat.position.y = lerpf(bat.position.y, 0.05, f5 * f5)
				bat.rotation.z = lerpf(bat.rotation.z, PI * 0.9 * (1 if i % 2 == 0 else -1), f5)
				if bat.get_child_count() >= 2:
					bat.get_child(0).rotation.z = 0.2; bat.get_child(1).rotation.z = -0.2
		"mimic":
			var f6 := smoothstep(0.0, 0.5, tt)
			if parts.has("lid"): parts.lid.rotation.x = -1.4 * f6 + sin(tt * 30.0) * 0.1 * (1.0 - f6)
			rotation.z = 0.25 * f6 * fall_sign
		_:
			pass

func _death_humanoid(tt: float) -> void:
	var legL: Node3D = parts.get("legL"); var legR: Node3D = parts.get("legR")
	var armL: Node3D = parts.get("armL"); var armR: Node3D = parts.get("armR")
	var torso: Node3D = parts.get("torso"); var head: Node3D = parts.get("head"); var hips: Node3D = parts.get("hips")
	var hy: float = parts.get("hips_y", 0.95)
	var take := sin(clampf(tt / 0.2, 0.0, 1.0) * PI)        # the blow lands: thrown off balance
	var buckle := smoothstep(0.1, 0.42, tt)                 # knees go
	var g := clampf((tt - 0.32) / 0.42, 0.0, 1.0); g = g * g # the drop, accelerating
	var bnc := sin(clampf((tt - 0.74) / 0.22, 0.0, 1.0) * PI) * 0.14 * g
	var settle := smoothstep(0.9, 1.6, tt)
	match fall:
		"back":
			# staggers back, sits down hard, falls flat on the back, arms flung out
			var leg := 1.2 * buckle + 0.28 * g
			if legL: legL.rotation = Vector3(leg, 0.12 * g, -0.12 * g)
			if legR: legR.rotation = Vector3(leg * 0.92, -0.1 * g, 0.14 * g)
			if hips:
				hips.position = Vector3(0.0, maxf(hy * cos(leg), 0.16), 0.08 * take)
				hips.rotation = Vector3.ZERO
			if torso: torso.rotation = Vector3(-stoop * (1.0 - buckle) + 0.35 * take - 0.3 * buckle * (1.0 - g) + 1.5 * g - bnc, 0.15 * buckle, 0.0)
			if head: head.rotation = Vector3(0.4 * take - 0.25 * buckle * (1.0 - g) - 0.1 * g, 0.55 * settle * fall_sign, 0.0)
			if armL: armL.rotation = Vector3(-0.9 * take + 0.3 * buckle * (1.0 - g) - 0.4 * g, 0.0, -1.15 * g - 0.2 * take)
			if armR: armR.rotation = Vector3(-0.7 * take + 0.25 * buckle * (1.0 - g) - 0.25 * g, 0.0, 1.05 * g + 0.2 * take)
			rotation.x = 0.0; rotation.z = 0.0; position.y = 0.0
		"side":
			var d := fall_sign
			if legL: legL.rotation = Vector3(0.55 * buckle * (1.0 - g * 0.5), 0.0, 0.25 * g * d)
			if legR: legR.rotation = Vector3(0.25 * buckle * (1.0 - g * 0.5), 0.0, 0.1 * g * d)
			if hips:
				hips.position = Vector3(0.0, hy - 0.16 * buckle * (1.0 - g), 0.0)
				hips.rotation = Vector3(0.0, 0.0, -0.1 * take * d)
			if torso: torso.rotation = Vector3(-stoop * (1.0 - buckle) - 0.4 * buckle * (1.0 - g), 0.25 * buckle * d, -0.25 * take * d - 0.2 * g * d)
			if head: head.rotation = Vector3(-0.35 * buckle + 0.2 * g, 0.0, 0.3 * take * d - 0.5 * settle * d)
			if armL: armL.rotation = Vector3(-0.5 * take + 0.4 * buckle - 1.3 * g * (1.0 if d < 0 else 0.3), 0.0, 0.3 + 0.4 * g)
			if armR: armR.rotation = Vector3(-0.5 * take + 0.4 * buckle - 1.3 * g * (1.0 if d > 0 else 0.3), 0.0, -0.3 - 0.4 * g)
			rotation.z = -d * (PI / 2.0 * 0.93 * g - bnc)
			rotation.x = 0.0
			position.y = 0.0
		_:
			# folds at the waist, knees give, pitches face-down, arms thrown out to break the fall
			if legL: legL.rotation = Vector3(0.75 * buckle * (1.0 - g * 0.65), 0, 0.15 * g)
			if legR: legR.rotation = Vector3(0.5 * buckle * (1.0 - g * 0.65), 0, -0.2 * g)
			if hips:
				hips.position = Vector3(0.0, hy, 0.0)
				hips.rotation = Vector3.ZERO
			if torso: torso.rotation = Vector3(-stoop - 0.25 * take - 0.55 * buckle * (1.0 - g * 0.75), 0.2 * buckle * fall_sign, 0)
			if head: head.rotation = Vector3(-0.5 * buckle + 0.95 * g, 0.35 * g * fall_sign, 0.2 * g)
			if armL: armL.rotation = Vector3(lerpf(-0.2 + 0.4 * take, -2.6, g), 0, 0.3 + 0.55 * g)
			if armR: armR.rotation = Vector3(lerpf(-0.2 + 0.3 * take, -2.2, g), 0, -0.3 - 0.75 * g)
			rotation.x = -PI / 2.0 * g + bnc
			rotation.z = 0.0
			position.y = -0.14 * buckle * (1.0 - g)
	_tick_skirt()

## Rising (revived enemies, companions back on their feet): ease out of whatever pose it lay in.
func _tick_rise(dt: float) -> void:
	if _rise_from.is_empty():
		_rise_from = {"rot": rotation, "pos": position}
		for nm in ["hips", "torso", "head", "armL", "armR", "legL", "legR", "body"]:
			var n: Node3D = parts.get(nm)
			if n: _rise_from[nm] = [n.rotation, n.position]
	rise_t += dt
	var k := smoothstep(0.0, 1.0, clampf(rise_t / 1.0, 0.0, 1.0))
	var r0: Vector3 = _rise_from.rot
	rotation = Vector3(lerpf(r0.x, 0.0, k), rotation.y, lerpf(r0.z, 0.0, k))
	var p0: Vector3 = _rise_from.pos
	position = p0.lerp(Vector3.ZERO, k)
	for nm in ["hips", "torso", "head", "armL", "armR", "legL", "legR", "body"]:
		if not _rise_from.has(nm): continue
		var n: Node3D = parts.get(nm)
		if n == null: continue
		var rr: Vector3 = _rise_from[nm][0]
		n.rotation = rr.lerp(Vector3(-stoop if nm == "torso" else 0.0, 0.0, 0.0), k)
		var pp: Vector3 = _rise_from[nm][1]
		if nm == "hips": n.position = pp.lerp(Vector3(0.0, parts.get("hips_y", 0.95), 0.0), k)
		if nm == "body" and parts.has("body_y"): n.position = pp.lerp(Vector3(0.0, parts.body_y, 0.0), k)
	if kind == "humanoid": _tick_skirt()
	if k >= 1.0:
		rise_t = -1.0; rotation.x = 0.0; rotation.z = 0.0; position = Vector3.ZERO
		_rise_from = {}

## ------------------------------------------------------------------ quadrupeds
func _tick_quad(dt: float, mv: float) -> void:
	var mvc := clampf(mv, 0.0, 1.0)
	var body: Node3D = parts.get("body")
	var head: Node3D = parts.get("head")
	var tail: Node3D = parts.get("tail")
	var by: float = parts.get("body_y", 0.55)
	var ph := phase * 1.3
	var s := sin(ph)
	var lf := 0.0; var lr := 0.0; var bl := 0.0; var br := 0.0   # FL, FR, BL, BR leg swings
	var bob := 0.0; var pitch := 0.0; var roll := 0.0; var yaw := 0.0
	var hx := 0.0; var hyw := 0.0
	match gait:
		"gallop":
			# bounding: front pair nearly together, back pair half a stride behind; the body pitches with it
			var a := 0.95 * mvc
			lf = sin(ph) * a; lr = sin(ph - 0.45) * a
			bl = sin(ph + PI) * a; br = sin(ph + PI - 0.45) * a
			pitch = sin(ph + 0.6) * 0.13 * mvc
			bob = (0.5 + 0.5 * sin(ph * 2.0 - 0.5)) * 0.09 * mvc
			hx = -pitch * 0.7 + 0.08 * mvc
		"skitter":
			# quick, small, nervous: rapid diagonal steps, a body that jitters and a head that darts
			var a2 := 0.6 * mvc
			lf = s * a2; br = s * a2; lr = -s * a2; bl = -s * a2
			bob = absf(s) * 0.03 * mvc
			yaw = (sin(t * 23.0 + phase_seed) * 0.06 + sin(t * 9.0) * 0.04) * mvc
			roll = s * 0.06 * mvc
			hyw = sin(t * 3.1 + phase_seed) * 0.3 * (1.0 - mvc) + (0.25 if sin(t * 1.7 + phase_seed) > 0.85 else 0.0)
			hx = 0.1 * mvc
		"heavy":
			# four-beat walk: each foot in turn, the head dips with the front steps, the bulk rolls
			var a3 := 0.5 * mvc
			lf = sin(ph) * a3; br = sin(ph + PI * 0.5) * a3
			lr = sin(ph + PI) * a3; bl = sin(ph + PI * 1.5) * a3
			bob = -absf(sin(ph)) * 0.05 * mvc
			roll = s * 0.06 * mvc
			hx = absf(sin(ph)) * 0.12 * mvc
			pitch = sin(ph * 2.0) * 0.03 * mvc
		"slither":
			# a long body that winds: a yaw wave down the body into the tail, the legs only paddle
			var a4 := 0.35 * mvc
			lf = s * a4; br = s * a4; lr = -s * a4; bl = -s * a4
			yaw = s * 0.22 * (0.4 + mvc)
			hyw = -yaw * 0.8
			roll = sin(ph - 0.5) * 0.05
		_:
			var sw := s * 0.8 * mvc
			lf = sw; br = sw; lr = -sw; bl = -sw
			bob = absf(s) * 0.06 * mvc
			roll = s * 0.04 * mvc
			hx = sin(ph * 2.0) * 0.06 * mvc
	if parts.has("legFL"): parts.legFL.rotation = Vector3(lf, 0, 0)
	if parts.has("legFR"): parts.legFR.rotation = Vector3(lr, 0, 0)
	if parts.has("legBL"): parts.legBL.rotation = Vector3(bl, 0, 0)
	if parts.has("legBR"): parts.legBR.rotation = Vector3(br, 0, 0)
	var breath := sin(t * 2.0 + phase_seed)
	var e := _flinch_e()
	var fa := (0.1 if heavy else 0.3) * e
	if body:
		body.position = Vector3(-flinch_v.x * fa * 0.3, by + bob + breath * 0.01 * (1.0 - mvc), flinch_v.y * fa * 0.4)
		body.rotation = Vector3(pitch + flinch_v.y * fa * 0.5, yaw, roll + _turn * mvc * 0.8 - flinch_v.x * fa * 0.6)
	if tail:
		var ty := sin(t * (3.0 + 4.0 * mvc) + phase) * 0.4
		if gait == "slither": ty = sin(ph - 1.3) * 0.75 * (0.4 + mvc)
		tail.rotation = Vector3(-pitch * 1.5, ty - _turn * 1.2, 0.0)
	if head:
		head.rotation = Vector3(sin(t * 1.3) * 0.05 + hx - fa * 0.4, sin(t * 0.7 + phase_seed) * 0.15 * (1.0 - mvc) + hyw + _turn * 0.6, 0.0)
	var p = _anim_p()
	if p >= 0.0 and body:
		_quad_attack(p, body, head)

func _quad_attack(p: float, body: Node3D, head: Node3D) -> void:
	var by: float = parts.get("body_y", 0.55)
	if anim_kind == "hurt":
		body.rotation.x += 0.2 * sin(p * PI)
		return
	var ph := _phases(p)
	var kw: float = ph[0]; var ks: float = ph[1]; var kr: float = ph[2]
	var bl := _attack_blend(p)
	var coil := kw * (1.0 - ks)          # crouch back, weight on the haunches
	var hit := ks * (1.0 - kr)           # the lunge
	if heavy:
		# rears up on the hind legs (front hooves pawing), then comes down head / antlers first
		var tr := sin(t * 30.0) * 0.06 * coil
		body.rotation.x = lerpf(body.rotation.x, 0.5 * coil - 0.3 * hit, bl)
		body.position.y = lerpf(body.position.y, by + 0.25 * coil - 0.08 * hit, bl)
		body.position.z = lerpf(body.position.z, 0.1 * coil - 0.35 * hit, bl)
		for n in ["legFL", "legFR"]:
			if parts.has(n): parts[n].rotation.x = lerpf(parts[n].rotation.x, 0.9 * coil + 0.2 * hit + tr, bl)
		for n2 in ["legBL", "legBR"]:
			if parts.has(n2): parts[n2].rotation.x = lerpf(parts[n2].rotation.x, -0.35 * coil, bl)
		if head: head.rotation.x = lerpf(head.rotation.x, -0.35 * coil + 0.65 * hit, bl)
		return
	body.rotation.x = lerpf(body.rotation.x, 0.12 * coil - 0.32 * hit, bl)
	body.position.y = lerpf(body.position.y, by - 0.1 * coil + 0.06 * hit, bl)
	body.position.z = lerpf(body.position.z, 0.18 * coil - 0.42 * hit, bl)
	for n in ["legFL", "legFR"]:
		if parts.has(n): parts[n].rotation.x = lerpf(parts[n].rotation.x, -0.3 * coil + 0.85 * hit, bl)
	for n2 in ["legBL", "legBR"]:
		if parts.has(n2): parts[n2].rotation.x = lerpf(parts[n2].rotation.x, 0.45 * coil - 0.65 * hit, bl)
	if head: head.rotation.x = lerpf(head.rotation.x, 0.3 * coil - 0.2 * hit + 0.45 * hit * sin(clampf(ks, 0.0, 1.0) * PI), bl)

## ------------------------------------------------------------------ floaters
func _tick_floater(dt: float, mv: float) -> void:
	var mvc := clampf(mv, 0.0, 1.0)
	var b: Node3D = parts.get("body")
	var by: float = parts.get("body_y", 1.2)
	var e := _flinch_e()
	var fa := (0.12 if heavy else 0.35) * e
	var flap := t * (11.0 + 7.0 * mvc)
	if b:
		var drift := sin(t * 1.7 + phase_seed) * 0.12
		var sway := sin(t * 0.83 + phase_seed) * 0.07
		if gait == "glide": drift = sin(flap - 0.8) * 0.06 + sin(t * 1.1) * 0.05   # lifts on each downstroke
		b.position = Vector3(sway - flinch_v.x * fa * 0.5, by + drift, flinch_v.y * fa * 0.5)
		b.rotation = Vector3(-mvc * 0.32 + flinch_v.y * fa + sin(t * 1.3) * 0.04, 0.0, sin(t * 0.9 + phase_seed) * 0.06 + _turn * 1.2 - flinch_v.x * fa)
		if secondary and gait == "drift":
			var pulse := 1.0 + sin(t * 3.0 + phase_seed) * 0.035
			b.scale = Vector3(pulse, 2.0 - pulse, pulse)
		else:
			b.scale = Vector3.ONE
	if parts.has("armL"):
		# arms trail and ripple like cloth in water; they stream back when it moves
		parts.armL.rotation = Vector3(-0.55 * mvc + sin(t * 2.4 + phase_seed) * 0.18, 0.0, 0.5 + sin(t * 2.5) * 0.2)
		parts.armR.rotation = Vector3(-0.55 * mvc + sin(t * 2.4 + phase_seed + 1.3) * 0.18, 0.0, -0.5 - sin(t * 2.5 + 0.4) * 0.2)
	if parts.has("wingL"):
		var f := sin(flap) * (0.6 + 0.15 * mvc)
		parts.wingL.rotation.z = 0.4 + f; parts.wingR.rotation.z = -0.4 - f
	var p = _anim_p()
	if p >= 0.0 and b:
		var ph := _phases(p)
		var kw: float = ph[0]; var ks: float = ph[1]; var kr: float = ph[2]
		var bl := _attack_blend(p)
		var coil := kw * (1.0 - ks)
		var hit := ks * (1.0 - kr)
		var cast := anim_kind == "cast"
		b.position.y = lerpf(b.position.y, by + (0.15 if cast else 0.25) * coil - 0.15 * hit, bl)
		b.position.z = lerpf(b.position.z, 0.15 * coil - (0.1 if cast else 0.45) * hit, bl)
		b.rotation.x = lerpf(b.rotation.x, 0.3 * coil - 0.5 * hit, bl)
		if cast:
			var swell := 1.0 + 0.18 * coil + 0.08 * hit
			b.scale = b.scale.lerp(Vector3(swell, swell, swell), bl)
		if parts.has("armL"):
			var ax := -2.1 * coil + 1.45 * hit
			var az := 0.9 * hit if cast else 0.0
			parts.armL.rotation = parts.armL.rotation.lerp(Vector3(ax, 0.0, 0.5 + az), bl)
			parts.armR.rotation = parts.armR.rotation.lerp(Vector3(ax, 0.0, -0.5 - az), bl)

## ------------------------------------------------------------------ blobs, swarms, mimics
func _tick_blob(dt: float, mv: float) -> void:
	var b: Node3D = parts.get("body")
	var e := _flinch_e()
	if b:
		var s = 1.0 + sin(t * 1.5) * 0.04 + (sin(t * 4.3 + phase_seed) * 0.015 if secondary else 0.0)
		var hitw := 0.12 * e * (0.4 if heavy else 1.0)
		b.scale = Vector3(s + hitw, 1.0 / s - hitw, s + hitw)
	if parts.has("maw"):
		var open: float = parts.get("maw_open", 0.0)
		parts.maw.scale = Vector3(1, lerpf(0.4, 1.0, open), 1)
	for i in range(8):
		var n = "tent%d" % i
		if parts.has(n):
			parts[n].rotation.x = sin(t * 2.0 + i) * 0.25 + 0.3 * e
			parts[n].rotation.z = cos(t * 1.7 + i * 1.3) * 0.25
	var p = _anim_p()
	if p >= 0.0 and b:
		var ph := _phases(p)
		var kw: float = ph[0]; var ks: float = ph[1]; var kr: float = ph[2]
		var coil := kw * (1.0 - ks)
		var hit := ks * (1.0 - kr)
		# squash down to gather, then stretch up and out at the strike
		b.scale *= Vector3(1.0 + 0.16 * coil - 0.06 * hit, 1.0 - 0.18 * coil + 0.22 * hit, 1.0 + 0.16 * coil - 0.06 * hit)
		if parts.has("maw"): parts.maw.scale.y = lerpf(parts.maw.scale.y, 1.15, hit)
		for i in range(8):
			var n2 = "tent%d" % i
			if parts.has(n2): parts[n2].rotation.x += -0.5 * coil + 0.9 * hit * sin(i * 1.7 + 1.0)

func _tick_swarm(dt: float) -> void:
	var p = _anim_p()
	var dive := 0.0
	if p >= 0.0:
		var ph := _phases(p)
		dive = float(ph[1]) * (1.0 - float(ph[2])) - 0.3 * float(ph[0]) * (1.0 - float(ph[1]))
	var e := _flinch_e()
	for i in swarm.size():
		var bat: Node3D = swarm[i]
		var a = t * (2.0 + i * 0.3) + i * 1.7
		var r := 0.5 + sin(t * 1.3 + i * 2.1) * 0.12 + 0.3 * e
		var stag := clampf(dive * 1.4 - (i % 3) * 0.15, -0.3, 1.0)      # the cloud dives in a ragged wave
		var jit := sin(t * 7.0 + i * 3.0) * 0.06 if secondary else 0.0
		bat.position = Vector3(cos(a) * r, 0.7 + sin(a * 1.3 + i) * 0.35 + jit - 0.25 * maxf(stag, 0.0), sin(a) * r - 0.85 * stag)
		bat.rotation = Vector3(0.4 * maxf(stag, 0.0), -a, sin(a) * 0.35)
		var f = sin(t * (20.0 + i) + i) * 0.85
		if bat.get_child_count() >= 2:
			bat.get_child(0).rotation.z = f; bat.get_child(1).rotation.z = -f

func _tick_mimic(dt: float, mv: float) -> void:
	var mvc := clampf(mv, 0.0, 1.0)
	var lid: Node3D = parts.get("lid")
	if lid:
		var open: float = parts.get("open", 0.0)
		lid.rotation.x = -open * 1.0 + sin(t * 8.0) * 0.05 * open - absf(sin(phase * 0.8)) * 0.25 * mvc
	var b: Node3D = parts.get("body")
	if b:
		b.position = Vector3(0.0, absf(sin(phase * 0.8)) * 0.15 * mvc, 0.0)
		b.rotation = Vector3(-0.12 * mvc * cos(phase * 0.8), 0.0, sin(phase * 0.8) * 0.05 * mvc)
	var p = _anim_p()
	if p >= 0.0 and lid:
		var ph := _phases(p)
		var coil: float = float(ph[0]) * (1.0 - float(ph[1]))
		var hit: float = float(ph[1]) * (1.0 - float(ph[2]))
		lid.rotation.x = -1.25 * coil + 0.05 * hit
		if b: b.position.z = 0.12 * coil - 0.35 * hit
