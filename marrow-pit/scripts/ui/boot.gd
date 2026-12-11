extends Control
## Loads or creates a run, then routes to the stub hub.

const HUB_SCENE: String = "res://scenes/hub/hub.tscn"


func _ready() -> void:
	L10n.install()
	if SaveService.has_run() and SaveService.load_run():
		pass
	else:
		GameState.new_run(int(Time.get_unix_time_from_system()))
		SaveService.save_now("new_run")
	SceneRouter.go_to(HUB_SCENE)
