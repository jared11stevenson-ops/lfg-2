class_name TitanHud
extends FightHud
## The duel HUD plus what a titan needs: its legs, its heart, the three of yours, and a loud word about the floor.
var team: Array = []; var icons: Array = []; var ts: TitanSim; var card := []; var card_t := 0.0   # name and title, along the bottom so the face stays clear
func _ready() -> void: super._ready(); call_name = "SWAP"
func _states(q: FightSim.Fighter) -> Array:
	var o := super._states(q); for s in o: if s[0] == "Second wind": s[0] = "Enraged"
	return o
func _draw() -> void:
	super._draw(); if card.size() and card_t > 0: var al := clampf(card_t * 2, 0, 1); _txt(Vector2(size.x * .5, size.y * .84), card[0], 84, Color(card[2], al), HORIZONTAL_ALIGNMENT_CENTER, Ui.display, 1100); _txt(Vector2(size.x * .5, size.y * .84 + 40), card[1], 32, Color(Ui.BONE, al), HORIZONTAL_ALIGNMENT_CENTER, null, 1100)
	if ts == null or cine: return
	var W := size.x; var bw := minf(W * .36, 560.0); var x1 := W - ins.z - 12; var y := ins.y + 12 + 100.0
	# its legs, drawn as they stand: front pair first
	var bx := x1 - 178.0; var by := y + 38.0; draw_style_box(Ui.box(Color(0, 0, 0, .5), Color(Ui.BLOOD, .35), 1, 5), Rect2(bx - 8, y - 4, 186, 96))
	for k in 6:
		var v: float = ts.legs[k] / ts.leg_max; var left := k % 2 == 1; var r := Rect2(bx + (0 if left else 92), y + 4 + (k / 2) * 28, 80, 20); draw_rect(r, Color("2a1f17")); if v > 0: draw_rect(Rect2(r.position, Vector2(r.size.x * v, r.size.y)), Ui.AMBER.lerp(Ui.BLOOD, 1.0 - v))
		else: draw_line(r.position + Vector2(4, 4), r.end - Vector2(4, 4), Color(Ui.DIM, .7), 3); draw_line(r.position + Vector2(r.size.x - 4, 4), r.position + Vector2(4, r.size.y - 4), Color(Ui.DIM, .7), 3)
		if k == ts.part and not ts.downed() and ts.f[0].locked: draw_rect(r.grow(3), Ui.BONE, false, 3)
	if ts.downed() and not ts.over:
		var left_t := 1.0 if ts.final else 1.0 - float(ts.f[1].t) / ts.f[1].dur; var w := minf(W * .30, 420.0); var p := Vector2(W * .5 - w * .5, ins.y + 104); draw_rect(Rect2(p, Vector2(w, 14)), Color(0, 0, 0, .6)); draw_rect(Rect2(p, Vector2(w * left_t, 14)), Ui.BLOOD.lerp(Color.WHITE, .3 * absf(sin(clock * 9)))); _txt(Vector2(W * .5, p.y + 48), "STRIKE THE HEART", 32, Color("ffd0b0"), HORIZONTAL_ALIGNMENT_CENTER, Ui.display)
	# the three of yours
	for i in team.size():
		var q := ts.squad[i]; var p := Vector2(ins.x + 14 + i * 88, ins.y + 146); var gone := q.st == FightSim.St.FALLEN; var act := i == ts.on
		draw_style_box(Ui.box(Color(0, 0, 0, .55), Ui.AMBER if act else Color(Ui.BONE, .25), 3 if act else 1, 5), Rect2(p, Vector2(80, 88))); draw_texture_rect(icons[i], Rect2(p + Vector2(8, 4), Vector2(64, 64)), false, Color(.28, .22, .20) if gone else Color.WHITE)
		if gone: draw_line(p + Vector2(14, 12), p + Vector2(66, 62), Ui.BLOOD, 5); draw_line(p + Vector2(66, 12), p + Vector2(14, 62), Ui.BLOOD, 5)
		else: draw_rect(Rect2(p + Vector2(8, 72), Vector2(64, 8)), Color("2a1f17")); draw_rect(Rect2(p + Vector2(8, 72), Vector2(64 * q.hp / q.hpmax, 8)), Ui.LEAF)
	var a := ts.warning(me); if a.size() and not ts.over:
		var hot: bool = a.text == "DODGE"; var c := Color("fff0b8") if hot else Color("ff8a1f"); var s := 58 + int(10 * absf(sin(clock * (14 if hot else 8)))); _txt(Vector2(W * .5, size.y * .91), a.text, s, c, HORIZONTAL_ALIGNMENT_CENTER, Ui.display, 900); if hot: pulse["dodge"] = maxf(pulse.get("dodge", 0.0), .05)
		var bw2 := 240.0; draw_rect(Rect2(W * .5 - bw2 * .5, size.y * .91 + 14, bw2, 8), Color(0, 0, 0, .6)); draw_rect(Rect2(W * .5 - bw2 * .5, size.y * .91 + 14, bw2 * a.k, 8), c)
		for k in 4: draw_rect(Rect2(Vector2.ONE * k * 6, size - Vector2.ONE * k * 12), Color(c, .20 * (1.0 - k * .2)), false, 8)
