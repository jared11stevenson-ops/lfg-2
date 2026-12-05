class_name Photo
extends RefCounted
## Photo mode: file naming and saving. On a phone the app's storage is private, so the path is shown in a toast.
static func file_name(t: Dictionary) -> String:
	return "ascendant_%04d%02d%02d_%02d%02d%02d.png" % [int(t["year"]), int(t["month"]), int(t["day"]), int(t["hour"]), int(t["minute"]), int(t["second"])]
static func dir() -> String:
	if OS.has_feature("mobile"):
		var pics := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		if pics != "": return pics
	return ProjectSettings.globalize_path("user://photos")
static func save(img: Image) -> String:
	var d := dir()
	DirAccess.make_dir_recursive_absolute(d)
	var p := d.path_join(file_name(Time.get_datetime_dict_from_system()))
	if img.save_png(p) != OK:
		d = ProjectSettings.globalize_path("user://photos"); DirAccess.make_dir_recursive_absolute(d)
		p = d.path_join(file_name(Time.get_datetime_dict_from_system()))
		if img.save_png(p) != OK: return ""
	return p
