class_name Signs extends RefCounted
## What the player's grief and the way out put into a run: stakes nobody marks, a stone you can walk past, a road that is straight for once, and faces in the crowd.
var run: Run; var cry := 16.0; var hand := 0.0; var done := false; var still := 0.0; var shown := ""
func setup() -> void:
	if run.mode != "forest": return
	if Way.wants_stake(run.bid): _put("stake", run.forest._free(52), ["fence", "lantern"])
	if run.wg and int(run.wg.leg) >= 3 and Way.on() and not Way.has("mile"): _put("mile", run.forest._free(30), ["grave"])
	if Way.road_open() and run.wg == null: _put("straight", run.forest._free(30), ["pillar", "lantern"])
func _put(k: String, p: Vector3, props: Array) -> void:
	for i in props.size(): run.forest.prop(props[i], p + Vector3(0.7 * i, 0, -0.9), 0.3, 0.3, 0.5 if props[i] == "fence" else 0.8)
	run.forest.nodes.append({"k": k, "p": p, "done": false, "node": null})
func take(n: Dictionary) -> void:
	n.done = true; run.act_node = {}; Sfx.play("holy", -4); run.fx.beam(n.p, 0.6, 8, Color(0.6, 0.75, 1.0), 1.4)
	match n.k:
		"stake": run.hud.toast(Way.stake(run.bid), Color("c8d8ff")); run.say("Somebody was here")
		"mile": Way.mile(); run.say("There is a back to the stone")
		"straight": run._end({"win": true, "straight": true}); return
	Game.save()
func tick(d: float) -> void:
	var T: Dictionary = Game.s.town; var N := Souls.names(); var toll := float(T.get("toll", 0))
	if toll >= 60 and int(run.time * 3) != int((run.time - d) * 3): run.fx.add_shake(0.05 + (toll - 60) * 0.002) # your hands
	if toll >= 30 and not N.is_empty() and run.crowd.alive > 12:
		cry -= d; if cry <= 0: cry = lerpf(30, 13, toll / 100.0) * randf_range(0.8, 1.3); _face(N.pick_random())
	if run.mode == "siege" and not done and Way.on() and not Way.has("gate") and run.sg.stage == 0: _gate(d)
	if still > 0:
		still -= d; if still <= 0: run.crowd.flee = false; Sfx.play("drum", 4)
func _face(n: String) -> void: ## one of them has a face you know
	var b := -1; var bd := 1e9
	for q in 40: var i := randi() % maxi(1, run.crowd.n); if run.crowd.st[i] == 1: var l: float = absf(run.crowd.pos(i).distance_to(run.hero.pos) - 8.0); if l < bd: bd = l; b = i
	if b < 0: return
	shown = n; var l := Label3D.new(); l.text = n; l.font = Kit.body; l.font_size = 46; l.pixel_size = 0.013; l.outline_size = 12; l.modulate = Color(0.72, 0.82, 1.0, 0.0); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; run.add_child(l); l.position = run.crowd.pos(b) + Vector3.UP * 2.3; var tw := l.create_tween(); tw.tween_property(l, "modulate:a", 0.85, 0.6); tw.tween_interval(1.6); tw.tween_property(l, "modulate:a", 0.0, 0.9); tw.tween_callback(l.queue_free)
func _gate(d: float) -> void: ## stand at the gate, touch nothing, and hold still. Four seconds is a long time on a night like that
	var at := absf(run.hero.pos.x) < 3.0 and run.hero.pos.z < Siege.WALL_Z + 4.6 and not run.hero.in_atk and run.hero.in_move.length() < 0.15 and not run.hero.dead
	hand = hand + d if at else 0.0
	if hand < 4.0: return
	done = true; Way.gate(); still = 7.0; run.crowd.flee = true; run.slow = 1.2; run.say("They stop"); Sfx.play("omen", 0); run.fx.ring(run.hero.pos, 14, Color(0.5, 0.65, 1.0), 1.6); run.hud.toast("Codex: " + Db.t.lore.w13.name, Color("9fc8ff")); Game.buzz(300, 1.0)
