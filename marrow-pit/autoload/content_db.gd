extends Node
## Autoload wrapper around ContentRegistry. Code asks by ID, never by path.

const CONTENT_ROOT: String = "res://data"

var registry: ContentRegistry = ContentRegistry.new()
var assets: AssetManifest = AssetManifest.new()
var load_ok: bool = false


func _ready() -> void:
	var l10n_errors: Array[String] = L10n.install()
	for e: String in l10n_errors:
		push_error("L10n: %s" % e)
	reload()


func reload() -> void:
	registry.clear()
	var n: int = registry.load_dir(CONTENT_ROOT)
	registry.check_references()
	assets = AssetManifest.new()
	assets.load_files(["res://data/asset_manifest_art.json", "res://data/asset_manifest_audio.json"])
	for e: String in assets.errors:
		registry.errors.append(e)
	load_ok = registry.errors.is_empty()
	if not load_ok:
		for e: String in registry.errors:
			push_error("ContentDB: %s" % e)
	print("ContentDB: %d entries loaded" % n)
