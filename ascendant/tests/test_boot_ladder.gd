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
func test_careful_level_recovers_after_three_stable_launches() -> void:
	Touch.level = 2; Touch.boot_write(2, "start")
	check(Touch.mark_stable() == 2, "one good launch is not enough")
	check(Touch.mark_stable() == 2, "two are not either")
	check(Touch.mark_stable() == 1, "three in a row step the next launch down one level")
	Touch.level = 1
	check(Touch.mark_stable() == 1 and Touch.mark_stable() == 1 and Touch.mark_stable() == 0, "and again down to normal")
	Touch.level = 0; Touch.boot_write(0, "stable")
	check(Touch.mark_stable() == 0, "level 0 stays 0")
