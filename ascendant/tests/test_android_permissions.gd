extends "res://tests/test_case.gd"
## Run 47: the phone's vibration (Touch.haptic -> Input.vibrate_handheld) never worked in the committed APKs, because the Android preset declared only INTERNET. Godot's Android bridge
## (GodotNativeBridge.vibrate, read from the 4.7 template's bytecode) asks for the VIBRATE permission first, catches the SecurityException and logs "VIBRATE permission not found" instead
## of crashing: the call simply does nothing. This reads export_presets.cfg so the game's preset keeps the permission (and does not gain one it has no use for).

func _preset_options(preset_name: String) -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load("res://export_presets.cfg") != OK: return {}
	for sec in cf.get_sections():
		if sec.ends_with(".options"): continue
		if str(cf.get_value(sec, "name", "")) == preset_name:
			var out := {}
			for k in cf.get_section_keys(sec + ".options"): out[k] = cf.get_value(sec + ".options", k)
			return out
	return {}

func test_the_game_preset_declares_vibrate_and_internet() -> void:
	var o := _preset_options("Android")
	check(not o.is_empty(), "the Android (game) preset was found")
	if o.is_empty(): return
	check(bool(o.get("permissions/vibrate", false)), "the game preset enables VIBRATE (without it Input.vibrate_handheld does nothing on the phone)")
	check(bool(o.get("permissions/internet", false)), "and keeps INTERNET (unchanged)")

func test_no_other_permission_is_asked_for() -> void:
	var o := _preset_options("Android")
	var on := []
	for k in o.keys():
		if str(k).begins_with("permissions/") and bool(o[k]): on.append(str(k))
	on.sort()
	check(on == ["permissions/internet", "permissions/vibrate"], "only INTERNET and VIBRATE are on (%s): a new permission is a decision, not an accident" % str(on))

func test_the_diagnostics_app_asks_for_nothing_new() -> void:
	var o := _preset_options("AndroidDiag")
	check(not o.is_empty(), "the AndroidDiag preset was found")
	check(not bool(o.get("permissions/vibrate", false)), "the diagnostics app does not vibrate, so it does not declare VIBRATE (its APK is unchanged)")

func test_the_vibration_call_site_is_the_one_the_permission_is_for() -> void:
	var src := FileAccess.get_file_as_string("res://core/touch.gd")
	check(src.contains("Input.vibrate_handheld"), "core/touch.gd still calls Input.vibrate_handheld (the one place the permission is for)")
	var n := 0
	for dir in ["res://core", "res://game", "res://sim", "res://ui"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd") and FileAccess.get_file_as_string(dir + "/" + f).contains("vibrate_handheld"): n += 1
	check(n == 1, "no other script vibrates (%d)" % n)
