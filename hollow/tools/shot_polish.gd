extends Node
## v1.0 polish review shots (one per run: one render at a time on the build box).
## usage: xvfb-run -a -s "-screen 0 2340x1080x24" godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_polish.gd --shot=<name>
##   settings     the Settings panel over the title (100% text)
##   settings130  the Settings panel at 130% text
##   telegraph    a road fight with colour-safe telegraphs on (circle, poison circle, line) beside the hero
##   telegraph_off the same telegraphs in the default red (for comparison)
##   hud130       the road HUD at 130% text, touch controls, subtitle plates, FPS counter, a banter line and a whisper
##   icon         the launcher icons: adaptive layers through a circle and a squircle mask, and the 192 px icon
## Saves /tmp/polish/shots/<shot>.png. Uses its own settings file.
var main
var shot := "settings"
const OUT := "/tmp/polish/shots"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="): shot = a.substr(7)
	DirAccess.make_dir_recursive_absolute(OUT)
	Game.autotest = true   # never write the player's save
	Game.settings_path = "user://shot_polish_settings.cfg"
	Game.settings = Game.SETTING_DEFAULTS.duplicate()
	Game.apply_settings()
	match shot:
		"settings", "settings130": await _settings(1.3 if shot == "settings130" else 1.0)
		"telegraph", "telegraph_off": await _telegraph(shot == "telegraph")
		"hud130": await _hud130()
		"icon": _icon()
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout

func _save() -> void:
	var p = "%s/%s.png" % [OUT, shot]
	get_viewport().get_texture().get_image().save_png(p)
	print("saved ", p)

func _settings(ts: float) -> void:
	Game.set_setting("text_scale", ts)
	main.show_title()
	await _wait(1.5)
	main.open_settings()
	await _wait(0.8)
	_save()

func _road_near_pack() -> Player:
	seed(4242)
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	Game.profile.intro_seen = true
	main.go_run(Game.gen_roads()[1])
	await _wait(3.2)
	if main.panel: main._close_panel()
	var p: Player = Game.player
	var best = null; var bd := 1e9
	for e in get_tree().get_nodes_in_group("enemies"):
		var d: float = e.global_position.distance_to(p.global_position)
		if d < bd: bd = d; best = e
	if best: p.global_position = best.global_position + Vector3(0, 0.2, 5.0); p.yaw = 0.0; p.pitch = -0.45
	for e in get_tree().get_nodes_in_group("enemies"):
		e.process_mode = Node.PROCESS_MODE_DISABLED   # a still frame: the pack holds its pose
	await _wait(0.6)
	return p

func _telegraph(safe: bool) -> void:
	Game.set_setting("colour_safe", safe)
	var p = await _road_near_pack()
	var f = Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var r = Vector3(cos(p.yaw), 0, -sin(p.yaw))
	var o = p.global_position
	Fx.telegraph_circle(o + f * 3.2 - r * 2.4, 2.0, 30.0)                         # a slam (red)
	Fx.telegraph_circle(o + f * 3.6 + r * 2.8, 1.8, 30.0, Color(0.4, 0.9, 0.3))   # a poison pool (green)
	Fx.telegraph_line(o + f * 1.2 + r * 0.2, f, 6.5, 1.6, 30.0)                   # a charge (red line)
	await _wait(1.4)
	_save()

func _hud130() -> void:
	Game.set_setting("text_scale", 1.3)
	Game.set_setting("subtitle_bg", true)
	Game.set_setting("fps_counter", true)
	Game.touch = true
	if not main.has_node("TouchControls"):
		var tc = TouchControls.new(); tc.name = "TouchControls"; tc.main = main; main.add_child(tc)
	var p = await _road_near_pack()
	Game.msg("Ambrose: Stay in the light. The fog has teeth tonight.", Color(0.7, 0.8, 1.0))
	if main.story and main.story.dialogue: main.story.dialogue.whisper("Every road comes home to Ashwick.")
	await _wait(2.6)
	_save()

func _icon() -> void:
	var bg = Image.load_from_file(ProjectSettings.globalize_path("res://art/icons/adaptive_bg_432.png"))
	var fg = Image.load_from_file(ProjectSettings.globalize_path("res://art/icons/adaptive_fg_432.png"))
	var i192 = Image.load_from_file(ProjectSettings.globalize_path("res://art/icons/icon_192.png"))
	var mono = Image.load_from_file(ProjectSettings.globalize_path("res://art/icons/adaptive_mono_432.png"))
	bg.convert(Image.FORMAT_RGBA8); fg.convert(Image.FORMAT_RGBA8); i192.convert(Image.FORMAT_RGBA8); mono.convert(Image.FORMAT_RGBA8)
	var comp = bg.duplicate(); comp.blend_rect(fg, Rect2i(0, 0, 432, 432), Vector2i.ZERO)
	var sheet = Image.create(1700, 520, false, Image.FORMAT_RGBA8); sheet.fill(Color(0.12, 0.12, 0.14))
	# 72/108 of the layer is what a launcher shows
	var inner = comp.get_region(Rect2i(72, 72, 288, 288)); inner.resize(360, 360, Image.INTERPOLATE_LANCZOS)
	for k in 2:
		var tile = inner.duplicate()
		for y in 360:
			for x in 360:
				var d: float
				if k == 0: d = Vector2(x - 179.5, y - 179.5).length() - 180.0
				else:
					var q = (Vector2(absf(x - 179.5), absf(y - 179.5)) - Vector2(180 - 90, 180 - 90)).max(Vector2.ZERO)
					d = q.length() - 90.0
				if d > 0.0: tile.set_pixel(x, y, Color(0, 0, 0, 0))
		sheet.blend_rect(tile, Rect2i(0, 0, 360, 360), Vector2i(40 + k * 400, 80))
	var big = i192.duplicate(); big.resize(360, 360, Image.INTERPOLATE_LANCZOS)
	sheet.blend_rect(big, Rect2i(0, 0, 360, 360), Vector2i(840, 80))
	var mm = mono.duplicate(); mm.resize(360, 360, Image.INTERPOLATE_LANCZOS)
	var mt = Image.create(360, 360, false, Image.FORMAT_RGBA8); mt.fill(Color(0.24, 0.3, 0.36))
	mt.blend_rect(mm, Rect2i(0, 0, 360, 360), Vector2i.ZERO)
	sheet.blend_rect(mt, Rect2i(0, 0, 360, 360), Vector2i(1260, 80))
	var p = "%s/icon.png" % OUT
	sheet.save_png(p)
	print("saved ", p)
