extends "res://tests/test_case.gd"
## Saving and loading must bring back everything the player has built up, not just the world.

func test_player_state_survives_a_save_and_load() -> void:
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "rook", 40)
	ps.generation = 4
	ps.journal = [{"tick": 40, "text": "The Ash Rook found X", "scope": "me"}, {"tick": 90, "text": "Generation 3 died (old age).", "scope": "life"}]
	ps.breed_focus = "c_plan"
	ps.speed_idx = 3
	ps.acted = {"move": true, "graze": true, "strike": true}
	ps.hints_done = {"people": 1, "move": 99}
	ps.run_seen = {"orbit": true}
	ps.play_seconds = 321.0
	var base: float = Genome.get_g(ps.lineage_base, "speed")
	var ok := SaveGame.write("zz_test_slot", ps)
	check(ok, "the save is written")
	var d := SaveGame.read("zz_test_slot")
	var ps2 := PlayScene.new(); ps2.autoplay_input = false
	tree_root.add_child(ps2); ps2.load_game(d)
	check(ps2.generation == 4, "generation")
	check(ps2.journal.size() == 2 and ps2.journal[1]["scope"] == "life", "the journal")
	check(ps2.breed_focus == "c_plan" and ps2.speed_idx == 3, "breeding focus and world-time speed")
	check(ps2.acted.has("strike") and ps2.hints_done.has("people"), "tutorial progress (no first steps again after loading)")
	check(ps2.run_seen.has("orbit"), "announced run events (an orbit already announced does not fire again)")
	check(absf(float(ps2.play_seconds) - 321.0) < 0.01, "play time")
	check(ps2.lineage_base.size() == Genome.N and absf(Genome.get_g(ps2.lineage_base, "speed") - base) < 0.0001, "the founder genome the bloodline panel compares against")
	DirAccess.remove_absolute(SaveGame.path("zz_test_slot"))
	ps.queue_free(); ps2.queue_free()

func test_an_old_save_without_the_new_fields_still_loads() -> void:
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "vole", 20)
	SaveGame.write("zz_old_slot", ps)
	var d := SaveGame.read("zz_old_slot")
	for k in ["journal", "lineage_base", "breed_focus", "speed_idx", "acted", "hints_done", "run_seen", "play_seconds"]: d.erase(k)
	var ps2 := PlayScene.new(); ps2.autoplay_input = false
	tree_root.add_child(ps2); ps2.load_game(d)
	check(ps2.speed_idx == 0 and ps2.journal.is_empty() and ps2.breed_focus == "", "defaults fill in for saves from earlier versions")
	DirAccess.remove_absolute(SaveGame.path("zz_old_slot"))
	ps.queue_free(); ps2.queue_free()

func test_save_slots_list_load_and_delete() -> void:
	var ps := PlayScene.new(); ps.autoplay_input = false
	tree_root.add_child(ps); ps.start_new(3, "vole", 20)
	var before := SaveGame.slots()
	check(before.size() == 4 and before[0]["id"] == "autosave" and before[3]["id"] == "slot3", "autosave plus three manual slots")
	check(SaveGame.write("slot3", ps), "write to slot 3")
	var after := SaveGame.slots()
	check(after[3]["exists"] and "generation" in after[3]["summary"], "slot 3 now shows a summary (%s)" % after[3]["summary"])
	check(SaveGame.read("slot3")["generation"] == ps.generation, "and reads back")
	check(SaveGame.delete("slot3") and not SaveGame.exists("slot3"), "delete removes it")
	check(not SaveGame.delete("slot3"), "deleting an empty slot is a no-op")
	check(SaveGame.label_of("slot2") == "Slot 2" and SaveGame.label_of("zzz") == "zzz", "labels")
	ps.queue_free()
