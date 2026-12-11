extends TestCase

const TMP: String = "user://test_save.sav"

func _new_state() -> CampaignState:
	var s := CampaignState.new()
	s.rng.reseed(1234)
	s.week = 4
	s.debt = 4227
	var c := CreatureData.new()
	c.id = s.new_id("c")
	c.species_id = "creature.ash_hound"
	c.stats = {"might": 6, "guile": 4}
	c.mutation_ids = ["mutation.bone_spurs"]
	c.scars = [{"id": "scar.claw", "bout": 2, "week": 3}]
	c.bonds = {"c_9": 2}
	s.creatures.append(c)
	s.rng.stream("combat").next_u32()
	return s

func test_save_roundtrip_equality() -> void:
	var s: CampaignState = _new_state()
	var text: String = SaveCodec.encode(s.to_dict())
	var res: Dictionary = SaveCodec.decode(text)
	assert_true(bool(res["ok"]), "decode ok")
	var back: CampaignState = CampaignState.from_dict(res["payload"])
	assert_eq(JSON.stringify(back.to_dict()), JSON.stringify(s.to_dict()), "state equal")
	assert_eq(back.rng.stream("combat").next_u32(), s.rng.stream("combat").next_u32(), "rng continues")

func test_save_checksum_detects_corruption() -> void:
	var text: String = SaveCodec.encode(_new_state().to_dict())
	var tampered: String = text.replace("4227", "9999")
	var res: Dictionary = SaveCodec.decode(tampered)
	assert_true(not bool(res["ok"]))
	assert_eq(res["error"], "checksum_mismatch")

func test_save_rejects_future_version() -> void:
	var text: String = SaveCodec.encode({"week": 1}, SaveCodec.CURRENT_VERSION + 1)
	assert_eq(SaveCodec.decode(text)["error"], "from_future_version")

func test_save_rejects_garbage() -> void:
	assert_eq(SaveCodec.decode("not json")["error"], "not_json")
	assert_eq(SaveCodec.decode("{\"a\":1}")["error"], "bad_magic")

func test_migration_chain_runs_in_order() -> void:
	SaveCodec.clear_migrations()
	SaveCodec.register_migration(0, func(p: Dictionary) -> Dictionary:
		p["week"] = int(p.get("turn", 1))
		p.erase("turn")
		return p)
	var text: String = SaveCodec.encode({"turn": 7}, 0)
	var res: Dictionary = SaveCodec.decode(text)
	SaveCodec.clear_migrations()
	assert_true(bool(res["ok"]), "migrated ok")
	assert_true(bool(res["migrated"]))
	var payload: Dictionary = res["payload"]
	assert_eq(int(payload["week"]), 7)

func test_migration_missing_step_fails_cleanly() -> void:
	SaveCodec.clear_migrations()
	var res: Dictionary = SaveCodec.decode(SaveCodec.encode({}, 0))
	assert_true(not bool(res["ok"]))

func test_save_store_write_read_and_backup() -> void:
	var store := SaveStore.new(TMP)
	store.delete_all()
	var a: String = SaveCodec.encode({"v": 1})
	var b: String = SaveCodec.encode({"v": 2})
	assert_eq(store.write(a), OK)
	assert_eq(store.write(b), OK)
	assert_true(FileAccess.file_exists(store.backup_path()), "backup rotated")
	var r: Dictionary = store.read()
	assert_true(bool(r["ok"]) and r["text"] == b and not bool(r["used_backup"]))
	store.delete_all()

func test_save_falls_back_to_backup() -> void:
	var store := SaveStore.new(TMP)
	store.delete_all()
	store.write(SaveCodec.encode({"v": 1}))
	store.write(SaveCodec.encode({"v": 2}))
	var f: FileAccess = FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string("{corrupt")
	f.close()
	var r: Dictionary = store.read()
	assert_true(bool(r["ok"]), "recovered")
	assert_true(bool(r["used_backup"]), "from backup")
	store.delete_all()

func test_save_interrupted_write_keeps_old_copy() -> void:
	var store := SaveStore.new(TMP)
	store.delete_all()
	var good: String = SaveCodec.encode({"v": 1})
	store.write(good)
	# Simulate a crash after the temp file was written but before rename.
	var f: FileAccess = FileAccess.open(store.tmp_path(), FileAccess.WRITE)
	f.store_string("half written")
	f.close()
	var r: Dictionary = store.read()
	assert_true(bool(r["ok"]) and r["text"] == good)
	store.delete_all()

func test_save_fuzz_never_crashes() -> void:
	var text: String = SaveCodec.encode(_new_state().to_dict())
	var rng := RngStream.new(2024)
	for i: int in 200:
		var mutated: String = text
		if rng.chance(0.5):
			mutated = text.substr(0, rng.range_int(0, text.length() - 1))
		else:
			var pos: int = rng.range_int(0, text.length() - 1)
			mutated = text.substr(0, pos) + char(rng.range_int(33, 125)) + text.substr(pos + 1)
		var res: Dictionary = SaveCodec.decode(mutated)
		# Either valid state or a recoverable error; never a crash.
		assert_true(bool(res["ok"]) or str(res["error"]) != "", "iteration %d" % i)
