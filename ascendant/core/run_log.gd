class_name RunLog
extends RefCounted
## The game's run log and the text a phone player can copy from Settings (run 34). user://ascendant_run.log gets one heartbeat line every few seconds (fps, node count, memory, stage); until now
## it was only shown after a crash. "Copy log" in Settings puts the device, the live numbers and the log's last lines on the clipboard, so real speed and memory numbers from a phone can be
## pasted into the chat without having to crash first. Pure text building here; the file is read only when the button is pressed.

const PATH := "user://ascendant_run.log"          # the same file Main writes (Main.RUN_LOG)

## The device line the last-run report also starts with: model, OS, GPU, boot level, safe mode, screen size and the OS safe area (cut-out).
## The build number this game was exported with: project.godot application/config/version, kept equal to the Android preset's version/name (tests/test_build_label.gd checks that).
static func build_label() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "dev"))

static func device_line() -> String:
	var win := DisplayServer.window_get_size(); var sa := DisplayServer.get_display_safe_area()
	return "Device: %s | %s %s | GPU: %s | careful level %d | safe mode %s | screen %dx%d, safe area %d,%d %dx%d | build %s" % [OS.get_model_name(), OS.get_name(), OS.get_version(), RenderingServer.get_video_adapter_name(), Touch.level, "on" if Settings.safe_mode else "off", win.x, win.y, sa.position.x, sa.position.y, sa.size.x, sa.size.y, build_label()]

## The last `n` lines of `text` ("" for an empty text).
static func tail_text(text: String, n: int) -> String:
	var lines := text.strip_edges().split("\n")
	return "\n".join(lines.slice(maxi(0, lines.size() - maxi(n, 1))))

## What the Copy log button copies. `log_text` is for tests; "" reads the real file.
static func report(n: int = 40, log_text: String = "") -> String:
	var txt := log_text
	if txt == "" and FileAccess.file_exists(PATH): txt = FileAccess.get_file_as_string(PATH)
	var live := "Now: fps %d, %d nodes, memory %.0f MB, video memory %.0f MB, drawing tier %d" % [Engine.get_frames_per_second(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Quality.tier]
	var tail := tail_text(txt, n)
	return "ASCENDANT run log (copied from Settings).\n%s\n%s\nLast log lines:\n%s" % [device_line(), live, tail if tail != "" else "(nothing logged yet)"]
