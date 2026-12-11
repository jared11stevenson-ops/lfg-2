class_name SettingsModel
extends RefCounted
## Accessibility and preference values. Persisted separately from run saves.

var text_scale: float = 1.0        # 0.8 .. 2.0
var reduce_motion: bool = false
var high_contrast: bool = false
var colorblind_mode: String = "off" # off | deutan | protan | tritan
var haptics: bool = true
var master_volume: float = 1.0
var gentle_mode: bool = false


func set_text_scale(value: float) -> void:
	text_scale = clampf(value, 0.8, 2.0)


func to_dict() -> Dictionary:
	return {
		"text_scale": text_scale, "reduce_motion": reduce_motion,
		"high_contrast": high_contrast, "colorblind_mode": colorblind_mode,
		"haptics": haptics, "master_volume": master_volume, "gentle_mode": gentle_mode,
	}


func from_dict(d: Dictionary) -> void:
	set_text_scale(float(d.get("text_scale", 1.0)))
	reduce_motion = bool(d.get("reduce_motion", false))
	high_contrast = bool(d.get("high_contrast", false))
	colorblind_mode = Palette.normalize(str(d.get("colorblind_mode", "off")))
	haptics = bool(d.get("haptics", true))
	master_volume = clampf(float(d.get("master_volume", 1.0)), 0.0, 1.0)
	gentle_mode = bool(d.get("gentle_mode", false))
