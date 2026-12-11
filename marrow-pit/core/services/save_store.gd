class_name SaveStore
extends RefCounted
## Atomic file persistence for save envelopes: temp write, flush, verify, rotate backup, rename.
## FileAccess exposes flush() only (no fsync), so durability is best-effort; see DECISIONS D-005.

var path: String

func _init(save_path: String) -> void:
	path = save_path


func tmp_path() -> String:
	return path + ".tmp"


func backup_path() -> String:
	return path + ".bak"


## Writes envelope text atomically. Returns OK or an Error code.
func write(envelope_text: String) -> Error:
	var tmp: String = tmp_path()
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(envelope_text)
	f.flush()
	f.close()
	# Verify what hit the disk before it replaces the good copy.
	var check: String = FileAccess.get_file_as_string(tmp)
	if check != envelope_text:
		DirAccess.remove_absolute(tmp)
		return ERR_FILE_CORRUPT
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(backup_path()):
			DirAccess.remove_absolute(backup_path())
		var err_b: Error = DirAccess.rename_absolute(path, backup_path())
		if err_b != OK:
			return err_b
	return DirAccess.rename_absolute(tmp, path)


## Reads the main file, falling back to the backup. Result: {ok, text, used_backup, error}
func read() -> Dictionary:
	for candidate: String in [path, backup_path()]:
		if not FileAccess.file_exists(candidate):
			continue
		var text: String = FileAccess.get_file_as_string(candidate)
		var decoded: Dictionary = SaveCodec.decode(text)
		if bool(decoded["ok"]):
			return {"ok": true, "text": text, "used_backup": candidate != path, "error": ""}
	return {"ok": false, "text": "", "used_backup": false, "error": "no_valid_save"}


func exists() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(backup_path())


func delete_all() -> void:
	for p: String in [path, backup_path(), tmp_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
