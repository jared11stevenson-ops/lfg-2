class_name Settings
extends RefCounted
## Persistent user settings (user://settings.cfg).
static var master := 0.8
static var sfx := 0.8
static var music := 0.5
static var ui_scale := 1.0
static var show_numbers := true
static var hints := true
static var tooltips := true      # hover help on the HUD and panels (separate from the teaching hints)
static var reduce_motion := false
static var high_contrast := false
static var captions := true            # on-screen captions for sound cues (stingers, danger drone)
static var safe_mode := true           # no screen shaders, particles or music thread; on by default until full effects are known to run on this machine (F9)
static var fx_tips := 0              # how many times the "Full effects" tip has been shown on a phone (twice at most, ever)
static var perf_start := 0           # the drawing tier (Quality) the next run starts at: raised when a run had to go lighter, lowered again after three good sessions (PerfTier)
static var perf_good := 0            # good sessions in a row at that tier
static var sense_view := true          # the Umwelt view (N): the screen shows the world as the body senses it
static var difficulty := 1             # 0 gentle, 1 standard, 2 harsh
static var lefty := false              # touch layout mirrored for left-handed play
static var touch_scale := 1.0          # size of the on-screen buttons
static var touch_opacity := 1.0        # how visible they are
static var haptics := 2                # 0 off, 1 light, 2 full

## Run 46: one Settings row is "Hover tooltips" on a computer and "Vibrate on hits" on a phone: tooltips are never drawn on a touch screen (no hover), so that checkbox did nothing there, while vibration
## (the Hall's Options tab had it) had no place in Settings. On = any vibration; turning it on from off gives full strength. The buzz fires only when the player hits or is hit (Critter.hurt -> Touch.buzz), hence "on hits" (run 46 first called it "on touch", which promised more than it does).
static func hover_row_label(phone: bool) -> String: return "Vibrate on hits" if phone else "Hover tooltips"
static func hover_row_on(phone: bool) -> bool: return haptics > 0 if phone else tooltips
static func hover_row_toggle(phone: bool) -> void:
	if phone: haptics = 0 if haptics > 0 else 2
	else: tooltips = not tooltips
static var battery_saver := false      # cap at 30 fps
static var colorblind := false         # blue/orange instead of green/red for good/bad
const PATH := "user://settings.cfg"
static func load_all() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK: return
	master = c.get_value("audio", "master", master); sfx = c.get_value("audio", "sfx", sfx); music = c.get_value("audio", "music", music)
	ui_scale = c.get_value("ui", "scale", ui_scale); show_numbers = c.get_value("ui", "numbers", show_numbers); hints = c.get_value("ui", "hints", hints); tooltips = c.get_value("ui", "tooltips", tooltips)
	reduce_motion = c.get_value("access", "reduce_motion", reduce_motion); high_contrast = c.get_value("access", "high_contrast", high_contrast)
	captions = c.get_value("access", "captions", captions); colorblind = c.get_value("access", "colorblind", colorblind); sense_view = c.get_value("access", "sense_view", sense_view); safe_mode = c.get_value("access", "safe_mode", safe_mode)
	difficulty = int(c.get_value("play", "difficulty", difficulty)); lefty = c.get_value("play", "lefty", lefty); touch_scale = float(c.get_value("play", "touch_scale", touch_scale))
	touch_opacity = float(c.get_value("play", "touch_opacity", touch_opacity)); haptics = int(c.get_value("play", "haptics", haptics)); battery_saver = c.get_value("play", "battery_saver", battery_saver); fx_tips = int(c.get_value("play", "fx_tips", fx_tips)); perf_start = clampi(int(c.get_value("play", "perf_start", perf_start)), 0, 2); perf_good = maxi(int(c.get_value("play", "perf_good", perf_good)), 0)
	if c.has_section("keys"):
		var kd := {}
		for k in c.get_section_keys("keys"): kd[k] = c.get_value("keys", k)
		Keys.from_dict(kd)
static func save_all() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "master", master); c.set_value("audio", "sfx", sfx); c.set_value("audio", "music", music)
	c.set_value("ui", "scale", ui_scale); c.set_value("ui", "numbers", show_numbers); c.set_value("ui", "hints", hints); c.set_value("ui", "tooltips", tooltips)
	c.set_value("access", "reduce_motion", reduce_motion); c.set_value("access", "high_contrast", high_contrast)
	c.set_value("access", "captions", captions); c.set_value("access", "colorblind", colorblind); c.set_value("access", "sense_view", sense_view); c.set_value("access", "safe_mode", safe_mode)
	c.set_value("play", "difficulty", difficulty); c.set_value("play", "lefty", lefty); c.set_value("play", "touch_scale", touch_scale)
	c.set_value("play", "touch_opacity", touch_opacity); c.set_value("play", "haptics", haptics); c.set_value("play", "battery_saver", battery_saver); c.set_value("play", "fx_tips", fx_tips); c.set_value("play", "perf_start", perf_start); c.set_value("play", "perf_good", perf_good)
	var kd2 := Keys.to_dict()
	for k in kd2: c.set_value("keys", k, kd2[k])
	c.save(PATH)
static func apply() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null: tree.root.content_scale_factor = clampf(ui_scale, 0.8, 1.5)     # the "Interface size" slider
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0: AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master, 0.0001)))

## Good / bad colours for deltas, relations and bars. The colour-blind palette separates them by hue AND brightness (blue vs orange) instead of green vs red.
static func good() -> Color: return Color(0.12, 0.38, 0.78) if colorblind else Color(0.15, 0.5, 0.25)
static func bad() -> Color: return Color(0.88, 0.5, 0.05) if colorblind else Color(0.66, 0.27, 0.2)
