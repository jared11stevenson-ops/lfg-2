class_name EndScreen
extends Control
## End-of-run (or milestone) card: outcome, legacy score and its breakdown, and what to do next.
signal action(id: String)
var result: Dictionary = {}
var score: Dictionary = {}
var btns: Array = []
func setup(res: Dictionary, sc: Dictionary) -> void:
	result = res; score = sc
func _ready() -> void:
	UiKit.fit(self)
	for i in 2:
		var b := UiKit.Btn.new(); b.id = ["continue", "title"][i]; b.label = ["Keep playing", "Return to title"][i]
		b.rect = Rect2(size.x * 0.5 - 360 + i * 380, size.y - 120, 340, 52); btns.append(b)
func _process(_d: float) -> void: queue_redraw()
func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		for b in btns: b.hover = b.rect.has_point(ev.position)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		for b in btns:
			if b.rect.has_point(ev.position): action.emit(b.id)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ENTER or ev.keycode == KEY_SPACE: action.emit("continue")
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.1, 0.72))
	var win: bool = result.get("victory", false)
	var pr := Rect2(size.x * 0.5 - 420, 70, 840, size.y - 210)
	UiKit.panel(self, pr, 0.97)
	var f := ThemeDB.fallback_font
	var col := UiKit.GOLD.darkened(0.15) if win else UiKit.RUST
	draw_string(f, Vector2(pr.position.x, pr.position.y + 70), str(result.get("title", "")), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 44, col)
	draw_string(f, Vector2(pr.position.x + 40, pr.position.y + 112), str(result.get("text", "")), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x - 80, 18, UiKit.INK)
	draw_string(f, Vector2(pr.position.x, pr.position.y + 170), "Legacy score", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 18, UiKit.INK.lightened(0.2))
	draw_string(f, Vector2(pr.position.x, pr.position.y + 220), str(int(score.get("total", 0))), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 52, UiKit.INK)
	var parts: Dictionary = score.get("parts", {})
	var y := pr.position.y + 262.0
	for k in parts:
		if int(parts[k]) <= 0: continue
		draw_string(f, Vector2(pr.position.x + 220, y), str(k), HORIZONTAL_ALIGNMENT_LEFT, 300, 16, UiKit.INK)
		draw_string(f, Vector2(pr.position.x + 520, y), "+%d" % int(parts[k]), HORIZONTAL_ALIGNMENT_RIGHT, 100, 16, UiKit.INK)
		y += 22.0
	if str(score.get("oracle", "")) != "":
		draw_string(f, Vector2(pr.position.x + 40, y + 14), str(score["oracle"]), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x - 80, 15, UiKit.INK.lightened(0.15))
	for b in btns: UiKit.draw_btn(self, b, 0.0)
