class_name Tongue
extends RefCounted
## EXPERIMENTAL: each people speaks through the channel its body is best at (chirp, scent, tremor, glow, song, sign).
## Peoples that share a channel understand each other faster; peoples that don't must build a pidgin slowly, and
## a pidgin has a ceiling set by how much channel they share. Understanding speeds trade, norm transfer and calms friction.
## civ["lex"][other_id] = how much THIS people understands THAT one (0..1). Same species always understand each other.

const CHANNELS := ["chirp", "scent", "tremor", "glow", "song", "sign"]
const NAMES := {"chirp": "echo-chirps", "scent": "scent trails", "tremor": "ground tremors", "glow": "light pulses", "song": "song and call", "sign": "gesture and sight"}
## overlap between channels: 1 same; unlisted pairs share little
const NEAR := {"chirp|song": 0.55, "glow|sign": 0.45, "scent|tremor": 0.15, "tremor|chirp": 0.2, "song|sign": 0.2, "scent|sign": 0.15, "scent|glow": 0.15}

static func channel_of(civ: Dictionary) -> String:
	var g: PackedFloat32Array = civ["g"]
	var bp: int = civ.get("bp", -1)
	var sc := {
		"chirp": g[Genome.I_HEARING] * (1.6 if bp == Genome.BP.BAT else 0.7),
		"scent": g[Genome.I_SMELL] * (1.5 if bp == Genome.BP.INSECT else 0.8),
		"tremor": g[Genome.I_VIBE] * (1.5 if bp in [Genome.BP.ARACH, Genome.BP.WORM] else 0.8),
		"glow": g[Genome.I_GLOW] * 1.4 + (0.5 if bp == Genome.BP.MEDUSA else 0.0),
		"song": g[Genome.I_HEARING] * (1.4 if bp in [Genome.BP.AVIAN, Genome.BP.AMPHIB] else 0.6),
		"sign": g[Genome.I_VISION] * (0.6 + 0.6 * Invention.effective_manip(g)),
	}
	var best := "sign"; var bv := -1.0
	for k in CHANNELS:
		if float(sc[k]) > bv: bv = float(sc[k]); best = k
	return best

static func overlap(a: String, b: String) -> float:
	if a == b: return 1.0
	return float(NEAR.get(a + "|" + b, NEAR.get(b + "|" + a, 0.08)))

## highest understanding a pair can ever reach; grows with era (translators, writing, shared symbols)
static func cap(a: Dictionary, b: Dictionary) -> float:
	if a["sp"] == b["sp"]: return 1.0
	return minf(1.0, 0.3 + 0.7 * overlap(channel_of(a), channel_of(b)) + 0.05 * float(mini(int(a["era"]), int(b["era"]))))

static func understanding(a: Dictionary, b: Dictionary) -> float:
	if a["sp"] == b["sp"]: return 1.0
	return float((a.get("lex", {}) as Dictionary).get(b["id"], 0.0))

## multiplier for anything one people learns from another
static func factor(a: Dictionary, b: Dictionary) -> float:
	return 0.3 + 0.7 * understanding(a, b)

## called for every neighbouring pair on each interaction tick
static func contact(sim: EcoSim, a: Dictionary, b: Dictionary, rel: float = 0.0) -> float:
	if a["sp"] == b["sp"]: return rel
	if not a.has("lex"): a["lex"] = {}
	if not b.has("lex"): b["lex"] = {}
	if not a["lex"].has(b["id"]):
		a["lex"][b["id"]] = 0.0; b["lex"][a["id"]] = 0.0
		var ca := channel_of(a); var cb := channel_of(b)
		sim.events.append({"tick": sim.tick, "type": "contact", "text": "First contact: %s (%s) meet %s (%s)" % [a["name"], NAMES[ca], b["name"], NAMES[cb]], "sp": a["sp"], "region": a["home"]})
		sim.events.append({"tick": sim.tick, "type": "contact", "text": "First contact: %s (%s) meet %s (%s)" % [b["name"], NAMES[cb], a["name"], NAMES[ca]], "sp": b["sp"], "region": b["home"]})
	_grow(a, b, 1.0); _grow(b, a, 1.0)
	# poor mutual understanding breeds incidents: a gesture read as a threat, a trail read as a trespass
	var um := 0.5 * (understanding(a, b) + understanding(b, a))
	if um < 0.3 and sim.rng.randf() < 0.006 * (1.0 - um / 0.3):
		a["rel"][b["id"]] = clampf(float(a["rel"].get(b["id"], 0.0)) - 0.2, -2.0, 2.0)
		b["rel"][a["id"]] = clampf(float(b["rel"].get(a["id"], 0.0)) - 0.2, -2.0, 2.0)
		rel -= 0.2
		for pair in [[a, b], [b, a]]:
			sim.events.append({"tick": sim.tick, "type": "contact", "text": "Misunderstanding: %s read %s's %s as a threat" % [pair[0]["name"], pair[1]["name"], NAMES[channel_of(pair[1])]], "sp": pair[0]["sp"], "region": pair[0]["home"]})
	return rel

static func _grow(me: Dictionary, other: Dictionary, boost: float) -> void:
	var u: float = float(me["lex"].get(other["id"], 0.0))
	var c := cap(me, other)
	var ov := overlap(channel_of(me), channel_of(other))
	var rate := 0.003 * (0.3 + ov) * (0.5 + float(me["g"][Genome.I_C_LEARN]) + float(me["g"][Genome.I_C_COMM])) * boost
	me["lex"][other["id"]] = minf(c, u + rate)

## player action: dedicate scholars to the other people's speech
static func study(sim: EcoSim, me: Dictionary, other: Dictionary) -> Dictionary:
	if me["sp"] == other["sp"]: return {"ok": false, "text": "You already speak the same tongue."}
	if not me.has("lex"): me["lex"] = {}
	var u := understanding(me, other); var c := cap(me, other)
	if u >= c - 0.005: return {"ok": false, "text": "You have reached the limit of what %s can share through %s; new ages or a shared channel would raise it." % [other["name"], NAMES[channel_of(other)]]}
	var gain := 0.1 * (0.4 + overlap(channel_of(me), channel_of(other))) * (0.7 + float(me["g"][Genome.I_C_LEARN]))
	me["lex"][other["id"]] = minf(c, u + gain)
	return {"ok": true, "text": "Your scholars learn %s: understanding %d%% (limit %d%%)." % [NAMES[channel_of(other)], int(100.0 * float(me["lex"][other["id"]])), int(100.0 * c)]}

## one-sentence explanation for the V panel
static func explain(me: Dictionary, other: Dictionary) -> String:
	if me["sp"] == other["sp"]: return "Same species: you share one tongue."
	var cm := channel_of(me); var co := channel_of(other)
	return "They speak by %s, you by %s. Shared ground %d%%. You understand %d%% (limit %d%%)." % [NAMES[co], NAMES[cm], int(100.0 * overlap(cm, co)), int(100.0 * understanding(me, other)), int(100.0 * cap(me, other))]

## the pidgin glossary: concepts become known as understanding grows. Words are built from the other people's channel.
const CONCEPTS := [["food", 0.08], ["water", 0.2], ["danger", 0.32], ["peace", 0.45], ["trade", 0.6], ["kin", 0.75]]
const SYL := {
	"chirp": ["tik", "ree", "kwi", "tsu", "pi"], "scent": ["~m", "~s", "~o", "~l", "~n"], "tremor": ["dum", "thr", "bom", "rr", "tok"],
	"glow": ["◦", "•", "◌", "◍", "○"], "song": ["lo", "wee", "tra", "oo", "fi"], "sign": ["⌒", "⌐", "∿", "╵", "⊓"]}

static func word(other: Dictionary, concept: String) -> String:
	var syl: Array = SYL[channel_of(other)]
	var h: int = hash(str(other["id"]) + concept)
	var a: int = absi(h) % syl.size(); var b: int = absi(h / 7) % syl.size()
	return str(syl[a]) + str(syl[b])

static func glossary(me: Dictionary, other: Dictionary) -> Array:
	var u := understanding(me, other); var out := []
	for c in CONCEPTS: out.append([c[0], word(other, c[0]) if u >= float(c[1]) else "?"])
	return out
