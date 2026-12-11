class_name Palette
extends RefCounted
## Semantic colors per colorblind mode (Okabe-Ito based). Meaning is never carried by color alone:
## the UI also adds text labels (YOU / FOE). Pure data, no scene access.

const MODES: Array[String] = ["off", "deutan", "protan", "tritan"]

const _TABLE: Dictionary = {
	"off": {"player": "#e8e0d0", "enemy": "#d2402f", "good": "#8fae6a", "bad": "#a8261c"},
	"deutan": {"player": "#9fd8f5", "enemy": "#b85a00", "good": "#0072b2", "bad": "#d55e00"},
	"protan": {"player": "#f0e442", "enemy": "#2a8fd0", "good": "#0072b2", "bad": "#e69f00"},
	"tritan": {"player": "#e8e0d0", "enemy": "#d55e00", "good": "#009e73", "bad": "#d55e00"},
}


static func normalize(mode: String) -> String:
	return mode if MODES.has(mode) else "off"


static func color(mode: String, role: String) -> Color:
	var row: Dictionary = _TABLE[normalize(mode)]
	return Color(str(row.get(role, "#e8e0d0")))


static func next_mode(mode: String) -> String:
	var i: int = MODES.find(normalize(mode))
	return MODES[(i + 1) % MODES.size()]


## Relative luminance (WCAG) for contrast checks.
static func luminance(c: Color) -> float:
	var ch: Array[float] = [c.r, c.g, c.b]
	for i: int in 3:
		ch[i] = ch[i] / 12.92 if ch[i] <= 0.03928 else pow((ch[i] + 0.055) / 1.055, 2.4)
	return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2]


static func contrast(a: Color, b: Color) -> float:
	var la: float = luminance(a)
	var lb: float = luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)
