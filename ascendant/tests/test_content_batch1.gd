extends "res://tests/test_case.gd"
## Content integrity for the norms and generic doctrines added in improvement batch 1.
const STATS := ["pop", "expand", "atk", "def", "wealth", "research", "trade", "food"]

func test_every_norm_is_well_formed() -> void:
	var ids := {}
	var names := {}
	for m in Memes.POOL:
		check(not ids.has(m["id"]), "%s is unique" % m["id"]); ids[m["id"]] = true
		check(not names.has(m["name"]), "name %s is unique" % m["name"]); names[m["name"]] = true
		check(not (m["fx"] as Dictionary).is_empty(), "%s has an effect" % m["id"])
		for k in m["fx"]: check(k in STATS and absf(float(m["fx"][k])) <= 0.16, "%s effect %s is a stat and modest" % [m["id"], k])
		check(m["gate"] in ["", "comm", "wing", "burrow", "hand", "group", "smell", "vibe", "glow", "aqua"], "%s has a known gate" % m["id"])
	check(Memes.POOL.size() >= 58, "the norm pool has grown (%d)" % Memes.POOL.size())
	for m in Memes.POOL:
		if m["rival"] != "":
			var o := Memes.index_of(m["rival"])
			check(o >= 0, "%s rival exists" % m["id"])
			if int(Memes.index_of(m["id"])) >= 18: check(Memes.POOL[o]["rival"] == m["id"], "%s (new) rivalry is mutual" % m["id"])

func test_gene_pressure_covers_the_new_norms_and_uses_real_traits() -> void:
	var covered := 0
	for m in Memes.POOL: if Memes.GENES.has(m["id"]): covered += 1
	check(covered >= 50, "most norms breed something (%d of %d)" % [covered, Memes.POOL.size()])
	for id in Memes.GENES:
		check(Memes.index_of(id) >= 0, "%s is a real norm" % id)
		for t in Memes.GENES[id]: check(Genome.IDX.has(t), "%s names a real trait %s" % [id, t])

func test_new_gates_follow_the_body() -> void:
	var g := PackedFloat32Array(); g.resize(Genome.N); g.fill(0.0)
	var civ := {"g": g, "pop": 10.0, "bp": Genome.BP.QUAD}
	var scent: Dictionary = Memes.POOL[Memes.index_of("scent_signatures")]
	check(not Memes.can_carry(civ, scent), "no sense of smell, no scent signatures")
	g[Genome.I_SMELL] = 0.9
	check(Memes.can_carry(civ, scent), "a keen nose carries them")
	check(not Memes.can_carry(civ, Memes.POOL[Memes.index_of("light_vigils")]), "light vigils need a glow")
	g[Genome.I_GLOW] = 0.8
	check(Memes.can_carry(civ, Memes.POOL[Memes.index_of("light_vigils")]), "a glowing body can")
	g[Genome.I_AQUA] = 0.9
	check(Memes.can_carry(civ, Memes.POOL[Memes.index_of("tide_tables")]), "swimmers keep tide tables")

func test_every_doctrine_is_well_formed() -> void:
	var fns := ["cut", "pierce", "pound", "dig", "bind", "contain", "carry", "roof", "float", "trap", "preserve", "sense", "armor", "lever", "irrigate", "wheel", "kiln", "engine", "loom", "circuit", "lens", "cell", "launcher", "mind_core"]
	var names := {}
	var generic := 0
	for id in Doctrine.POOL:
		var d: Dictionary = Doctrine.POOL[id]
		check(not names.has(d["name"]), "doctrine name %s is unique" % d["name"]); names[d["name"]] = true
		check(str(d["text"]).length() > 20, "%s has a description" % id)
		for k in d["bonus"]: check(k in STATS, "%s bonus %s is a stat" % [id, k])
		for f in d["fn"]: check(f in fns, "%s function %s exists" % [id, f])
		check(int(d["min_era"]) >= 1 and int(d["min_era"]) <= 4, "%s era is sensible" % id)
		if not d.has("arch"): generic += 1
	check(generic >= 39, "generic doctrines have grown (%d)" % generic)
