extends SceneTree
## Same scene, same moment, at a chosen quality tier: screenshot to compare the art detail. Usage: tools/shot.sh res://tools/quality_look.gd out.png 0|1|2
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var s := EcoSim.new(); s.generate(5)
	for i in 120: s.step()
	Scenario.apply(s, "origins", "vole")
	var ps := PlayScene.new(); ps.autoplay_input = false
	root.add_child(ps)
	ps.start_from_sim(s, "vole")
	ps.perf.locked = true
	Quality.set_tier(int(args[1])); Engine.max_fps = 0
	for i in 40: await process_frame
	root.get_texture().get_image().save_png(args[0])
	Quality.set_tier(0); Engine.max_fps = 0
	quit()
