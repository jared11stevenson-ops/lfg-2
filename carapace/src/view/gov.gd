class_name Gov
extends Node
## Keeps the frame rate up on phones nobody tested: watches frame times and walks a ladder of quality steps.
## Modes: auto (walks the ladder), sharp (top step), balanced (third step), battery (30 fps, low step).
const LADDER := [
	{"scale": 1.0, "msaa": 1, "shadow": 2048, "crowd": 1.0}, {"scale": .85, "msaa": 1, "shadow": 2048, "crowd": 1.0}, {"scale": .75, "msaa": 0, "shadow": 2048, "crowd": .65},
	{"scale": .65, "msaa": 0, "shadow": 1024, "crowd": .4}, {"scale": .55, "msaa": 0, "shadow": 0, "crowd": .2}]
const WINDOW := 90; const SLOW := 19.6; const HEADROOM := 9.5
var level := 0; var ceil_ := 0; var n := 0; var times := PackedFloat32Array(); var calm := 0; var since_up := 99; var stage: Node; var frozen := false

func _ready() -> void: times.resize(WINDOW); RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true); set_mode()
func set_mode() -> void:
	var m: String = Game.cfg.get("gfx", "auto"); Engine.max_fps = 30 if m == "battery" else 60; ceil_ = 0
	level = {"auto": clampi(int(Game.cfg.get("gov", 0)), 0, LADDER.size() - 1), "sharp": 0, "balanced": 2, "battery": 3}.get(m, 0); apply()
func watch(s: Node) -> void: stage = s; n = 0; apply.call_deferred()   # a new scene: its loading hitches do not count
func apply() -> void:
	if frozen: return
	var q: Dictionary = LADDER[level]; var v := get_viewport(); v.scaling_3d_scale = q.scale; v.msaa_3d = q.msaa as Viewport.MSAA
	if q.shadow: RenderingServer.directional_shadow_atlas_set_size(q.shadow, true)
	var a: ArenaSet = null
	if is_instance_valid(stage): a = stage if stage is ArenaSet else stage.get("arena")
	if a and a.sun: a.sun.shadow_enabled = q.shadow > 0
	if a and a.crowd: a.crowd.multimesh.visible_instance_count = int(a.crowd.multimesh.instance_count * q.crowd)
func _process(d: float) -> void:
	if frozen or Game.cfg.get("gfx", "auto") != "auto" or get_tree().paused or not is_instance_valid(stage): return
	times[n] = d * 1000.0; n += 1
	if n < WINDOW: return
	n = 0; var s := times.duplicate(); s.sort(); var to := judge(s[WINDOW / 2], RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	if to != level: level = to; Game.cfg.gov = level; apply()
## Pure decision so it can be tested: median frame time and GPU time in, next step out.
func judge(median: float, gpu: float) -> int:
	since_up += 1
	if median > SLOW:
		calm = 0
		if since_up < 4: ceil_ = mini(level + 1, LADDER.size() - 1)   # the last step up was a mistake: do not try it again
		return mini(level + (2 if median > 30.0 else 1), LADDER.size() - 1)
	calm += 1
	if calm >= 6 and level > ceil_ and gpu > 0 and gpu < HEADROOM: calm = 0; since_up = 0; return level - 1
	return level
