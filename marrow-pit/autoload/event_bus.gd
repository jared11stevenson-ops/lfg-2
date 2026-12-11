extends Node
## Typed, past-tense signals only. No game rules here.

signal run_started(seed_value: int)
signal run_loaded(used_backup: bool)
signal run_saved(reason: String)
signal week_advanced(week: int)
signal creature_added(creature_id: String)
signal creature_died(creature_id: String, cause: String)
signal settings_changed
signal screen_changed(screen_id: String)
