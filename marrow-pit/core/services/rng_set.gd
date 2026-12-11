class_name RngSet
extends RefCounted
## Named, independent RNG streams derived from one master seed.

const STREAM_NAMES: PackedStringArray = [
	"expedition", "combat", "mutation", "crowd", "economy", "events", "ids", "cosmetic",
]

var master_seed: int = 0
var _streams: Dictionary[String, RngStream] = {}


func _init(seed_value: int = 1) -> void:
	reseed(seed_value)


func reseed(seed_value: int) -> void:
	master_seed = seed_value
	_streams.clear()
	for i: int in STREAM_NAMES.size():
		_streams[STREAM_NAMES[i]] = RngStream.new(seed_value, i * 2 + 1)


func stream(stream_name: String) -> RngStream:
	assert(_streams.has(stream_name), "Unknown RNG stream: %s" % stream_name)
	return _streams[stream_name]


func to_dict() -> Dictionary:
	var out: Dictionary = {"master": str(master_seed), "streams": {}}
	var streams_out: Dictionary = out["streams"]
	for key: String in _streams:
		streams_out[key] = _streams[key].to_dict()
	return out


func from_dict(data: Dictionary) -> void:
	reseed(int(str(data.get("master", "1"))))
	var saved: Dictionary = data.get("streams", {})
	for key: String in saved:
		if _streams.has(key):
			var entry: Dictionary = saved[key]
			_streams[key].from_dict(entry)
