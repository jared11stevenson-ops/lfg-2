class_name Hall
extends RefCounted
## The Hall: one panel, four tabs (Achievements, Perks, Bestiary, Options), driven by the same keys a touch pad sends.
const TABS := ["Trials", "Achievements", "Perks", "Bestiary", "Options"]
const OPTIONS := ["Difficulty", "Left-handed buttons", "Button size", "Button opacity", "Haptics", "Battery saver (30 fps)", "Senses view", "Full effects (music, weather)"]
var tab := 0
var sel := 0
var scroll := 0
var trials: Array = []            # this run's trials (set by the play scene)
var stats: RunStats = null
var done: Dictionary = {}
var armed := -1          # phones: the row that has been tapped once; a second tap on it does it (run 35)

## Rows shown at once: a phone shows fewer, 48 px tall rows.
static func visible_rows() -> int:
	return 7 if Touch.active else 9

func rows() -> Array:
	var out: Array = []
	match tab:
		0:
			if trials.is_empty(): out.append({"title": "No trials yet", "sub": "start a run", "on": false})
			for t in trials:
				var v := int(stats.get_run(str(t["stat"]))) if stats != null else 0
				out.append({"title": t["text"], "sub": "%d / %d  -  %d marks" % [mini(v, int(t["goal"])), int(t["goal"]), int(t["reward"])], "on": done.has(str(t["id"]))})
		1:
			for d in Achievements.DEFS:
				var done := Achievements.unlocked(str(d["id"]))
				out.append({"title": d["name"], "sub": "%s  (%d%%)" % [d["desc"], int(Achievements.progress(d) * 100.0)], "on": done})
		2:
			for p in Meta.PERKS:
				var own := Meta.owned(str(p["id"]))
				out.append({"title": p["name"], "sub": "%s  -  %s" % [p["desc"], "owned" if own else "%d marks" % int(p["cost"])], "on": own})
		3:
			for e in Bestiary.entries(): out.append({"title": e["name"], "sub": ("%s  ·  first met year %d" % [e["diet"], int(e["year"])]) if e["seen"] else "not met yet", "on": e["seen"]})
		4:
			for i in OPTIONS.size(): out.append({"title": OPTIONS[i], "sub": option_value(i), "on": true})
	return out

static func option_value(i: int) -> String:
	match i:
		0: return Difficulty.name_of()
		1: return "on" if Settings.lefty else "off"
		2: return "%d%%" % int(Settings.touch_scale * 100.0)
		3: return "%d%%" % int(Settings.touch_opacity * 100.0)
		4: return ["off", "light", "full"][clampi(Settings.haptics, 0, 2)]
		5: return "on" if Settings.battery_saver else "off"
		6: return "on" if Settings.sense_view else "off"
		7: return "off" if Settings.safe_mode else "on"
	return ""

## ENTER on the selected row: buy a perk or step an option. Returns a message for a toast ("" for none).
func activate() -> String:
	armed = -1
	if tab == 2 and sel < Meta.PERKS.size():
		var p: Dictionary = Meta.PERKS[sel]
		if Meta.owned(str(p["id"])): return "%s is already yours" % p["name"]
		if Meta.buy(str(p["id"])): return "%s bought" % p["name"]
		return "Not enough marks (%d needed)" % int(p["cost"])
	if tab == 4:
		match sel:
			0: Difficulty.cycle()
			1: Settings.lefty = not Settings.lefty
			2: Settings.touch_scale = 0.8 if Settings.touch_scale >= 1.3 else Settings.touch_scale + 0.1
			3: Settings.touch_opacity = 0.4 if Settings.touch_opacity >= 1.0 else Settings.touch_opacity + 0.2
			4: Settings.haptics = (Settings.haptics + 1) % 3
			5: Settings.battery_saver = not Settings.battery_saver; PerfTier.apply_cap()
			6: Settings.sense_view = not Settings.sense_view          # the play scene copies it to the senses view (the N key's job, for phones)
			7: Settings.safe_mode = not Settings.safe_mode          # safe mode off = full effects; a crash puts safe mode back
		Settings.save_all()
		return "%s: %s" % [OPTIONS[sel], option_value(sel)]
	return ""

## Returns true when the key was used. Out gets the toast text of an activation.
func key(code: int) -> bool:
	var n := rows().size()
	match code:
		KEY_LEFT: tab = (tab + TABS.size() - 1) % TABS.size(); sel = 0; scroll = 0; armed = -1; return true
		KEY_RIGHT, KEY_TAB: tab = (tab + 1) % TABS.size(); sel = 0; scroll = 0; armed = -1; return true
		KEY_UP: sel = maxi(sel - 1, 0); armed = -1; _clamp_scroll(); return true
		KEY_DOWN: sel = mini(sel + 1, maxi(n - 1, 0)); armed = -1; _clamp_scroll(); return true
	return false

func _clamp_scroll() -> void:
	if sel < scroll: scroll = sel
	var vis := visible_rows()
	if sel >= scroll + vis: scroll = sel - vis + 1

## A swipe on the list (phones): the window moves `n` rows (+ = later rows). The chosen row stays chosen while it is still in the window; otherwise the nearest row in it is chosen and
## the arming is cleared (so a row that is out of sight is never what the next tap or OK does).
func scroll_by(n: int) -> void:
	var total := rows().size()
	var vis := visible_rows()
	var ns := clampi(scroll + n, 0, maxi(total - vis, 0))
	if ns == scroll: return
	scroll = ns
	var inside := clampi(sel, scroll, maxi(mini(scroll + vis - 1, total - 1), 0))
	if inside != sel: sel = inside; armed = -1

## A tap on tab `i` (phones).
func tap_tab(i: int) -> void:
	tab = clampi(i, 0, TABS.size() - 1); sel = 0; scroll = 0; armed = -1

## A tap on row `i` (an index into rows()): the first tap only chooses it (a perk costs marks, an option can flip the whole layout); a second tap on the same row does it, like OK.
## Returns the toast text of what was done ("" when it only chose the row, or the row has nothing to do).
func tap_row(i: int) -> String:
	if i < 0 or i >= rows().size(): return ""
	if i != sel or armed != i:
		sel = i; armed = i; _clamp_scroll()
		return ""
	return activate()
