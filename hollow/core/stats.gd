class_name Stats
extends RefCounted
## Modifier aggregation: value = (base + sum(add)) * (1 + sum(inc)/100) * prod(1 + more/100)
## Flags are stored as "flag.<name>" with kind "flag".

var add = {}
var inc := {}
var more := {}
var flags := {}

func clear() -> void:
	add.clear(); inc.clear(); more.clear(); flags.clear()

func push(m: Array) -> void:
	var s: String = m[0]
	var k: String = m[1]
	var v: float = float(m[2])
	match k:
		"add": add[s] = add.get(s, 0.0) + v
		"inc": inc[s] = inc.get(s, 0.0) + v
		"more": more[s] = more.get(s, 1.0) * (1.0 + v / 100.0)
		"flag":
			flags[s.trim_prefix("flag.")] = flags.get(s.trim_prefix("flag."), 0) + 1

func push_all(arr: Array) -> void:
	for m in arr:
		push(m)

func a(s: String) -> float:
	return add.get(s, 0.0)

func i(s: String) -> float:
	return inc.get(s, 0.0)

func m(s: String) -> float:
	return more.get(s, 1.0)

func val(s: String, base: float = 0.0) -> float:
	return (base + a(s)) * (1.0 + i(s) / 100.0) * m(s)

func flag(s: String) -> bool:
	return flags.get(s, 0) > 0

## Sum of inc and product of more for a set of tag keys under a prefix, e.g. dmg + dmg.fire + dmg.melee
func tagged_inc(prefix: String, tags: Array) -> float:
	var t: float = i(prefix)
	for tg in tags:
		t += i(prefix + "." + tg)
	return t

func tagged_more(prefix: String, tags: Array) -> float:
	var t: float = m(prefix)
	for tg in tags:
		t *= m(prefix + "." + tg)
	return t

func tagged_add(prefix: String, tags: Array) -> float:
	var t: float = a(prefix)
	for tg in tags:
		t += a(prefix + "." + tg)
	return t
