extends Node
## Run persistence. Autosaves on app pause/focus loss and on state boundaries.

const RUN_PATH: String = "user://run.sav"

var store: SaveStore = SaveStore.new(RUN_PATH)


func has_run() -> bool:
	return store.exists()


func save_now(reason: String = "manual") -> bool:
	var text: String = SaveCodec.encode(GameState.state.to_dict())
	var err: Error = store.write(text)
	if err != OK:
		push_error("SaveService: write failed (%s)" % error_string(err))
		return false
	EventBus.run_saved.emit(reason)
	return true


func load_run() -> bool:
	var res: Dictionary = store.read()
	if not bool(res["ok"]):
		return false
	var decoded: Dictionary = SaveCodec.decode(str(res["text"]))
	var payload: Dictionary = decoded["payload"]
	GameState.replace_state(CampaignState.from_dict(payload))
	EventBus.run_loaded.emit(bool(res["used_backup"]))
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if GameState.state.week > 0:
			save_now("pause")
