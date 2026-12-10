class_name SaveGame
extends RefCounted
## Whole-world save: simulation + the player's bloodline (living kin) + carried items.
const DIR := "user://saves"
static func path(slot: String) -> String: return "%s/%s.ascend" % [DIR, slot]
static func exists(slot: String) -> bool: return FileAccess.file_exists(path(slot))

static func write(slot: String, play: PlayScene) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var kin := []
	for c in play.critters:
		if is_instance_valid(c) and (c.bloodline >= 0 or c == play.player):
			kin.append(_critter_dict(c))
	var d := {"v": 1, "sim": play.sim.save_dict(), "kin": kin, "player_id": play.player.id if is_instance_valid(play.player) else -1,
		"generation": play.generation, "bloodline": play.bloodline_id, "chronicle": play.chronicle, "season_t": play.season_t, "deaths": play.deaths, "ev_seen": play._ev_seen,
		"rep": play.rep, "journal": play.journal, "nemesis": play.nemesis.reg.to_dict() if play.nemesis else {}, "lineage_base": play.lineage_base, "breed_focus": play.breed_focus, "speed_idx": play.speed_idx, "acted": play.acted, "hints_done": play.hints_done, "run_seen": play.run_seen, "oracle_log": play.oracle_log, "play_seconds": play.play_seconds, "searched": play.searched, "known": play.known, "items": play.items.map(func(i): return i.to_dict()), "stamp": Time.get_datetime_string_from_system(), "year": play.year()}
	var f := FileAccess.open(path(slot) + ".tmp", FileAccess.WRITE)
	if f == null: return false
	f.store_var(d, false)
	f.close()
	DirAccess.rename_absolute(path(slot) + ".tmp", path(slot))
	return true

static func _critter_dict(c: Critter) -> Dictionary:
	return {"id": c.id, "g": c.genome, "bp": c.bp, "sp": c.sp, "pos": c.position, "age": c.age_s, "hp": c.hp, "energy": c.energy, "bloodline": c.bloodline, "gen": c.gen,
		"parents": c.parents, "kills": c.kills, "weapon": c.weapon.get("id", -1)}

static func read(slot: String) -> Dictionary:
	if not exists(slot): return {}
	var f := FileAccess.open(path(slot), FileAccess.READ)
	var d = f.get_var(false)
	return d if d is Dictionary else {}

static func summary(slot: String) -> String:
	var d := read(slot)
	if d.is_empty(): return ""
	return "Year %d · seed %d · generation %d · %s" % [d.get("year", 0), d["sim"]["seed"], d["generation"], stamp_text(str(d["stamp"]))]

const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
## "2026-12-08T07:50:05" -> "8 Dec 07:50" (a save slot is a line a player reads, not a log). Anything that does not look like a stamp is returned as it came.
static func stamp_text(stamp: String) -> String:
	var parts := stamp.split("T")
	if parts.size() != 2: return stamp
	var ymd := parts[0].split("-")
	var hms := parts[1].split(":")
	if ymd.size() != 3 or hms.size() < 2: return stamp
	for q in [ymd[0], ymd[1], ymd[2], hms[0], hms[1]]:
		var qs: String = q
		if not qs.is_valid_int(): return stamp
	var mo := int(ymd[1])
	if mo < 1 or mo > 12: return stamp
	return "%d %s %02d:%02d" % [int(ymd[2]), MONTHS[mo - 1], int(hms[0]), int(hms[1])]


## The save slots shown to the player: the autosave plus three manual slots.
const SLOTS := [["autosave", "Autosave"], ["slot1", "Slot 1"], ["slot2", "Slot 2"], ["slot3", "Slot 3"]]

static func slots() -> Array:
	var out: Array = []
	for sl in SLOTS:
		var ex := exists(sl[0])
		out.append({"id": sl[0], "label": sl[1], "exists": ex, "summary": summary(sl[0]) if ex else "empty"})
	return out

static func delete(slot: String) -> bool:
	if not exists(slot): return false
	return DirAccess.remove_absolute(path(slot)) == OK

static func label_of(slot: String) -> String:
	for sl in SLOTS: if sl[0] == slot: return sl[1]
	return slot

## A short description for narrow menus: "Year 10 · gen 3", or "empty".
static func short(slot: String) -> String:
	var d := read(slot)
	if d.is_empty(): return "empty"
	return "Year %d · gen %d" % [int(d.get("year", 0)), int(d.get("generation", 1))]
