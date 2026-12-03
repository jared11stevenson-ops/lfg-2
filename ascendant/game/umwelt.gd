class_name Umwelt
extends CanvasLayer
## The world as the player's own body perceives it (the signature idea made visible). Short sight dims and blurs the rim of the view; the
## kind's lead sense then draws what it can feel beyond sight: echo pings (bats), scent plumes, ground tremors. N toggles it.
const MAX_SRC := 24
var play
var rect: ColorRect
var mat: ShaderMaterial
var label := ""
var on := Settings.sense_view
var t := 0.0
var lite := false              # set by the frame-time guard on a slow machine: no sense overlays, weaker grade
var slow_t := 0.0
var guard_enabled := true
var guard_note := ""

## Pure: which sense leads for a body, and how far each reaches. ph is a phenotype.
static func profile(ph: Dictionary) -> Dictionary:
	var sight := float(ph.get("sight", 200.0)); var smell := float(ph.get("smell", 100.0)); var vibe := float(ph.get("vibe", 0.0)); var hear := float(ph.get("hear", 100.0))
	var mode := "sight"; var reach := sight
	if int(ph.get("bp", -1)) == Genome.BP.BAT:
		mode = "echo"; reach = maxf(hear, 220.0)
	elif vibe >= 200.0 and vibe / 260.0 >= smell / 360.0 - 0.1:
		mode = "tremor"; reach = vibe * 1.6
	elif smell >= 305.0 and smell / 360.0 >= sight / 420.0 + 0.1:
		mode = "scent"; reach = smell * 1.4
	return {"mode": mode, "reach": reach, "sight": sight}

static func mode_name(mode: String) -> String:
	return {"sight": "Sight", "echo": "Echo-sight", "scent": "Scent-sense", "tremor": "Tremor-sense"}.get(mode, "Sight")

func _init() -> void:
	layer = 5
	rect = ColorRect.new(); rect.set_anchors_preset(Control.PRESET_FULL_RECT); rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new(); mat.shader = load("res://art/shaders/umwelt.gdshader")
	rect.material = mat
	add_child(rect)

## Frame-time guard: if the game stays under about 15 fps for several seconds, drop to a lite look rather than let a weak GPU stall.
func _guard(dt: float) -> void:
	if lite or not guard_enabled or t < 8.0: return          # the first seconds (shader compile, world build) are always slow
	if dt > 0.07: slow_t += dt
	else: slow_t = maxf(slow_t - dt * 2.0, 0.0)
	if slow_t > 6.0:
		lite = true; guard_note = "Visual effects reduced: the game was running slowly."
		if play != null: play.chronicle.append(guard_note)
		if play != null and play.atmo != null: play.atmo.visible = false

func _process(dt: float) -> void:
	t += dt
	rect.visible = not Settings.safe_mode
	if Settings.safe_mode:
		label = "Safe mode, F9 for full effects"; return
	_guard(dt)
	if play != null and play.grading != null: play.grading.apply(mat, lite)
	if play == null or not is_instance_valid(play.player):
		mat.set_shader_parameter("amount", 0.0); mat.set_shader_parameter("n_src", 0); return
	if not rect.is_inside_tree(): return
	var p: Critter = play.player
	var vp := rect.get_viewport_rect().size
	if vp.y <= 1.0: return
	var xf: Transform2D = rect.get_viewport().get_canvas_transform()
	var prof := profile(p.ph)
	var zoom := xf.get_scale().x
	var to_h := zoom / vp.y
	var pc: Vector2 = xf * p.global_position
	mat.set_shader_parameter("center", pc / vp)
	mat.set_shader_parameter("aspect", vp.x / vp.y)
	# the rim only closes in on bodies that see poorly; keen-eyed kinds keep a wide, clear view
	var sr := clampf(float(prof["sight"]) * to_h, 0.3, 1.2)
	mat.set_shader_parameter("sight_r", sr)
	var poor := clampf(1.0 - float(prof["sight"]) / 330.0, 0.0, 1.0)
	mat.set_shader_parameter("dim", poor * 0.9)
	mat.set_shader_parameter("blur", 1.0 + poor * 3.0)
	var m: String = str(prof["mode"])
	mat.set_shader_parameter("mode", {"sight": 0, "echo": 1, "scent": 2, "tremor": 3}[m])
	var sense_r := clampf(float(prof["reach"]) * to_h, 0.25, 1.1)
	mat.set_shader_parameter("sense_r", sense_r)
	mat.set_shader_parameter("time", t)
	mat.set_shader_parameter("amount", 1.0 if (on and not Settings.reduce_motion and not lite) else 0.0)
	var srcs := PackedVector4Array()
	if m == "scent" or m == "tremor":
		var reach_w: float = float(prof["reach"])
		for c in play.critters:
			var o: Critter = c
			if o == p or not is_instance_valid(o) or srcs.size() >= MAX_SRC: continue
			var dd: float = o.global_position.distance_to(p.global_position)
			if dd > reach_w: continue
			if m == "tremor" and o.vel.length() < 8.0: continue
			var sp: Vector2 = (xf * o.global_position) / vp
			srcs.append(Vector4(sp.x, sp.y, 1.0 if float(o.carniv) < 0.35 else -1.0, 1.0 - dd / reach_w))
		if m == "scent":
			for cc in play.carcasses:
				if not is_instance_valid(cc) or srcs.size() >= MAX_SRC: continue
				var dd2: float = cc.global_position.distance_to(p.global_position)
				if dd2 > reach_w: continue
				var sp2: Vector2 = (xf * cc.global_position) / vp
				srcs.append(Vector4(sp2.x, sp2.y, 1.0, 1.0 - dd2 / reach_w))
	var n := srcs.size()
	while srcs.size() < MAX_SRC: srcs.append(Vector4())
	mat.set_shader_parameter("src", srcs)
	mat.set_shader_parameter("n_src", n)
	label = mode_name(m) + (" (lite)" if lite else "") + (" (off: reduced motion)" if Settings.reduce_motion else "")
