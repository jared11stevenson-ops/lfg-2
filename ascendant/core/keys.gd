class_name Keys
extends RefCounted
## Rebindable keyboard controls. Mouse buttons, Esc, the panel keys (1-3, Up/Down/Enter) and the arrow-key movement aliases are fixed.
const ACTIONS := [
	# id, label, default key, group
	["up", "Move up", KEY_W, "Your animal"], ["down", "Move down", KEY_S, "Your animal"], ["left", "Move left", KEY_A, "Your animal"], ["right", "Move right", KEY_D, "Your animal"],
	["strike", "Strike (also left mouse)", KEY_SPACE, "Your animal"], ["dodge", "Dodge", KEY_SHIFT, "Your animal"], ["ability", "Special move", KEY_Q, "Your animal"],
	["graze", "Graze / eat", KEY_E, "Your animal"], ["gather", "Gather materials", KEY_G, "Your animal"], ["craft", "Invent and craft", KEY_C, "Your animal"],
	["items", "Items", KEY_I, "Your animal"], ["secrete", "Secrete", KEY_F, "Your animal"], ["mate", "Mate", KEY_R, "Your animal"], ["mate_next", "Next mate", KEY_Z, "Your animal"],
	["trade", "Trade with a people", KEY_T, "Your animal"], ["search", "Search a ruin", KEY_X, "Your animal"],
	["journal", "Journal", KEY_J, "Your people"], ["people", "People panel", KEY_P, "Your people"], ["diplomacy", "Diplomacy panel", KEY_V, "Your people"], ["bloodline", "Bloodline panel", KEY_B, "Your people"], ["oracle", "Oracle (race odds)", KEY_O, "Your people"],
	["faster", "World time faster", KEY_BRACKETRIGHT, "The world"], ["slower", "World time slower", KEY_BRACKETLEFT, "The world"],
	["observer", "Observer camera", KEY_TAB, "The world"], ["help", "Controls help", KEY_F1, "The world"],
]
static var map: Dictionary = {}          # id -> keycode (only overrides)

static func default_of(id: String) -> int:
	for a in ACTIONS: if a[0] == id: return int(a[2])
	return 0

static func code(id: String) -> int:
	return int(map.get(id, default_of(id)))

static func is_down(id: String) -> bool:
	return Input.is_key_pressed(code(id)) or Pad.is_down(id) or Touch.is_down(id)

## Which action does this key trigger? "" if none.
static func action_for(keycode: int) -> String:
	for a in ACTIONS:
		if code(a[0]) == keycode: return a[0]
	return ""

## Bind a key to an action. If another action already uses that key the two swap keys, so no key ever has two meanings. Returns the action that was swapped, or "".
static func set_key(id: String, keycode: int) -> String:
	var old := code(id)
	var other := action_for(keycode)
	if other == id: return ""
	map[id] = keycode
	if other != "":
		map[other] = old
		return other
	return ""

static func reset() -> void:
	map = {}

static func label(id: String) -> String:
	var c := code(id)
	if c == KEY_BRACKETRIGHT: return "]"
	if c == KEY_BRACKETLEFT: return "["
	var s := OS.get_keycode_string(c)
	return s if s != "" else "?"

static func to_dict() -> Dictionary:
	var d := {}
	for a in ACTIONS:
		if code(a[0]) != int(a[2]): d[a[0]] = code(a[0])
	return d

static func from_dict(d: Dictionary) -> void:
	map = {}
	for k in d:
		if default_of(String(k)) != 0: map[String(k)] = int(d[k])
	# repair duplicates from an edited file: keep the first user, reset the later ones to defaults
	var seen := {}
	for a in ACTIONS:
		var c := code(a[0])
		if seen.has(c): map.erase(a[0]); c = code(a[0])
		seen[c] = true
