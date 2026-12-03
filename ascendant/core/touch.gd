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
