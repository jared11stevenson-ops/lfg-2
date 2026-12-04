class_name Touch
extends RefCounted
## Touch-screen state shared by the on-screen controls and the player input code. Static so Keys/Play can read it without a reference.
static var active := false            # touch layer is on (touch device, or forced for tests)
static var move := Vector2.ZERO       # virtual stick, -1..1
static var held: Dictionary = {}      # action id -> true while a button is held

static func is_down(id: String) -> bool:
	return active and held.has(id)

static func reset() -> void:
	move = Vector2.ZERO; held.clear()

## Should the touch layer be shown? Real touch hardware, or the user's setting / the --touch flag.
static func wanted() -> bool:
	return DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args() or OS.has_feature("mobile")

## Automatic fallback ladder for phones (no way to read a crash log there): the boot remembers how far it got; if a launch never reached a stable title, the next one
## starts one level more careful. 0 normal, 1 no live backdrop world, 2 also no audio.
const BOOT_FILE := "user://boot_level.cfg"
static var level := 0
static func boot_read() -> Dictionary:
	var c := ConfigFile.new()
	if c.load(BOOT_FILE) != OK: return {"level": 0, "stage": "stable"}
	return {"level": int(c.get_value("b", "level", 0)), "stage": str(c.get_value("b", "stage", "stable"))}

static func boot_write(lv: int, stage: String) -> void:
	var c := ConfigFile.new(); c.set_value("b", "level", lv); c.set_value("b", "stage", stage); c.save(BOOT_FILE)

static func boot_stage(stage: String) -> void:
	boot_write(level, stage)
