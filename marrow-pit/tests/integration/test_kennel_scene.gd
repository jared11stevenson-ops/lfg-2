extends TestCase

func test_kennel_scene_builds_and_acts() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.get_node("ContentDB").call("reload")
	root.get_node("GameState").call("new_run", 21)
	var scene: Control = (load("res://scenes/enclosure/enclosure_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	assert_true(scene.get_child_count() > 0, "ui built")
	scene.call("_select", (root.get_node("GameState").get("state") as CampaignState).creatures[0].id)
	scene.call("_on_advance")
	assert_eq((root.get_node("GameState").get("state") as CampaignState).week, 2)
	root.remove_child(scene)
	scene.free()
	(root.get_node("SaveService").get("store") as SaveStore).delete_all()

func test_hub_scene_builds() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.get_node("GameState").call("new_run", 22)
	var scene: Control = (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	assert_true(scene.get_child_count() > 0)
	root.remove_child(scene)
	scene.free()
