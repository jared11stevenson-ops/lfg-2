class_name Boss extends CharacterBody3D
## Three bosses, one rule: the shield is public approval. Hijack a relay and it collapses until the next phase.
const T := {
	"ballast": {"name": "BALLAST", "sub": "THE WEIGHT OF THE WORLD, HANDLED", "hp": 1500.0, "h": 2.55, "r": .75, "col": Color(1, .5, .12)},
	"glasswing": {"name": "GLASSWING", "sub": "HONESTY YOU CAN SEE THROUGH", "hp": 1350.0, "h": 1.9, "r": .4, "col": Color(.35, .95, 1)},
	"marquee": {"name": "MARQUEE", "sub": "97% OF YOU CAN'T BE WRONG", "hp": 1650.0, "h": 2.02, "r": .42, "col": Color(1, .72, .28)}}
const LINES := {
	"ballast": {"break": ["My numbers. What did you do to my numbers?", "They used to CHANT.", "I was only standing where they told me to stand!"], "surge": ["Still sixty percent. Sixty percent is a landslide.", "Somebody out there still loves me."]},
	"glasswing": {"break": ["That file is sealed. I paid for it to be sealed.", "Thirty others. You think I don't know their names?", "Stop reading. Stop READING it."], "surge": ["Smile. Reset. Going again.", "They'll forgive me. I have a very forgivable face."]},
	"marquee": {"break": ["Cut the feed. CUT the - why are we still live?", "They're booing. Do you hear that? Nobody boos me.", "Without them I'm just a man in a jacket."], "surge": ["Applause sign. Now. Louder.", "You see? They always come back."]}}
var type := "ballast"; var d: Dictionary; var h: Humanoid; var hp := 1.0; var mhp := 1.0; var shield := 1.0; var up := true; var phase := 0; var dead := false; var alert := true; var stagger := 0.0; var act := ""; var at := 0.0; var cool := 2.5; var last := ""; var sm: ShaderMaterial; var bubble: MeshInstance3D; var hitf := 0.0; var active := false; var n := 0; var goal := Vector3.ZERO; var re := 0.0; var agent: NavigationAgent3D; var arena := Vector3.ZERO; var arad := 18.0; var wings: Array = []; var dv := Vector3.ZERO; var did := false; var decoys: Array = []; var alt := 0.0; var light: OmniLight3D; var aware := 1.0; var stage := -1
func _ready() -> void:
	floor_max_angle = deg_to_rad(63); d = T[type]; collision_layer = 4; collision_mask = 1; hp = d.hp * Game.diff(.75, 1.0, 1.3); mhp = hp; var s := CollisionShape3D.new(); var c := CapsuleShape3D.new(); c.radius = d.r; c.height = d.h; s.shape = c; s.position.y = d.h * .5; add_child(s)
	h = Humanoid.new().setup(type); add_child(h); h.param("wet", Game.level.wetness); h.footstep.connect(func() -> void: Audio.at("slam" if type == "ballast" else "step1", global_position, -12 if type == "ballast" else -5); if type == "ballast": Game.shake(.07))
	agent = NavigationAgent3D.new(); agent.path_desired_distance = .8; add_child(agent)
	bubble = MeshInstance3D.new(); var m := SphereMesh.new(); m.radius = d.h * .62; m.height = d.h * 1.24; bubble.mesh = m; bubble.position.y = d.h * .52; sm = ShaderMaterial.new(); sm.shader = load("res://shaders/shield.gdshader"); sm.set_shader_parameter("color", Vector3(d.col.r, d.col.g, d.col.b)); bubble.material_override = sm; bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(bubble)
	light = OmniLight3D.new(); light.light_color = d.col; light.light_energy = 2.5; light.omni_range = 7; light.position.y = d.h * .7; add_child(light)
	if type == "glasswing": _wings()
func _wings() -> void:
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(.45, .85, .95, .42); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.roughness = .03; gm.metallic = .4; gm.cull_mode = BaseMaterial3D.CULL_DISABLED; gm.emission_enabled = true; gm.emission = Color(.15, .7, .85); gm.emission_energy_multiplier = .7; gm.rim_enabled = true
	for g in [-1, 1]:
		var w := Node3D.new(); w.position = Vector3(g * .06, 1.42, .15); add_child(w); wings.append(w)
		for i in 9: var sh := MeshInstance3D.new(); var p := PrismMesh.new(); var L := 1.55 - i * .12; p.size = Vector3(.24 - i * .008, L, .018); sh.mesh = p; sh.material_override = gm; var a: float = g * (-.35 - i * .24); sh.rotation = Vector3(.12, g * .25, a); sh.position = Vector3(-sin(a), cos(a), 0) * (L * .5 + .22) + Vector3(0, 0, i * .02); w.add_child(sh)
func is_head(p: Vector3) -> bool: return p.y > global_position.y + d.h * .86
func can_takedown() -> bool: return false
func hear(_p: Vector3) -> void: pass
func go_alert(_c := true) -> void: pass
func say(k: String) -> void: var l: Array = LINES[type][k]; Game.say(d.name, l[mini(phase, l.size() - 1)])
func hurt(dm: float, from: Vector3, p := Vector3.ZERO, k := "gun") -> void:
	if dead or not active: return
	hitf = 1
	if up:
		Audio.at("shield", p, -4); Fx.burst(p, (from - p).normalized(), d.col, 6, 5, .02, .25); shield -= dm / mhp * .05
		if k == "feedback": shield -= .22
		if shield <= 0: collapse()
		return
	Fx.blood(p, (from - p).normalized()); Audio.at("hit", p, -5); h.hit_flash(); hp -= dm * (1.35 if stagger > 0 else 1.0); var gate := mhp * (2 - phase) / 3.0
	if hp <= gate:
		hp = maxf(gate, 0); if phase >= 2: die(from); return
		phase += 1; up = true; shield = 1; stagger = 0; act = "surge"; at = 0; Audio.ui("applause"); say("surge"); Fx.ring(global_position + Vector3.UP, d.col, 9, .8); Game.shake(.5); Game.level.boss_phase(phase)
		if global_position.distance_to(Game.player.global_position) < 5: Game.player.ext += (Game.player.global_position - global_position).normalized() * 12
func collapse() -> void: ## a relay was hijacked (or enough Feedback landed)
	if not up or dead: return
	up = false; shield = 0; stagger = 4.0; act = ""; cool = 1.2; Audio.at("glass", global_position, 6); Audio.ui("stinger", -6); Fx.burst(global_position + Vector3.UP * 1.3, Vector3.UP, d.col, 70, 11, .06, 1.0); Fx.ring(global_position + Vector3.UP, d.col, 7); Game.shake(.6); Game.hitstop(.12); say("break")
	for x in decoys: if is_instance_valid(x): x.queue_free()
	decoys.clear(); h.rest_hands()
func die(from: Vector3) -> void:
	dead = true; collision_layer = 0; bubble.visible = false; for w in wings: w.visible = false; Fx.burst(global_position + Vector3.UP * 1.4, Vector3.UP, d.col, 90, 12, .06, 1.4) if w == wings[0] else null
	for x in decoys: if is_instance_valid(x): x.queue_free()
	light.queue_free(); h.fly = false; var dir := (global_position - from); dir.y = 0; h.die(dir.normalized() * 3 + Vector3.UP * 2, Game.level.floor_at(global_position)); Game.hitstop(.35); Game.shake(.9); Audio.ui("stinger"); Game.level.boss_dead(self)
func pick(o: Array) -> String: o.erase(last); var r: String = o.pick_random(); last = r; return r
func begin(a: String) -> void: act = a; at = 0; n = 0; did = false
func finish(c := 1.4) -> void: act = ""; cool = c * (1.0 - phase * .16) * Game.diff(1.35, 1, .75); h.rest_hands(); h.lean = 0
func face(v: Vector3, dt: float, k := 6.0) -> void: if Vector2(v.x, v.z).length() > .05: rotation.y = lerp_angle(rotation.y, atan2(-v.x, -v.z), 1 - exp(-dt * k))
func walk(to: Vector3, sp: float, dt: float) -> void:
	var v := Vector3.ZERO
	if Vector2(to.x - global_position.x, to.z - global_position.z).length() > 1: agent.target_position = to; var q := agent.get_next_path_position() - global_position; q.y = 0; v = q.normalized() * sp
	velocity.x = lerpf(velocity.x, v.x, 1 - exp(-dt * 5)); velocity.z = lerpf(velocity.z, v.z, 1 - exp(-dt * 5))
func _physics_process(dt: float) -> void:
	hitf = maxf(0, hitf - dt * 6); sm.set_shader_parameter("hit", hitf); var vis := lerpf(float(sm.get_shader_parameter("amount") if sm.get_shader_parameter("amount") != null else 1.0), (.35 + .65 * shield) if up else 0.0, 1 - exp(-dt * 8)); sm.set_shader_parameter("amount", vis); bubble.visible = vis > .02 and not dead
	if dead: return
	var p: Player = Game.player; if not is_instance_valid(p): return
	var to := p.global_position - global_position; h.aim_dir = (p.eye() - global_position - Vector3.UP * d.h * .8).normalized(); h.velocity = velocity; stagger = maxf(0, stagger - dt); h.stagger = stagger if not h.fly else 0.0
	for i in wings.size(): wings[i].rotation.y = (-1 if i == 0 else 1) * (sin(Time.get_ticks_msec() * .001 * (9 if h.fly else 2)) * (.35 if h.fly else .06) + (.2 if h.fly else -.55)); wings[i].rotation.x = 0.0 if h.fly else .25
	if not active or p.dead: velocity.x = 0; velocity.z = 0; if type != "glasswing": velocity.y -= 19 * dt; move_and_slide()
	if not active or p.dead: return
	at += dt; cool -= dt
	if type == "glasswing": _glass(dt, p, to)
	else:
		velocity.y -= 19 * dt
		if stagger > 0: velocity.x *= .9; velocity.z *= .9
		elif act == "surge":
			velocity.x = 0; velocity.z = 0; h.pose_hands(Vector3(-.7, .45, -.1), Vector3(.7, .45, -.1))
			if at > 1.6: finish(.4)
		elif type == "ballast": _ballast(dt, p, to)
		else: _marquee(dt, p, to)
	move_and_slide()
func _ballast(dt: float, p: Player, to: Vector3) -> void:
	var dist := to.length(); if act != "charge": face(to, dt)
	match act:
		"":
			walk(p.global_position, 2.6 + phase * .5, dt); if cool <= 0: begin("slam" if dist < 5.5 and last != "slam" else pick(["throw", "well", "charge", "slam"]))
		"slam":
			velocity.x *= .8; velocity.z *= .8; h.pose_hands(Vector3(-.22, .85, -.1), Vector3(.22, .85, -.1)) if at < .75 else h.pose_hands(Vector3(-.2, -.45, -.5), Vector3(.2, -.45, -.5)); h.lean = 0.0 if at < .75 else .6
			if at > .85 and not did: did = true; n += 1; Hazard.fire("ring", global_position + Vector3.UP * .1, {"dmg": 24.0, "radius": 15.0, "speed": 10.0 + phase, "color": d.col}); Audio.at("slam", global_position, 6); Game.shake(.6); Fx.smoke(global_position, Color(.3, .28, .26, .6), 14, 2.2, 1.6, 4)
			if at > 1.35: if n <= phase: at = .2; did = false
			else: finish()
		"throw":
			velocity.x *= .8; velocity.z *= .8; h.pose_hands(Vector3(-.5, .8, 0), Vector3(.5, .8, 0)) if at < 1 else h.pose_hands(Vector3(-.2, .1, -.7), Vector3(.2, .1, -.7))
			if at > 1 and not did: did = true; n += 1; var lead := p.global_position + p.velocity * .8; lead.y = p.global_position.y; Hazard.fire("lob", global_position + Vector3.UP * 3.4, {"target": lead, "delay": 1.25, "dmg": 34.0, "radius": 4.2, "life": 3.0}); Audio.at("whoosh", global_position, 5)
			if at > 1.4: if n <= phase: at = .55; did = false
			else: finish()
		"well":
			velocity.x *= .8; velocity.z *= .8; h.pose_hands(Vector3(-.15, .1, -.75), Vector3(.15, .1, -.75)); if at > .6 and not did: did = true; Hazard.fire("well", p.global_position + p.velocity * .4 + Vector3.UP * 1.1, {"dmg": 26.0, "radius": 8.0, "life": 4.0, "color": d.col})
			if at > 1.2: finish(.7)
		"charge":
			if at < .8: velocity.x = 0; velocity.z = 0; face(to, dt, 12); h.lean = .5; h.pose_hands(Vector3(-.4, -.2, -.1), Vector3(.4, -.2, -.1)); dv = Vector3(to.x, 0, to.z).normalized() * 15; did = false
			else: velocity.x = dv.x; velocity.z = dv.z; h.lean = .5; if not did and dist < 2.1: did = true; p.hurt(28, global_position); p.ext += dv * .9; Audio.at("takedown", global_position, 4)
			if at > 1.75 or (at > .95 and is_on_wall()): if is_on_wall(): stagger = 1.6 if not up else .8; Game.shake(.6); Audio.at("slam", global_position, 5)
			if at > 1.75 or (at > .95 and is_on_wall()): finish()
func _glass(dt: float, p: Player, to: Vector3) -> void:
	var fl := Game.level.floor_at(global_position) as float; var grounded := stagger > 0; h.fly = not grounded; face(to, dt)
	alt = 0.0 if grounded else (.4 if act == "dive" and at > .7 else 4.2 + sin(at) * .4)
	velocity.y = clampf((fl + alt - global_position.y) * 5, -14, 8)
	if grounded: velocity.x *= .9; velocity.z *= .9; h.rest_hands(); return
	if act != "dive":
		re -= dt; if re <= 0: re = randf_range(1.5, 2.8); var a := randf() * TAU; goal = p.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(7, 11); goal = arena + (goal - arena).limit_length(arad - 2)
		var v := (goal - global_position); v.y = 0; v = v.limit_length(1) * (5 + phase); velocity.x = lerpf(velocity.x, v.x, 1 - exp(-dt * 3)); velocity.z = lerpf(velocity.z, v.z, 1 - exp(-dt * 3))
	var ch := global_position + Vector3.UP * 1.3
	match act:
		"": if cool <= 0: begin(pick(["fan", "rain", "dive"]))
		"surge": h.pose_hands(Vector3(-.7, .4, -.1), Vector3(.7, .4, -.1)); if at > 1.4: finish(.3)
		"fan":
			h.pose_hands(Vector3(-.65, .2, -.2), Vector3(.65, .2, -.2)) if at < .55 else h.pose_hands(Vector3(-.1, .1, -.6), Vector3(.1, .1, -.6))
			if at > .6 and not did:
				did = true; n += 1; var b := (p.eye() - Vector3.UP * .3 - ch).normalized(); Audio.at("glass", ch, -2)
				for i in range(-3 - phase, 4 + phase): Hazard.fire("shard", ch, {"vel": b.rotated(Vector3.UP, i * .13) * 19, "dmg": 13.0, "color": d.col})
			if at > .95: if n <= phase + 1: at = .25; did = false
			else: finish()
		"rain":
			h.pose_hands(Vector3(-.2, .7, -.1), Vector3(.2, .7, -.1)); if at > .5 + n * (.24 - phase * .04):
				n += 1; var q := p.global_position + p.velocity * .5 + Vector3(randf_range(-2.4, 2.4), .1, randf_range(-2.4, 2.4)); Hazard.fire("warn", q, {"radius": 1.3, "delay": .75}); var tm := get_tree().create_timer(.45, false); tm.timeout.connect(func() -> void: if is_instance_valid(Game.level) and not dead: Hazard.fire("shard", q + Vector3.UP * 9, {"vel": Vector3.DOWN * 30, "dmg": 16.0, "color": d.col}); Audio.at("glass", q, -8))
			if n > 9 + phase * 3: finish()
		"dive":
			if at < .7:
				velocity.x *= .85; velocity.z *= .85; dv = to; dv.y = 0; dv = dv.normalized() * 21; h.pose_hands(Vector3(-.5, .3, .3), Vector3(.5, .3, .3))
				if not did: did = true; Hazard.fire("warn", p.global_position + Vector3.UP * .1, {"radius": 1.8, "delay": .7}); Audio.at("dash", ch)
			else:
				velocity.x = dv.x; velocity.z = dv.z; h.pose_hands(Vector3(-.1, 0, -.75), Vector3(.1, 0, -.75)); if n == 0 and to.length() < 1.9: n = 1; p.hurt(24, global_position); Audio.at("glass", ch)
				if at > 1.45 or is_on_wall(): finish(1.0)
func _marquee(dt: float, p: Player, to: Vector3) -> void:
	var dist := to.length(); face(to, dt); var ch := global_position + Vector3.UP * 1.45
	match act:
		"":
			re -= dt; if re <= 0: re = randf_range(1.2, 2.4); var a := randf() * TAU; goal = arena + (p.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(6, 10) - arena).limit_length(arad - 2)
			walk(goal, 3.6 + phase * .5, dt); if cool <= 0: begin("strike" if dist < 3 else pick(["bolts", "spots", "encore", "blink"] if phase > 0 else ["bolts", "spots", "blink"]))
		"strike":
			velocity.x *= .7; velocity.z *= .7; h.pose_hands(Vector3(-.4, .3, .1), Vector3(.5, .4, .2)) if at < .4 else h.pose_hands(Vector3(-.1, 0, -.7), Vector3(.1, .1, -.75)); if at > .45 and not did: did = true; Hazard.fire("ring", global_position + Vector3.UP * .1, {"dmg": 20.0, "radius": 7.0, "speed": 14.0, "color": d.col}); Audio.at("slam", global_position)
			if at > .9: finish(.8)
		"bolts":
			velocity.x *= .85; velocity.z *= .85; h.pose_hands(Vector3(-.5, .1, -.1), Vector3(.12, .16, -.72)); if at > .5 + n * .13: n += 1; Hazard.fire("bolt", ch - global_basis.z * .8, {"vel": ((p.eye() + p.velocity * .22 - Vector3.UP * .25 - ch).normalized() + Vector3(randf_range(-.05, .05), randf_range(-.02, .03), randf_range(-.05, .05))) * 25, "dmg": 8.0, "color": d.col}); Audio.at("zap", ch, -10)
			if n > 7 + phase * 2: finish()
		"spots":
			velocity.x *= .85; velocity.z *= .85; h.pose_hands(Vector3(-.6, .75, -.1), Vector3(.6, .75, -.1)); if not did and at > .5: did = true; Audio.ui("applause", -8)
			if did and n == 0:
				n = 1; Hazard.fire("spot", p.global_position + Vector3(4, 0, 0), {"radius": 2.0, "speed": 2.2 + phase * .2, "dmg": 16.0, "life": 6.0, "color": Color(1, .85, .55)})
				for i in 1 + mini(phase, 1): Hazard.fire("spot", arena, {"radius": 2.2, "speed": .75, "orbit": Vector3(i * PI, 8, 4), "target": arena, "dmg": 16.0, "life": 6.0, "color": Color(1, .6, .3)})
			if at > 1.3: finish(1.2)
		"encore":
			if not did:
				did = true; Audio.ui("applause", -4); Game.say("MARQUEE", "Encore.", 1.4)
				for i in 2: var x := Decoy.new(); var a := i * PI + randf(); Game.level.add_child(x); x.global_position = NavigationServer3D.map_get_closest_point(agent.get_navigation_map(), p.global_position + Vector3(cos(a), 0, sin(a)) * 8); decoys.append(x); Game.level.enemies.append(x)
			h.pose_hands(Vector3(-.7, .1, -.1), Vector3(.7, .1, -.1)); if at > .9: finish(1.6)
		"blink": if not did: did = true; Fx.burst(ch, Vector3.UP, d.col, 40, 7, .05, .6); Fx.light(ch, d.col, 9, 12, .3); var a := randf() * TAU; global_position = NavigationServer3D.map_get_closest_point(agent.get_navigation_map(), arena + (p.global_position + Vector3(cos(a), 0, sin(a)) * 7 - arena).limit_length(arad - 3)); Fx.burst(global_position + Vector3.UP, Vector3.UP, d.col, 40, 7, .05, .6); Audio.at("dash", ch); finish(.25)
class Decoy extends CharacterBody3D: ## holographic double, dies in one hit
	var dead := false; var alert := true; var stagger := 0.0; var h: Humanoid; var cd := randf_range(1, 2); var t := 0.0; var d := {"h": 2.0}; var aware := 1.0; var stage := -2; var type := "decoy"; var hp := 1.0; var mhp := 1.0
	func _ready() -> void: collision_layer = 4; collision_mask = 1; var s := CollisionShape3D.new(); var c := CapsuleShape3D.new(); c.radius = .4; c.height = 2; s.shape = c; s.position.y = 1; add_child(s); h = Humanoid.new().setup("marquee"); add_child(h); h.param("holo", .6); h.pose_hands(Vector3(-.5, .1, -.1), Vector3(.12, .16, -.72))
	func can_takedown() -> bool: return true
	func hear(_p: Vector3) -> void: pass
	func go_alert(_c := true) -> void: pass
	func hurt(_a: float, _b: Vector3, _c := Vector3.ZERO, _d := "") -> void:
		if dead: return
		dead = true; Fx.burst(global_position + Vector3.UP, Vector3.UP, Color(1, .7, .3), 40, 6, .04, .7); Audio.at("glass", global_position, -4); queue_free()
	func _physics_process(dt: float) -> void:
		var p: Player = Game.player; if not is_instance_valid(p) or p.dead: return
		t += dt; cd -= dt; var to := p.global_position - global_position; rotation.y = atan2(-to.x, -to.z); h.aim_dir = to.normalized(); velocity = global_basis.x * sin(t * .8 + get_instance_id() % 7) * 2 + Vector3.DOWN * 4; h.velocity = Vector3(velocity.x, 0, velocity.z); move_and_slide()
		if cd <= 0: cd = randf_range(1.4, 2.4); var m := global_position + Vector3.UP * 1.45 - global_basis.z * .7; Hazard.fire("bolt", m, {"vel": (p.eye() - Vector3.UP * .25 - m).normalized() * 22, "dmg": 7.0, "color": Color(1, .7, .3)}); Audio.at("zap", m, -12)
		if t > 14: dead = true; queue_free()
