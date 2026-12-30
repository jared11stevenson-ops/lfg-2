class_name Night extends RefCounted
## A night inside the walls. The lamps go out one by one. People are still outside, and something is walking. You cannot kill it. You can only get to them first.
## Whoever you reach follows you to any door that still has a light. Hold the lamp on the thing and it stops, but the oil burns. One of the voices calling is somebody you buried.
const LEN := 78.0; const REACH := 2.2
var hub: Hub; var m; var out: Array = []; var doors: Array = []; var it: Actor; var ip := Vector3.ZERO; var t := 0.0; var oil := 100.0; var lamp: OmniLight3D; var next := 9.0; var over := false; var lure := {}; var safe: Array = []; var gone: Array = []; var last := {}; var cry := 1.0; var lit := false; var bitten := 0.0; var first := {}; var pat := 0.0
func setup(h: Hub, main) -> void:
	hub = h; m = main; hub.nw = self; for x in hub.signs + hub.marks.map(func(q): return q.n): x.visible = false
	for f in hub.folk: f.a.visible = false
	for a in hub.pack: a.visible = false
	var air = hub.forest.air; for x in air.shafts: x.set_shader_parameter("col", Color(0, 0, 0, 0))
	air.base.sun_e *= 0.06; air.base.amb = float(air.base.amb) * 0.2; air.base.fog = Color("060910"); air.base.far *= 0.7; air.m = air.base.duplicate(); air._apply()
	for k: String in hub.blds:
		if not (Db.t.buildings.has(k) or k == "house") or k in ["walls", "watchtower", "well", "farm", "graveyard"] or (TownSim.lvl(k) == 0 and k != "house") or (k == "house" and House.lv() == 0): continue
		var l := OmniLight3D.new(); l.light_color = Color("ffb050"); l.light_energy = 3.4; l.omni_range = 9; hub.add_child(l); var p := hub.door(k); l.position = p + Vector3.UP * 2.0; doors.append({"k": k, "p": p, "l": l, "on": true})
	var fire := OmniLight3D.new(); fire.light_color = Color("ff9040"); fire.light_energy = 3.6; fire.omni_range = 9; hub.add_child(fire); fire.position = Vector3(2.4, 1.6, 3.0); doors.append({"k": "fire", "p": Vector3(2.4, 0, 3.0), "l": fire, "on": true}); var bf := Models.inst("bonfire"); hub.add_child(bf); bf.position = Vector3(2.4, 0, 3.0); bf.scale = Vector3.ONE * 0.5
	lamp = OmniLight3D.new(); lamp.light_color = Color("ffc878"); lamp.omni_range = 11; lamp.light_energy = 3.2; hub.add_child(lamp); var P := hub.folk.duplicate(); P.shuffle(); for f in P: f.luck = randf() * (2.0 if f.v.has("soul") else 1.0)
	P.sort_custom(func(a, b): return a.luck > b.luck)
	var n := mini(P.size(), 3 + mini(3, int(Game.s.town.day) / 12)); var a0 := randf() * TAU
	for i in n: # spread round the walls, so that you can only be at one end
		var f: Dictionary = P[i]; var an := a0 + i * TAU / n + randf_range(-0.3, 0.3); var r := randf_range(19, 26); var p := _spot(Vector3(cos(an) * r, 0, sin(an) * r * 0.8)); f.a.position = p; f.a.visible = true; out.append({"f": f, "p": p, "st": 0, "say": 0.0}); f.a.play("idle")
	it = Actor.new(); hub.add_child(it); it.setup("villager3", 1.32); for x: MeshInstance3D in it.parts: var mt := ShaderMaterial.new(); mt.shader = preload("res://shaders/shade.gdshader"); x.material_override = mt
	ip = _spot(Vector3(0, 0, -27)); it.position = ip; var N := Souls.names(); if N.is_empty(): N = ["Your mother"]
	var la := a0 + PI / n; lure = {"name": N.pick_random(), "p": _spot(Vector3(cos(la) * 23, 0, sin(la) * 18)), "on": true}; hub.pos = Vector3(0, 0, 5); hub.cp = hub.pos; Sfx.music("m_night"); Sfx.play("omen", -4)
func _spot(p: Vector3) -> Vector3: p.z = clampf(p.z, -24, 18); var c := hub.forest.push(p.x, p.z, 0.8); return Vector3(c.x, 0, c.y)
func left() -> int: return out.filter(func(o): return o.st < 2).size()
func open_doors() -> Array: return doors.filter(func(o): return o.on)
func near_door(p: Vector3) -> Dictionary:
	var b := {}; var bd := INF; for o in open_doors(): var l: float = o.p.distance_to(p); if l < bd: bd = l; b = o
	return b
func tick(d: float) -> void:
	if over: return
	t += d; var h := hub.pos; lamp.position = h + Vector3(0, 2.3, 0); var fl := 1.0 + 0.12 * sin(t * 11.0) * sin(t * 7.3); var gap := ip.distance_to(h); lit = gap < 7.5 and oil > 0; oil = maxf(0, oil - d * (7.0 if lit else 0.7)); lamp.light_energy = (0.9 + 4.2 * oil / 100.0) * fl; lamp.omni_range = 5.0 + 6.5 * oil / 100.0; bitten = maxf(0, bitten - d)
	next -= d; if next <= 0 and open_doors().size() > 1: next = lerpf(8.5, 5.5, t / LEN); _snuff()
	for o in out: if o.st < 2: _person(o, d)
	_walk(d); _lure(d); pat -= d; if pat <= 0: pat = clampf(gap / 9.0, 0.45, 2.2); if gap < 26: Sfx.play("thud%d" % (randi() % 3), -10.0 - gap * 0.5)
	if left() == 0 or t >= LEN: _end()
func _snuff() -> void: ## the furthest from you goes first. It is not being fair
	var L := open_doors(); L.sort_custom(func(a, b): return a.p.distance_to(hub.pos) > b.p.distance_to(hub.pos)); var o: Dictionary = L[0]; o.on = false; var tw := hub.create_tween(); tw.tween_property(o.l, "light_energy", 0.0, 0.5); Sfx.play("whoosh", -14)
func _person(o: Dictionary, d: float) -> void:
	var a: Actor = o.f.a; var to := Vector3.ZERO
	if o.st == 0:
		o.say -= d; if o.p.distance_to(hub.pos) < REACH + 0.6: o.st = 1; if first.is_empty(): first = o.f.v
		if o.st == 1: hub.speak(o.f, _thanks(o.f.v), 2.4); Sfx.play("pickup", -6)
		elif o.say <= 0: o.say = randf_range(4.5, 7.5); hub.speak(o.f, _call(o.f.v), 3.0)
		return
	var q := near_door(o.p); var home: bool = not q.is_empty() and q.p.distance_to(o.p) < 3.4
	if home: o.st = 2; safe.append(o.f.v); a.visible = false; Sfx.play("level", -14); m.toast("%s is in" % Souls.first(o.f.v)); return
	to = hub.pos - o.p if q.is_empty() or q.p.distance_to(o.p) > 7.5 else q.p - o.p; to.y = 0; var l := to.length()
	if l > 1.3: var s := minf(5.6, l * 3.0) * d; var c := hub.forest.push(o.p.x + to.x / l * s, o.p.z + to.z / l * s, 0.35); o.p = Vector3(c.x, 0, c.y); a.position = o.p; a.rotation.y = lerp_angle(a.rotation.y, atan2(to.x, to.z), d * 8); a.move(true, 0.9)
	else: a.move(false)
func _call(v: Dictionary) -> String: return ["Over here!", "Is that you? Say something only you'd say.", "I can't see the door.", "Please.", "It's behind the houses. It's just walking."].pick_random() if not v.has("mute") else "(she is knocking on something, slowly)"
func _thanks(v: Dictionary) -> String: return ["Don't let go of me.", "Go. Go, I'm with you.", "I knew it was you. You breathe like you.", "Is everyone in?"].pick_random() if not v.has("mute") else "(she has hold of your sleeve)"
func _walk(d: float) -> void: ## it goes to whoever is loneliest
	it.tick(d); var aim := Vector3.INF; var who := {}; var bd := INF
	for o in out: if o.st < 2: var s: float = o.p.distance_to(ip) - o.p.distance_to(hub.pos) * 0.35; if s < bd: bd = s; aim = o.p; who = o
	if aim == Vector3.INF: return
	if oil <= 0 and hub.pos.distance_to(ip) < aim.distance_to(ip): aim = hub.pos; who = {}
	var to := aim - ip; to.y = 0; var l := to.length(); var sp := lerpf(2.1, 3.5, t / LEN) * (0.0 if lit else 1.0)
	if lit: to = hub.pos - ip; it.rotation.y = lerp_angle(it.rotation.y, atan2(to.x, to.z), d * 3); it.move(false)
	elif l > 0.1: ip += to / l * sp * d; it.rotation.y = lerp_angle(it.rotation.y, atan2(to.x, to.z), d * 4); it.move(true, 0.35)
	it.position = ip # walls are nothing to it
	if l < 1.3 and not lit:
		if who.is_empty(): _touch()
		else: who.st = 3; gone.append(who.f.v); hub.speak(who.f, "...", 1.0); who.f.a.visible = false; Sfx.play("die", -4); Game.buzz(120, 0.8); m.toast("%s is not there any more" % Souls.first(who.f.v)); m.dark(0.7)
func _touch() -> void:
	if bitten > 0: return
	bitten = 6.0; Souls.toll(8); m.dark(1.0); Sfx.play("roar", -8); Game.buzz(200, 1.0); m.toast("It put its hand on your face, quite gently"); oil = 25.0; ip = _spot(ip + (ip - hub.pos).normalized() * 16.0 + Vector3(1, 0, 0))
func _lure(d: float) -> void: ## somebody you know is calling, and you know that they can't be
	if not lure.on: return
	cry -= d; if cry <= 0: cry = randf_range(6, 9); _voice(lure.p, lure.name + ": \"%s\"" % ["Over here. I'm over here.", "It's all right. I got out.", "I'm cold. Bring the lamp.", "You came. I knew that you'd come."].pick_random())
	if lure.p.distance_to(hub.pos) < 4.0: lure.on = false; ip = lure.p + (lure.p - hub.pos).normalized() * 6.0; m.dark(0.8); Sfx.play("growl", -4); m.toast("There is nobody there. There is a pair of shoes"); Souls.toll(3)
func _voice(p: Vector3, s: String) -> void: var l := Label3D.new(); l.text = s; l.font = Kit.body; l.font_size = 44; l.pixel_size = 0.0145; l.outline_size = 14; l.modulate = Color("9ab4d8"); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; hub.add_child(l); l.position = p + Vector3.UP * 2.6; var tw := l.create_tween(); tw.tween_interval(3.2); tw.tween_property(l, "modulate:a", 0.0, 0.8); tw.tween_callback(l.queue_free)
func _end() -> void:
	over = true; for o in out: if o.st < 2: (safe if o.st == 1 or randf() < 0.45 else gone).append(o.f.v)
	Night.settle(safe, gone, false); m.night_over(safe, gone)
# --- what morning finds. Used by the walk, and by staying in bed
static func settle(ok: Array, bad: Array, bed: bool) -> void:
	for v in ok: House.warm(v, 5 if not bed else 0); v.fear = minf(100, v.fear + 6)
	if not bad.is_empty() and not ok.is_empty() and not bed: Souls.t().flags.chose = int(Souls.t().day)
	for v in bad:
		if v.has("child") or v.get("soul", "") == "osie": Souls.silence(v)
		elif v.has("soul") or Game.rng.randf() < 0.7: TownSim.kill(v, "was outside when the lamps went out.")
		else: v.hurt = 3; v.health = 35.0; v.fear = 95.0; TownSim.log_("%s was found at dawn on the chapel step, barefoot, and will not say how they got there." % v.name, true)
	if bad.is_empty() and not bed: TownSim.mood(4); Souls.toll(-5)
	Game.save()
static func stay_in() -> Array: ## you did not go. [came home, did not]
	var P := TownSim.ppl().duplicate(); P.shuffle(); var n := mini(P.size() - 2, 3); var ok := []; var bad := []
	for v in P.slice(0, n): (bad if Game.rng.randf() < 0.42 * (0.6 if not Leaders.who("sheriff").is_empty() else 1.0) else ok).append(v)
	Souls.toll(8); settle(ok, bad, true); return [ok, bad]
