class_name Widgets
extends RefCounted
## Shared immediate-mode drawing for HUD + touch layer: round skill buttons with icon,
## cooldown sweep and cost badge; flask buttons; text with outline.

static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, font: Font = null, outline: int = 6) -> void:
	var f = font if font else ThemeDB.fallback_font
	if outline > 0:
		ci.draw_string_outline(f, pos, s, align, width, size, outline, Color(0, 0, 0, 0.85 * col.a))
	ci.draw_string(f, pos, s, align, width, size, col)

## text centred on a point (vertically by font metrics)
static func text_c(ci: CanvasItem, c: Vector2, s: String, size: int, col: Color, font: Font = null, outline: int = 6) -> void:
	var f = font if font else ThemeDB.fallback_font
	var asc = f.get_ascent(size); var desc = f.get_descent(size)
	text(ci, Vector2(c.x - 600, c.y + (asc - desc) * 0.5 - 1), s, size, col, HORIZONTAL_ALIGNMENT_CENTER, 1200, f, outline)

## Filled pie wedge starting at 12 o'clock, clockwise, covering `frac` of the circle.
static func pie(ci: CanvasItem, c: Vector2, r: float, frac: float, col: Color) -> void:
	frac = clampf(frac, 0.0, 1.0)
	if frac <= 0.001: return
	if frac >= 0.999:
		ci.draw_circle(c, r, col, true, -1.0, true); return
	var pts = PackedVector2Array([c])
	var n = maxi(3, int(48 * frac))
	for i in n + 1:
		var a = -PI / 2 + TAU * frac * i / n
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	ci.draw_colored_polygon(pts, col)

## Disc with a soft dark halo, inner gradient ring and metal rim.
static func disc(ci: CanvasItem, c: Vector2, r: float, fill: Color, rim: Color, rim_w: float = 4.0) -> void:
	ci.draw_circle(c, r + rim_w + 6, Color(0, 0, 0, 0.28 * fill.a), true, -1.0, true)
	ci.draw_circle(c, r, fill, true, -1.0, true)
	ci.draw_circle(c + Vector2(0, -r * 0.12), r * 0.82, Color(1, 1, 1, 0.035), true, -1.0, true)
	ci.draw_arc(c, r, 0, TAU, 64, rim, rim_w, true)
	ci.draw_arc(c, r - rim_w * 1.4, 0, TAU, 64, Color(0, 0, 0, 0.35), 2.0, true)

## A skill slot. `slot` indexes the player's 5 skill slots. Works with or without a player.
static func skill_button(ci: CanvasItem, c: Vector2, r: float, slot: int, pressed: bool, key: String = "", main: bool = false) -> void:
	var p = Game.player
	var sid = ""
	if Game.has_method("ch") and not Game.profile.is_empty() and not Game.profile.get("char", {}).is_empty():
		sid = Game.ch().slots[slot]
	var col = UiTheme.GOLD
	var s: Dictionary = Data.skills.get(sid, {}) if sid != "" else {}
	if not s.is_empty(): col = Color.html(s.get("color", "#e0b060"))
	var fill = Color(0.07, 0.055, 0.05, 0.78) if not pressed else Color(0.2, 0.13, 0.06, 0.92)
	var rim = UiTheme.GOLD if main else UiTheme.GOLD_DIM.lerp(UiTheme.GOLD, 0.45)
	if pressed: rim = Color(1, 0.85, 0.5)
	var sc = 0.94 if pressed else 1.0
	if s.is_empty():
		disc(ci, c, r * 0.8, Color(0.05, 0.04, 0.04, 0.35), Color(rim, 0.35), 3.0)
		ci.draw_circle(c, r * 0.1, Color(UiTheme.ASH, 0.5), true, -1.0, true)
		return
	disc(ci, c, r * sc, fill, rim, 5.0 if main else 4.0)
	# coloured inner ring tint so each skill reads at a glance
	ci.draw_arc(c, r * sc - 9, 0, TAU, 56, Color(col, 0.35), 5.0, true)
	var cost = float(s.get("cost", 0))
	var cant = p != null and is_instance_valid(p) and cost > 0 and p.spirit < cost
	var icol = col.lightened(0.25) if not cant else Color(0.45, 0.45, 0.55)
	Icons.draw(ci, Icons.for_skill(s), c, r * 0.5 * sc, icol)
	# cooldown sweep
	if p != null and is_instance_valid(p) and p.cd.size() > slot and p.cd[slot] > 0.0:
		var total = maxf(0.1, float(s.get("cd", 0.1)))
		var frac = clampf(p.cd[slot] / total, 0.0, 1.0)
		var has_charge = p.get("charges") != null and p.charges.size() > slot and p.charges[slot] > 0 and p.charge_max[slot] > 1
		pie(ci, c, r * sc - 4, frac, Color(0, 0, 0, 0.3 if has_charge else 0.74))
		ci.draw_arc(c, r * sc - 2, -PI / 2, -PI / 2 + TAU * (1.0 - frac), 48, Color(col, 0.95), 4.0, true)
		if p.cd[slot] >= 0.95:
			text_c(ci, c, "%d" % ceili(p.cd[slot]), int(r * 0.52), Color(1, 0.95, 0.85))
		else:
			text_c(ci, c, "%.1f" % p.cd[slot], int(r * 0.42), Color(1, 0.95, 0.85))
	# charge pips (mastery transforms with charges)
	if p != null and is_instance_valid(p) and p.get("charge_max") != null and p.charge_max.size() > slot and p.charge_max[slot] > 1:
		var pc = c + Vector2(r * 0.7, -r * 0.7)
		var pr = maxf(15.0, r * 0.26)
		ci.draw_circle(pc, pr, Color(0.06, 0.04, 0.02, 0.95), true, -1.0, true)
		ci.draw_arc(pc, pr, 0, TAU, 24, UiTheme.GOLD, 2.0, true)
		text_c(ci, pc, str(int(p.charges[slot])), int(pr * 1.05), UiTheme.GOLD if p.charges[slot] > 0 else UiTheme.ASH, null, 3)
	# cost badge
	if cost > 0:
		var bc = c + Vector2(r * 0.68, r * 0.68)
		var br = maxf(17.0, r * 0.3)
		ci.draw_circle(bc, br, Color(0.04, 0.05, 0.09, 0.95), true, -1.0, true)
		ci.draw_arc(bc, br, 0, TAU, 24, UiTheme.SPIRIT if not cant else UiTheme.BLOOD, 2.5, true)
		text_c(ci, bc, str(int(cost)), int(br * 1.05), Color(0.75, 0.85, 1.0) if not cant else Color(1, 0.45, 0.4), null, 4)
	if key != "":
		var kc = c + Vector2(-r * 0.7, -r * 0.7)
		var kr = maxf(15.0, r * 0.26)
		ci.draw_circle(kc, kr, Color(0.04, 0.035, 0.03, 0.95), true, -1.0, true)
		ci.draw_arc(kc, kr, 0, TAU, 24, Color(UiTheme.GOLD_DIM, 0.9), 2.0, true)
		text_c(ci, kc, key, int(kr * (0.95 if key.length() < 3 else 0.7)), UiTheme.BONE, null, 3)

static func flask_button(ci: CanvasItem, c: Vector2, r: float, life: bool, count: int, pressed: bool, key: String = "") -> void:
	var rim = Color(0.85, 0.3, 0.28) if life else Color(0.4, 0.62, 1.0)
	disc(ci, c, r * (0.94 if pressed else 1.0), Color(0.07, 0.05, 0.05, 0.8 if count > 0 else 0.55), rim.lerp(UiTheme.GOLD_DIM, 0.35), 4.0)
	Icons.draw(ci, "flask_life" if life else "flask_spirit", c, r * 0.55, UiTheme.BONE if count > 0 else UiTheme.ASH)
	var bc = c + Vector2(r * 0.66, r * 0.62)
	var br = maxf(16.0, r * 0.32)
	ci.draw_circle(bc, br, Color(0.05, 0.03, 0.03, 0.95), true, -1.0, true)
	ci.draw_arc(bc, br, 0, TAU, 24, rim, 2.5, true)
	text_c(ci, bc, str(count), int(br * 1.1), UiTheme.BONE if count > 0 else Color(1, 0.4, 0.35), null, 4)
	if key != "":
		text_c(ci, c + Vector2(-r * 0.72, -r * 0.72), key, int(r * 0.32), UiTheme.BONE_DIM, null, 4)

## Icon-in-a-circle button (menus, dodge, interact).
static func icon_button(ci: CanvasItem, c: Vector2, r: float, icon: String, pressed: bool, label: String = "", accent: Color = UiTheme.GOLD_DIM, alpha: float = 1.0) -> void:
	disc(ci, c, r * (0.94 if pressed else 1.0), Color(0.07, 0.055, 0.05, 0.72 * alpha), Color(accent, alpha), 3.5)
	Icons.draw(ci, icon, c + (Vector2(0, -r * 0.1) if label != "" else Vector2.ZERO), r * (0.46 if label != "" else 0.52), Color(UiTheme.BONE, alpha))
	if label != "":
		text_c(ci, c + Vector2(0, r * 0.55), label, int(maxf(16.0, r * 0.27)), Color(UiTheme.BONE_DIM, alpha), null, 3)
