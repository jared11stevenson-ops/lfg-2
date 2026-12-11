class_name SaveCodec
extends RefCounted
## Pure save envelope: versioning, checksum, migrations. No file I/O here.

const CURRENT_VERSION: int = 1
const MAGIC: String = "marrowpit"

## Migration chain: key N is a Callable(Dictionary) -> Dictionary taking v N to v N+1.
## Add one entry per schema bump, never edit old ones.
static var _migrations: Dictionary[int, Callable] = {}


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
		if not _migrations.has(version):
			return _fail("no_migration_from_%d" % version)
		var fn: Callable = _migrations[version]
		var step: Variant = fn.call(payload)
		if typeof(step) != TYPE_DICTIONARY:
			return _fail("migration_failed_%d" % version)
		payload = step
		version += 1
		migrated = true
	return {"ok": true, "error": "", "payload": payload, "version": version, "migrated": migrated}


static func _fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason, "payload": {}, "version": 0, "migrated": false}
