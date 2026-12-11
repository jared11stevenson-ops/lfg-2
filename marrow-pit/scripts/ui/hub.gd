extends Control
## Stub hub (M1). Shows week and creature count; replaced by the real hub in M2.

@onready var _label: Label = $Center/Label


func _ready() -> void:
	_label.text = tr("HUB_WEEK_FMT") % [GameState.state.week, GameState.state.creatures.size()]
