extends Node
## Named deterministic streams, persisted inside GameState.

func stream(stream_name: String) -> RngStream:
	return GameState.state.rng.stream(stream_name)
