extends Node
## Plays sfx/music by manifest ID. Pooled one-shot players (no per-play allocation after warmup).

const POOL_SIZE: int = 8

var _pool: Array[AudioStreamPlayer] = []
var _next: int = 0
var _music: AudioStreamPlayer
var _cache: Dictionary[String, AudioStream] = {}
var last_played: String = ""   # for tests/diagnostics


func _ready() -> void:
	for i: int in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)


func _stream_for(asset_id: String) -> AudioStream:
	if _cache.has(asset_id):
		return _cache[asset_id]
	var path: String = ContentDB.assets.path_of(asset_id)
	if path == "" or not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path) as AudioStream
	_cache[asset_id] = stream
	return stream


## Short vibration if the player has haptics on (mobile only; a no-op elsewhere).
func buzz(duration_ms: int = 30) -> void:
	if Settings.model.haptics:
		Input.vibrate_handheld(duration_ms)


func play_sfx(sfx_id: String) -> void:
	var stream: AudioStream = _stream_for(sfx_id)
	if stream == null or _pool.is_empty():
		return
	var p: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.play()
	last_played = sfx_id


func play_music(music_id: String) -> void:
	var stream: AudioStream = _stream_for(music_id)
	if stream == null or _music.stream == stream:
		return
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / 2   # 16-bit mono frames
	_music.stream = stream
	_music.volume_db = -8.0
	_music.play()
	last_played = music_id


func _exit_tree() -> void:
	for p: AudioStreamPlayer in _pool:
		p.stop()
		p.stream = null
	if _music != null:
		_music.stop()
		_music.stream = null
	_cache.clear()
