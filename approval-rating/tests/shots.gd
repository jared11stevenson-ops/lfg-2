extends Node
## Visual capture: -- --shot=<name> --out=<dir>
var opts := {}
func _ready() -> void: go.call_deferred()
func snap(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s.png" % [opts.out, n]); print("SNAP ", n)
func fr(n: int) -> void: for i in n: await get_tree().process_frame
func go() -> void:
	var M := get_parent(); var n: String = opts.shot
	if n == "menu": await M.title(); await fr(int(opts.get("f", 14))); await snap(n); get_tree().quit(); return
	if n == "brief": Game.data.unlocked = 2; await M.title(); M.briefing(1); await fr(6); await snap(n); M.missions(); await fr(3); await snap("missions"); M.settings(false); await fr(3); await snap("settings"); M.settlement({"time": 512.0, "kills": 22, "stealth": 7, "acc": .61, "evidence": 3}); await fr(5); await snap("settle"); get_tree().quit(); return
	var V := {
		"street": [0, 1, Vector3(1.5, .1, 60), .02, -.02, "guard"], "street2": [0, 3, Vector3(-3, .1, 14), .25, .06, "fight"], "plaza": [0, 6, Vector3(2, .3, -82), .05, .02, "boss"],
		"lab": [1, 1, Vector3(0, .1, 16), .1, -.03, "guard"], "lab2": [1, 3, Vector3(2, .1, -29), .1, -.03, "fight"], "atrium": [1, 5, Vector3(3, .1, -68), .12, .08, "boss"],
		"roof": [2, 0, Vector3(1, .2, 58), .0, -.02, "guard"], "roof2": [2, 2, Vector3(0, .1, 12), .1, .0, "fight"], "stage": [2, 4, Vector3(3, .1, -30), .1, .04, "boss"]}
	var v: Array = V[n]; Game.bot = true; await M.start(v[0], v[1])
	while not Game.level.ready_ or Game.level.si < 0: await get_tree().process_frame
	var p: Player = Game.player; p.global_position = v[2]; p.yaw = v[3]; p.pitch = v[4]; p.rotation.y = v[3]; p.max_hp = 9999; p.hp = 9999; M.hud.ttl_t = 99
	if v[5] != "guard":
		p.ctl.aim = v[5] == "fight"
		for i in 26:
			if i > 8: p.ctl.fire = v[5] == "fight" and i % 4 < 3
			await get_tree().process_frame
	else: await fr(12)
	p.max_hp = 100; p.hp = 82; M.hud.hp_l = 82; await fr(2); await snap(n); print(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " prims"); get_tree().quit()
