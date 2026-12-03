class_name Genome
extends RefCounted
## Heritable genome: a fixed-length vector of loci in [0,1]. Body plan (clade) is NOT a gene:
## it is lineage-fixed developmental constraint, so descendants stay recognisably related.

enum BP { QUAD, AMPHIB, ARACH, INSECT, AVIAN, REPTILE, FISH, MEDUSA, MOLLUSC, CRUST, BAT, WORM, SEAHORSE, TURTLE, LANDCRAB }
const BP_NAMES := ["quadruped", "amphibian", "arachnid", "insect", "avian", "reptile", "fish", "jellyfish", "snail", "deep crab", "bat", "glow worm", "seahorse", "snapping turtle", "land crab"]

const NAMES: Array[String] = [
	"size", "elong", "girth", "limb", "head", "snout", "tail", "ear", "wing", "spine",
	"strength", "speed", "stamina", "metab", "lifespan", "fertility", "aggr", "social", "carniv",
	"vision", "hearing", "smell", "vibe",
	"armor", "toxin", "camo", "secrete",
	"c_spatial", "c_memory", "c_comm", "c_coop", "c_manip", "c_plan", "c_curio", "c_learn",
	"heat", "cold", "aqua", "burrow", "climb",
	"hue", "sat", "val", "pat", "pat_i", "acc_hue", "fur", "glow", "grip",
]
const N := 49

## Gene index constants (compile-time; hot paths use these instead of a dictionary lookup per access).
const I_SIZE := 0
const I_ELONG := 1
const I_GIRTH := 2
const I_LIMB := 3
const I_HEAD := 4
const I_SNOUT := 5
const I_TAIL := 6
const I_EAR := 7
const I_WING := 8
const I_SPINE := 9
const I_STRENGTH := 10
const I_SPEED := 11
const I_STAMINA := 12
const I_METAB := 13
const I_LIFESPAN := 14
const I_FERTILITY := 15
const I_AGGR := 16
const I_SOCIAL := 17
const I_CARNIV := 18
const I_VISION := 19
const I_HEARING := 20
const I_SMELL := 21
const I_VIBE := 22
const I_ARMOR := 23
const I_TOXIN := 24
const I_CAMO := 25
const I_SECRETE := 26
const I_C_SPATIAL := 27
const I_C_MEMORY := 28
const I_C_COMM := 29
const I_C_COOP := 30
const I_C_MANIP := 31
const I_C_PLAN := 32
const I_C_CURIO := 33
const I_C_LEARN := 34
const I_HEAT := 35
const I_COLD := 36
const I_AQUA := 37
const I_BURROW := 38
const I_CLIMB := 39
const I_HUE := 40
const I_SAT := 41
const I_VAL := 42
const I_PAT := 43
const I_PAT_I := 44
const I_ACC_HUE := 45
const I_FUR := 46
const I_GLOW := 47
const I_GRIP := 48
static var IDX: Dictionary = _build_idx()
static func _build_idx() -> Dictionary:
	var d := {}
	for i in NAMES.size():
		d[NAMES[i]] = i
	return d

const COG := ["c_spatial", "c_memory", "c_comm", "c_coop", "c_manip", "c_plan", "c_curio", "c_learn"]
const COG_IDX := [27, 28, 29, 30, 31, 32, 33, 34]      # indices of COG in NAMES (checked by a test)

static func get_g(g: PackedFloat32Array, name: String) -> float:
	return g[IDX[name]]

static func set_g(g: PackedFloat32Array, name: String, v: float) -> void:
	g[IDX[name]] = clampf(v, 0.0, 1.0)

static func blank() -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(N)
	g.fill(0.5)
	return g

## Bauplan-specific constraints (what the developmental program forbids / forces).
const COG_CAP := [1.0, 0.65, 0.6, 0.5, 0.85, 0.7, 0.6, 0.12, 0.25, 0.5, 0.75, 0.05, 0.35, 0.45, 0.5]    # neuron budget per body plan
const MANIP_CAP := [0.9, 0.55, 0.7, 0.65, 0.75, 0.7, 0.15, 0.0, 0.0, 0.7, 0.5, 0.0, 0.05, 0.1, 0.7]   # per body plan: what the anatomy can physically handle
## Body plans that cannot leave the water (fish, jellyfish, deep-sea crabs).
## The manipulator organ: whatever the body has that can hold and work the world. Ceiling per body plan (how good that organ can
## become by selection): quad paws+teeth, amphibian hands, spider silk+pedipalps, insect mandibles (collective), avian bill+feet,
## reptile jaws+forelimbs, fish mouth+fins, jellyfish tentacles, snail foot+radula, crab claws, bat wing-thumbs+mouth, worm mouthparts,
## seahorse prehensile tail, snapping turtle jaws and tongue lure.
const GRIP_CAP := [0.65, 0.55, 0.5, 0.45, 0.6, 0.45, 0.3, 0.3, 0.2, 0.75, 0.5, 0.12, 0.5, 0.42, 0.78]
const GRIP_ORGAN := ["paws and teeth", "hands", "silk and pedipalps", "mandibles", "bill and feet", "jaws and forelimbs", "mouth and fins",
	"tentacles", "foot and radula", "claws", "wing thumbs", "mouthparts", "prehensile tail", "jaws and tongue lure", "crushing claws"]

## Experiment hook: raises every body plan's neuron budget to at least this value (used by 'what if every animal were sentient' runs).
static var cog_cap_floor := 0.0

static func aquatic_bp(bp: int) -> bool:
	return bp == BP.FISH or bp == BP.MEDUSA or bp == BP.CRUST or bp == BP.SEAHORSE

## `bonus`: a species' evolved cap increases (see Innovations): cog / manip / grip add to the body plan's caps; armor_floor, speed_cap and size_cap relax the shell limits of molluscs.
static func constrain(g: PackedFloat32Array, bp: int, bonus: Dictionary = {}) -> void:
	g[I_C_MANIP] = clampf(minf(g[I_C_MANIP], MANIP_CAP[bp] + float(bonus.get("manip", 0.0))), 0.0, 1.0)
	g[I_GRIP] = clampf(minf(g[I_GRIP], GRIP_CAP[bp] + float(bonus.get("grip", 0.0))), 0.0, 1.0)
	var cog_cap: float = maxf(COG_CAP[bp] + float(bonus.get("cog", 0.0)), cog_cap_floor)
	for ci in COG_IDX:
		if g[ci] > cog_cap: g[ci] = cog_cap
	match bp:
		BP.ARACH, BP.INSECT:
			g[I_SIZE] = clampf(minf(g[I_SIZE], 0.8), 0.0, 1.0)     # tracheal/book-lung scaling limit
			g[I_SNOUT] = clampf(0.1, 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0)
			g[I_FUR] = clampf(minf(g[I_FUR], 0.35), 0.0, 1.0)
			if bp == BP.ARACH:
				g[I_WING] = clampf(0.0, 0.0, 1.0)
		BP.QUAD, BP.REPTILE:
			g[I_WING] = clampf(0.0, 0.0, 1.0)
			if bp == BP.REPTILE:
				g[I_FUR] = clampf(0.0, 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0)
		BP.AMPHIB:
			g[I_WING] = clampf(0.0, 0.0, 1.0); g[I_FUR] = clampf(0.0, 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0)
			g[I_TAIL] = clampf(0.0, 0.0, 1.0)
		BP.AVIAN:
			g[I_WING] = clampf(maxf(g[I_WING], 0.35), 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0)
			g[I_SIZE] = clampf(minf(g[I_SIZE], 0.85), 0.0, 1.0)    # flight mass limit
		BP.FISH:
			g[I_WING] = clampf(0.0, 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0); g[I_FUR] = clampf(0.0, 0.0, 1.0)
			g[I_AQUA] = clampf(1.0, 0.0, 1.0); g[I_BURROW] = clampf(minf(g[I_BURROW], 0.2), 0.0, 1.0)
			g[I_CLIMB] = clampf(0.0, 0.0, 1.0)
		BP.MEDUSA:      # bell + tentacles: no limbs, nerve net, drifts
			g[I_WING] = clampf(0.0, 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0); g[I_FUR] = clampf(0.0, 0.0, 1.0); g[I_SNOUT] = clampf(0.0, 0.0, 1.0)
			g[I_AQUA] = clampf(1.0, 0.0, 1.0); g[I_BURROW] = clampf(0.0, 0.0, 1.0); g[I_CLIMB] = clampf(0.0, 0.0, 1.0)
			g[I_ARMOR] = clampf(minf(g[I_ARMOR], 0.1), 0.0, 1.0); g[I_SPEED] = clampf(minf(g[I_SPEED], 0.35), 0.0, 1.0)
			g[I_SIZE] = clampf(minf(g[I_SIZE], 0.9), 0.0, 1.0)
		BP.MOLLUSC:     # shelled, slow, moist-skinned
			g[I_WING] = clampf(0.0, 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0); g[I_FUR] = clampf(0.0, 0.0, 1.0); g[I_SNOUT] = clampf(0.1, 0.0, 1.0)
			g[I_ARMOR] = clampf(maxf(g[I_ARMOR], float(bonus.get("armor_floor", 0.45))), 0.0, 1.0); g[I_SPEED] = clampf(minf(g[I_SPEED], float(bonus.get("speed_cap", 0.12))), 0.0, 1.0)
			g[I_SIZE] = clampf(minf(g[I_SIZE], float(bonus.get("size_cap", 0.7))), 0.0, 1.0); g[I_BURROW] = clampf(minf(g[I_BURROW], 0.4), 0.0, 1.0)
		BP.BAT:         # leathery-winged night flier: echolocation, roosts hanging
			g[I_WING] = clampf(maxf(g[I_WING], 0.6), 0.0, 1.0); g[I_EAR] = clampf(maxf(g[I_EAR], 0.4), 0.0, 1.0)
			g[I_SIZE] = clampf(minf(g[I_SIZE], 0.55), 0.0, 1.0); g[I_HEARING] = clampf(maxf(g[I_HEARING], 0.6), 0.0, 1.0)
			g[I_VISION] = clampf(minf(g[I_VISION], 0.55), 0.0, 1.0); g[I_CLIMB] = clampf(maxf(g[I_CLIMB], 0.5), 0.0, 1.0)
			g[I_AQUA] = clampf(minf(g[I_AQUA], 0.2), 0.0, 1.0); g[I_BURROW] = clampf(0.0, 0.0, 1.0)
		BP.WORM:        # luminous larva: tiny, legless, lures prey with light
			g[I_WING] = clampf(0.0, 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0); g[I_FUR] = clampf(0.0, 0.0, 1.0); g[I_SNOUT] = clampf(0.05, 0.0, 1.0); g[I_LIMB] = clampf(0.0, 0.0, 1.0)
			g[I_SIZE] = clampf(minf(g[I_SIZE], 0.25), 0.0, 1.0); g[I_SPEED] = clampf(minf(g[I_SPEED], 0.08), 0.0, 1.0)
			g[I_GLOW] = clampf(maxf(g[I_GLOW], 0.7), 0.0, 1.0); g[I_AQUA] = clampf(minf(g[I_AQUA], 0.3), 0.0, 1.0); g[I_CLIMB] = clampf(minf(g[I_CLIMB], 0.4), 0.0, 1.0)
		BP.SEAHORSE:    # upright, bony-plated, slow; anchors by a prehensile tail; camouflaged ambusher
			g[I_WING] = clampf(0.0, 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0); g[I_FUR] = clampf(0.0, 0.0, 1.0); g[I_SNOUT] = clampf(maxf(g[I_SNOUT], 0.6), 0.0, 1.0)
			g[I_AQUA] = clampf(1.0, 0.0, 1.0); g[I_CLIMB] = clampf(0.0, 0.0, 1.0); g[I_BURROW] = clampf(0.0, 0.0, 1.0)
			g[I_SPEED] = clampf(minf(g[I_SPEED], 0.15), 0.0, 1.0); g[I_SIZE] = clampf(minf(g[I_SIZE], 0.3), 0.0, 1.0)
			g[I_ARMOR] = clampf(maxf(g[I_ARMOR], 0.3), 0.0, 1.0); g[I_CAMO] = clampf(maxf(g[I_CAMO], 0.5), 0.0, 1.0)
		BP.TURTLE:      # armoured river ambusher with a worm-like lure; long-lived
			g[I_WING] = clampf(0.0, 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0); g[I_FUR] = clampf(0.0, 0.0, 1.0)
			g[I_ARMOR] = clampf(maxf(g[I_ARMOR], 0.7), 0.0, 1.0); g[I_SPEED] = clampf(minf(g[I_SPEED], 0.3), 0.0, 1.0)
			g[I_AQUA] = clampf(maxf(g[I_AQUA], 0.6), 0.0, 1.0); g[I_LIFESPAN] = clampf(maxf(g[I_LIFESPAN], 0.7), 0.0, 1.0); g[I_BURROW] = clampf(minf(g[I_BURROW], 0.3), 0.0, 1.0)
		BP.LANDCRAB:    # terrestrial crab: heavy claws, thick shell, climbs, lives on the shore and in the palms
			g[I_WING] = clampf(0.0, 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0); g[I_FUR] = clampf(0.0, 0.0, 1.0)
			g[I_AQUA] = clampf(minf(g[I_AQUA], 0.35), 0.0, 1.0)
			g[I_ARMOR] = clampf(maxf(g[I_ARMOR], 0.5), 0.0, 1.0); g[I_SPEED] = clampf(minf(g[I_SPEED], 0.5), 0.0, 1.0)
			g[I_SIZE] = clampf(minf(g[I_SIZE], 0.85), 0.0, 1.0)
		BP.CRUST:       # armoured benthic crab: deep, cold, dark
			g[I_WING] = clampf(0.0, 0.0, 1.0); g[I_EAR] = clampf(0.0, 0.0, 1.0); g[I_FUR] = clampf(0.0, 0.0, 1.0)
			g[I_AQUA] = clampf(1.0, 0.0, 1.0); g[I_CLIMB] = clampf(0.0, 0.0, 1.0)
			g[I_ARMOR] = clampf(maxf(g[I_ARMOR], 0.5), 0.0, 1.0); g[I_SPEED] = clampf(minf(g[I_SPEED], 0.55), 0.0, 1.0)
			g[I_SIZE] = clampf(minf(g[I_SIZE], 0.85), 0.0, 1.0)

static func mutate(g: PackedFloat32Array, bp: int, rng: RandomNumberGenerator, rate: float = 0.12, sd: float = 0.06, bonus: Dictionary = {}) -> PackedFloat32Array:
	var o := g.duplicate()
	for i in N:
		if rng.randf() < rate:
			o[i] = clampf(o[i] + rng.randfn(0.0, sd), 0.0, 1.0)
	constrain(o, bp, bonus)
	return o

static func cross(a: PackedFloat32Array, b: PackedFloat32Array, rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Linked blocks (morphology, physiology, senses, cognition, colour) inherit together mostly.
	var o := a.duplicate()
	var blocks := [[0, 10], [10, 19], [19, 27], [27, 35], [35, 40], [40, 49]]
	for bl in blocks:
		var from_b := rng.randf() < 0.5
		for i in range(bl[0], bl[1]):
			var src: float = b[i] if from_b else a[i]
			# small within-block recombination noise
			if rng.randf() < 0.1:
				src = (a[i] + b[i]) * 0.5
			o[i] = src
	return o

static func distance(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var s := 0.0
	for i in N:
		if i >= 40: continue   # colour drifts neutrally; not counted for speciation
		var d := a[i] - b[i]
		s += d * d
	return sqrt(s / 40.0)

static func cognition(g: PackedFloat32Array) -> Dictionary:
	var d := {}
	for n in COG:
		d[n] = get_g(g, n)
	return d

## Metabolic cost of cognition: brains are expensive (trade-off enforced in the sim).
static func brain_cost(g: PackedFloat32Array) -> float:
	var s := 0.0
	for n in COG:
		var v := get_g(g, n)
		s += v * v          # extreme specialisation is expensive: the cost is convex
	return s / COG.size() * 1.6

## Switch (on since session 61; was off): unspecified traits start random around 0.5, so silk secretion and burrowing (two ways through the awakening 'hands' gate) are coin flips for any kind
## whose template does not set them. When on, they start low (about 0.1) unless the template says otherwise, so the gate follows anatomy. See tools/hands_gate_audit.gd.
static var low_wild_secretion := true

static func random_for(bp: int, rng: RandomNumberGenerator, template: Dictionary = {}) -> PackedFloat32Array:
	var g := blank()
	for i in N:
		g[i] = clampf(rng.randfn(0.5, 0.18), 0.02, 0.98)
	if low_wild_secretion:
		set_g(g, "secrete", clampf(rng.randfn(0.1, 0.05), 0.0, 0.3)); set_g(g, "burrow", clampf(rng.randfn(0.1, 0.05), 0.0, 0.3))
	set_g(g, "grip", clampf(rng.randfn(0.18, 0.07), 0.02, 0.4))      # wild animals use their organ crudely; selection can raise it
	# low baseline cognition for wild animals
	for n in COG:
		set_g(g, n, clampf(rng.randfn(0.22, 0.07), 0.02, 0.5))
	for k in template:
		set_g(g, k, float(template[k]))
	constrain(g, bp)
	return g
