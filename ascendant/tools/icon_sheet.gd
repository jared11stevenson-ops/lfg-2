extends SceneTree
## Renders every mutation card icon (plus the evolution star) on a sheet: xvfb-run godot --path . --rendering-driver opengl3 --resolution 960x400 -s tools/icon_sheet.gd -- /tmp/icons.png
func _initialize() -> void:
	var path := "/tmp/icon_sheet.png"
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"): path = a
	var ctl := Control.new(); ctl.size = Vector2(960, 400); root.add_child(ctl)
	var bg := ColorRect.new(); bg.color = Color(0.12, 0.1, 0.16); bg.size = ctl.size; ctl.add_child(bg)
	var ids: Array = Mutations.CATALOG.keys(); ids.append("evo")
	var d := Control.new(); d.size = ctl.size; ctl.add_child(d)
	d.draw.connect(func():
		for i in ids.size():
			var id: String = ids[i]
			var col: Color = Color(1, 0.8, 0.25) if id == "evo" else Mutations.CATALOG[id]["col"]
			var c := Vector2(70 + (i % 8) * 110, 80 + (i / 8) * 150)
			AscentHud.draw_icon(d, id, c, 30.0, col)
			d.draw_string(ThemeDB.fallback_font, c + Vector2(-50, 52), id, HORIZONTAL_ALIGNMENT_CENTER, 100, 14, Color.WHITE))
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(path)
	print("icon sheet saved: ", path)
	quit()
