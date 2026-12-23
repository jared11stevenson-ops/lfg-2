extends Node
## Visual check: xvfb-run godot res://tests/shots.tscn -- outdir what...
var out := ""
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); out = a[0]; Game.save_path = "user://shots_%s.save" % a[1].replace(":", "_"); Game.new_game(); Game.s.seen = Db.version(); Game.s.settings.gfx = int(OS.get_environment("GFX")) if OS.has_environment("GFX") else 2
	for w in a.slice(1):
		var q: PackedStringArray = w.split(":")
		if q[0] == "run": await run(q[1], q[2], int(q[3]), q[4])
		else: await ui(q)
	get_tree().quit()
func save(n: String) -> void:
	await get_tree().create_timer(0.5).timeout
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
func run(cls: String, bio: String, lvl: int, stage: String) -> void:
	Game.pick_class(cls); Game.hero().level = lvl; TownSim.start(); Game.s.town.siege = stage == "siege"; var r := Run.new(); add_child(r); r.start({"biome": bio, "seed": 9, "mode": stage if stage in ["siege", "raid"] else "forest"}); r.paused = true; r.auto = true; r.hero.hp = 99999; r.hero.st.max_hp = 99999; var b = load("res://tests/bot.gd").new(); b.r = r
	var n: int = {"horde": 330, "ult": 400, "siege": 400, "raid": 400}.get(stage, 120)
	if stage == "loot": r.kills = 400; r._cleared(); n = 420
	if stage == "boss": r.phase = Run.P.LOOT; r.ring_bell(); n = 420
	for i in n:
		b.bot()
		if stage == "ult" and i == n - 40: r.hero.ult = 100; r.hero.skill(3)
		r.step(1 / 60.0, 1 / 60.0)
	r.fx.shake = 0; r.hero.hp = r.hero.st.max_hp * 0.7; r._camera(0.0); await save("%s_%s" % [cls, stage]); print(stage, " alive ", r.crowd.alive); b.free(); r.queue_free(); await get_tree().process_frame
func ui(q: PackedStringArray) -> void:
	Game.pick_class("judge"); Game.hero().level = 14; TownSim.start(); var t: Dictionary = Game.s.town; t.level = 5
	for i in 9: TownSim.add_survivor()
	for k in ["wood", "stone", "iron", "cloth", "herbs", "gold", "salt", "food", "water", "bone"]: Game.s.res[k] = 90
	for k in ["bunkhouse", "smithy", "chapel", "tavern", "infirmary", "walls", "watchtower", "stage", "kitchen", "archive", "workshop", "storehouse", "graveyard"]: t.buildings[k] = 1 + randi() % 2
	for i in 12: Game.give(Game.make_item(12, i % 6, "judge"))
	for i in 7: Game.unlock_lore("relic")
	TownSim.go_rogue(TownSim.add_survivor()); TownSim.end_day(); t.siege = false
	var m = load("res://core/main.tscn").instantiate(); add_child(m)
	for s in q.slice(1):
		match s:
			"title": m.title()
			"class": m.sel = "watchman"; m.classes()
			"town":
				m.town()
				for i in 40: await get_tree().process_frame
			"roads": m.town(); m.roads()
			_: if m.hub == null: m.town()
		if m.has_method("_p_" + s): m.town_panel(s)
		await save("ui_" + s)
	m.queue_free()
