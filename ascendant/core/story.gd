class_name Story
extends RefCounted
## The story opening: chapters, each with ONE goal that teaches a mechanic by doing it, a keepsake, and a cinematic beat when it is met.
## Pure logic (no nodes): game/story_layer.gd feeds it a snapshot of facts once a second (see facts keys below) and plays what it returns.
## Facts: meals, kills, mated, generation, deaths, civs (peoples alive in the world), crafted, inventions (world total), contact (met a people), wonders (world total),
##        moved, speed (time-speed index), seconds (story seconds).
## Behind a flag: Story.enabled (Settings-free static so tests and tools can switch it; a returning player gets the short "brisk" flow, see brisk).

static var enabled := true

## id, numeral, title, goal (keyboard wording: Touch.say rewrites it on a phone), the control it teaches, keepsake, the cinematic line, the fact test.
const CHAPTERS := [
	{"id": "hunger", "num": "I", "title": "Hunger", "goal": "Eat: hold E on open ground, or beside a carcass", "teaches": "graze",
		"keepsake": "A bitten seed husk", "beat": "The first meal. The world is food, and you are in it.", "fact": "meal"},
	{"id": "heir", "num": "II", "title": "The First Heir", "goal": "Grow up, find one of your kind and press R to mate", "teaches": "mate",
		"keepsake": "A tuft of your mate's fur", "beat": "Two become a line. Something of you will outlive you.", "fact": "mated"},
	{"id": "night", "num": "III", "title": "The Long Night", "goal": "Live. When you fall, an heir takes up your line", "teaches": "bloodline",
		"keepsake": "Your first name, carved on nothing", "beat": "You died. You did not end.", "fact": "heir"},
	{"id": "dawn", "num": "IV", "title": "Dawn", "goal": "Speed time up (press ]) until a mind awakens somewhere", "teaches": "faster",
		"keepsake": "A stone that someone stacked on purpose", "beat": "Somewhere, an animal looked at the stars and wondered.", "fact": "dawn"},
	{"id": "fire", "num": "V", "title": "Fire", "goal": "Gather (hold G) and invent (C), or see a people make its first tool", "teaches": "craft",
		"keepsake": "A coal that will not go out", "beat": "A made thing. The world will never be only found again.", "fact": "tool"},
	{"id": "strangers", "num": "VI", "title": "Strangers", "goal": "Find a people's land and trade with them (T)", "teaches": "trade",
		"keepsake": "A gift you do not understand", "beat": "Them. Not prey, not kin. Something new: others.", "fact": "contact"},
	{"id": "wonder", "num": "VII", "title": "Wonder", "goal": "Help your people raise a wonder (P shows the race)", "teaches": "people",
		"keepsake": "A chip of the first wonder", "beat": "They built something to be remembered. So will you be.", "fact": "wonder"},
]

const CARD_S := 3.2            # how long a chapter card stays up (a tap skips it)
const BEAT_S := 3.6            # the cinematic beat: letterbox, pull-back, slowed time
const BRISK_CARD_S := 1.4
const MIN_CHAPTER_S := 8.0     # a goal met at once (a world that already has a people) still gets a moment before its beat

var chapter := 0               # index into CHAPTERS; == CHAPTERS.size() when the story is over
var done: Array = []           # chapter ids completed, in order
var keepsakes: Array = []
var brisk := false             # returning player: shorter cards, no slowed time
var phase := "card"            # card (chapter title up) / play (goal shown) / beat (cinematic) / over
var phase_t := 0.0             # seconds left in a card or beat
var in_chapter_s := 0.0
var times: Dictionary = {}     # chapter id -> story seconds it was completed (for the bot report)
var seconds := 0.0

func _init(returning: bool = false) -> void:
	brisk = returning
	phase_t = BRISK_CARD_S if brisk else CARD_S

func current() -> Dictionary: return CHAPTERS[chapter] if chapter < CHAPTERS.size() else {}
func over() -> bool: return chapter >= CHAPTERS.size()

## Card title: "Chapter I: Hunger".
static func card_title(c: Dictionary) -> String: return "Chapter %s: %s" % [c["num"], c["title"]]

## Is the chapter's goal met by these facts?
static func fact_met(fact: String, f: Dictionary) -> bool:
	match fact:
		"meal": return float(f.get("meals", 0.0)) >= 1.0 or float(f.get("kills", 0.0)) >= 1.0
		"mated": return bool(f.get("mated", false))
		"heir": return int(f.get("generation", 1)) >= 2
		"dawn": return int(f.get("civs", 0)) >= 1
		"tool": return bool(f.get("crafted", false)) or int(f.get("inventions", 0)) >= 1
		"contact": return bool(f.get("contact", false))
		"wonder": return int(f.get("wonders", 0)) >= 1
	return false

## Advance by dt seconds with the latest facts. Returns events for the layer to play, in order:
##   {"type": "beat", "chapter": c} the goal was met: play the cinematic for c (keepsake c["keepsake"])
##   {"type": "card", "chapter": c} a new chapter begins: show its title card
##   {"type": "over"} every chapter done
func update(dt: float, f: Dictionary) -> Array:
	var out: Array = []
	seconds += dt
	if over(): return out
	phase_t -= dt
	match phase:
		"card":
			if phase_t <= 0.0: phase = "play"; in_chapter_s = 0.0
		"play":
			in_chapter_s += dt
			var c := current()
			if fact_met(str(c["fact"]), f) and in_chapter_s >= (2.0 if brisk else MIN_CHAPTER_S):
				phase = "beat"; phase_t = 1.2 if brisk else BEAT_S
				done.append(c["id"]); keepsakes.append(c["keepsake"]); times[c["id"]] = snappedf(seconds, 0.1)
				out.append({"type": "beat", "chapter": c})
		"beat":
			if phase_t <= 0.0:
				chapter += 1
				if over():
					phase = "over"; out.append({"type": "over"})
				else:
					phase = "card"; phase_t = BRISK_CARD_S if brisk else CARD_S
					out.append({"type": "card", "chapter": current()})
	return out

## A tap on a card or a beat skips the rest of it.
func skip() -> void:
	if phase in ["card", "beat"]: phase_t = minf(phase_t, 0.0)

## Slowed time during a beat (1 otherwise; brisk players keep full speed). Eases in and out.
func time_scale() -> float:
	if phase != "beat" or brisk: return 1.0
	var k := clampf(phase_t / BEAT_S, 0.0, 1.0)          # 1 at the start of the beat, 0 at the end
	return lerpf(1.0, 0.35, sin(k * PI))

## Camera pull-back factor during a beat (multiplies the zoom: < 1 shows more of the world).
func zoom_factor() -> float:
	if phase != "beat": return 1.0
	var span := 1.2 if brisk else BEAT_S
	var k := clampf(1.0 - phase_t / span, 0.0, 1.0)
	return _zoom_curve(k)

static func _zoom_curve(k: float) -> float:
	# out over the first 60 %, hold, then back in over the last 25 %
	var out_k := clampf(k / 0.6, 0.0, 1.0)
	var back_k := clampf((k - 0.75) / 0.25, 0.0, 1.0)
	return lerpf(1.0, 0.55, smoothstep(0.0, 1.0, out_k) * (1.0 - smoothstep(0.0, 1.0, back_k)))

## Letterbox bars 0..1 (in during a beat or a card, out in play).
func letterbox() -> float:
	if phase == "beat": return 1.0
	if phase == "card": return 0.6
	return 0.0

func save() -> Dictionary: return {"chapter": chapter, "done": done, "keepsakes": keepsakes, "brisk": brisk, "seconds": seconds, "times": times}
static func from_save(d: Dictionary) -> Story:
	var s := Story.new(bool(d.get("brisk", false)))
	s.chapter = int(d.get("chapter", 0)); s.done = d.get("done", []); s.keepsakes = d.get("keepsakes", []); s.seconds = float(d.get("seconds", 0.0)); s.times = d.get("times", {})
	s.phase = "over" if s.over() else "play"; s.phase_t = 0.0
	return s
