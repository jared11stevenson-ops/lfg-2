class_name ScreenBase
extends Control
## Shared safe-area margin + vertical box for code-built screens.

var root_box: VBoxContainer


func build_root(separation: int = 16) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m: Vector4 = UiKit.safe_margins(DisplayServer.window_get_size(), DisplayServer.get_display_safe_area())
	margin.add_theme_constant_override("margin_left", 30 + int(m.x))
	margin.add_theme_constant_override("margin_top", 40 + int(m.y))
	margin.add_theme_constant_override("margin_right", 30 + int(m.z))
	margin.add_theme_constant_override("margin_bottom", 40 + int(m.w))
	scroll.add_child(margin)
	root_box = VBoxContainer.new()
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.add_theme_constant_override("separation", separation)
	margin.add_child(root_box)
	return root_box
