extends Node
# Save data and the care simulation: needs, illness, time, death, experience. No visuals in here.
signal toast(msg: String, kind: String)
const DAY := 210.0 # seconds of real time per sanctuary day
const NEEDS := [["food", "Food", 60.0], ["water", "Water", 78.0], ["rest", "Rest", 42.0], ["clean", "Coat", 36.0], ["joy", "Spirits", 46.0]]
const FOODS := {"meat": ["Meat", 14], "fish": ["Fish", 12], "fruit": ["Fruit", 10], "greens": ["Greens", 8]}
const MED_COST := 35
const TRAIN := {"pow": ["Power", "Hits harder"], "grd": ["Hide", "Takes less damage"], "spd": ["Speed", "Moves and lunges faster"], "hrt": ["Heart", "Builds fury faster"]}
const NAMES := ["Ash", "Bramble", "Juno", "Koda", "Marrow", "Nettle", "Onyx", "Pike", "Rook", "Sable", "Thistle", "Umber", "Vesper", "Wren", "Zephyr", "Clover", "Flint", "Hazel", "Moss", "Tallow"]
const PATH := "user://save.json"
const PREFS := "user://prefs.json"
var path := PATH
var s := {}
var prefs := {"sfx": true, "music": true, "vib": true, "quality": 0}

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var p = _read(PREFS)
	if p is Dictionary: for k in prefs: if p.has(k) and p[k] != null: prefs[k] = int(p[k]) if k == "quality" else bool(p[k])
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST]: save()

func save_prefs() -> void: _write(PREFS, prefs)
func buzz(ms: int) -> void: if prefs.vib: Input.vibrate_handheld(ms)
func _read(f: String): return JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
# Write to a second file and swap, so being killed mid-save cannot corrupt the sanctuary.
func _write(f: String, d: Dictionary) -> void:
	var h := FileAccess.open(f + ".tmp", FileAccess.WRITE)
	if h == null: return
	h.store_string(JSON.stringify(d)); h.close(); DirAccess.rename_absolute(f + ".tmp", f)

func fresh() -> Dictionary: return {"v": 1, "coins": 60, "day": 1, "tod": .32, "beasts": [], "active": 0, "fallen": [], "circuit": 0, "items": {"meat": 2, "fish": 2, "fruit": 2, "greens": 2, "med": 1}, "unlocked": ["wolf", "tiger", "bear"], "seen": {}, "t": Time.get_unix_time_from_system()}
func make(key: String, nm: String, coat := 0) -> Dictionary: return {"id": "%08x" % randi(), "key": key, "name": nm, "coat": coat, "lv": 1, "xp": 0, "st": {"pow": 0, "grd": 0, "spd": 0, "hrt": 0}, "need": {"food": 62.0, "water": 58.0, "rest": 85.0, "clean": 66.0, "joy": 60.0}, "hp": 90.0, "bond": 20.0, "sick": false, "wins": 0, "losses": 0, "born": s.day}
func cur() -> Dictionary: return s.beasts[s.active] if s.get("beasts", []).size() else {}
func save() -> void:
	if s.is_empty(): return
	s.t = Time.get_unix_time_from_system(); _write(path, s)

# JSON turns every number into a float and a save may be damaged, so rebuild it field by field.
func load_save() -> Dictionary:
	var d = _read(path)
	if not (d is Dictionary) or not (d.get("beasts") is Array): return {}
	var o := fresh()
	for k in ["coins", "day", "circuit", "active"]: o[k] = maxi(0, int(_num(d.get(k), o[k])))
	o.circuit = mini(o.circuit, 12); o.tod = fposmod(_num(d.get("tod"), .32), 1.0); o.t = _num(d.get("t"), o.t)
	if d.get("items") is Dictionary: for k in o["items"]: o["items"][k] = maxi(0, int(_num(d["items"].get(k), 0)))
	if d.get("seen") is Dictionary: o.seen = d.seen
	if d.get("unlocked") is Array: for k in d.unlocked: if Data.SPECIES.has(k) and not k in o.unlocked: o.unlocked.append(k)
	for b in d.beasts:
		if not (b is Dictionary) or not Data.SPECIES.has(b.get("key", "")) or o.beasts.size() >= 3: continue
		s = o; var n := make(b.key, str(b.get("name", "Ash")).left(14), clampi(int(_num(b.get("coat"), 0)), 0, Data.COATS[b.key].size() - 1))
		for k in ["lv", "xp", "wins", "losses", "born"]: n[k] = maxi(0, int(_num(b.get(k), n[k])))
		for k in ["hp", "bond"]: n[k] = clampf(_num(b.get(k), n[k]), 0, 100)
		n.lv = maxi(1, n.lv); n.hp = maxf(1, n.hp); n.sick = bool(b.get("sick", false)); n.id = str(b.get("id", n.id))
		if b.get("need") is Dictionary: for k in n.need: n.need[k] = clampf(_num(b.need.get(k), 50), 0, 100)
		if b.get("st") is Dictionary: for k in n.st: n.st[k] = maxi(0, int(_num(b.st.get(k), 0)))
		o.beasts.append(n)
	if d.get("fallen") is Array:
		for f in d.fallen: if f is Dictionary and Data.SPECIES.has(f.get("key", "")): o.fallen.append({"name": str(f.get("name", "")), "key": f.key, "lv": int(_num(f.get("lv"), 1)), "wins": int(_num(f.get("wins"), 0)), "days": int(_num(f.get("days"), 1)), "cause": str(f.get("cause", "")), "day": int(_num(f.get("day"), 1))})
	o.active = clampi(o.active, 0, maxi(0, o.beasts.size() - 1)); return o
func _num(v, d) -> float: return float(v) if (v is float or v is int) and is_finite(v) else float(d)

# Time away. Animals get hungry and may lose health, but never die while the game is closed.
func resume() -> bool:
	s = load_save(); if s.is_empty(): s = fresh()
	var away := clampf(Time.get_unix_time_from_system() - s.t, 0, 8 * 3600); return absent(away)
func absent(away: float) -> bool:
	if away <= 60: return false
	var d := away / DAY / 24
	for b in s.beasts:
		for n in NEEDS: b.need[n[0]] = maxf(minf(b.need[n[0]], 8), b.need[n[0]] - n[2] * d)
		if d > 1: b.hp = maxf(minf(b.hp, 30), b.hp - 14 * d)
	return d > .4

# Pass time in days. Returns the animals that died, each with the cause.
func advance(d: float, asleep = null) -> Array:
	s.tod += d; var dead := []
	while s.tod >= 1: s.tod -= 1; s.day += 1
	for b in s.beasts:
		var n: Dictionary = b.need; var sl: bool = asleep != null and b.id == asleep.id
		for q in NEEDS:
			var k: String = q[0]; n[k] = clampf(n[k] - q[2] * d * ((-5.2 if k == "rest" else .55) if sl else 1.0) * (1.6 if k == "joy" and b.sick else 1.0), 0, 100)
		if not b.sick and n.clean < 22 and randf() < d * 1.5: b.sick = true; toast.emit("%s has caught an infection. Clean coats prevent this." % b.name, "bad")
		var r := 0.0
		if n.food <= 0: r -= 60
		if n.water <= 0: r -= 80
		if n.rest <= 0: r -= 18
		if b.sick: r -= 38
		if r == 0 and n.food > 35 and n.water > 35: r = 66.0 if sl else 26.0
		b.hp = clampf(b.hp + r * d, 0, 100); b.bond = clampf(b.bond + (4.0 if n.joy > 60 else -14.0 if n.joy < 15 else 0.0) * d, 0, 100)
		if b.hp <= 0: dead.append([b, "thirst" if n.water <= 0 else "hunger" if n.food <= 0 else "an untreated infection" if b.sick else "exhaustion"])
	return dead

func bury(b: Dictionary, cause: String) -> Dictionary:
	var i := -1
	for k in s.beasts.size(): if s.beasts[k].id == b.id: i = k
	if i < 0: return {}
	s.beasts.remove_at(i); s.active = clampi(s.active - 1 if s.active > i else s.active, 0, maxi(0, s.beasts.size() - 1))
	var f := {"name": b.name, "key": b.key, "lv": b.lv, "wins": b.wins, "days": s.day - b.born + 1, "cause": cause, "day": s.day}
	s.fallen.append(f); save(); return f

# How an animal's state carries into the ring.
func cond(b: Dictionary) -> Dictionary:
	var n: Dictionary = b.need; var q := func(v: float, lo: float) -> float: return lerpf(lo, 1, clampf(v / 55, 0, 1))
	return {"atk": q.call(n.food, .68), "spd": q.call(n.rest, .78), "def": q.call(n.water, .74) * (.85 if b.sick else 1.0), "fury": q.call(n.joy, .5) * (1 + b.bond * .003), "start": clampf(.45 + b.hp / 90 * .55, .3, 1)}
func add_xp(b: Dictionary, x: int) -> int:
	b.xp += x; var up := 0
	while b.xp >= b.lv * 55: b.xp -= b.lv * 55; b.lv += 1; up += 1
	return up
func bump(d: Dictionary, k: String, v: float) -> void: d[k] = clampf(d[k] + v, 0, 100)
func pay(i: int) -> int: return roundi((34 + i * 13 + (45 if Data.CIRCUIT[i].get("boss") else 0)) * (.45 if i < s.circuit else 1.0))
# [text, severity 0..3]
func mood(b: Dictionary) -> Array:
	var n: Dictionary = b.need
	if b.hp < 25: return ["Dying", 3]
	if b.sick: return ["Sick, needs medicine", 3]
	var low := ""; for q in NEEDS: if n[q[0]] < 22 and (low == "" or n[q[0]] < n[low]): low = q[0]
	if low: return [{"food": "Starving" if n.food <= 0 else "Very hungry", "water": "Dangerously dry" if n.water <= 0 else "Very thirsty", "rest": "Exhausted", "clean": "Filthy", "joy": "Miserable"}[low], 3 if n[low] <= 0 else 2]
	for q in NEEDS: if n[q[0]] < 45: return [{"food": "Peckish", "water": "Thirsty", "rest": "Tired", "clean": "Scruffy", "joy": "Restless"}[q[0]], 1]
	return ["Devoted to you" if b.bond > 70 else "Content", 0]
