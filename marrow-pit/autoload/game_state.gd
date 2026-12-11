extends Node
## Single owner of the saveable world. Systems mutate it through core/systems methods.

var state: CampaignState = CampaignState.new()


func new_run(seed_value: int) -> void:
	state = CampaignState.new()
	state.rng.reseed(seed_value)
	NewRunSetup.apply(state, ContentDB.registry)
	state.gentle = Settings.model.gentle_mode
	EventBus.run_started.emit(seed_value)


func replace_state(new_state: CampaignState) -> void:
	state = new_state
