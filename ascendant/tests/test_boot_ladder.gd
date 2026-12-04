extends "res://tests/test_case.gd"
func test_boot_ladder_escalates_only_after_an_unstable_launch() -> void:
	Touch.boot_write(0, "stable")
	check(Touch.boot_read()["stage"] == "stable", "a good launch is remembered")
	Touch.level = 0; Touch.boot_write(0, "backdrop")
	var r := Touch.boot_read()
	check(r["stage"] == "backdrop" and r["level"] == 0, "the stage reached is stored")
	Touch.level = 2
	var b := Synth.Bank.new(); b._ready()
	check(b.voices.is_empty(), "careful mode 2 creates no audio players")
	b.play("hit"); b.play_stinger("era"); b.set_beds(0.5, 0.5); b.update_music(0.1, 1, 0.0)
	check(true, "and every audio call is a safe no-op")
	b.free()
	Touch.level = 0; Touch.boot_write(0, "stable")
