class_name Difficulty
extends RefCounted
## Gentle / Standard / Harsh. Scales what the player takes and how fast hunger bites; Harsh also removes the second wind.
const NAMES := ["Gentle", "Standard", "Harsh"]
const DMG := [0.7, 1.0, 1.25]
const HUNGER := [0.75, 1.0, 1.3]
static func level() -> int: return clampi(Settings.difficulty, 0, 2)
static func name_of() -> String: return NAMES[level()]
static func damage_taken() -> float: return DMG[level()]
static func hunger() -> float: return HUNGER[level()]
static func second_wind_allowed() -> bool: return level() < 2
static func cycle() -> void: Settings.difficulty = (level() + 1) % 3
