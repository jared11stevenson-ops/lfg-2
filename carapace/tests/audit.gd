extends Node
# measures what a phone would feel: scene build time, draw calls, triangles, memory, leaks. godot tests/audit.tscn
var main: Node
func t() -> int: return Time.get_ticks_msec()
func mon(k: int) -> float: return Performance.get_monitor(k)
func report(n: String, ms: int) -> void:
	for i in 4: await RenderingServer.frame_post_draw
	print("AUDIT %-14s build=%5d ms draws=%4d prims=%7d objs=%4d vram=%4d MB tex=%4d MB nodes=%4d orphans=%d static=%d MB" % [n, ms, mon(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), mon(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), mon(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), mon(Performance.RENDER_VIDEO_MEM_USED) / 1048576, mon(Performance.RENDER_TEXTURE_MEM_USED) / 1048576, mon(Performance.OBJECT_NODE_COUNT), mon(Performance.OBJECT_ORPHAN_NODE_COUNT), mon(Performance.MEMORY_STATIC) / 1048576])
func _ready() -> void:
	Game.path = "user://test_audit.save"; DirAccess.remove_absolute(Game.path); DirAccess.remove_absolute(Game.path + ".bak"); Game.load_game(); Game.rng.seed = 5; get_viewport().scaling_3d_scale = .3
	for s in [["goliarch", 9], ["manthrax", 7], ["lunath", 6]]: Game.add_bug(Game.new_bug(s[0], s[1]))
	Game.p.hunts = 1; for r in Data.RIVALS: Game.p.beaten.append(r.id)
	for k in [["mandible_greatblade", 2], ["bronze_helm", 1], ["bronze_plate", 1], ["bronze_greave", 1], ["titan_horn", 1], ["geode_back", 1], ["scythe_tail", 1]]: Game.equip(Game.active(), Game.item(k[0], k[1]))
	var a := t(); main = load("res://scenes/main.tscn").instantiate(); add_child(main); main.gov.frozen = true; await report("title", t() - a)
	a = t(); main.den(); await report("den", t() - a)
	var quick := OS.get_cmdline_user_args().size() > 0; var lairs := "lairs" in OS.get_cmdline_user_args()   # audit.tscn -- quick: one of each. -- lairs: the four lairs and one pit
	for i in ([] if lairs else ([0] if quick else [0, 1, 2, 3])): a = t(); main.begin_hunt(i); var ms := t() - a; await report("hunt %s" % Data.REGIONS[i].key, ms); main.den()
	var ks: Array = Data.SPECIES.keys(); for i in 4: Game.hab(i).level = 3; for k in 6: Game._house(Game.new_bug(ks[(i * 4 + k) % 16], 9), i)
	for i in ([] if lairs else ([2] if quick else [0, 1, 2, 3])): a = t(); main.habitats(i); var ms := t() - a; await report("habitat %s" % Data.REGIONS[i].key, ms)
	main.den()
	for id in (["root"] if quick else ["root", "khepra", "nyx", "emperor"]):
		a = t(); Game.begin_bout(id); main.bout({}); var ms := t() - a; for i in (6 if lairs else 30): await get_tree().process_frame
		await report("pit %s" % id, ms); Game.p.pending = {}; main.clear_stage(); main.den(); await get_tree().process_frame
	for i in ([2] if quick and not lairs else [0, 1, 2, 3]):
		a = t(); Game.begin_titan(i); main.titan_bout(); var ms := t() - a; for k in (6 if lairs else 30): await get_tree().process_frame
		await report("lair %s" % Titans.at(i).key, ms); Game.p.pending = {}; main.clear_stage(); main.den(); await get_tree().process_frame
	await report("den again", 0); var n0 := mon(Performance.OBJECT_COUNT); var m0 := mon(Performance.MEMORY_STATIC)
	for i in 6: Game.begin_bout("moss"); main.bout({}); await get_tree().process_frame; Game.p.pending = {}; main.clear_stage(); main.den(); await get_tree().process_frame
	await report("den +6 bouts", 0); print("AUDIT leak objects=%d static=%d KB" % [mon(Performance.OBJECT_COUNT) - n0, (mon(Performance.MEMORY_STATIC) - m0) / 1024]); get_tree().quit()
