class_name ExitInfo
extends RefCounted
## What Android itself recorded about how the previous run of this app ended (ActivityManager.getHistoricalProcessExitReasons, Android 11 / API 30 and later): a native crash with its
## signal, a Java crash, "not responding", killed for memory, closed by the user, the app quitting itself. The owner has no computer, so this is shown in the on-screen last-run
## report (and COPY) after a run that did not finish. Android only; everywhere else every function returns an empty answer. The Java calls are made through Godot's JavaClassWrapper
## and have NOT been run on a phone: each step checks its result, and when one fails the report says which step and why, so even a failure is information.
## Pure helpers (names, wording, trace strings) are unit-tested on Linux; the Java part is not testable there.

const REASONS := {0: "UNKNOWN", 1: "EXIT_SELF (the app quit itself)", 2: "SIGNALED (killed by a signal)", 3: "LOW_MEMORY (killed to free memory)", 4: "CRASH (Java exception)", 5: "CRASH_NATIVE (native crash)",
	6: "ANR (not responding)", 7: "INITIALIZATION_FAILURE", 8: "PERMISSION_CHANGE", 9: "EXCESSIVE_RESOURCE_USAGE", 10: "USER_REQUESTED (closed by the user)", 11: "USER_STOPPED",
	12: "DEPENDENCY_DIED", 13: "OTHER", 14: "FREEZER", 15: "PACKAGE_STATE_CHANGE", 16: "PACKAGE_UPDATED"}
const SIGNALS := {4: "SIGILL", 6: "SIGABRT", 7: "SIGBUS", 8: "SIGFPE", 9: "SIGKILL", 11: "SIGSEGV", 13: "SIGPIPE", 15: "SIGTERM"}
const TRACE_KEYWORDS := ["sig", "abort", "fault", "fatal", "signal", "assert", "gles", "egl", "vulkan", "mali", "adreno", "powervr", "godot", "libc.so", "libart", "oom", "alloc", "memory"]
const MAX_TRACE_BYTES := 65536

static func reason_name(code: int) -> String:
	return str(REASONS.get(code, "reason %d" % code))

## The status number means a signal for the two signal reasons, an exit code for EXIT_SELF, and nothing useful otherwise.
static func status_text(reason: int, status: int) -> String:
	if reason == 2 or reason == 5: return "signal %d (%s)" % [status, str(SIGNALS.get(status, "?"))]
	if reason == 1: return "exit code %d" % status
	return "status %d" % status

## One short block of lines for the report. `d` is what newest() returned (keys reason, status, description, rss_kb, pss_kb, importance, age_s, note).
static func summary(d: Dictionary) -> String:
	if d.is_empty(): return ""
	if not bool(d.get("ok", false)): return "Android exit record: not available (%s)." % str(d.get("note", "unknown"))
	var reason := int(d.get("reason", 0))
	var lines: Array = ["Android's record of the last exit: %s, %s." % [reason_name(reason), status_text(reason, int(d.get("status", 0)))]]
	var more: Array = []
	var age := float(d.get("age_s", -1.0))
	if age >= 0.0: more.append("%s ago" % (("%d s" % int(age)) if age < 120.0 else ("%d min" % int(age / 60.0)) if age < 7200.0 else ("%d h" % int(age / 3600.0))))
	if int(d.get("rss_kb", 0)) > 0: more.append("memory in use %d MB (rss) / %d MB (pss)" % [int(d["rss_kb"]) / 1024, int(d.get("pss_kb", 0)) / 1024])
	if int(d.get("importance", 0)) > 0: more.append("importance %d" % int(d["importance"]))
	if not more.is_empty(): lines.append(", ".join(more) + ".")
	var desc := str(d.get("description", "")).strip_edges()
	if desc != "": lines.append("Description: " + desc.substr(0, 200))
	return "\n".join(lines)

## The readable strings of a native-crash trace (a protobuf tombstone): runs of printable text of at least 5 characters, the ones that mention a signal, a library or an abort first, then
## any other .so or function-looking lines; deduplicated, at most `max_lines` of at most 100 characters each. Plain text for the report; the bytes themselves are not shown.
static func trace_lines(bytes: PackedByteArray, max_lines: int = 24) -> PackedStringArray:
	var runs: Array = []
	var cur := ""
	for b in bytes:
		if b >= 32 and b <= 126: cur += char(b)
		else:
			if cur.length() >= 5: runs.append(cur)
			cur = ""
	if cur.length() >= 5: runs.append(cur)
	var first: Array = []; var second: Array = []; var seen := {}
	for r in runs:
		var s: String = (r as String).substr(0, 100)
		if seen.has(s): continue
		seen[s] = true
		var low := s.to_lower()
		var hit := false
		for k in TRACE_KEYWORDS: if low.contains(k): hit = true; break
		if hit: first.append(s)
		elif low.contains(".so") or s.contains("(") or s.contains("::"): second.append(s)
	var out := PackedStringArray()
	for s in first + second:
		if out.size() >= max_lines: break
		out.append(s)
	return out

# ------------------------------------------------------------------ the Java part (Android only, unverified on a phone)
static func available() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime")

## The newest earlier exit of this app as a Dictionary (see summary), plus "info": the Java ApplicationExitInfo object for trace_bytes(). {} when this is not Android.
static func newest() -> Dictionary:
	if OS.get_name() != "Android": return {}
	var out := {"ok": false, "note": ""}
	if not Engine.has_singleton("AndroidRuntime"): out["note"] = "no AndroidRuntime singleton in this Godot build"; return out
	var rt = Engine.get_singleton("AndroidRuntime")
	var activity = rt.getActivity() if rt != null else null
	if activity == null: out["note"] = "no activity object"; return out
	var pkg = activity.getPackageName()
	var am = activity.getSystemService("activity")
	if am == null: out["note"] = "no ActivityManager"; return out
	if not am.has_java_method("getHistoricalProcessExitReasons"): out["note"] = "this Android is older than 11 (no exit records)"; return out
	var list = am.getHistoricalProcessExitReasons(str(pkg), 0, 2)
	if list == null: out["note"] = "the exit-record call returned nothing: " + _java_error(); return out
	var it = list.iterator()
	if it == null or not bool(it.hasNext()): out["note"] = "Android has no record of an earlier exit of this app"; return out
	var info = it.next()
	if info == null: out["note"] = "the exit record was empty"; return out
	out["reason"] = int(info.getReason()); out["status"] = int(info.getStatus())
	var desc = info.getDescription()
	out["description"] = str(desc) if desc != null else ""
	out["rss_kb"] = int(info.getRss()); out["pss_kb"] = int(info.getPss()); out["importance"] = int(info.getImportance())
	var ts := int(info.getTimestamp())
	out["age_s"] = (Time.get_unix_time_from_system() * 1000.0 - float(ts)) / 1000.0 if ts > 0 else -1.0
	out["info"] = info
	out["ok"] = true
	return out

## The native-crash trace of that exit (the first MAX_TRACE_BYTES bytes), or an empty array when there is none. One call; takes a few tens of milliseconds at most.
static func trace_bytes(d: Dictionary) -> PackedByteArray:
	var empty := PackedByteArray()
	if not bool(d.get("ok", false)) or not d.has("info"): return empty
	var info = d["info"]
	if info == null or not info.has_java_method("getTraceInputStream"): return empty
	var stream = info.getTraceInputStream()
	if stream == null: return empty
	var all = null
	if stream.has_java_method("readAllBytes"): all = stream.readAllBytes()
	if all is PackedByteArray: return (all as PackedByteArray).slice(0, MAX_TRACE_BYTES)
	var buf := PackedByteArray()
	while buf.size() < 12288:              # older Android: one byte per call (about 12 KB at most)
		var v := int(stream.read())
		if v < 0: break
		buf.append(v)
	return buf

static func _java_error() -> String:
	var e = JavaClassWrapper.get_exception()
	return str(e.toString()) if e != null and e.has_java_method("toString") else "no Java exception recorded"
