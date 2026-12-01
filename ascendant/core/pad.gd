class_name Pad
extends RefCounted
## Gamepad controls for playing the animal and the main panels (menus still need mouse/keyboard).
## Layout (Xbox naming): left stick move, right stick aim, A strike, B dodge, X special move, Y graze/eat, LB gather, RB mate,
## L3 craft, R3 bloodline, Back journal, D-pad up people, D-pad down diplomacy, D-pad left/right world time slower/faster, Start pause.
const BUTTONS := {
	"strike": JOY_BUTTON_A, "dodge": JOY_BUTTON_B, "ability": JOY_BUTTON_X, "graze": JOY_BUTTON_Y, "gather": JOY_BUTTON_LEFT_SHOULDER, "mate": JOY_BUTTON_RIGHT_SHOULDER,
	"craft": JOY_BUTTON_LEFT_STICK, "bloodline": JOY_BUTTON_RIGHT_STICK, "journal": JOY_BUTTON_BACK, "people": JOY_BUTTON_DPAD_UP, "diplomacy": JOY_BUTTON_DPAD_DOWN,
	"slower": JOY_BUTTON_DPAD_LEFT, "faster": JOY_BUTTON_DPAD_RIGHT,
}
const DEADZONE := 0.25

static func action_for_button(button: int) -> String:
	for k in BUTTONS: if BUTTONS[k] == button: return k
	return ""

static func is_down(action: String) -> bool:
	if not BUTTONS.has(action): return false
	for dev in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(dev, BUTTONS[action]): return true
	return false

## Apply a radial dead zone and rescale so the stick starts at 0 just outside it.
static func stick(x: float, y: float, dead: float = DEADZONE) -> Vector2:
	var v := Vector2(x, y)
	var m := v.length()
	if m < dead: return Vector2.ZERO
	return v.normalized() * clampf((m - dead) / (1.0 - dead), 0.0, 1.0)

static func move_vector() -> Vector2:
	for dev in Input.get_connected_joypads():
		var v := stick(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
		if v != Vector2.ZERO: return v
	return Vector2.ZERO

## Aim direction from the right stick, or Vector2.ZERO if it is at rest.
static func aim_vector() -> Vector2:
	for dev in Input.get_connected_joypads():
		var v := stick(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y), 0.3)
		if v != Vector2.ZERO: return v
	return Vector2.ZERO

static func connected() -> bool:
	return not Input.get_connected_joypads().is_empty()
