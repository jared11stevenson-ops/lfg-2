extends "res://tests/test_case.gd"
## What Android recorded about the previous exit (core/exit_info.gd): the wording and the trace-string extraction are pure and tested here; the Java calls are Android-only.

func test_reasons_and_statuses_are_worded_for_a_reader() -> void:
	check(ExitInfo.reason_name(5).begins_with("CRASH_NATIVE") and ExitInfo.reason_name(3).begins_with("LOW_MEMORY") and ExitInfo.reason_name(10).begins_with("USER_REQUESTED"), "the common reasons are named")
	check(ExitInfo.reason_name(99) == "reason 99", "an unknown code still says something")
	check(ExitInfo.status_text(5, 11) == "signal 11 (SIGSEGV)" and ExitInfo.status_text(2, 9) == "signal 9 (SIGKILL)", "a signal reason shows the signal")
	check(ExitInfo.status_text(5, 77) == "signal 77 (?)", "an unknown signal is marked")
	check(ExitInfo.status_text(1, 0) == "exit code 0" and ExitInfo.status_text(6, 3) == "status 3", "exit code for a self exit, plain status otherwise")

func test_the_summary_says_what_happened_or_why_it_cannot() -> void:
	check(ExitInfo.summary({}) == "", "nothing to say off Android")
	var bad := ExitInfo.summary({"ok": false, "note": "no activity object"})
	check(bad.contains("not available") and bad.contains("no activity object"), "a failed step is named in the report")
	var d := {"ok": true, "reason": 5, "status": 11, "description": "crash", "rss_kb": 412 * 1024, "pss_kb": 300 * 1024, "importance": 100, "age_s": 400.0}
	var s := ExitInfo.summary(d)
	check(s.contains("CRASH_NATIVE") and s.contains("signal 11 (SIGSEGV)"), "reason and signal")
	check(s.contains("6 min ago") and s.contains("412 MB (rss)") and s.contains("300 MB (pss)") and s.contains("importance 100"), "time, memory and importance")
	check(s.contains("Description: crash"), "the description")
	check(ExitInfo.summary({"ok": true, "reason": 3, "status": 0, "age_s": 30.0}).contains("30 s ago"), "a recent exit is in seconds")

func _bytes_of(parts: Array) -> PackedByteArray:
	var b := PackedByteArray()
	for p in parts:
		b.append_array(String(p).to_utf8_buffer()); b.append(0); b.append(8)          # a protobuf-ish separator: a zero and a tag byte
	return b

func test_trace_strings_put_the_crash_first_and_drop_noise() -> void:
	var b := _bytes_of(["ab", "/system/lib64/libc.so", "SIGSEGV", "SEGV_MAPERR", "xyzzy", "libGLESv2_adreno.so", "godot::RenderingServer::draw()", "SIGSEGV", "some other plain words here"])
	var lines := ExitInfo.trace_lines(b, 24)
	check(lines.size() >= 4, "the informative strings are kept (%d)" % lines.size())
	check(not lines.has("ab"), "very short runs are dropped")
	check(lines.count("SIGSEGV") == 1, "duplicates are dropped")
	check(lines.find("SIGSEGV") < lines.find("godot::RenderingServer::draw()"), "signal lines come before function-looking ones")
	check(lines.has("libGLESv2_adreno.so") and lines.has("/system/lib64/libc.so"), "the libraries are kept")
	check(not lines.has("some other plain words here") and not lines.has("xyzzy"), "plain text without a signal, library or function shape is dropped")

func test_trace_strings_are_capped() -> void:
	var parts: Array = []
	for i in 60: parts.append("libthing%d.so" % i)
	check(ExitInfo.trace_lines(_bytes_of(parts), 10).size() == 10, "at most max_lines")
	var long := ""
	for i in 200: long += "a"
	long = "SIGABRT " + long
	check(ExitInfo.trace_lines(_bytes_of([long]), 5)[0].length() == 100, "a long run is cut to 100 characters")
	check(ExitInfo.trace_lines(PackedByteArray(), 5).is_empty(), "no bytes, no lines")

func test_off_android_everything_is_empty() -> void:
	check(ExitInfo.newest().is_empty() and not ExitInfo.available(), "Linux: no record and no bridge")
	check(ExitInfo.trace_bytes({}).is_empty() and ExitInfo.trace_bytes({"ok": true}).is_empty(), "no trace without a Java exit record")

func test_the_report_text_carries_the_exit_record_before_the_log() -> void:
	var t: String = (load("res://main.gd") as GDScript).report_text("12:00:01 line", "Device: x", "Android's record: CRASH_NATIVE")
	check(t.find("CRASH_NATIVE") > t.find("Device: x") and t.find("CRASH_NATIVE") < t.find("Last log lines:"), "device, then the exit record, then the log")
	check((load("res://main.gd") as GDScript).report_text("tail", "dev") == "ASCENDANT: the last run did not finish.\ndev\nLast log lines:\ntail", "without an exit record the text is as before")

func test_one_line_and_the_report_lines_for_several_records() -> void:
	var ok := {"ok": true, "reason": 5, "status": 11, "description": "crashed", "rss_kb": 204800, "pss_kb": 102400, "importance": 100, "age_s": 30.0}
	var o2 := {"ok": true, "reason": 10, "status": 0, "description": "", "age_s": 5000.0}
	var bad := {"ok": false, "note": "no activity object"}
	var l1 := ExitInfo.one_line(ok)
	check(l1.begins_with("CRASH_NATIVE") and "SIGSEGV" in l1 and "\n" not in l1 and "200 MB" in l1, "one line: the reason first, the signal, the memory, no line breaks")
	check(ExitInfo.one_line(bad) == "not available (no activity object)", "a failed read says which step")
	var lines := ExitInfo.report_lines([ok, o2, bad])
	check(lines.size() == 4, "one line per record, plus one line saying the crash had no readable trace (no Java object off Android)")
	check(str(lines[0]).begins_with("exit 1: CRASH_NATIVE") and str(lines[1]).contains("no readable trace for exit 1"), "the newest exit comes first, its missing trace is stated")
	check(str(lines[2]).begins_with("exit 2: USER_REQUESTED") and str(lines[3]).begins_with("exit 3: not available"), "a user close and a failure keep their own lines and get no trace line")
	check(ExitInfo.report_lines([]).is_empty(), "no records, no lines")
	check(ExitInfo.CRASH_LIKE.has(5) and ExitInfo.CRASH_LIKE.has(6) and not ExitInfo.CRASH_LIKE.has(10) and not ExitInfo.CRASH_LIKE.has(3), "native crash and not-responding leave a trace worth reading, a user close and a memory kill do not")

func test_the_static_functions_can_be_called_through_a_loaded_script_as_the_diag_app_does() -> void:
	var s: GDScript = load("res://core/exit_info.gd")
	check(str(s.call("reason_name", 5)).begins_with("CRASH_NATIVE"), "the diag app reaches ExitInfo by load(), not by class name")
	var r: Variant = s.call("recent", 5)
	check(r is Array and (r as Array).is_empty(), "off Android recent() is an empty list")
	var l: Variant = s.call("report_lines", [{"ok": false, "note": "x"}], 2, 10)
	check(l is Array and (l as Array).size() == 1, "report_lines through a loaded script")

func test_the_safe_mode_note_shows_on_the_main_title_only() -> void:
	var m := load("res://main.gd") as GDScript
	check(m.safe_note_visible(true, 0, "title") and m.safe_note_visible(false, 1, "title"), "safe mode or a careful level: the note shows on the main title")
	check(not m.safe_note_visible(false, 0, "title"), "full effects and no careful level: nothing to say")
	for mode in ["new", "settings", "load", "controls", "generating", ""]:
		check(not m.safe_note_visible(true, 2, mode), "no note on the '%s' screen (it ran through the Begin / Back buttons there)" % mode)

func test_a_flag_file_stops_the_exit_record_call_from_closing_the_app_twice() -> void:
	var flag := "user://test_exit_probe.flag"
	if FileAccess.file_exists(flag): DirAccess.remove_absolute(ProjectSettings.globalize_path(flag))
	check(ExitInfo.newest_guarded(false, flag).is_empty() and not FileAccess.file_exists(flag), "off a phone: nothing asked, no flag written")
	var seen := {"calls": 0, "flag_during": false}
	var ask := func() -> Dictionary:
		seen["calls"] = int(seen["calls"]) + 1; seen["flag_during"] = FileAccess.file_exists(flag)
		return {"ok": true, "reason": 5}
	var r := ExitInfo.newest_guarded(true, flag, ask)
	check(int(seen["calls"]) == 1 and bool(seen["flag_during"]) and bool(r.get("ok", false)), "on a phone: the flag is there while the call runs, and the answer is passed on")
	check(not FileAccess.file_exists(flag), "a call that returns clears the flag")
	# the app died inside the call: the flag is left behind
	var f := FileAccess.open(flag, FileAccess.WRITE); f.store_string("asking"); f.close()
	var r2 := ExitInfo.newest_guarded(true, flag, ask)
	check(int(seen["calls"]) == 1, "with the flag still there the call is NOT made again")
	check(not bool(r2.get("ok", true)) and str(r2.get("note", "")).contains("closed the app") and ExitInfo.summary(r2).contains("closed the app"), "the report says why there is no exit record")
	check(FileAccess.file_exists(flag), "the flag stays, so the next launch skips it too")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(flag))

func test_a_flag_file_guards_the_trace_read_separately() -> void:
	var flag := "user://test_exit_trace.flag"
	if FileAccess.file_exists(flag): DirAccess.remove_absolute(ProjectSettings.globalize_path(flag))
	var n := {"calls": 0}
	var ask := func() -> PackedByteArray:
		n["calls"] = int(n["calls"]) + 1
		return PackedByteArray([1, 2, 3])
	check(ExitInfo.trace_bytes_guarded({}, flag, ask).size() == 3 and not FileAccess.file_exists(flag), "a trace read that returns passes its bytes on and clears the flag")
	var f := FileAccess.open(flag, FileAccess.WRITE); f.store_string("asking"); f.close()
	check(ExitInfo.trace_bytes_guarded({}, flag, ask).is_empty() and int(n["calls"]) == 1, "with the flag left behind the trace is skipped (the exit reason still works: it has its own flag)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(flag))
	check(ExitInfo.PROBE_FLAG != ExitInfo.TRACE_FLAG, "two different flag files")
