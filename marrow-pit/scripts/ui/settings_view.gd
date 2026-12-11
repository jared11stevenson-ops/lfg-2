extends ScreenBase
## Accessibility and preference settings. Applies immediately and persists.

func _ready() -> void:
	build_root()
	_show()


func _show() -> void:
	UiKit.clear(root_box)
	var m: SettingsModel = Settings.model
	root_box.add_child(UiKit.label(tr("UI_SETTINGS"), 48))
	root_box.add_child(UiKit.label("%s: %d%%" % [tr("UI_TEXT_SIZE"), int(round(m.text_scale * 100.0))], 32))
	var row := HBoxContainer.new()
	row.add_child(UiKit.button("A-", func() -> void: _scale(-0.1), 160))
	row.add_child(UiKit.button("A+", func() -> void: _scale(0.1), 160))
	root_box.add_child(row)
	root_box.add_child(_toggle(tr("UI_REDUCE_MOTION"), m.reduce_motion, func(on: bool) -> void: m.reduce_motion = on))
	root_box.add_child(_toggle(tr("UI_HIGH_CONTRAST"), m.high_contrast, func(on: bool) -> void: m.high_contrast = on))
	root_box.add_child(UiKit.button("%s: %s" % [tr("UI_COLORBLIND"), tr("UI_CB_" + m.colorblind_mode.to_upper())], func() -> void:
		m.colorblind_mode = Palette.next_mode(m.colorblind_mode)
		Settings.apply_change()
		_show()))
	root_box.add_child(_toggle(tr("UI_HAPTICS"), m.haptics, func(on: bool) -> void: m.haptics = on))
	root_box.add_child(_toggle(tr("UI_GENTLE_MODE"), m.gentle_mode, func(on: bool) -> void: m.gentle_mode = on))
	root_box.add_child(UiKit.button(tr("UI_BACK"), func() -> void: SceneRouter.go_back()))


func _scale(delta: float) -> void:
	Settings.model.set_text_scale(Settings.model.text_scale + delta)
	Settings.apply_change()
	_show()


func _toggle(text: String, value: bool, setter: Callable) -> CheckButton:
	var cb := CheckButton.new()
	cb.text = text
	cb.button_pressed = value
	cb.focus_mode = Control.FOCUS_NONE
	cb.custom_minimum_size = Vector2(0, UiKit.MIN_TAP)
	cb.add_theme_font_size_override("font_size", UiKit.fs(30))
	cb.toggled.connect(func(on: bool) -> void:
		setter.call(on)
		Settings.apply_change())
	return cb
