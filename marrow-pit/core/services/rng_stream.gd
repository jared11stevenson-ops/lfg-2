class_name RngStream
extends RefCounted
## Deterministic PCG32 stream. Independent of the engine RNG so replays and saves are stable.

const _MULT: int = 6364136223846793005
const _MASK32: int = 0xFFFFFFFF

var _state: int = 0
var _inc: int = 1


func _init(seed_value: int = 0, sequence: int = 54) -> void:
	reseed(seed_value, sequence)


func reseed(seed_value: int, sequence: int = 54) -> void:
	_state = 0
	_inc = (sequence << 1) | 1
	next_u32()
	_state += seed_value
	next_u32()


static func _lsr(value: int, bits: int) -> int:
	return (value >> bits) & ((1 << (64 - bits)) - 1)


func next_u32() -> int:
	var old: int = _state
	_state = old * _MULT + _inc
	var xorshifted: int = _lsr((_lsr(old, 18) ^ old), 27) & _MASK32
	var rot: int = _lsr(old, 59)
	return ((xorshifted >> rot) | (xorshifted << ((-rot) & 31))) & _MASK32


## Uniform float in [0, 1).
func next_float() -> float:
	return float(next_u32()) / 4294967296.0


## Uniform int in [low, high] inclusive.
func range_int(low: int, high: int) -> int:
	assert(high >= low, "range_int: high < low")
	var span: int = high - low + 1
	return low + int(next_u32() % span)


func chance(probability: float) -> bool:
	return next_float() < probability


## Picks an index by non-negative weights; returns -1 if all weights are zero.
func weighted_index(weights: Array[float]) -> int:
	var total: float = 0.0
	for w: float in weights:
		total += maxf(w, 0.0)
	if total <= 0.0:
		return -1
	var roll: float = next_float() * total
	for i: int in weights.size():
		roll -= maxf(weights[i], 0.0)
		if roll < 0.0:
			return i
	return weights.size() - 1


func to_dict() -> Dictionary:
	# 64-bit values are stored as strings so JSON round trips never lose precision.
	return {"s": str(_state), "i": str(_inc)}


func from_dict(data: Dictionary) -> void:
	_state = int(str(data.get("s", "0")))
	_inc = int(str(data.get("i", "1")))
