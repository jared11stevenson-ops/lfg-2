class_name Boons
## Rare pieces that change how you fight, not how big the numbers are. Data in boons.json; every one can be seen on the hero.
static func make(k: String, lv: int) -> Dictionary:
	var b: Dictionary = Db.t.boons[k]; var it := Game.make_weapon(b.base, 4, lv) if b.slot == "weapon" else Game.make_armor(b.slot, 4, lv); it.boon = k; it.name = b.name; return it
static func dress(ac: Actor) -> void: ## put everything special where it can be seen
	for n in ac.find_children("boon_*", "", true, false): n.name = "gone"; n.queue_free()
	if ac.skel == null: return
	var e: Dictionary = Game.hero().equip
	for sl in e:
		if not e[sl].has("boon"): continue
		var b: Dictionary = Db.t.boons[e[sl].boon]
		if sl == "weapon": if ac.hand and ac.hand.get_child_count() > 0: var w: Node3D = ac.hand.get_child(ac.hand.get_child_count() - 1); w.scale = Vector3.ONE * 1.18; for m: MeshInstance3D in Models.meshes(w): m.set_instance_shader_parameter("tint", Color(b.col).lerp(Color.WHITE, 0.25))
		for q in b.get("on", []): # [model, bone, x, y, z, scale]
			if ac.skel.find_bone(q[1]) < 0: continue
			var a := BoneAttachment3D.new(); a.name = "boon_" + sl; a.bone_name = q[1]; ac.skel.add_child(a); var n := Models.inst(q[0]); a.add_child(n); n.position = Vector3(q[2], q[3], q[4]); n.scale = Vector3.ONE * float(q[5])
static func blow(h: Hero, heavy: bool, n: int) -> void: ## after every swing. n: how many it struck
	var run := h.run; var dir := Vector3(sin(h.yaw), 0, cos(h.yaw)); var P := h.power()
	if heavy and h.flag("boon_digger"):
		for i in 9: var p := h.pos + dir * (2.0 + i * 1.5); run.later(0.05 + i * 0.045, func(): run.hit_area(p, 1.8, P * 1.5, {"kb": 7, "launch": 9.0, "proc": true}); run.fx.burst(p, Color(0.35, 0.27, 0.2), 14, 9, 0.6); run.fx.scar(p, 1.7, Color(0.02, 0.015, 0.01), 1, 20); run.fx.add_shake(0.35); if i % 3 == 0: Sfx.play("boom", -6))
	if heavy and h.flag("boon_rod"):
		var side := Vector3(dir.z, 0, -dir.x); Sfx.play("whoosh", 2); run.fx.add_shake(0.4)
		for i in 6:
			var m := h.pos + dir * (2.0 + i * 1.7)
			run.later(i * 0.03, func(): for q in [1.0, -1.0]: run.hit_area(m + side * q * 1.3, 1.6, P * 0.9, {"kb": 13, "launch": 5.0, "yaw": atan2(side.x * q, side.z * q), "half": PI, "from": m, "proc": true}); run.fx.puff(m + side * q * 1.6, Color(0.55, 0.62, 0.7), 3, 0.9, 0.7, 4.0))
	if heavy and h.flag("boon_sentence"):
		var b := PackedInt32Array(); var c := h.pos + dir * 4.0; var k := run.crowd.near(c.x, c.z, 5.0, b); var at: Array = []; for f in run.foes: if f.pos.distance_to(c) < 6: at.append(f.pos)
		for i in mini(k, 5): at.append(run.crowd.pos(b[randi() % k]))
		run.later(0.55, func():
			for p: Vector3 in at: run.fx.beam(p, 0.5, 11, Color(1, 0.86, 0.5), 0.35); run.hit_area(p, 2.1, P * 1.5, {"kb": 6, "launch": 6.0, "proc": true}); run.fx.scar(p, 1.1, Color(0.02, 0.015, 0.01), 1, 14)
			if not at.is_empty(): Sfx.play("boom", -2); run.fx.add_shake(0.4))
	if heavy and h.flag("boon_vigilcross"):
		var p := h.pos + dir * 3.2; var w := Models.inst("w_cross"); run.add_child(w); w.scale = Vector3.ONE * 2.0; w.rotation = Vector3(PI / 2, h.yaw, 0); w.position = p + Vector3.UP * 2.2; var tw := w.create_tween(); tw.tween_property(w, "position:y", 2.2, 0.01); tw.tween_interval(4.2); tw.tween_property(w, "position:y", -2.0, 0.5); tw.tween_callback(w.queue_free)
		run.zones.append({"p": p, "r": 3.4, "t": 4.4, "tick": 0.55, "n": 0.1, "dmg": P * 0.55, "o": {"quiet": true, "kb": 0, "proc": true, "st": {"burn": 2.0, "stun": 0.5}}, "follow": false, "col": Color(1, 0.7, 0.3), "beam": false, "weak": false}); run.fx.pool(p, 3.2, Color(1, 0.6, 0.2) * 0.6, 4.4); run.fx.flash(p, Color(1, 0.75, 0.4), 4, 12); Sfx.play("holy", -4)
	if heavy and h.flag("boon_hail"):
		for i in 14: var p := h.pos + dir * randf_range(4, 11) + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)); run.later(0.4 + i * 0.09, func(): run.hit_area(p, 1.7, P * 0.8, {"kb": 3, "proc": true, "quiet": i % 3 != 0}); run.fx.beam(p, 0.07, 7, Color(0.85, 0.9, 0.7), 0.16); run.fx.puff(p, Color(0.4, 0.36, 0.3), 1, 0.5, 0.5))
	if heavy and h.flag("boon_barb"):
		var e := h.pos + dir * 7.0; run.later(0.1, func(): for i in 4: run.crowd_pull(h.pos + dir * (2.5 + i * 1.5), 2.4)); run.later(0.22, func(): run.crowd_pull(e, 6.0)); run.later(0.42, func(): run.impact(run.hit_area(e, 3.0, P * 1.6, {"kb": 8, "launch": 8.0, "proc": true}), true); Sfx.play("crunch", 0))
	if heavy and h.flag("boon_returner"): _throw(h, dir, P)
	if not heavy and n > 0 and h.flag("boon_hook"): run.crowd_pull(h.pos + dir * 1.4, 6.0)
	if n > 0 and h.flag("boon_toll"):
		h.toll += 1
		if h.toll % 4: return
		var b := PackedInt32Array(); var k := run.crowd.near(h.pos.x, h.pos.z, 7.0, b)
		for i in k: run.crowd.status(b[i], "stun", 1.3)
		run.fx.ring(h.pos, 7, Color(0.8, 0.75, 0.5), 0.4); run.fx.flash(h.pos, Color(1, 0.85, 0.5), 3, 12); Sfx.play("bell", 2); for f in run.foes: if f.pos.distance_to(h.pos) < 7: f.status("stun", 1.0)
static func _throw(h: Hero, dir: Vector3, P: float) -> void: ## out through the crowd and back to the hand
	var run := h.run; var w := Models.inst(Game.hero().equip.weapon.base); run.add_child(w); w.scale = Vector3.ONE * 2.2; w.rotation.z = PI / 2; var from := h.pos; var once := [{}, {}]; if h.ac.hand: h.ac.hand.visible = false
	for i in 25:
		run.later(i * 0.03, func():
			if not is_instance_valid(w): return
			var k := i / 12.0; var p := from.lerp(from + dir * 13, k) if k <= 1 else (from + dir * 13).lerp(h.pos, k - 1); w.position = p + Vector3.UP; w.rotation.y += 1.3; run.hit_area(p, 1.7, P * 1.3, {"kb": 5, "launch": 5.0, "proc": true, "once": once[0 if k <= 1 else 1]}); if i % 5 == 0: Sfx.play("whoosh", -5)
			if i == 24: w.queue_free(); if h.ac.hand: h.ac.hand.visible = true)
static func struck(h: Hero) -> void:
	if h.flag("boon_nails") and h.nail <= 0: h.nail = 1.5; h.run.hit_area(h.pos, 5.0, h.power() * 1.2, {"kb": 15, "launch": 6.0, "st": {"stun": 1.5}, "proc": true}); h.run.fx.ring(h.pos, 5, Color(0.7, 0.1, 0.08)); Sfx.play("crunch", 2)
static func dodged(h: Hero) -> void:
	if h.flag("boon_wolf"): h.dodge_t = 0.36; h.iframe = 0.46; h.run.later(0.36, func(): if not h.dead: h.run.impact(h.run.hit_area(h.pos, 4.2, h.power() * 2.0, {"kb": 11, "launch": 8.0, "proc": true}), true); h.run.fx.ring(h.pos, 4.2, Color(0.5, 0.45, 0.4)); Sfx.play("growl", 3))
static func tick(h: Hero, d: float) -> void:
	h.nail -= d; if not h.flag("boon_cinder"): return
	h.trail -= d; if h.vel.length() > 3 and h.trail <= 0: h.trail = 0.22; h.run.zones.append({"p": h.pos, "r": 1.7, "t": 2.6, "tick": 0.5, "n": 0.1, "dmg": h.power() * 0.45, "o": {"quiet": true, "kb": 0, "proc": true, "st": {"burn": 2.0}}, "follow": false, "col": Color(1, 0.4, 0.1), "beam": false, "weak": false}); h.run.fx.pool(h.pos, 1.5, Color(1, 0.35, 0.08) * 0.7, 2.6)
