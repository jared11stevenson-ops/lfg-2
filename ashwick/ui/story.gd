class_name Story extends Control
## A storyboard scene: paintings, a slow camera and a voice (data/scenes.json, assets/story, assets/vo). Awaitable:  await Story.play(parent, "intro").
## Tap for the next picture. Hold, or press Skip, to leave. Words are always on the screen, so nothing is lost with the sound off.
signal done
var id := ""; var shots: Array = []; var i := -1; var t := 0.0; var dur := 5.0; var a: TextureRect; var b: TextureRect; var said: Label; var say: AudioStreamPlayer; var ended := false; var move := "in"; var shade: ColorRect; var old := ""
static func has(k: String) -> bool: return Db.t.scenes.has(k)
static func seen(k: String) -> bool: return Game.s.get("scenes", {}).has(k)
static func play(on: Node, k: String) -> void:
	if not has(k) or DisplayServer.get_name() == "headless": Game.s.get_or_add("scenes", {})[k] = 1; return
	var s := Story.new(); s.id = k; on.add_child(s); await s.done
static func once(on: Node, k: String) -> void: ## the first time only
	if not seen(k): await play(on, k)
func _ready() -> void:
	Game.s.get_or_add("scenes", {})[id] = 1; process_mode = PROCESS_MODE_ALWAYS; Kit.fill(self); mouse_filter = MOUSE_FILTER_STOP; z_index = 50; theme = Kit.theme(); shots = Db.t.scenes[id]; var bk := ColorRect.new(); bk.color = Color.BLACK; bk.mouse_filter = MOUSE_FILTER_IGNORE; add_child(bk); Kit.fill(bk); clip_contents = true
	b = _pic(); a = _pic(); add_child(Kit.vignette(0.85)); shade = ColorRect.new(); shade.mouse_filter = MOUSE_FILTER_IGNORE; add_child(shade); Kit.fill(shade); shade.anchor_top = 0.72
	var gr := GradientTexture2D.new(); var g := Gradient.new(); g.set_color(0, Color(0, 0, 0, 0)); g.set_color(1, Color(0, 0, 0, 0.92)); gr.gradient = g; gr.fill_from = Vector2(0, 0); gr.fill_to = Vector2(0, 1); shade.color = Color(0, 0, 0, 0); var gt := TextureRect.new(); gt.texture = gr; gt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; gt.mouse_filter = MOUSE_FILTER_IGNORE; shade.add_child(gt); Kit.fill(gt)
	said = Kit.wrap("", 30, Color("f2e8d2")); said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; said.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; said.add_theme_constant_override("outline_size", 8); said.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); said.mouse_filter = MOUSE_FILTER_IGNORE; add_child(said); said.anchor_left = 0.14; said.anchor_right = 0.86; said.anchor_top = 0.66; said.anchor_bottom = 0.93; said.offset_left = 0; said.offset_right = 0; said.offset_top = 0; said.offset_bottom = 0
	say = AudioStreamPlayer.new(); add_child(say); say.volume_db = linear_to_db(maxf(0.001, float(Game.setting("voice", 1.0)))) + 3.0; old = Sfx.cur; Sfx.duck(true)
	var sk := Kit.button("Skip", finish, 130); sk.custom_minimum_size.y = 60; add_child(sk); sk.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 24); sk.grow_horizontal = GROW_DIRECTION_BEGIN; sk.modulate.a = 0.75; next()
func _pic() -> TextureRect: var r := TextureRect.new(); r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; r.mouse_filter = MOUSE_FILTER_IGNORE; add_child(r); Kit.fill(r); return r
func next() -> void:
	i += 1; if i >= shots.size(): finish(); return
	var s: Dictionary = shots[i]; var p := "res://assets/story/%s.webp" % s.pic; b.texture = a.texture; b.scale = a.scale; b.position = a.position; b.pivot_offset = a.pivot_offset; a.texture = load(p) if ResourceLoader.exists(p) else null; a.modulate.a = 0.0; a.create_tween().tween_property(a, "modulate:a", 1.0, 1.1); move = s.move; t = 0.0
	said.text = s.text; said.modulate.a = 0.0; said.create_tween().tween_property(said, "modulate:a", 1.0, 0.7); var v := "res://assets/vo/%s_%d.ogg" % [id, i]; say.stop(); dur = clampf(s.text.length() * 0.075, 3.5, 12.0)
	if ResourceLoader.exists(v): say.stream = load(v); dur = say.stream.get_length() + 1.7; get_tree().create_timer(0.55).timeout.connect(func(): if is_instance_valid(say) and not ended: say.play())
	_cam()
func _cam() -> void: ## never still, never fast
	var k := clampf(t / (dur + 1.0), 0, 1); var z := 1.12; var o := Vector2.ZERO; var w := size
	match move:
		"in": z = lerpf(1.03, 1.17, k)
		"out": z = lerpf(1.18, 1.04, k)
		"left": o.x = lerpf(0.05, -0.05, k) * w.x
		"right": o.x = lerpf(-0.05, 0.05, k) * w.x
		"up": o.y = lerpf(0.05, -0.05, k) * w.y
		"down": o.y = lerpf(-0.05, 0.05, k) * w.y
	a.pivot_offset = w / 2; a.scale = Vector2(z, z); a.position = o
func _process(d: float) -> void:
	if ended: return
	t += minf(d, 0.1); _cam(); if t > dur: next()
func _gui_input(e: InputEvent) -> void:
	if (e is InputEventScreenTouch and e.pressed or e is InputEventMouseButton and e.pressed) and t > 0.5: accept_event(); next()
func finish() -> void:
	if ended: return
	ended = true; Sfx.duck(false); mouse_filter = MOUSE_FILTER_IGNORE; var tw := create_tween(); tw.tween_property(self, "modulate:a", 0.0, 0.5); tw.parallel().tween_property(say, "volume_db", -60.0, 0.5); tw.tween_callback(func(): done.emit(); queue_free())
