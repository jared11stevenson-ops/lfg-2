extends SceneTree
## CONSTRUCTED FIXTURE: the era-gated late structures (kiln, mill, signal net, launch spire, mind vault), pristine and ruined, 3x.
class G extends Node2D:
	var styles := ["kiln_works", "mill_works", "signal_net", "launch_spire", "mind_vault"]
	func _draw():
		draw_rect(Rect2(0, 0, 1280, 480), Color(0.5, 0.58, 0.36))
		for i in styles.size():
			for row in 2:
				var s := {"style": styles[i], "state": "alive" if row == 0 else "ruin", "hp": 1.0 if row == 0 else 0.3, "tile": Vector2i(0, 0), "layer": "surface", "kind": "x"}
				var pal := Ink.palette(0.08 + i * 0.13, 0.5, 0.5, 0.2, 0.5)
				draw_set_transform(Vector2(130 + i * 250, 150 + row * 200), 0.0, Vector2(3, 3))
				StructureArt.draw(self, s, pal, 1.3, 32.0, i * 31)
func _initialize():
	root.add_child(G.new())
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://captures/late_structures.png")
	quit()
