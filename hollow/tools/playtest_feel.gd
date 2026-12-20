extends Node
## QA: touch combat-feel checks through the real input path (Input actions, like the on-screen buttons).
##  1. skills fire on touch without a captured mouse
##  2. aim assist: a foe 50 degrees off the camera's facing still gets hit by a melee swing
##  3. input buffer: a short tap of skill 2 during a swing fires right after the swing
##  4. heavy hits stagger (interrupt a windup) and shove; light hits don't
## godot --headless --path . --fixed-fps 60 -- --tool=res://tools/playtest_feel.gd --touch
var main
var fails := 0

func check(ok: bool, what: String) -> void:
	print("QA FEEL %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok: fails += 1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.touch = true
	Game.new_profile(); Game.new_character("nazarite", "QA", false)
	main.go_run({"name": "QA", "biome": "pines", "tier": 1, "mods": [], "seed": 777, "rumor": ""})
	await _f(3)
	var d: Dungeon = Game.world
	var p: Player = Game.player
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Boss): e.queue_free()
		else: e.asleep = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _f(2)
	# a wolf 50 degrees to the right of the camera, 2.4 m away
	p.yaw = 0.0
	var fwd = Vector3(0, 0, -1)
	var pos = p.global_position + fwd.rotated(Vector3.UP, deg_to_rad(-50)) * 2.4
	var e: Enemy = d.spawn_creature("shambler", pos, 1)
	e.global_position = Vector3(pos.x, p.global_position.y, pos.z)
	e.revive_chance = 0.0
	e.aware = false
	e.asleep = false
	e.speed_base = 0.0
	await _f(2)
	var hp0 = e.hp
	Input.action_press("skill1")
	await _f(40)
	Input.action_release("skill1")
	check(e.hp < hp0 or not e.alive, "touch: attack button fires with the mouse not captured, and aim assist hits a foe 50deg off-axis (hp %d -> %d)" % [hp0, e.hp])
	# buffer: start a swing, tap skill2 (Pillars Down) for 3 frames mid-swing, release
	await _f(30)
	p.spirit = p.max_spirit
	p.cd = [0.0, 0.0, 0.0, 0.0, 0.0]
	Input.action_press("skill1"); await _f(2); Input.action_release("skill1")
	check(p.cast_slot == 0, "swing started (cast_slot %d)" % p.cast_slot)
	await _f(3)
	Input.action_press("skill2"); await _f(3); Input.action_release("skill2")
	var fired2 = false
	for i in 60:
		await _f(1)
		if p.cast_slot == 1 or p.cd[1] > 0.0: fired2 = true; break
	check(fired2, "input buffer: a 3-frame tap of skill 2 during a swing fires when the swing ends")
	# stagger: big enemy in windup, heavy hit cancels it
	var g: Enemy = d.spawn_creature("gravedigger", p.global_position + Vector3(0, 0, -2.5), 1)
	g.aware = true; g.target = p
	await _f(2)
	g._start_ability(0)
	var st0 = g.state
	var kp = g.global_position
	g.take_hit({"dmg": {"phys": g.max_hp * 0.3}, "src": p})
	check(st0 == "windup" and g.state == "recover", "heavy hit (30%% life) staggers a windup (%s -> %s)" % [st0, g.state])
	await _f(10)
	check(g.global_position.distance_to(kp) > 0.3, "heavy hit shoves the creature back (%.2f m)" % g.global_position.distance_to(kp))
	g.recover_t = 0.0; g.state = "chase"
	await _f(2)
	g._start_ability(0)
	g.take_hit({"dmg": {"phys": g.max_hp * 0.05}, "src": p})
	check(g.state == "windup", "light hit does not interrupt (%s)" % g.state)
	print("QA FEEL %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit()

func _f(n: int) -> void:
	for i in n: await get_tree().physics_frame
