class_name Tale extends RefCounted
## Shows what Souls and Way decide: arrivals, scenes, deaths, burials, the walk with the lamp, the notebook. Everything waits in town.queue until it has been answered.
var m ## core/main.gd
func _init(main) -> void: m = main
static func T() -> Dictionary: return Game.s.town
static func painted(id: String) -> bool: return ResourceLoader.exists("res://assets/story/f_%s.webp" % id)
static func face(id: String, h := 300.0) -> Control:
	var p := PanelContainer.new(); var b := StyleBoxFlat.new(); b.bg_color = Color("0c0d12"); b.border_color = Color("6a5838"); b.set_border_width_all(2); b.set_content_margin_all(4); p.add_theme_stylebox_override("panel", b); var r := TextureRect.new(); r.texture = load("res://assets/story/f_%s.webp" % id) if painted(id) else null; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; r.custom_minimum_size = Vector2(h * 0.8, h); p.add_child(r); p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; p.mouse_filter = Control.MOUSE_FILTER_IGNORE; return p
func page(id: String, title: String, text: String, opts: Array, close: String, then: Callable, col := Kit.GOLD) -> void: ## a painted face, a passage, and what you can do about it. opts: [label, call, enabled]
	var tx := Kit.col([Kit.label(title, 34, col, true), Kit.rich(_it(text))], 10); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; (tx.get_child(1) as RichTextLabel).add_theme_font_size_override("normal_font_size", 24); (tx.get_child(1) as RichTextLabel).add_theme_font_size_override("italics_font_size", 24)
	var a := [Kit.row([face(id), tx], 22) if id != "" and painted(id) else tx]
	for o in opts: a.append(m._off(Kit.button(o[0], o[1], 0, true), not o[2] if o.size() > 2 else false))
	m.popup(a, 900, close if close != "" else "Not yet", then, opts.is_empty())
static func _it(s: String) -> String: var r := RegEx.create_from_string("\\*([^*]+)\\*"); return r.sub(s, "[i]$1[/i]", true)
func waiting() -> bool: return not T().queue.is_empty()
func done(q: Dictionary) -> void: T().queue.erase(q); Game.save()
func next() -> void: ## one thing at a time
	var q: Dictionary = T().queue[0]; var on := func(): m.town_next()
	match q.k:
		"cut":
			done(q); if not (q.has("once") and Story.seen(q.id)): await Story.play(m.ui, q.id)
			if m.hub: m.town_next()
		"come":
			var d := Souls.d(q.id); Sfx.play("holy", -10); page(q.id, d.come[0], d.come[1], [], "Let them in" if q.id != "tam" else "Say nothing", func(): done(q); _refresh(); m.town_next())
		"scene":
			var v := Souls.who(q.id); if v.is_empty() or int(v.get("scene", 0)) != int(q.i): done(q); m.town_next(); return
			var s: Dictionary = Souls.d(q.id).scenes[int(q.i)]; var O := []; for i in s.opts.size(): O.append([s.opts[i].label, func(): var r := Souls.choose(q, i); done(q); _refresh(); page(q.id, s.title, r, [], "Go on", on)])
			page(q.id, s.title, s.text, O, "Not now", func(): T().queue.erase(q); v.next = int(T().day) + 1; Game.save(); m.town_next())
		"visit":
			var v := Souls.prey(); if v.is_empty(): done(q); m.town_next(); return
			var th := Souls.thing(); var O := [["Sit up with them all night (1 hour)", func(): var r := Souls.sit_up(v); done(q); page(v.soul, th.name, r, [], "Sleep, if you can", on), int(T().hours) > 0], ["Let it talk, and listen", func(): var r := Souls.listen(v); done(q); _refresh(); page(v.soul, th.name, r, [], "Cover your ears", on), not Way.w().get("heard", {}).has(T().thing.k)]]
			page(v.soul, "%s, at four in the morning" % Souls.first(v), "%s\n\n\"%s\"\n\n[color=#9a9484]%s[/color]" % [Souls.fill(th.seen, v), Souls.of(v).held[clampi(int((Souls.hold(v) - 30) / 24.0), 0, 2)], "It has most of them already." if Souls.hold(v) > 75 else "There is still time. There is less than there was."], O, "Leave them be", func(): done(q); m.town_next(), Color("9ab4d8"))
		"gone":
			await Story.once(m.ui, "burial"); if m.hub == null: return
			var d := Souls.d(q.id); var how: String = d.fate if q.why == "is dead." and d.fate != "" else "%s %s" % [d.name, q.why]; Sfx.play("bell", -6); var O := []
			for i in d.bury.size(): O.append([d.bury[i].label, func(): var r := Souls.bury(q.id, i); done(q); _refresh(); page(q.id, d.name, r + "\n\n[color=#9fc8ff]Among their things there was a page. It is in the Codex.[/color]", [], "Go down the hill", on)])
			page(q.id, "You have to say something", how + "\n\nThey are all looking at you.", O, "Say nothing at all", func(): Souls.silent(q.id); done(q); _refresh(); m.town_next(), Color("c8b8a0"))
		"mute": page("osie", "Eleven", Souls.d("osie").fate, [], "Sit with her", func(): Game.s.codex["s_osie"] = int(T().day); done(q); m.town_next(), Color("9ab4d8"))
		"tell":
			var O := [["Tell her that he is alive", func(): var r := Souls.tell(true); done(q); page("maud", "Two cups", r, [], "Listen", on)], ["Say nothing, and drink the second cup", func(): var r := Souls.tell(false); done(q); page("maud", "Two cups", r, [], "Stay a while longer", on)]]
			page("maud", "Two cups", "There are two cups out. She does not look up when you come in. \"You've mud on your knees,\" says Maud. \"You've been up at the graves.\"\n\nYou have the chain in your pocket. You think of what it said in the notebook. *Mourned first.* You think: somewhere, tonight, on the far side of all those trees, there is a man of nearly thirty with his mother's eyes, and what is keeping him there is that she is sure.", O, "Not tonight", func(): done(q); m.town_next())
		"walk":
			await Story.once(m.ui, "night"); if m.hub == null: return
			page("", "The lamps are going out", "It is past the hour, and not everybody is in. You can hear them, out there between the houses, calling as quietly as they can.\n\nSomething else is out there, and it is only walking.\n\n[color=#b8b0a0]Reach them and they will follow you to any door with a light in it. Turn the lamp on the thing and it will stop, for as long as the oil lasts. You will not get to everyone.[/color]", [["Take the lamp and go out", func(): m.start_night()], ["Bar the door, and stay in", func(): done(q); var r := Night.stay_in(); _refresh(); _morning(r[0], r[1], true)]], "Look for your boots", func(): m.start_night(), Color("9ab4d8"))
		_: done(q); m.town_next()
func _refresh() -> void: if m.hub: m.hub.rebuild(); m.hub.people(); m.hub_bar()
func _morning(ok: Array, bad: Array, bed: bool) -> void:
	for q in T().queue.duplicate(): if q.k == "walk": done(q)
	var a := "Everyone is in.\n\nYou go round and count, and then you go round again and count, because the first time it was so easy." if bad.is_empty() else ("In the morning you find out who you did not get to.\n\n" + "\n".join(bad.map(func(v): return "%s." % v.name)))
	if not bad.is_empty() and not ok.is_empty() and not bed: a += "\n\nYou went the other way first. You had a reason. They all look at your face to see if you know what they know."
	if not ok.is_empty(): a += "\n\n[color=#9fe0a8]Indoors: %s.[/color]" % ", ".join(ok.map(func(v): return Souls.first(v)))
	if bed: a = ("You lay and listened to it. You will always have done that.\n\n" + a) if not bad.is_empty() else "You lay and listened to it, and in the morning they were all there, every one, and not one of them would say good morning."
	page("", "Morning", a, [], "Go out to them", func(): m.town_next(), Kit.GOLD if bad.is_empty() else Color("ff9a8a"))
func chair(g: Dictionary) -> void: ## where one of them used to be
	var d := Souls.d(g.id); var n := int(T().day) - int(g.day); page(g.id, g.name, "%s\n\n%s" % ["Day %d. %s" % [g.day, "You said: %s" % g.said if g.said != "" and g.said != "Nothing was said." else "Nothing was said."], "It was %s." % ("today" if n == 0 else ("yesterday" if n == 1 else "%d days ago" % n))], [], "Get up", Callable(), Color("c8b8a0")); if int(g.get("sat", -1)) != int(T().day): g.sat = int(T().day); Souls.toll(-2); Game.save()
func talk_rows(v: Dictionary) -> Array: ## what you can do for somebody who matters
	var o := []; if not v.has("soul"): return o
	var h := int(T().hours); var sb: Button = m._off(Kit.button("Sit with them a while (1 of your %d hours)" % h if h > 0 else "No hours left today", func(): var r := Souls.sit(v); m.hub_bar(); page(v.soul, v.name, r, [], "Go on, then", Callable()), 0, true), h <= 0); o.append(sb)
	if Souls.hold(v) >= 30 and not T().thing.is_empty() and T().thing.who == v.soul: o.append(Kit.wrap("They keep looking past you." if Souls.hold(v) < 60 else "They are hardly here at all.", 21, Color("9ab4d8"))); o.append(m._off(Kit.button("Sit up with them tonight (1 hour)", func(): var r := Souls.sit_up(v); m.hub_bar(); page(v.soul, "All night", r, [], "Sleep, if you can", Callable()), 0, true), h <= 0))
	return o
# --- the way out
static func marks(s: String, known: String) -> Control: ## the last leaf of the register. A letter you have been told is written over its mark
	var c := Control.new(); var W := 40.0; var per := 21; var L := []; var line := ""
	for w in s.split(" "):
		if line.length() + w.length() > per: L.append(line.strip_edges()); line = ""
		line += w + " "
	L.append(line.strip_edges()); c.custom_minimum_size = Vector2(per * W, L.size() * 96); c.draw.connect(func():
		for j in L.size(): for i in L[j].length():
			var ch: String = L[j][i]; if ch == " ": continue
			var o := Vector2(i * W + 8, j * 96 + 34); var n := ch.unicode_at(0) - 65; var ink := Color("2a1c14"); c.draw_line(o + Vector2(10, 0), o + Vector2(10, 44), ink, 3.0)
			for q in 5: if (n * 7 + 5) >> q & 1: var y := 6.0 + q * 8.0; c.draw_line(o + Vector2(10, y), o + Vector2(24 if q % 2 == 0 else -4, y + (5 if q % 3 == 0 else -3)), ink, 2.6)
			if ch in known: c.draw_string(Kit.bold, o + Vector2(2, -6), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("8a2a1a")))
	return c
func notebook(D: Control) -> void:
	D.add_child(Kit.label("Thorne's Notebook", 38, Color("efe3c8"), true)); D.add_child(Kit.label("The margins. The writing is yours by now, more than his.", 20, Kit.DIM)); D.add_child(Kit.page("IT ISN'T A WALL. IT'S A SUM.\n\n" + "\n\n".join(Way.margin())))
	if Way.has("rung"): var p := PanelContainer.new(); var b := Kit.plate("paper", 44, 60); p.add_theme_stylebox_override("panel", b); p.add_child(marks(Way.TEXT, Way.known())); D.add_child(p)
func room(B: Control, k: String) -> void: ## what else a place is for, once you know
	match k:
		"well": if Way.can_knock(): _knocker(B)
		"stage": if Way.can_ring(): _bells(B)
		"graveyard":
			for g in T().graves: B.add_child(Kit.wrap("%s. Day %d." % [g.name, g.day], 22, Color("e8d0a8")))
			if Way.can_dig(): B.add_child(Kit.label("The old stones", 25, Kit.GOLD, true)); B.add_child(Kit.wrap("Somebody here was written out while they still walked. You have a spade.", 21, Kit.DIM)); var g := GridContainer.new(); g.columns = 2; B.add_child(g); for i in Way.STONES.size(): var b := Kit.button("%s, %s" % [Way.STONES[i][0].capitalize(), Way.STONES[i][1]], func(): _dig(i), 330); b.add_theme_font_size_override("font_size", 20); g.add_child(b)
			if Way.ready(): B.add_child(Kit.label("One more", 25, Kit.GOLD, true)); B.add_child(Kit.wrap("There is room at the end of the row.", 21, Kit.DIM)); B.add_child(Kit.button("Dig one with your own name on it", _own, 0, true))
func _dig(i: int) -> void: page("", "Dig up %s?" % Way.STONES[i][0].capitalize(), "Nobody is looking. That does not help as much as you would think.", [["Dig", func(): var r := Way.dig(i); m.again(); page("", Way.STONES[i][0].capitalize(), r, [], "Climb out", func(): if waiting() and Way.has("dug") and T().queue[0].k == "cut": m.close_panel(); m.town_next())]], "Leave them be", Callable())
func _own() -> void:
	var L := Way.mourners(); var O := []; for v in L.slice(0, 5): O.append([v.name, func(): _bury_me(v)])
	page("", "Who would it break?", "It cannot be a trick between friends. It knows the difference. One of them has to find you cold, and carry you up the hill, and mean it, with the whole of their heart. And they must never be told; because if you tell them, you will be back by supper.\n\n" + ("You go through them all in your mind. You are looking for the one who would never get over it." if not L.is_empty() else "You go through them all. There is nobody yet who would never get over it. You are surprised by how much you mind."), O, "Put the spade back", Callable(), Color("9ab4d8"))
func _bury_me(v: Dictionary) -> void:
	Way.die(v); await Story.play(m.ui, "funeral"); if m.hub: _refresh(); m.close_panel(); page(v.get("soul", ""), "The lid", "It is %s who does the nails. You can tell, because they stop after every one.\n\nWhen it has been quiet for a long time, you push. The earth is not deep. They could not bear to make it deep.\n\nThe road will know by morning. Take it, any forest at all, and when it is quiet, go and look." % Souls.first(v), [], "Get up", Callable())
var _g: Array = []; var _n := 0; var _tk := 0
func _knocker(B: Control) -> void:
	_g = []; _n = 0; B.add_child(Kit.wrap("There is a wooden lid. The wood in the middle is worn pale, about the size of a fist.", 21, Kit.DIM)); var dots := Kit.label(" ", 30, Kit.GOLD, true); var show := func(): dots.text = "    ".join((_g + ([_n] if _n > 0 else [])).map(func(x): return "•".repeat(int(x)))) + " "
	var b := Kit.button("Knock", func():
		_n += 1; _tk += 1; var me := _tk; Sfx.play("thud%d" % (_n % 3), 4, 0.03, 0); Game.buzz(20, 0.5); show.call(); await m.get_tree().create_timer(1.15).timeout
		if me != _tk or not is_instance_valid(dots): return
		_g.append(_n); _n = 0; show.call(); Sfx.play("whoosh", -22); if _g.size() < 3: return
		var g := _g; _g = []; await m.get_tree().create_timer(0.8).timeout
		if not is_instance_valid(dots): return
		if not Way.knock(g): dots.text = "Nothing."; Sfx.play("whoosh", -14); return
		dots.text = " "; await answer(dots)
		if is_instance_valid(dots): m.again()
		page("", "It knocks back", "Not from under the lid. From under the ground you are standing on, and from under the chapel, and, very faintly, from the direction of the trees.\n\nFive of them, up and down, and then nothing. It goes up at the end.\n\nIt isn't angry. It has been asked a civil question, for the first time in years, and it would like to be asked another.", [], "Step off the lid", Callable(), Color("9ab4d8")), 0, true); b.custom_minimum_size.y = 84; B.add_child(b); B.add_child(dots)
const PITCH := [0.67, 0.75, 0.84, 1.0, 1.12]; const COLS := ["8fa8d8", "9ad0b0", "e8d080", "e8a060", "e87a70"]
func chime(i: int) -> void: var p := AudioStreamPlayer.new(); p.stream = Sfx._get_stream("bell"); p.pitch_scale = PITCH[i] * 1.35; p.volume_db = -6; m.add_child(p); p.play(); p.finished.connect(p.queue_free)
func answer(l: Label) -> void: ## what it played, heard and seen: a place on the line for each note
	for i in Way.w().tune:
		if not is_instance_valid(l): return
		l.text = "  ".join(range(5).map(func(q): return "●" if q == int(i) else "·")); l.add_theme_color_override("font_color", Color(COLS[int(i)])); chime(int(i)); Game.buzz(40, 0.7); await m.get_tree().create_timer(0.95).timeout
func _bells(B: Control) -> void:
	_g = []; B.add_child(Kit.wrap("Five hand bells on a rail, low to high. Nobody remembers bringing them.", 21, Kit.DIM)); var said := Kit.label(" ", 30, Kit.GOLD, true); var r := Kit.row([], 10)
	for i in 5: var b := Kit.button("%d" % (i + 1), func():
		chime(i); _g.append(i); said.text = "  ".join(_g.map(func(x): return "%d" % (x + 1))); if _g.size() < 5: return
		var g := _g; _g = []; await m.get_tree().create_timer(0.9).timeout
		if not is_instance_valid(said): return
		if Way.ring(g): m.again(); page("jonah" if not Souls.who("jonah").is_empty() else "", "Everybody stops", "You play it back, the same five. It is only manners.\n\nA man in the square stops walking. So does a woman with a basket. So, you see, does every single person in Ashwick, in the middle of whatever it was, with their heads a little on one side. And then they go on. None of them knows that it happened.\n\nIn the chapel, the parish register is lying open. It has been turned to the last leaf, the one that had been gummed down. There is one line on it. It is not in letters.", [], "Read it", Callable(), Color("9ab4d8"))
		else: said.text = "Nothing answers."; Sfx.play("whoosh", -16), 96, true); b.custom_minimum_size.y = 90; r.add_child(b); b.add_theme_color_override("font_color", Color(COLS[i]))
	B.add_child(r); B.add_child(said); var ag := Kit.button("Listen to the well again", func(): answer(said), 330); B.add_child(ag)
