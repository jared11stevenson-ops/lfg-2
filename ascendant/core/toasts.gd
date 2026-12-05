class_name Toasts
extends RefCounted
## A small queue of timed messages. Kinds colour them: info, gold (achievement), good, warn, danger. Used for toasts (corner) and banners (centre title cards).
var items: Array = []
var max_items := 4

func add(text: String, kind: String = "info", ttl: float = 3.5) -> void:
	for it in items:
		if it["text"] == text: it["t"] = ttl; it["ttl"] = ttl; return
	items.append({"text": text, "kind": kind, "t": ttl, "ttl": ttl})
	while items.size() > max_items: items.pop_front()

func update(dt: float) -> void:
	for it in items: it["t"] = float(it["t"]) - dt
	items = items.filter(func(it): return float(it["t"]) > 0.0)

## Fade in over 0.15 s, out over the last 0.4 s.
static func alpha(it: Dictionary) -> float:
	var t := float(it["t"]); var ttl := float(it["ttl"])
	return clampf(minf(t / 0.4, (ttl - t) / 0.15 + 0.01), 0.0, 1.0)

static func color(kind: String) -> Color:
	match kind:
		"gold": return Color(1.0, 0.82, 0.35)
		"good": return Color(0.55, 0.9, 0.55)
		"warn": return Color(1.0, 0.7, 0.3)
		"danger": return Color(1.0, 0.4, 0.35)
	return Color(0.95, 0.93, 0.85)
