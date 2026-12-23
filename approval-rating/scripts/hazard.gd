class_name Hazard extends Node3D
## Everything dangerous that isn't an actor: bolts, shockwaves, thrown cars, gravity wells, spotlights, Feedback charges.
var kind := "bolt"; var vel := Vector3.ZERO; var dmg := 10.0; var life := 4.0; var t := 0.0; var color := Color(.3, 1, .9); var radius := 6.0; var speed := 9.0; var target := Vector3.ZERO; var start := Vector3.ZERO; var delay := 0.0; var hit := false; var owner_: Node3D; var vis: Node3D; var orbit := Vector3.ZERO
static func fire(k: String, pos: Vector3, props := {}) -> Hazard:
	var hz := Hazard.new(); hz.kind = k; for p in props: hz.set(p, props[p])
	Game.level.add_child(hz); hz.global_position = pos; hz.start = pos; hz.build(); return hz
func _ready() -> void: if kind == "feedback": build()
func mesh(m: Mesh, mt: Material) -> MeshInstance3D: var i := MeshInstance3D.new(); i.mesh = m; i.material_override = mt; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i); return i
func disc(r: float, c: Color, e := 1.0) -> MeshInstance3D: var m := TorusMesh.new(); m.inner_radius = r - .09; m.outer_radius = r; m.rings = 48; m.ring_segments = 4; var i := mesh(m, Fx.glow(c, 2.5 * e)); i.scale.y = .2; i.position.y = .06; return i
func build() -> void:
	match kind:
		"bolt": var m := BoxMesh.new(); m.size = Vector3(.05, .05, .55); vis = mesh(m, Fx.glow(color, 6.0)); if vel.length() > .1: look_at(global_position + vel, Vector3.UP if absf(vel.normalized().y) < .98 else Vector3.RIGHT)
		"shard": var m := PrismMesh.new(); m.size = Vector3(.16, .8, .05); vis = mesh(m, Fx.glow(color, 3.0)); vis.rotation.x = -PI / 2; look_at(global_position + vel, Vector3.UP if absf(vel.normalized().y) < .98 else Vector3.RIGHT)
		"feedback": var m := SphereMesh.new(); m.radius = .08; m.height = .16; mesh(m, Fx.glow(Color(1, .25, .6), 5.0)); life = 1.1; radius = 7.5 if Game.has("feedback") else 5.5
		"ring": life = radius / speed; vis = disc(1, color, 2.0); vis.scale = Vector3(.1, 1.5, .1)
		"lob": vis = Node3D.new(); add_child(vis); var c := MeshInstance3D.new(); c.mesh = load("res://assets/chars/car.res"); c.material_override = Humanoid.material(); vis.add_child(c); var w := disc(radius, Color(1, .25, .1)); w.top_level = true; w.global_position = target + Vector3.UP * .08
		"warn": disc(radius, Color(1, .25, .1)); life = delay
		"well": var m := SphereMesh.new(); m.radius = .9; m.height = 1.8; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/shield.gdshader"); sm.set_shader_parameter("color", Vector3(1, .45, .1)); mesh(m, sm); disc(radius, color); Audio.at("whoosh", global_position, 3)
		"spot":
			var m := CylinderMesh.new(); m.top_radius = .15; m.bottom_radius = radius; m.height = 16; m.cap_top = false; m.cap_bottom = false; m.radial_segments = 32; var g := Fx.glow(Color(color, .10), 1.0); vis = mesh(m, g); vis.position.y = 8; disc(radius, color, 1.6)
			var l := SpotLight3D.new(); l.light_color = color; l.light_energy = 14; l.spot_range = 20; l.spot_angle = rad_to_deg(atan(radius / 14)); l.rotation.x = -PI / 2; l.position.y = 15; add_child(l)
func pd() -> float: var p: Vector3 = Game.player.global_position - global_position; return Vector2(p.x, p.z).length()
func _physics_process(dt: float) -> void:
	t += dt; var p: Player = Game.player; if not is_instance_valid(p): return
	match kind:
		"bolt", "shard":
			var n := global_position + vel * dt; var q := PhysicsRayQueryParameters3D.create(global_position, n, 1 | 2); var r := get_world_3d().direct_space_state.intersect_ray(q)
			if r:
				if r.collider == p: p.hurt(dmg, start, Vector3.ZERO, kind)
				else: Fx.impact(r.position, r.normal)
				if kind == "shard": Fx.burst(r.position, r.normal, color, 10, 4, .04, .5, 9, 2.0)
				queue_free(); return
			global_position = n
		"feedback":
			vel.y -= 16 * dt; var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, global_position + vel * dt, 1 | 4))
			if r:
				vel = vel.bounce(r.normal) * .45
				if r.collider.has_method("hurt"): t = life
			else: global_position += vel * dt
			if t >= life: Game.level.feedback_blast(global_position, radius); queue_free()
			return
		"ring":
			var rr := radius * t / life; vis.scale = Vector3(maxf(.1, rr), 1.5, maxf(.1, rr))
			if not hit and absf(pd() - rr) < .7 and absf(p.global_position.y - global_position.y) < 1.5: hit = true; p.hurt(dmg, global_position, Vector3.ZERO, kind)
		"lob":
			var k := t / delay; global_position = start.lerp(target, k) + Vector3.UP * sin(k * PI) * 6; vis.rotation += Vector3(3.1, 1.3, 2.2) * dt
			if k >= 1: Fx.explosion(target, Color(1, .5, .15), radius); Audio.at("boom", target, 4); Game.shake(.55); if pd() < radius: p.hurt(dmg, target, Vector3.ZERO, kind)
			if k >= 1: queue_free(); return
		"well":
			var v := global_position - p.global_position; v.y = 0; if v.length() < radius: p.ext += v.normalized() * 26 * dt * (1.2 - v.length() / radius * .5)
			if v.length() < 1.5: p.hurt(dmg * dt, global_position, Vector3.ZERO, kind)
		"spot":
			if orbit != Vector3.ZERO: var a := t * speed + orbit.x; var c := target + Vector3(cos(a), 0, sin(a)) * (orbit.y + sin(t * .7) * orbit.z); global_position = c
			else: var v := p.global_position - global_position; v.y = 0; global_position += v.limit_length(1) * speed * dt
			if t > .8 and pd() < radius * .85: p.hurt(dmg * dt, global_position + Vector3.UP * 10, Vector3.ZERO, kind)
	if t >= life: queue_free()
