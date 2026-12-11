class_name SaveCodec
extends RefCounted
## Pure save envelope: versioning, checksum, migrations. No file I/O here.

const CURRENT_VERSION: int = 8
const MAGIC: String = "marrowpit"

## Migration chain: key N is a Callable(Dictionary) -> Dictionary taking v N to v N+1.
## Add one entry per schema bump, never edit old ones.
static var _migrations: Dictionary[int, Callable] = {}


## Built-in migrations (never edit old ones; add one per version bump).
static func _builtin(from_version: int) -> Callable:
	match from_version:
		1:
			return _migrate_1_to_2
		2:
			return _migrate_2_to_3
		3:
			return _migrate_3_to_4
		4:
			return _migrate_4_to_5
		5:
			return _migrate_5_to_6
		6:
			return _migrate_6_to_7
		7:
			return _migrate_7_to_8
	return Callable()


## v1 -> v2 (M2): kennel pens, vein pressure, keeper actions, creature meters.
static func _migrate_1_to_2(p: Dictionary) -> Dictionary:
	if not p.has("pens"):
		var pens: Array[Dictionary] = []
		var defs: Array[Array] = [["pen_a", 4, false], ["pen_b", 4, false], ["pen_c", 2, true]]
		for i: int in defs.size():
			var pen := PenData.new()
			pen.id = str(defs[i][0])
			pen.index = i
			pen.size_su = int(defs[i][1])
			pen.wet = bool(defs[i][2])
			pen.habitat_id = "habitat.pen_wet_2" if pen.wet else "habitat.pen_dry_4"
			pens.append(pen.to_dict())
		p["pens"] = pens
	p["vein_pressure"] = float(p.get("vein_pressure", 30.0))
	p["actions_left"] = int(p.get("actions_left", 5))
	p["pending_breaches"] = p.get("pending_breaches", [])
	return p


## v2 -> v3 (M3): Hands crew, bones, marrow vials.
static func _migrate_2_to_3(p: Dictionary) -> Dictionary:
	p["bones"] = int(p.get("bones", 0))
	p["marrow_vials"] = int(p.get("marrow_vials", 0))
	if not p.has("hands"):
		p["hands"] = default_hands()
	return p


## v3 -> v4 (M5): trophies, Hall of Bones, debt notices, creature wins/renown.
static func _migrate_3_to_4(p: Dictionary) -> Dictionary:
	p["trophies"] = p.get("trophies", [])
	p["hall_of_bones"] = p.get("hall_of_bones", [])
	p["shortfall"] = int(p.get("shortfall", 0))
	p["missed_tallies"] = int(p.get("missed_tallies", 0))
	p["claim_armed"] = bool(p.get("claim_armed", false))
	p["paid_this_tally"] = int(p.get("paid_this_tally", 0))
	return p


## v4 -> v5 (M5/M6): season end state and bout counter.
static func _migrate_4_to_5(p: Dictionary) -> Dictionary:
	p["season_over"] = bool(p.get("season_over", false))
	p["ending"] = str(p.get("ending", ""))
	p["bouts_fought"] = int(p.get("bouts_fought", 0))
	return p


## v5 -> v6: queued Bone Ceremonies for creatures that died.
static func _migrate_5_to_6(p: Dictionary) -> Dictionary:
	p["pending_ceremonies"] = p.get("pending_ceremonies", [])
	return p


## v6 -> v7 (M6): final tournament progress.
static func _migrate_6_to_7(p: Dictionary) -> Dictionary:
	p["tournament_round"] = int(p.get("tournament_round", 0))
	p["tournament_wins"] = int(p.get("tournament_wins", 0))
	return p


## v7 -> v8: Gentle mode flag (chosen at campaign start).
static func _migrate_7_to_8(p: Dictionary) -> Dictionary:
	p["gentle"] = bool(p.get("gentle", false))
	return p


static func default_hands() -> Array[Dictionary]:
	return [
		{"id": "hand_1", "name": "Orrin", "nerve": 12, "status": "ready", "hurt_until_week": 0},
		{"id": "hand_2", "name": "Sabe", "nerve": 10, "status": "ready", "hurt_until_week": 0},
		{"id": "hand_3", "name": "Teague", "nerve": 8, "status": "ready", "hurt_until_week": 0},
	]


static func register_migration(from_version: int, fn: Callable) -> void:
	_migrations[from_version] = fn


static func clear_migrations() -> void:
	_migrations.clear()


static func checksum(payload_json: String) -> String:
	return payload_json.sha256_text()


## Encodes a payload Dictionary to envelope JSON text.
static func encode(payload: Dictionary, version: int = CURRENT_VERSION) -> String:
	var payload_json: String = JSON.stringify(payload, "", true)
	var envelope: Dictionary = {
		"magic": MAGIC, "version": version,
		"checksum": checksum(payload_json), "payload": payload_json,
	}
	return JSON.stringify(envelope)


## Result: {ok: bool, error: String, payload: Dictionary, version: int, migrated: bool}
static func decode(text: String) -> Dictionary:
	var parsed: Variant = JsonUtil.parse(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _fail("not_json")
	var env: Dictionary = parsed
	if str(env.get("magic", "")) != MAGIC:
		return _fail("bad_magic")
	if not env.has("version") or not env.has("payload") or not env.has("checksum"):
		return _fail("missing_fields")
	var payload_json: String = str(env["payload"])
	if checksum(payload_json) != str(env["checksum"]):
		return _fail("checksum_mismatch")
	var inner: Variant = JsonUtil.parse(payload_json)
	if typeof(inner) != TYPE_DICTIONARY:
		return _fail("bad_payload")
	var payload: Dictionary = inner
	var version: int = int(env["version"])
	if version > CURRENT_VERSION:
		return _fail("from_future_version")
	var migrated: bool = false
	while version < CURRENT_VERSION:
		var fn: Callable = _migrations.get(version, _builtin(version))
		if not fn.is_valid():
			return _fail("no_migration_from_%d" % version)
		var step: Variant = fn.call(payload)
		if typeof(step) != TYPE_DICTIONARY:
			return _fail("migration_failed_%d" % version)
		payload = step
		version += 1
		migrated = true
	return {"ok": true, "error": "", "payload": payload, "version": version, "migrated": migrated}


static func _fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason, "payload": {}, "version": 0, "migrated": false}
