class_name JsonUtil
extends RefCounted
## Quiet JSON parsing: returns null on failure instead of logging engine errors.

static func parse(text: String) -> Variant:
	var j := JSON.new()
	if j.parse(text) != OK:
		return null
	return j.data


## JSON has one number type; restore ints in a flat dictionary after parsing.
static func restore_ints(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in d:
		var v: Variant = d[k]
		if typeof(v) == TYPE_FLOAT and is_equal_approx(float(v), roundf(float(v))):
			out[k] = int(v)
		else:
			out[k] = v
	return out
