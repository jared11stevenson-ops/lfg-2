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

func test_avian_and_fish_valid_deterministic() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 321
	for bp in [Genome.BP.AVIAN, Genome.BP.FISH]:
		for i in 40:
			var g := Genome.random_for(bp, rng)
			var ph := Phenotype.build(g, bp); ph["seed"] = 200 + i
			var a: Dictionary = Avian3D.build(ph) if bp == Genome.BP.AVIAN else Fish3D.build(ph)
			var b: Dictionary = Avian3D.build(ph) if bp == Genome.BP.AVIAN else Fish3D.build(ph)
			assert_eq(_hash(a["mesh"]), _hash(b["mesh"]), "deterministic (bp %d)" % bp)
			check(a["errors"].is_empty(), "valid %s: %s" % [Genome.BP_NAMES[bp], str(a["errors"])])
			var aabb: AABB = (a["mesh"] as ArrayMesh).get_aabb()
			check(aabb.size.x < 2.4 and aabb.size.y < 1.8 and aabb.size.z < 1.8, "bounds %s" % str(aabb.size))
			check(a["tris"] > 300 and a["tris"] < 16000, "tri budget %d" % a["tris"])

func test_lod_reduces_triangles() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 4
	var a := Archetypes.by_id("hare")
	var ph := Phenotype.build(Archetypes.make_genome(a, rng, 0.0), a["bp"]); ph["seed"] = 2
	var counts := []
	for q in [1.0, 0.5, 0.25]:
		Loft.quality = q
		counts.append(Quad3D.build(ph)["tris"])
	Loft.quality = 1.0
	check(counts[0] > counts[1] and counts[1] > counts[2], "LOD tiers strictly reduce triangles %s" % str(counts))
	check(counts[2] < 2500, "distant LOD under 2.5k tris (%d)" % counts[2])

func test_frog_valid_and_rig_consistent() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	for i in 40:
		var ph := Phenotype.build(Genome.random_for(Genome.BP.AMPHIB, rng), Genome.BP.AMPHIB); ph["seed"] = 300 + i
		var a := Frog3D.build(ph); var b := Frog3D.build(ph)
		assert_eq(_hash(a["mesh"]), _hash(b["mesh"]), "frog deterministic")
		check(a["errors"].is_empty(), "frog valid %s" % str(a["errors"]))
		check(a["names"].size() == a["parent"].size() and a["rest"].size() == a["names"].size(), "frog skeleton arrays consistent")

func test_rig_bone_indices_in_range() -> void:
	# every skinned vertex must reference an existing bone, or the engine silently collapses geometry
	var rng := RandomNumberGenerator.new(); rng.seed = 12
	for bp in [Genome.BP.QUAD, Genome.BP.AVIAN, Genome.BP.FISH, Genome.BP.AMPHIB, Genome.BP.ARACH, Genome.BP.INSECT, Genome.BP.MEDUSA, Genome.BP.MOLLUSC, Genome.BP.CRUST, Genome.BP.BAT, Genome.BP.WORM, Genome.BP.SEAHORSE, Genome.BP.TURTLE]:
		var ph := Phenotype.build(Genome.random_for(bp, rng), bp); ph["seed"] = 9
		var res: Dictionary = Quad3D.build(ph)
		match bp:
			Genome.BP.AVIAN: res = Avian3D.build(ph)
			Genome.BP.FISH: res = Fish3D.build(ph)
			Genome.BP.AMPHIB: res = Frog3D.build(ph)
			Genome.BP.ARACH: res = Spider3D.build(ph)
			Genome.BP.INSECT: res = Insect3D.build(ph)
			Genome.BP.MEDUSA: res = Medusa3D.build(ph)
			Genome.BP.MOLLUSC: res = Mollusc3D.build(ph)
			Genome.BP.CRUST: res = Crab3D.build(ph)
			Genome.BP.BAT: res = Bat3D.build(ph)
			Genome.BP.WORM: res = Worm3D.build(ph)
			Genome.BP.SEAHORSE: res = Seahorse3D.build(ph)
			Genome.BP.TURTLE: res = Turtle3D.build(ph)
		var nb: int = res["names"].size()
		for si in (res["mesh"] as ArrayMesh).get_surface_count():
			var arr := (res["mesh"] as ArrayMesh).surface_get_arrays(si)
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var bad := 0
			for k in bones.size():
				if w[k] > 0.0 and (bones[k] < 0 or bones[k] >= nb): bad += 1
			assert_eq(bad, 0, "bone index out of range in bp %d surface %d" % [bp, si])

func test_spider_and_insect_valid_deterministic_bounded() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 555
	for bp in [Genome.BP.ARACH, Genome.BP.INSECT]:
		for i in 40:
			var ph := Phenotype.build(Genome.random_for(bp, rng), bp); ph["seed"] = 400 + i
			var a: Dictionary = Spider3D.build(ph) if bp == Genome.BP.ARACH else Insect3D.build(ph)
			var b: Dictionary = Spider3D.build(ph) if bp == Genome.BP.ARACH else Insect3D.build(ph)
			assert_eq(_hash(a["mesh"]), _hash(b["mesh"]), "deterministic bp %d" % bp)
			check(a["errors"].is_empty(), "valid %s" % str(a["errors"]))
			var aabb: AABB = (a["mesh"] as ArrayMesh).get_aabb()
			check(aabb.size.x < 2.2 and aabb.size.z < 2.2 and aabb.size.y < 1.2, "bounds %s" % str(aabb.size))
			check(aabb.position.y > -0.03 and aabb.position.y < 0.05, "feet on ground (min y %.3f)" % aabb.position.y)
			check(a["names"].size() == a["parent"].size() and a["rest"].size() == a["names"].size(), "skeleton arrays consistent")

func test_no_mesh_tearing_under_animation() -> void:
	# CPU-skin through run/walk/idle poses; max ABSOLUTE edge-length change (body length = 1.0) must stay under the limit.
	# (Ratios are not used: tiny blend-zone edges make ratios meaningless. See docs/MODELS3D.md.)
	var limits := {"hare": 0.07, "stoat": 0.075, "mole": 0.045, "rook": 0.02, "pike": 0.015, "frog": 0.03, "weaver": 0.02, "ant": 0.035, "moonjelly": 0.075, "mossnail": 0.02, "abysscrab": 0.025, "nightbat": 0.075, "glowworm": 0.05, "seahorse": 0.02, "snapper": 0.03, "porcupine": 0.045, "oarfish": 0.02}
	var rng := RandomNumberGenerator.new(); rng.seed = 31
	for id in limits:
		var arch := Archetypes.by_id(id)
		var an := Animal3D.new().setup(Archetypes.make_genome(arch, rng, 0.0), arch["bp"], 5)
		tree_root.add_child(an)
		var arr := (an.info["mesh"] as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]; var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var worst := 0.0
		for step in 70:
			an.animate(0.05, 0.9 if step > 20 else 0.5, 0.0)
			if step % 6 != 0 or step < 24: continue
			var skel: Skeleton3D = an.skel
			var xf: Array = []
			for b in skel.get_bone_count(): xf.append(an.pose_global(b) * _rest_global(skel, b).affine_inverse())
			var sp := PackedVector3Array(); sp.resize(v.size())
			for i in v.size():
				var p := Vector3.ZERO; var ws := 0.0
				for k in 4:
					var wt: float = w[i * 4 + k]
					if wt > 0.0: p += (xf[bones[i * 4 + k]] as Transform3D) * v[i] * wt; ws += wt
				sp[i] = p / maxf(ws, 0.0001) if ws > 0.0 else v[i]
			for f in range(0, idx.size(), 3):
				for e in 3:
					var a2 := idx[f + e]; var b2 := idx[f + (e + 1) % 3]
					var l := v[a2].distance_to(v[b2])
					if l > 0.005: worst = maxf(worst, absf(sp[a2].distance_to(sp[b2]) - l))
		check(worst <= limits[id], "%s max abs edge change %.3f exceeds %.3f" % [id, worst, limits[id]])
		an.queue_free()

func test_bone_parents_precede_children() -> void:
	# Godot's Skeleton3D.set_bone_parent requires parent index < bone index (study notes, Part 3).
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	for bp in [Genome.BP.QUAD, Genome.BP.REPTILE, Genome.BP.AVIAN, Genome.BP.FISH, Genome.BP.AMPHIB, Genome.BP.ARACH, Genome.BP.INSECT, Genome.BP.MEDUSA, Genome.BP.MOLLUSC, Genome.BP.CRUST, Genome.BP.BAT, Genome.BP.WORM, Genome.BP.SEAHORSE, Genome.BP.TURTLE]:
		var ph := Phenotype.build(Genome.random_for(bp, rng), bp); ph["seed"] = 4
		var an := Animal3D.new()
		an.ph = ph; an.rebuild()
		var par: Array = an.info["parent"]
		for i in par.size():
			check(par[i] < i, "bp %d bone %d has parent %d (must be lower index)" % [bp, i, par[i]])
		an.queue_free()

func test_quad_gait_duty_factor_and_planted_feet() -> void:
	# Hildebrand: walk duty > 0.5, trot ~0.5, gallop < 0.5. Stance foot must not slide against the ground
	# (foot x relative to body moves at constant speed during stance) and must stay on the ground plane.
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var arch := Archetypes.by_id("hare")
	var duties := {}
	for spd in [0.2, 0.5, 0.95]:
		var an := Animal3D.new().setup(Archetypes.make_genome(arch, rng, 0.0), arch["bp"], 5)
		tree_root.add_child(an)
		for i in 60: an.animate(0.02, spd, 0.0)       # settle speed filter
		var lb: int = Quad3D.B_LEG0 + 2 * 3 + 2         # hind-right paw bone
		var ys: Array = []; var xs: Array = []
		for i in 400:
			an.animate(0.005, spd, 0.0)
			var g: Transform3D = an.pose_global(lb)
			ys.append(g.origin.y); xs.append(g.origin.x)
		var ymin: float = ys.min(); var ymax: float = ys.max()
		var thr := ymin + (ymax - ymin) * 0.15
		var ground := 0
		for y in ys: if y <= thr: ground += 1
		var d := float(ground) / ys.size()
		duties[spd] = d
		check(ymax - ymin > 0.004, "paw lifts during swing at speed %.2f" % spd)
		# stance slip: during ground contact, x velocity should be near-constant (low variance of dx)
		var dxs: Array = []
		for i in range(1, ys.size()):
			if ys[i] <= ymin + 0.0002 and ys[i - 1] <= ymin + 0.0002: dxs.append(xs[i] - xs[i - 1])
		if dxs.size() > 8:
			var mean := 0.0
			for q in dxs: mean += q
			mean /= dxs.size()
			var worst := 0.0
			for q in dxs: worst = maxf(worst, absf(q - mean))
			check(worst <= absf(mean) * 0.6 + 0.0004, "stance foot slides unevenly at speed %.2f (worst %.5f mean %.5f)" % [spd, worst, mean])
		an.queue_free()
	check(duties[0.2] > duties[0.95] + 0.05, "duty factor falls with speed: %s" % str(duties))

func _rest_global(skel: Skeleton3D, i: int) -> Transform3D:
	var g := Transform3D.IDENTITY
	var chain: Array = []
	var b := i
	while b >= 0:
		chain.append(b); b = skel.get_bone_parent(b)
	for k in range(chain.size() - 1, -1, -1): g = g * skel.get_bone_rest(chain[k])
	return g

func test_new_bodyplans_valid_deterministic_and_in_budget() -> void:
	# jellyfish, snail and deep-sea crab: valid meshes, deterministic, bounded triangle budget, validated phenotype
	var rng := RandomNumberGenerator.new(); rng.seed = 808
	for id in ["moonjelly", "mossnail", "abysscrab", "nightbat", "glowworm", "seahorse", "snapper"]:
		var arch := Archetypes.by_id(id)
		for i in 25:
			var g := Archetypes.make_genome(arch, rng, 0.08)
			var ph := Phenotype.build(g, arch["bp"]); ph["seed"] = i
			check(Phenotype.validate(ph).is_empty(), "%s phenotype invalid %s" % [id, str(Phenotype.validate(ph))])
			var a: Dictionary = {}
			match arch["bp"]:
				Genome.BP.MEDUSA: a = Medusa3D.build(ph)
				Genome.BP.MOLLUSC: a = Mollusc3D.build(ph)
				Genome.BP.CRUST: a = Crab3D.build(ph)
				Genome.BP.BAT: a = Bat3D.build(ph)
				Genome.BP.WORM: a = Worm3D.build(ph)
				Genome.BP.SEAHORSE: a = Seahorse3D.build(ph)
				Genome.BP.TURTLE: a = Turtle3D.build(ph)
			var b: Dictionary = {}
			match arch["bp"]:
				Genome.BP.MEDUSA: b = Medusa3D.build(ph)
				Genome.BP.MOLLUSC: b = Mollusc3D.build(ph)
				Genome.BP.CRUST: b = Crab3D.build(ph)
				Genome.BP.BAT: b = Bat3D.build(ph)
				Genome.BP.WORM: b = Worm3D.build(ph)
				Genome.BP.SEAHORSE: b = Seahorse3D.build(ph)
				Genome.BP.TURTLE: b = Turtle3D.build(ph)
			assert_eq(_hash(a["mesh"]), _hash(b["mesh"]), "%s deterministic" % id)
			check(a["errors"].is_empty(), "%s valid %s" % [id, str(a["errors"])])
			check(a["tris"] <= 12000, "%s tris %d over budget" % [id, a["tris"]])
			check(a["names"].size() == a["parent"].size() and a["rest"].size() == a["names"].size(), "%s skeleton arrays consistent" % id)
