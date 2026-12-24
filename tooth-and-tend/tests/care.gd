extends Node
# godot --headless --path . res://tests/care.tscn
# Drives the real game through circuit wins and losses, forfeits, the back button, time away and damaged saves.
var main: Node
var fails := 0
func ok(what: String, good: bool) -> void:
	print("ok    " if good else "FAIL  ", what); if not good: fails += 1
func settle() -> void:
	await get_tree().process_frame
	while main.busy or main.ui.veil.modulate.a > .02: await get_tree().process_frame
func fresh(health := 90.0) -> Dictionary:
	Store.s = Store.fresh(); Store.s.seen = {"home": true, "fight": true}; var b := Store.make("bear", "Koda"); b.hp = health; Store.s.beasts.append(b); return b
func bout(i: int) -> void: main.circuit_fight(i); await settle()
func _ready() -> void:
	Engine.time_scale = 4; Store.path = "user://test_care.json"; Store.prefs = {"sfx": false, "music": false, "vib": false, "quality": 3}
	main = load("res://main.tscn").instantiate(); main.touch = true; add_child(main); await settle()

	var b := fresh(); Store.s.t -= 8 * 3600; var f := FileAccess.open(Store.path, FileAccess.WRITE); f.store_string(JSON.stringify(Store.s)); f.close()
	Store.resume(); b = Store.cur(); ok("eight hours away leaves it hungry but alive (food %d, health %d)" % [b.need.food, b.hp], b.hp > 0 and b.need.food < 20)
	b.hp = 1.0; b.need.food = 0.0; for i in 50: Store.absent(8 * 3600.0)
	ok("fifty absences never kill", b.hp > 0 and Store.s.beasts.size() == 1)

	for t in ["", "null", "[]", "{\"beasts\":3}", "{\"beasts\":[1,null,{\"key\":\"dodo\"}],\"items\":5}", "{\"beasts\":[{\"key\":\"wolf\",\"hp\":\"x\",\"need\":{\"food\":-9e99},\"coat\":99,\"lv\":-4}],\"active\":77,\"circuit\":900}"]:
		f = FileAccess.open(Store.path, FileAccess.WRITE); f.store_string(t); f.close(); var L := Store.load_save(); ok("damaged save is survivable: %s" % t.left(34), L.is_empty() or (L.active == 0 and L.circuit <= 12 and L.beasts.all(func(x): return x.hp > 0 and x.lv >= 1 and x.need.food >= 0)))

	b = fresh(); await main.to_home(); await settle(); main.back(); ok("back opens the pause sheet in the sanctuary", main.ui.sheet_ != null); main.back(); ok("back again closes it", main.ui.sheet_ == null)
	main.home.begin("play"); main.back(); ok("back leaves an activity", main.home.mode.is_empty())

	await bout(0); main.back(); ok("back pauses a fight", main.paused and main.ui.sheet_ != null); main.back(); ok("back resumes it", not main.paused)
	var hp: float = b.hp; main.forfeit(); ok("forfeit costs health, pays nothing", b.hp < hp and Store.s.coins == 60 and b.losses == 1 and Store.s.circuit == 0); main.back(); ok("back cannot skip a result", main.ui.sheet_ != null); main.leave_results(); await settle(); ok("and returns home", main.mode == "care")

	b = fresh(20.0); await bout(0); main.fight_end(1); ok("losing while badly hurt is fatal", Store.s.beasts.is_empty() and Store.s.fallen.size() == 1); await main.to_home(); await settle(); ok("a stray turns up", main.mode == "choose" and main.choice.kind == "stray"); main.back(); ok("back cannot leave with no animal", main.mode == "choose")

	b = fresh()
	for i in 12:
		for k in b.need: b.need[k] = 100.0
		b.hp = 100.0; b.sick = false; await bout(i); main.fight_end(0); main.leave_results(); await settle()
	ok("the whole circuit can be won (level %d, %d coins)" % [b.lv, Store.s.coins], Store.s.circuit == 12 and b.wins == 12); ok("every species is unlocked: %s" % ", ".join(Store.s.unlocked), Store.s.unlocked.size() == 6)
	main.ui.circuit(mini(Store.s.circuit, 11)); ok("circuit still opens afterwards", main.ui.sheet_ != null); main.ui.close(); await bout(3); ok("a finished bout can be replayed", main.mode == "fight")
	DirAccess.remove_absolute(Store.path); print("care: %d failed" % fails); get_tree().quit(1 if fails else 0)
