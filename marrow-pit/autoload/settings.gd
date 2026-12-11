extends Node
## Owns the SettingsModel and persists it to user://settings.json.

const PATH: String = "user://settings.json"

var model: SettingsModel = SettingsModel.new()


func _ready() -> void:
	load_from_disk()
	_apply_runtime()


func apply_change() -> void:
	save_to_disk()
	_apply_runtime()
	EventBus.settings_changed.emit()


func load_from_disk() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed
		model.from_dict(d)


func save_to_disk() -> void:
	var f: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(model.to_dict()))
		f.close()


func _apply_runtime() -> void:
	UiKit.text_scale = model.text_scale
	UiKit.high_contrast = model.high_contrast
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(model.master_volume, 0.0001)))
