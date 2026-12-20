extends Node
## Headless bot: new game -> refuge -> dungeon -> attack nearest enemy for a while -> report.
var main
var t = 0.0
var stage = 0
var cls = "nazarite"
var dun: Dungeon
var _pr = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--class="): cls = a.substr(8)
	Game.new_profile()
	Game.new_character(cls, "Bot", false)
	main.go_refuge()
	print("REFUGE OK ", Game.world)
	Game.player.bot = true
	var roads = Game.gen_roads()
	main.go_run(roads[0])
	dun = Game.world
	print("DUNGEON OK enemies=", get_tree().get_nodes_in_group("enemies").size())
	Game.player.bot = true

func _process(dt: float) -> void:
	t += dt
	var p: Player = Game.player
	if p == null or not is_instance_valid(p): return
	p.bot = true
	var best = null; var bd = 1e9
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.alive: continue
		var d = p.global_position.distance_to(e.global_position)
		if d < bd: bd = d; best = e
	if best:
		var dir = (best.global_position - p.global_position); dir.y = 0
		var tgt = best.global_position
		if bd > 6.0:
			var path = dun.find_path(p.global_position, best.global_position)
			if path.size() > 0: tgt = path[mini(1, path.size() - 1)]
		var mv = tgt - p.global_position; mv.y = 0
		if bd > 3.0: p.bot_move = Vector2(mv.x, mv.z).normalized()
		else: p.bot_move = Vector2.ZERO
		p.look_at_dir(dir) if p.has_method("look_at_dir") else null
		p.bot_cast = [bd < 6.0, false, false, false, false]
	if p.hp < p.max_hp * 0.4: p.bot_flask = true
	if int(t) % 5 == 0 and not _pr:
		_pr = true
		print("t=%d hp=%d/%d lvl=%d kills=%d enemies=%d dist=%.1f" % [t, p.hp, p.max_hp, Game.ch().level, Game.run.get("kills", 0) if Game.run else 0, get_tree().get_nodes_in_group("enemies").size(), bd])
	if int(t) % 5 != 0: _pr = false
	if t > 90:
		print("AUTOTEST DONE")
		get_tree().quit()
