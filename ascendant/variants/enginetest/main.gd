extends Control
## ENGINE TEST: a tiny screen with no game code, no shaders, no audio, no assets. If you can read it, the Godot engine started on this phone and drew a frame.
## It prints what the engine reports about the device, counts frames (a frozen app shows a frozen counter and a frozen bar) and changes the background when touched (proves input).
## The same text goes to user://enginetest.txt (app-private on a phone: only readable with adb) and to the log (print).

const BGS: Array[Color] = [
	Color(0.05, 0.12, 0.22), Color(0.40, 0.08, 0.08), Color(0.06, 0.30, 0.12),
	Color(0.32, 0.24, 0.04), Color(0.24, 0.08, 0.34), Color(0.02, 0.02, 0.02),
]
const GPU_TYPES: Array[String] = ["other", "integrated", "discrete", "virtual", "cpu"]

var _vb: VBoxContainer
var _title: Label
var _body: Label
var _live: Label
var _bg_i := 0
var _frames := 0
var _touches := 0
var _mouse_clicks := 0
var _last_input := "none yet"
var _t0 := 0
var _static_text := ""
var _static_lines: Array[String] = []
var _screen_lines: Array[String] = []
var _size_px := 40
var _fit_frames := 0

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	var vname: String = str(ProjectSettings.get_setting("etest/variant_name", "?"))
	_vb = VBoxContainer.new()
	_vb.add_theme_constant_override("separation", 0)
	_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vb)
	_title = _make_label(44)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.text = "ENGINE TEST %s\nif you can read this, the engine started" % vname
	_body = _make_label(_size_px)
	_live = _make_label(_size_px)
	_gather(vname)
	_body.text = _static_text
	_layout()
	get_viewport().size_changed.connect(_layout)
	for l in _static_lines:
		print("[enginetest] ", l)

func _make_label(px: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vb.add_child(l)
	return l

func _layout() -> void:
	var sz: Vector2 = get_viewport_rect().size
	_vb.position = Vector2(40.0, 6.0)
	_vb.size = Vector2(sz.x - 80.0, sz.y - 12.0)
	_size_px = 40
	_body.add_theme_font_size_override("font_size", _size_px)
	_live.add_theme_font_size_override("font_size", _size_px)
	_fit_frames = 0

## the text wraps; its height is only known a frame after the width is set. If it overflows the screen, shrink the body font by 2 px steps (never below 30).
func _fit() -> void:
	_fit_frames += 1
	if _fit_frames > 8:
		return
	if _vb.get_combined_minimum_size().y > get_viewport_rect().size.y - 12.0 and _size_px > 30:
		_size_px -= 2
		_body.add_theme_font_size_override("font_size", _size_px)
		_live.add_theme_font_size_override("font_size", _size_px)
		_fit_frames = 0

func _gather(vname: String) -> void:
	var rs := RenderingServer
	var gtype: int = rs.get_video_adapter_type()
	var gtype_s: String = GPU_TYPES[gtype] if gtype >= 0 and gtype < GPU_TYPES.size() else str(gtype)
	var drv: PackedStringArray = OS.get_video_adapter_driver_info()
	var ver: Dictionary = Engine.get_version_info()
	var scr: Vector2i = DisplayServer.screen_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var cfg_m: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"))
	var cfg_mm: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile", "?"))
	var fb: String = str(ProjectSettings.get_setting("rendering/rendering_device/fallback_to_opengl3", "unset"))
	var mem: float = float(OS.get_static_memory_usage()) / 1048576.0
	var mem_peak: float = float(OS.get_static_memory_peak_usage()) / 1048576.0
	var safe_s := "%d,%d %dx%d" % [safe.position.x, safe.position.y, safe.size.x, safe.size.y]
	var gpu_name: String = rs.get_video_adapter_name()
	var gpu_vendor: String = rs.get_video_adapter_vendor()
	var driver_s: String = ", ".join(drv)
	var api_s: String = rs.get_video_adapter_api_version()
	var arch: String = Engine.get_architecture_name()
	var godot_s: String = str(ver.get("string", "?"))
	var method_s: String = rs.get_current_rendering_method()
	var rdriver_s: String = rs.get_current_rendering_driver_name()
	# on screen (kept short so it fits a phone at 40 px)
	_screen_lines = [
		"GPU: %s | %s" % [gpu_name, gpu_vendor],
		"driver: %s | api: %s" % [driver_s, api_s],
		"renderer: %s via %s" % [method_s, rdriver_s],
		"OS: %s %s | %s" % [OS.get_name(), OS.get_version(), OS.get_model_name()],
		"Godot %s | arch: %s" % [godot_s, arch],
		"screen: %dx%d | safe: %s" % [scr.x, scr.y, safe_s],
		"static memory: %.1f MB" % mem,
	]
	# in the file: everything, including what the project asked for
	_static_lines = ["ENGINE TEST %s" % vname]
	_static_lines.append_array(_screen_lines)
	_static_lines.append_array([
		"gpu type: %s | peak static memory %.1f MB" % [gtype_s, mem_peak],
		"project config: rendering_method=%s, rendering_method.mobile=%s, fallback_to_opengl3=%s" % [cfg_m, cfg_mm, fb],
		"cpu: %s x%d | distribution: %s | viewport %s" % [OS.get_processor_name(), OS.get_processor_count(), OS.get_distribution_name(), str(get_viewport_rect().size)],
		"version info: %s" % str(ver),
	])
	_static_text = "\n".join(_screen_lines)

func _live_text() -> String:
	var t: float = float(Time.get_ticks_msec() - _t0) / 1000.0
	var fps: float = Engine.get_frames_per_second()
	return "FRAME %d   %.1f s   %d fps\ntouch %d   mouse %d   last: %s" % [_frames, t, int(fps), _touches, _mouse_clicks, _last_input]

func _process(_delta: float) -> void:
	_frames += 1
	_live.text = _live_text()
	_fit()
	if _frames == 2 or _frames % 120 == 0:
		_write_file()
	queue_redraw()

func _write_file() -> void:
	var f := FileAccess.open("user://enginetest.txt", FileAccess.WRITE)
	if f == null:
		_last_input = _last_input if _last_input.begins_with("file") else _last_input + " (file write failed: %d)" % FileAccess.get_open_error()
		return
	f.store_string("\n".join(_static_lines) + "\n" + _live_text() + "\n")
	f.close()

func _draw() -> void:
	var sz: Vector2 = get_viewport_rect().size
	var t: float = float(Time.get_ticks_msec() - _t0) / 1000.0
	draw_rect(Rect2(Vector2.ZERO, sz), BGS[_bg_i])
	# a bar that sweeps along the bottom and a spinning square: a frozen app is visible at a glance
	var x: float = fmod(t * 360.0, sz.x + 80.0) - 80.0
	draw_rect(Rect2(x, sz.y - 22.0, 80.0, 14.0), Color(1, 1, 0.4))
	draw_set_transform(Vector2(sz.x - 52.0, 52.0), t * 3.0, Vector2.ONE)
	draw_rect(Rect2(-20, -20, 40, 40), Color(1, 0.6, 0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _next_bg() -> void:
	_bg_i = (_bg_i + 1) % BGS.size()
	queue_redraw()

func _input(e: InputEvent) -> void:
	var st := e as InputEventScreenTouch
	if st != null and st.pressed:
		_touches += 1
		_last_input = "touch %d,%d" % [int(st.position.x), int(st.position.y)]
		_next_bg()
		return
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed:
		_mouse_clicks += 1
		_last_input = "mouse %d,%d" % [int(mb.position.x), int(mb.position.y)]
		_next_bg()
