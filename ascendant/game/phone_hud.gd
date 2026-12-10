class_name PhoneHud
extends RefCounted
## WP3 phone HUD strip (BLOODLINE direction, docs/overhaul/phone_hud.md). On a touch screen the play view shows the animal and only:
## a compact vitals box (health / food / stamina as three thin bars, age as a hair line), ONE goal line at the top, an XP hair line when an Ascent life runs,
## a one-line mate chip, a one-line hint and the newest chronicle line as a fading toast. Every other box (clock, peoples, objectives list, first-steps list,
## time label, senses line) moved behind the MENU drawer (game/touch_controls.gd). Static helpers: game/hud.gd calls `draw` from its touch branch.
## `on = false` brings back the old dashboard layout (HUD and buttons) unchanged: a switch for the lead, not a player option.
static var on := true

const BG := Color(0.05, 0.04, 0.1, 0.62)
const VITALS_W := 212.0
const VITALS_H := 66.0
const CHRON_SHOW_S := 6.0

## The phone wording of the first steps (core/legacy.gd FIRST_STEPS ids): what the thumb does on THIS layout.
const STEP_PHONE := {
	"move": "Drag the %s side of the screen to move",
	"graze": "Hold EAT to graze, or to eat a carcass",
	"strike": "Hold STRIKE to attack: it aims for you",
	"ability": "Tap SPECIAL: your body's own move",
	"gather": "Hold EAT: it also picks up materials",
	"craft": "MENU > Craft: invent from what you gathered",
	"mate": "Find a mate: tap the button when it says MATE",
	"people": "MENU > Your kind: see your people",
}

## The compact vitals box, in HUD coordinates (the HUD is already inset by the notch). Left-handed: top right (the MENU button sits top left then).
static func vitals_rect(view: Vector2) -> Rect2:
	return Rect2(view.x - VITALS_W - 8.0, 8.0, VITALS_W, VITALS_H) if Settings.lefty else Rect2(8.0, 8.0, VITALS_W, VITALS_H)

## The goal line's band at the top centre: clear of the vitals box and the MENU button.
static func goal_band(view: Vector2) -> Rect2:
	var x0 := VITALS_W + 24.0
	return Rect2(x0, 6.0, maxf(view.x - 2.0 * x0, 200.0), 30.0)

## The free band at the bottom between the stick and the action cluster (mate chip and chronicle toast live there).
static func bottom_band(view: Vector2) -> Rect2:
	var l := 250.0; var r := 330.0
	if Settings.lefty:
		l = 330.0; r = 250.0
	return Rect2(l, view.y - 64.0, maxf(view.x - l - r, 160.0), 50.0)

## The single most useful goal right now, in plain words ("" = none). Order: a doctrine waiting for your people, the next first step (while hints are on),
## a starving body, an adult with no heir yet, then the first unfinished objective.
static func goal(play: PlayScene) -> String:
	if play == null or play.sim == null or not is_instance_valid(play.player) or not play.death_card.is_empty(): return ""
	var p: Critter = play.player
	var mine: Dictionary = Doctrine.players_civ(play.sim, p.sp)
	if not mine.is_empty() and not (mine.get("offer", []) as Array).is_empty(): return "Your people must choose a doctrine: tap 1, 2 or 3"
	if Settings.hints:
		for st in Legacy.first_steps(play.acted):
			if not st["done"]:
				var t: String = STEP_PHONE.get(str(st["id"]), Touch.say(str(st["text"])))
				if "%s" in t: t = t % ("right" if Settings.lefty else "left")
				return "Next: " + t
	if p.energy < 0.3: return "You are starving: find food and hold EAT"
	if p.is_adult() and not play.acted.has("mate"): return "Carry the line on: find a mate (MATE lights up near one)"
	for ob in Legacy.objectives(play.sim, play.player_sp, play.generation):
		if not ob["done"]: return "Goal: " + str(ob["text"])
	return ""

## The chronicle toast: the newest line, shown for CHRON_SHOW_S after it arrives, then gone. State lives here so hud.gd needs no new fields.
static var _chron_n := -1
static var _chron_t := 0.0
static func chronicle_line(play: PlayScene, dt: float) -> Array:
	var n: int = play.chronicle.size()
	if _chron_n < 0: _chron_n = n          # lines from before this screen do not pop up
	if n != _chron_n: _chron_n = n; _chron_t = CHRON_SHOW_S
	_chron_t = maxf(_chron_t - dt, 0.0)
	if _chron_t <= 0.0 or n == 0: return []
	return [str(play.chronicle[n - 1]), clampf(_chron_t / 0.8, 0.0, 1.0)]

static func reset() -> void:
	_chron_n = -1; _chron_t = 0.0

static var _last_ms := 0
## Everything the strip draws on the HUD canvas `h` (a Hud). Returns the mate chip rect (Rect2() when none) so touch can cycle mates.
static func draw(h: Control, f: Font) -> Rect2:
	var play: PlayScene = h.play
	var s := h.size
	var now := Time.get_ticks_msec()
	var dt := clampf(float(now - _last_ms) * 0.001, 0.0, 0.5) if _last_ms > 0 else 0.0
	_last_ms = now
	var p := play.player
	var covered: bool = play.open_panel_id() != "" or not play.death_card.is_empty()
	var mate_r := Rect2()
	if not is_instance_valid(p) or covered:
		return mate_r
	# vitals: name line, three thin bars, the age hair line
	var vr := vitals_rect(s)
	h.draw_rect(vr, BG)
	var stage := "young" if not p.is_adult() else ("elder" if p.age_s > p.life_s * 0.75 else "adult")
	h.draw_string(f, vr.position + Vector2(10, 16), UiKit.ellipsize(f, "%s · gen %d · %s" % [p.sp_name, play.generation, stage], 13, vr.size.x - 20.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.95, 0.85))
	var bars := [["HP", p.hp / maxf(p.hp_max, 0.001), Color(0.9, 0.3, 0.3)], ["FOOD", p.energy, Color(0.95, 0.7, 0.25)], ["STAM", p.stamina, Color(0.45, 0.85, 0.5)]]
	for i in bars.size():
		var y := vr.position.y + 22.0 + i * 13.0
		var v: float = clampf(float(bars[i][1]), 0.0, 1.0)
		var col: Color = bars[i][2]
		if v < 0.25 and int(now / 300) % 2 == 0: col = col.lightened(0.4)          # low: blink
		h.draw_string(f, Vector2(vr.position.x + 10, y + 9), str(bars[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.8))
		var br := Rect2(vr.position.x + 50, y + 2, vr.size.x - 60.0, 8)
		h.draw_rect(br, Color(0, 0, 0, 0.5))
		h.draw_rect(Rect2(br.position, Vector2(br.size.x * v, br.size.y)), col)
	h.draw_rect(Rect2(vr.position.x, vr.end.y - 3.0, vr.size.x * clampf(p.age_s / maxf(p.life_s, 0.001), 0.0, 1.0), 3.0), Color(0.6, 0.5, 0.9, 0.9))
	# XP hair line when an Ascent life runs (game/ascent.gd)
	var asc = play.get("ascent")
	if asc != null:
		var need: float = maxf(float(Mutations.xp_to_next(int(asc.level))), 1.0)
		h.draw_rect(Rect2(0, 0, s.x, 4), Color(0, 0, 0, 0.5))
		h.draw_rect(Rect2(0, 0, s.x * clampf(float(asc.xp) / need, 0.0, 1.0), 4), Color(0.45, 0.9, 1.0))
	# the goal line
	var gb := goal_band(s)
	var g := goal(play)
	if g != "":
		var gt := UiKit.ellipsize(f, g, 15, gb.size.x - 24.0)
		var gw := f.get_string_size(gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24.0
		var gr := Rect2(gb.position.x + (gb.size.x - gw) * 0.5, gb.position.y + 4.0, gw, 28.0)
		h.draw_rect(gr, BG)
		h.draw_rect(Rect2(gr.position, Vector2(3, gr.size.y)), Color(1, 0.8, 0.35))
		h.draw_string(f, gr.position + Vector2(12, 20), gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.95, 0.8))
	# the teaching hint: its first line only, under the goal line
	if play.current_hint != "" and not h.get_tree().paused:
		var ht := UiKit.ellipsize(f, Touch.say(play.current_hint).split("\n")[0], 13, gb.size.x - 24.0)
		var hw := f.get_string_size(ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 20.0
		var hr := Rect2(gb.position.x + (gb.size.x - hw) * 0.5, gb.position.y + 36.0, hw, 22.0)
		h.draw_rect(hr, Color(0.1, 0.08, 0.04, 0.55))
		h.draw_string(f, hr.position + Vector2(10, 16), ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.9, 0.65))
	var picks: bool = play.touch != null and is_instance_valid(play.touch) and play.touch.pick_buttons_up()
	var bb := bottom_band(s)
	# the mate chip: one line at the bottom; a tap on it shows the next candidate
	var cands := play.mate_candidates(p)
	if not cands.is_empty() and not picks:
		var o: Critter = cands[play.mate_pick % cands.size()]
		var txt := "Mate %d/%d: %s" % [play.mate_pick % cands.size() + 1, cands.size(), o.display_name()]
		for d in play.mate_traits(p, o).slice(0, 2): txt += "  %s %s%d%%" % [d[0], "+" if d[1] > 0 else "-", int(absf(d[1]) * 100)]
		mate_r = Rect2(bb.position, Vector2(bb.size.x, 48.0))
		h.draw_rect(mate_r, Color(0.12, 0.05, 0.12, 0.7))
		h.draw_rect(mate_r, Color(1, 0.6, 0.8, 0.8), false, 1.5)
		h.draw_string(f, mate_r.position + Vector2(10, 20), UiKit.ellipsize(f, txt, 14, mate_r.size.x - 20.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.9, 0.95))
		h.draw_string(f, mate_r.position + Vector2(10, 40), "tap here: next  ·  MATE: pair" if cands.size() > 1 else "tap MATE to pair: your young inherit a blend", HORIZONTAL_ALIGNMENT_LEFT, mate_r.size.x - 20.0, 11, Color(1, 0.85, 0.9, 0.8))
	# the chronicle: the newest line as a fading toast
	var cl := chronicle_line(play, dt)
	if not cl.is_empty() and not picks:
		var a: float = cl[1]
		var y := bb.position.y - 10.0 if mate_r.size.x > 0.0 else s.y - 18.0
		var ct := UiKit.ellipsize(f, str(cl[0]), 12, bb.size.x)
		h.draw_string_outline(f, Vector2(bb.position.x, y), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.7 * a))
		h.draw_string(f, Vector2(bb.position.x, y), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.9, 0.9, 1.0, 0.9 * a))
	return mate_r
