extends Node
## QA: screenshot of the hit flash / tell flash on a creature and a boss (checks the flash reads as a tint).
var main
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.new_profile(); Game.new_character("judge", "QA", false)
	main.go_run({"name": "QA", "biome": "crypt", "tier": 1, "mods": [], "seed": 99, "rumor": ""})
	for i in 3: await get_tree().physics_frame
	var d: Dungeon = Game.world
	var p: Player = Game.player
	p.bot = true
	var b: Boss = d.boss
	p.global_position = b.global_position + Vector3(0, 0.1, 6)
	p.yaw = 0.0
	var g: Enemy = d.spawn_creature("gravedigger", b.global_position + Vector3(-2.5, 0, 2.5), 1)
	g.asleep = true
	for i in 40: await get_tree().process_frame
	b.rig.flash(Color(1, 0.95, 0.9)); g.rig.flash(Color(1, 0.45, 0.12))
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/qa/flash_on.png")
	for i in 12: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/qa/flash_off.png")
	get_tree().quit()
