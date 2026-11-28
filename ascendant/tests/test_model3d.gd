extends "res://tests/test_case.gd"
## 3D animal generator: deterministic, structurally valid, bounded, symmetric, within budget - across many genomes.
func _hash(mesh: ArrayMesh) -> int:
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var h := 1469598103934665603
	for p in v:
		h = (h ^ int(p.x * 100000.0)) * 1099511628211
		h = (h ^ int(p.y * 100000.0)) * 1099511628211
		h = (h ^ int(p.z * 100000.0)) * 1099511628211
	return h

func test_deterministic_and_valid_across_genomes() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 99
	var checked := 0
	for bp in [Genome.BP.QUAD, Genome.BP.REPTILE]:
		for i in 60:
			var g := Genome.random_for(bp, rng)
			var ph := Phenotype.build(g, bp); ph["seed"] = 100 + i
			var a := Quad3D.build(ph); var b := Quad3D.build(ph)
			assert_eq(_hash(a["mesh"]), _hash(b["mesh"]), "same genome -> identical mesh")
			check(a["errors"].is_empty(), "structurally valid: %s" % str(a["errors"]))
			check(a["tris"] < 12000 and a["tris"] > 500, "triangle budget %d" % a["tris"])
			# bounds: model fits a sane box relative to body length 1.0 (+ tail/ears)
			var aabb: AABB = (a["mesh"] as ArrayMesh).get_aabb()
			check(aabb.size.x < 2.4 and aabb.size.y < 1.6 and aabb.size.z < 1.6, "bounds %s" % str(aabb.size))
			check(aabb.position.y > -0.05 and aabb.position.y < 0.08, "stands on the ground (min y %.3f)" % aabb.position.y)
			checked += 1
	assert_eq(checked, 120, "all genomes checked")

func test_left_right_symmetry() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var g := Archetypes.make_genome(Archetypes.by_id("hare"), rng, 0.0)
	var ph := Phenotype.build(g, Genome.BP.QUAD); ph["seed"] = 3
	var r := Quad3D.build(ph)
	var arr := (r["mesh"] as ArrayMesh).surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var sum_z := 0.0; var n := 0
	for p in v:
		sum_z += p.z; n += 1
	check(absf(sum_z / n) < 0.01, "mesh is mirrored about the sagittal plane (mean z %.4f)" % (sum_z / n))

func test_phenotype_changes_the_model() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 8
	var hare := Quad3D.build(_ph("hare", rng)); var mole := Quad3D.build(_ph("mole", rng)); var stoat := Quad3D.build(_ph("stoat", rng))
	var ah: AABB = (hare["mesh"] as ArrayMesh).get_aabb(); var am: AABB = (mole["mesh"] as ArrayMesh).get_aabb(); var ast: AABB = (stoat["mesh"] as ArrayMesh).get_aabb()
	check(ah.size.y > am.size.y, "hare (tall ears, long legs) taller than mole")
	check(ast.size.x / ast.size.y > am.size.x / am.size.y, "stoat is more elongated than mole")

func _ph(id: String, rng: RandomNumberGenerator) -> Dictionary:
	var a := Archetypes.by_id(id)
	var ph := Phenotype.build(Archetypes.make_genome(a, rng, 0.0), a["bp"]); ph["seed"] = 1
	return ph
