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

## Notch / camera cut-out / rounded-corner insets as (left, top, right, bottom) in view units (the stretched 576-high phone view). Pure: the window size and the OS safe area are in pixels.
## Zero when the OS reports no cut-out; each inset is capped at a fifth of its side so a bogus report cannot squeeze the game away.
static func insets_from(win: Vector2, sa: Rect2, view: Vector2) -> Vector4:
	if win.x <= 0.0 or win.y <= 0.0 or sa.size.x <= 0.0 or sa.size.y <= 0.0 or view.x <= 0.0 or view.y <= 0.0: return Vector4.ZERO
	var k := view.x / win.x
	var v := Vector4(maxf(sa.position.x, 0.0), maxf(sa.position.y, 0.0), maxf(win.x - sa.end.x, 0.0), maxf(win.y - sa.end.y, 0.0)) * k
	return Vector4(minf(v.x, view.x * 0.2), minf(v.y, view.y * 0.2), minf(v.z, view.x * 0.2), minf(v.w, view.y * 0.2))

static var test_insets := Vector4.ZERO      # tests and screenshots: pretend the phone has this notch
static func safe_insets(view: Vector2) -> Vector4:
	if test_insets != Vector4.ZERO: return test_insets
	if not OS.has_feature("mobile"): return Vector4.ZERO          # a desktop's "safe area" is its screen rectangle (a second monitor would read as a huge inset)
	return insets_from(Vector2(DisplayServer.window_get_size()), DisplayServer.get_display_safe_area(), view)

## Automatic fallback ladder for phones (no way to read a crash log there): the boot remembers how far it got; if a launch never reached a stable title, the next one
## starts one level more careful. 0 normal, 1 no live backdrop world, 2 also no audio.
const BOOT_FILE := "user://boot_level.cfg"
static var level := 0
static func boot_read() -> Dictionary:
	var c := ConfigFile.new()
	if c.load(BOOT_FILE) != OK: return {"level": 0, "stage": "stable"}
	return {"level": int(c.get_value("b", "level", 0)), "stage": str(c.get_value("b", "stage", "stable"))}

static func boot_write(lv: int, stage: String) -> void:
	var c := ConfigFile.new(); c.set_value("b", "level", lv); c.set_value("b", "stage", stage); c.set_value("b", "good", 0); c.save(BOOT_FILE)

static func boot_stage(stage: String) -> void:
	var c := ConfigFile.new(); c.load(BOOT_FILE)
	c.set_value("b", "level", level); c.set_value("b", "stage", stage); c.save(BOOT_FILE)

const GOOD_TO_RECOVER := 3
## A stable launch. After GOOD_TO_RECOVER in a row at a careful level, the next launch tries one level less careful. Returns the level the NEXT launch will use.
static func mark_stable() -> int:
	var c := ConfigFile.new(); c.load(BOOT_FILE)
	var good := int(c.get_value("b", "good", 0)) + 1
	var next := level
	if level > 0 and good >= GOOD_TO_RECOVER: next = level - 1; good = 0
	if level == 0: good = 0
	c.set_value("b", "level", next); c.set_value("b", "stage", "stable"); c.set_value("b", "good", good); c.save(BOOT_FILE)
	return next

## Touch has no mouse to aim with: while striking, face the nearest other creature in reach (a different species first), else keep the last heading. Returns NAN if none.
static func auto_aim(from: Node2D, my_sp: int, critters: Array, max_d: float = 190.0) -> float:
	var best := INF; var ang := NAN
	for c in critters:
		if c == from or not is_instance_valid(c) or not c.targetable(): continue
		var d: float = (c.position - from.position).length()
		if c.sp == my_sp: d += 70.0
		if d < best and d <= max_d + 70.0: best = d; ang = (c.position - from.position).angle()
	return ang

## A short buzz on contact (phones only; a no-op elsewhere).
static func buzz(ms: int) -> void:
	var m := haptic_ms(ms)
	if active and m > 0: Input.vibrate_handheld(m)

## Teaching text is written for keyboard and mouse. On a touch screen say the same thing with the on-screen buttons.
const SAY := [
	["WASD to move · mouse to aim", "Drag on the left to move · hold STRIKE to attack"],
	["Move with WASD, aim with the mouse", "Drag the left side of the screen to move"],
	["Strike with the left mouse button", "Hold the STRIKE button"],
	["Hold E on open ground to graze (or on a carcass to eat)", "Hold EAT on open ground to graze (or on a carcass to eat)"],
	["Carnivores: hold E beside a carcass to feed", "Carnivores: hold EAT beside a carcass to feed"],
	["Left-click or Space to strike. Shift dodges — it makes you untouchable for a moment", "Hold STRIKE to attack. DODGE makes you untouchable for a moment"],
	["Q uses your body's special move", "SPECIAL uses your body's special move"],
	["Hold G to gather materials from the land — then press C to invent", "Hold GATHER to collect materials from the land — then tap CRAFT to invent"],
	["R to pair with a nearby mate — Z cycles who.", "Tap MATE to pair with a nearby mate."],
	["Press B to read your bloodline", "Tap BLOOD to read your bloodline"],
	["stand in one and press X to search", "stand in one and tap SEARCH"],
	["T trades with them", "tap TRADE to trade with them"],
	["press 1, 2 or 3 to choose a doctrine (P for details)", "tap 1, 2 or 3 to choose a doctrine (FOLK for details)"],
	["Esc pauses and saves; F1 lists every key.", "The II button pauses and saves; ? shows help."],
	["Hold E to graze, or to eat a carcass", "Hold EAT to graze, or to eat a carcass"],
	["Hold G to gather materials from the land", "Hold GATHER to collect materials"],          # shorter than the keyboard line: the first-steps box is 280 px of 13 px text
	["with Q", "with SPECIAL"],
	["Press C to invent from what you gathered", "Tap CRAFT to invent from your materials"],
	["Press C to invent", "Tap CRAFT to invent"],
	["press R (heirs", "tap MATE (heirs"],
	["Press P to see", "Tap FOLK to see"],
	["(1-3 or A/B/X, Enter for the eldest; %d s)", "(tap a name; the eldest if you wait; %d s)"],
	["up/down choose · Enter favour/clear · B close", "UP/DOWN choose · OK favour/clear · CLOSE"],
	["Press C to", "Tap CRAFT to"],
	["Press R to", "Tap MATE to"],
	["Left-click a part to cycle materials (right-click: back).", "Tap a part to cycle through your materials."],
	["Empty. Hold G to gather from the land (or F to secrete, if your body can).", "Empty. Hold GATHER to collect materials from the land."],
	["find a mate (R)", "tap MATE to find a mate"],
	["craft something (C) or drop items in I.", "tap CRAFT to use them, or open its Heirlooms tab."],
	["press C to open the workbench", "tap CRAFT to open the workbench"],
	["In the bloodline panel (B), Enter on a trait makes", "In the BLOOD panel, pick a trait and tap OK: it makes"],
	["J opens your journal", "Tap LOG to open your journal"],
	["O shows each people's odds", "ORACLE shows each people's odds"],
	["P lists them and what they breed; V then 8 swaps one with a neighbour.", "FOLK lists them and what they breed; DIPLO then Cultural exchange swaps one with a neighbour."],
	["V then 6 studies their speech so you can", "DIPLO, then tap Study their speech, so you can"],
	["V then 7 signs a clean-works accord that halves", "DIPLO, then tap Clean-works accord: it halves"],
	["press ] to speed up time\n[ slows it again", "tap + to speed up time\n- slows it again"],
	# run 45: found in a first-minutes render and by tests/test_situation_hints.gd (it reads core/hints.gd): the starving, danger, neighbour and wonder hints still named keys
	["Starving: hold E on plants", "Starving: hold EAT on plants"],
	["Shift dodges, but cover and distance", "DODGE helps, but cover and distance"],
	["Press V for diplomacy", "Tap DIPLO for diplomacy"],
	["P shows the race", "FOLK shows the race"],
	["(P panel", "(FOLK panel"],          # five species tips (minnow, pike, mossnail, seahorse, snapper) pointed a phone at "the P panel"
	["hold E ", "hold EAT "],          # catch-alls for a hold-E hint written later (the longer lines above are applied first, and "hold EAT " does not match "hold E ")
	["Hold E ", "Hold EAT "],
]
static func say(t: String) -> String:
	if not active: return t
	for r in SAY: t = t.replace(r[0], r[1])
	return handed(t, Settings.lefty)

## Where the move stick is: "left" for the usual layout, "right" when the layout is mirrored for left-handed play. Teaching text says where to drag.
const HANDED := [
	["Drag on the left to move", "Drag on the right to move"],
	["Drag the left side of the screen to move", "Drag the right side of the screen to move"],
	["Drag left half", "Drag right half"],
]
static func handed(t: String, lefty: bool) -> String:
	if not lefty: return t
	for r in HANDED: t = t.replace(r[0], r[1])
	return t

## Haptic strength setting: 0 off, 1 half length, 2 full.
static func haptic_ms(ms: int) -> int:
	return 0 if Settings.haptics <= 0 else (ms if Settings.haptics >= 2 else maxi(ms / 2, 8))
