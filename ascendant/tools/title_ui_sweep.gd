extends SceneTree
## Drives the title screen like a person: open New World, scroll through every row, select every animal, hover and click everything.
func _initialize():
	var layer := CanvasLayer.new(); root.add_child(layer)
	var t := TitleScreen.new(); layer.add_child(t)
	t.size = Vector2(1280, 720)
	for i in 4: await process_frame
	t._press("new")
	for i in 4: await process_frame
	var rows := (Archetypes.LIST.size() + 4) / 5
	for sr in rows:
		t.scroll_row = sr
		t._build_new()
		for i in 3: await process_frame
	t.scroll_row = 0; t._build_new()
	for idx in Archetypes.LIST.size():
		t.arch_idx = idx
		t.scroll_row = idx / 5
		for i in 2: await process_frame
		var ev := InputEventMouseMotion.new(); ev.position = Vector2(100 + (idx % 5) * 232, 220 + ((idx / 5) - t.scroll_row) * 128); t._input(ev)
		for i in 2: await process_frame
		print("ok ", Archetypes.LIST[idx]["id"])
	for m in 3:
		t.mode_idx = m; t.depth_idx = m
		for i in 2: await process_frame
	for id in ["back", "settings", "back", "controls", "back"]:
		t._press(id)
		for i in 3: await process_frame
	print("TITLE SWEEP done")
	quit()
