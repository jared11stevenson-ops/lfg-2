class_name Way
## The way out, as far as anybody has got. Nothing in the game says that this is here: no marker, no list. Only what people let slip, and Thorne's notebook.
## 1 the notebook  2 a stake in every forest  3 knock on the well  4 answer it on the bells  5 what the three things know, and the page it opens
## 6 the grave with nobody in it  7 the ferryman's last penny  8 a hand on the gate while they push  9 the milestone, far out  10 be mourned  11 the straight road
## It does not let the player go. See LORE_BIBLE.md, "The one who left". The numbers change with every Ashwick.
const ROAD := ["pines", "marsh", "ashen"] ## the order in Osie's drawing: a tree, a wave, a flame
const TEXT := "HE WAS WRITTEN OUT WHILE HE STILL WALKED"
const STONES := [["ELIZA COBB", "aged 4"], ["R. PELL", "of the west tower"], ["AMOS TULL", "lamplighter"], ["TAM PELL", "aged 19, drowned"], ["THE PIKE BOY", "one day"], ["JOHN SAYLE", "aged 60"], ["T. GOODE", "founder's man"], ["A STRANGER", "already walking"]]
static func t() -> Dictionary: return Game.s.town
static func w() -> Dictionary: return Game.s.town.way
static func on() -> bool: return Game.s.has("town") and w().has("note")
static func has(k: String) -> bool: return w().has(k)
static func start() -> void: ## the notebook is yours
	if has("note"): return
	var r := Game.rng; w().note = int(t().day); w().n = {}; w().got = {}; w().tune = []; w().heard = w().get("heard", {})
	for k in ROAD: w().n[k] = 2 + r.randi() % 5
	while w().n.marsh == w().n.pines: w().n.marsh = 2 + r.randi() % 5
	for i in 5: w().tune.append(r.randi() % 5)
	if w().tune.count(w().tune[0]) == 5: w().tune[2] = (int(w().tune[0]) + 2) % 5
	page("w01"); Souls.push({"k": "cut", "id": "note"})
static func page(k: String) -> bool: ## a page for the Codex. True the first time
	if Game.s.codex.has(k): return false
	Game.s.codex[k] = int(t().day); return true
static func hear(k: String) -> void: w().get_or_add("heard", {})[k] = 1; page({"caller": "w05", "grey": "w06", "counter": "w07"}[k])
# --- 2 the stakes
static func wants_stake(b: String) -> bool: return on() and b in ROAD and not w().got.has(b)
static func stake(b: String) -> String:
	w().got[b] = 1; page({"pines": "w02", "marsh": "w03", "ashen": "w04"}[b]); var c := int(w().n[b]); return "E.S., and a T with a crooked bar. Under them, %s notches" % ["no", "one", "two", "three", "four", "five", "six", "seven"][c]
static func stakes() -> bool: return on() and ROAD.all(func(k): return w().got.has(k))
# --- 3 the well
static func can_knock() -> bool: return on() and not has("knock")
static func knock(g: Array) -> bool: ## three groups, in the order the road goes
	if not stakes() or g.size() != 3: return false
	for i in 3: if int(g[i]) != int(w().n[ROAD[i]]): return false
	w().knock = int(t().day); page("w08"); Souls.toll(4); Game.save(); return true
# --- 4 the bells
static func can_ring() -> bool: return has("knock") and not has("rung")
static func ring(g: Array) -> bool:
	if g.size() != 5 or not can_ring(): return false
	for i in 5: if int(g[i]) != int(w().tune[i]): return false
	w().rung = int(t().day); page("w09"); Game.save(); return true
# --- 5 the last leaf of the register
static func known() -> String: ## the letters you can read by now
	var o := ""; for k in w().get("heard", {}): o += Db.t.things[k].letters
	return o.to_upper()
static func readable() -> bool: var n := known(); return has("rung") and range(TEXT.length()).all(func(i): return TEXT[i] == " " or TEXT[i] in n)
# --- 6 the stone
static func can_dig() -> bool: return has("rung") and not has("dug")
static func dig(i: int) -> String:
	if STONES[i][0] == "TAM PELL": w().dug = int(t().day); page("w10"); Souls.toll(5); Souls.push({"k": "cut", "id": "box"}); Souls.t().flags.box = int(t().day); Game.save(); return "The box comes up light.\n\nThere is a pair of boots in it, stuffed with newspaper so that they would keep their shape. Under the boots there is a surveyor's chain, which she did not put there, and which is wet. Nobody has ever been in this grave. And you are standing in it, in the rain, with a dead boy's boots in your hands, thinking: *good for you. Oh, good for you.*\n\nWedged in the last link of the chain there is a penny's worth of torn paper. FARE, it says. ASK THE FERRYMAN WHO PAID."
	w().wrong = int(w().get("wrong", 0)) + 1; Souls.toll(9); TownSim.mood(-3); Game.save(); return "There was somebody in it.\n\nYou stand there for longer than you need to. You say you're sorry, and you say it out loud, and you use the name on the stone. Then you put it all back the way it was, and you do the top as neatly as you can, and on the way down the hill nobody looks at your hands."
# --- 7 to 9, out in the world
static func ferry() -> String:
	if not has("dug") or has("ferry"): return ""
	w().ferry = int(t().day); page("w11"); return "That one paid me to go the other way"
static func gate() -> bool:
	if not on() or has("gate"): return false
	w().gate = int(t().day); page("w13"); return true
static func mile() -> bool:
	if not on() or has("mile"): return false
	w().mile = int(t().day); page("w14"); return true
# --- 10 and 11
static func ready() -> bool: return readable() and has("dug") and has("ferry") and has("gate") and has("mile") and not has("grave")
static func mourners() -> Array: ## it has to be somebody it would break
	return TownSim.ppl().filter(func(v): return House.close(v) >= 60 and not v.has("mute"))
static func die(v: Dictionary) -> void: w().grave = v.id; Souls.toll(12); v.sanity = maxf(0, v.sanity - 30); page("w15"); Game.save()
static func road_open() -> bool: return has("grave") and not has("done")
static func walk() -> void: ## as far as anybody has got. For now
	w().done = int(t().day); page("w12"); var v := TownEvents.who(w().grave); if not v.is_empty(): v.close = maxf(30.0, House.close(v) - 25); v.sanity = 45.0; TownSim.log_("%s has laid you a place, and sat down across from it, and cannot look at you." % v.name)
	TownSim.log_("You were buried on a Tuesday and back by dusk. Nobody has asked you what you saw."); Souls.toll(-30); Game.save()
# --- what is written in the margins: only what you have done, in the hand of somebody who is thinking
static func margin() -> Array:
	var o := []; var W := w(); if not on(): return o
	var c := 0; for k in ROAD: if W.got.has(k): c += 1; o.append("%s. A stake. %s notches." % [Db.t.biomes[k].name, ["", "One", "Two", "Three", "Four", "Five", "Six", "Seven"][int(W.n[k])]])
	if c == 0: o.append("He says that there are marks. One to a forest. He says you don't see them until it's quiet.")
	elif c < 3 or not Souls.flag("order") and not has("knock"): o.append("Notches. A sum? A tune? Does it matter what order?")
	elif not has("knock"): o.append("A tree, a wave, a flame. And a hand on the lid.")
	if has("knock") and not has("rung"): o.append("It knocked back. Five, and it wanted something. You'd want bells for it.")
	if has("rung"):
		o.append("The last leaf of the register: \"%s\"" % read()); var h: int = W.get("heard", {}).size()
		if h < 3: o.append("Whoever wrote that wrote it in marks. There are things that know how to read them. I don't like to think what they'd want for it.")
		if not has("dug"): o.append("Who?")
	if has("dug") and not has("ferry"): o.append("Somebody paid a fare. The ferryman would know. The ferryman would have to be made to stop first.")
	if not has("gate") and (Souls.flag("gate") or has("dug")): o.append("The gate opens outward. Put a hand on it on a night with drums. Don't fight. Just put a hand on it.")
	if has("ferry") and not has("mile"): o.append("He walked past the milestone. You can only walk past it if you don't turn in at the gate. Three forests, he said, and look down.")
	if ready(): o.append("Oh.\n\nOh, no. I see how it's done.\n\nSomebody would have to put me in the ground.")
	if road_open(): o.append("They have put you in the ground. So don't stand about. It will not stay straight for long.")
	if has("done"): o.append("In and out ought to come to nothing. I come to seven, he says, and one left over. Seven what?")
	return o
static func read() -> String:
	var n := known(); var o := ""
	for c in TEXT: o += c if c == " " or c in n else "·"
	return o
