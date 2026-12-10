class_name Narrator
extends RefCounted
## The story's narrator: one voice, dry and fond, that comments on what REALLY happens (never on what did not). Short captions, one at a time,
## turns between funny and sad. Pure logic: game/story_layer.gd detects the moments and asks for a line.
## Tokens: {name} the player's animal, {kind} its kind, {gen} generation, {killer} what killed it, {other} another kind seen, {season}.

const LINES := {
	"start": ["This is {name}. {name} is a {kind}. Nobody has told {name} that the world is very large.",
		"Morning. A {kind} named {name} wakes, hungry, which is how most stories start.",
		"{name} the {kind}. Small. Mortal. The first of a line, if it lives long enough to be first of anything."],
	"moved": ["Good. Legs work. Most of survival is legs.", "{name} sets off, with the confidence of something that has never been eaten.",
		"The grass bends. The grass does not care. Go on."],
	"hungry": ["{name}'s stomach makes a sound that the whole meadow hears.", "Hunger: the oldest teacher, and the least patient.",
		"Food, {name}. Before the world decides you are food."],
	"meal": ["The first meal. It tasted of earth, and of being alive a little longer.", "{name} eats. Somewhere a philosopher will one day call this 'meaning'. It is lunch.",
		"Full. For now. Hunger always comes back; it has a key."],
	"kill": ["Something died so {name} would not. The world keeps very simple books.", "{name} wins. The other one does not get a narrator.",
		"Blood on the grass. {name} does not look back, which is either wisdom or not yet having learned to."],
	"danger": ["Something large is near. {name} feels it before seeing it, the old way.", "A {other} is watching {name}. Not admiringly.",
		"Run, or be brave. The {other} has opinions about which."],
	"escaped": ["Gone. The heart takes a while to believe it.", "Survived. Nobody saw. That is fine; the narrator saw."],
	"hurt": ["{name} is hurt. Find a quiet place; the world heals slowly, but it heals.", "Pain, sharp and new. Remember who did this.",
		"Bleeding. This is the part where wiser animals hide."],
	"adult": ["{name} is grown. The world notices, in its way: it starts expecting things.", "Grown now. Somewhere out there is someone else's {kind} who has also noticed."],
	"mate": ["Two {kind}s, one future. It was awkward. They all are.", "{name} has found a mate. The line will go on, which is the only kind of forever there is.",
		"Love, or the oldest arithmetic: one plus one makes more."],
	"death": ["{name} is dead. {killer}. The grass grows over it like it grows over everything.", "And that was {name}. It was small, and it was brave about it.",
		"{name} lies still. The world goes on, which is the cruel part and the kind part."],
	"heir": ["Generation {gen}. Same blood, new eyes. Try to keep these ones open.", "The line goes on: {name} now. {name} does not remember the one before, but the body does.",
		"An heir. Your parent's face, your parent's hunger. Different luck, with any luck."],
	"season": ["{season}. The year turns over in its sleep.", "{season} comes. {name} does not know the word, only the smell.", "{season}. Another, then another. This is how ages are made: slowly, then all at once."],
	"new_kind": ["A {other}. {name} has never seen one. It has never seen {name}, either. Mutual suspicion.", "A {other}, new to {name}. The world keeps more than it shows."],
	"dawn": ["Somewhere, an animal stopped, looked at its own paw, and thought: mine.", "The first people have woken. Nothing will be simple now."],
	"tool": ["A made thing. Clumsy, crooked, and the most important object on the planet.", "Fire, or something like it. The night is shorter now."],
	"contact": ["Strangers. They look at {name}, {name} looks at them. History is mostly this.", "Others. With names, and wants, and a word for {name} that is probably rude."],
	"wonder": ["They built something too big to be useful. That is how you know it matters.", "A wonder rises. Someone will stand here in ten thousand years and feel small."],
	"idle": ["{name} waits. The world does not.", "A long pause. Even the beetles are getting impatient.", "Thinking, {name}? It is a new habit. It may catch on."],
}

var used: Dictionary = {}          # kind -> times spoken (each kind cycles through its lines, so nothing repeats until all are heard)
var last_kind := ""
var cooldown := 0.0
var seed_ := 1

func _init(s: int = 1) -> void: seed_ = s

## Say something about `kind`, or "" when the narrator should keep quiet (a line spoken in the last few seconds, unless the moment is a big one).
func say(kind: String, ctx: Dictionary, big: bool = false) -> String:
	if not LINES.has(kind): return ""
	if cooldown > 0.0 and not big: return ""
	var n: int = int(used.get(kind, 0))
	var arr: Array = LINES[kind]
	var i := (n + seed_ * 7 + kind.length()) % arr.size()
	used[kind] = n + 1; last_kind = kind
	cooldown = 9.0 if not big else 6.0
	return fill(str(arr[i]), ctx)

func tick(dt: float) -> void: cooldown = maxf(cooldown - dt, 0.0)

static func fill(t: String, ctx: Dictionary) -> String:
	for k in ["name", "kind", "gen", "killer", "other", "season"]:
		t = t.replace("{" + k + "}", str(ctx.get(k, {"name": "the animal", "kind": "creature", "gen": "2", "killer": "It is not known how", "other": "stranger", "season": "The season"}[k])))
	return t
