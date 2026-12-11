extends TestCase

func test_rng_same_seed_same_sequence() -> void:
	var a := RngStream.new(42)
	var b := RngStream.new(42)
	for i: int in 200:
		assert_eq(a.next_u32(), b.next_u32(), "draw %d" % i)

func test_rng_different_seed_differs() -> void:
	var a := RngStream.new(1)
	var b := RngStream.new(2)
	assert_ne(a.next_u32(), b.next_u32())

func test_rng_known_vector() -> void:
	# PCG32 reference: seed 42, seq 54 -> 0xa15c02b7 (pcg32-demo).
	var r := RngStream.new(42, 54)
	assert_eq(r.next_u32(), 0xa15c02b7, "first output")

func test_rng_range_bounds() -> void:
	var r := RngStream.new(7)
	for i: int in 1000:
		var v: int = r.range_int(3, 9)
		assert_true(v >= 3 and v <= 9, "range %d" % v)
		var f: float = r.next_float()
		assert_true(f >= 0.0 and f < 1.0)

func test_rng_streams_independent() -> void:
	var s1 := RngSet.new(99)
	var s2 := RngSet.new(99)
	for i: int in 50:
		s1.stream("combat").next_u32()
	assert_eq(s1.stream("mutation").next_u32(), s2.stream("mutation").next_u32(), "mutation unaffected by combat")

func test_rng_state_roundtrip() -> void:
	var s1 := RngSet.new(5)
	for i: int in 17:
		s1.stream("crowd").next_u32()
	var json_text: String = JSON.stringify(s1.to_dict())
	var s2 := RngSet.new(1)
	var d: Dictionary = JSON.parse_string(json_text)
	s2.from_dict(d)
	for i: int in 20:
		assert_eq(s1.stream("crowd").next_u32(), s2.stream("crowd").next_u32(), "after restore %d" % i)

func test_rng_weighted_index() -> void:
	var r := RngStream.new(3)
	var w: Array[float] = [0.0, 1.0, 0.0]
	for i: int in 50:
		assert_eq(r.weighted_index(w), 1)
	var zero: Array[float] = [0.0, 0.0]
	assert_eq(r.weighted_index(zero), -1)

func test_rng_distribution_roughly_uniform() -> void:
	var r := RngStream.new(11)
	var buckets: Array[int] = [0, 0, 0, 0]
	for i: int in 4000:
		buckets[r.range_int(0, 3)] += 1
	for b: int in buckets:
		assert_true(b > 800 and b < 1200, "bucket %d" % b)
