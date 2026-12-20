extends Node
## Adaptive-layer check (run with --write-movie + mixcheck.py): the pines bed with its dread layer
## off for 4 s, then the layer at +8 dB for 4 s while the same player keeps playing.
var main

func _ready() -> void:
	Sfx.set_process(false)
	var s = Sfx._music_stream("mus_pines")
	print("[layer_test] stream class ", s.get_class())
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Music"
	add_child(p)
	s.set_sync_stream_volume(1, -60.0)
	p.play(20.0)
	await get_tree().create_timer(4.0).timeout
	s.set_sync_stream_volume(1, 8.0)
	print("[layer_test] layer up, pos ", p.get_playback_position())
	await get_tree().create_timer(4.0).timeout
	print("[layer_test] done, pos ", p.get_playback_position())
	get_tree().quit()
