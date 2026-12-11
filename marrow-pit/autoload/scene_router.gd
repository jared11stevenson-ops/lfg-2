extends Node
## Fade transitions between top-level screens, with a back stack.

const FADE_TIME: float = 0.25

var _fade: ColorRect
var _busy: bool = false
var _stack: Array[String] = []


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.04, 0.035, 1.0)
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)


func go_to(scene_path: String, push_current: bool = false) -> void:
	if _busy:
		return
	_busy = true
	if push_current and get_tree().current_scene != null:
		_stack.append(get_tree().current_scene.scene_file_path)
	var fade_time: float = 0.0 if Settings.model.reduce_motion else FADE_TIME
	await _fade_to(1.0, fade_time)
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("SceneRouter: cannot load %s" % scene_path)
	await get_tree().process_frame
	await _fade_to(0.0, fade_time)
	EventBus.screen_changed.emit(scene_path)
	_busy = false


func go_back() -> void:
	if _stack.is_empty():
		return
	go_to(_stack.pop_back())


func _fade_to(alpha: float, duration: float) -> void:
	if duration <= 0.0:
		_fade.modulate.a = alpha
		return
	var tw: Tween = create_tween()
	tw.tween_property(_fade, "modulate:a", alpha, duration)
	await tw.finished
