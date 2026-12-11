class_name TestCase
extends RefCounted
## Base class for tests. Methods named test_* are discovered by tools/run_tests.gd.

var failures: Array[String] = []
var assertions: int = 0


func assert_true(cond: bool, msg: String = "expected true") -> void:
	assertions += 1
	if not cond:
		failures.append(msg)


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	assertions += 1
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s expected <%s> got <%s>" % [msg, str(expected), str(actual)])


func assert_ne(actual: Variant, other: Variant, msg: String = "") -> void:
	assertions += 1
	if actual == other:
		failures.append("%s expected values to differ, both <%s>" % [msg, str(actual)])
