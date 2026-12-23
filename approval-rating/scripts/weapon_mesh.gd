class_name WeaponMesh
static func mat(c: Color, m := .8, r := .35, e := 0.0) -> StandardMaterial3D:
	var s := StandardMaterial3D.new(); s.albedo_color = c; s.metallic = m; s.roughness = r
	if e > 0: s.emission_enabled = true; s.emission = c; s.emission_energy_multiplier = e
	return s
static func make(kind: int) -> Node3D:
	var n := Node3D.new(); var dk := mat(Color(.035, .037, .042)); var st := mat(Color(.32, .33, .35), 1, .28); var yl := mat(Color(.75, .45, .04), .1, .45); var gr := mat(Color(.05, .035, .025), 0, .8)
	var b := func(p: Vector3, s: Vector3, m: Material, rx := 0.0) -> void: var i := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = s; i.mesh = x; i.material_override = m; i.position = p; i.rotation.x = rx; n.add_child(i)
	var c := func(p: Vector3, r: float, l: float, m: Material) -> void: var i := MeshInstance3D.new(); var x := CylinderMesh.new(); x.top_radius = r; x.bottom_radius = r; x.height = l; x.radial_segments = 20; i.mesh = x; i.material_override = m; i.position = p; i.rotation.x = PI / 2; n.add_child(i)
	b.call(Vector3(0, -.055, .075), Vector3(.032, .10, .045), gr, .25)
	match kind:
		0: # rivet gun: adjuster's tool, pneumatic body and drum
			b.call(Vector3(0, .01, 0), Vector3(.046, .066, .24), yl); b.call(Vector3(0, .045, -.02), Vector3(.022, .012, .20), dk); c.call(Vector3(0, .012, -.20), .017, .20, st); c.call(Vector3(0, .012, -.30), .024, .045, dk); b.call(Vector3(0, -.075, -.06), Vector3(.028, .11, .05), dk, -.15); c.call(Vector3(0, -.02, -.19), .02, .13, dk); b.call(Vector3(0, .062, -.10), Vector3(.008, .02, .012), st); b.call(Vector3(0, .062, .08), Vector3(.026, .018, .012), dk); c.call(Vector3(.034, .0, .03), .014, .13, st)
		1:
			b.call(Vector3(0, .01, .02), Vector3(.05, .07, .22), dk); c.call(Vector3(-.016, .02, -.27), .017, .42, st); c.call(Vector3(.016, .02, -.27), .017, .42, st); b.call(Vector3(0, -.018, -.21), Vector3(.056, .042, .15), gr); b.call(Vector3(0, -.025, .20), Vector3(.036, .075, .18), gr, .18); b.call(Vector3(0, .046, -.46), Vector3(.008, .012, .012), yl)
		2:
			b.call(Vector3(0, .01, .03), Vector3(.05, .08, .32), dk); b.call(Vector3(-.022, .02, -.32), Vector3(.012, .05, .46), st); b.call(Vector3(.022, .02, -.32), Vector3(.012, .05, .46), st); b.call(Vector3(0, .02, -.30), Vector3(.018, .014, .42), mat(Color(.2, .8, 1), 0, .3, 5)); c.call(Vector3(0, .085, .0), .022, .17, dk); b.call(Vector3(0, -.03, -.19), Vector3(.05, .035, .12), gr); b.call(Vector3(0, -.02, .23), Vector3(.034, .08, .12), dk)
		3:
			b.call(Vector3(0, .01, .02), Vector3(.05, .075, .30), dk); c.call(Vector3(0, .02, -.24), .015, .24, st); b.call(Vector3(0, .01, -.16), Vector3(.046, .055, .16), mat(Color(.6, .62, .64), .2, .4)); b.call(Vector3(0, -.08, -.05), Vector3(.026, .13, .055), dk, -.2); b.call(Vector3(0, .012, .21), Vector3(.03, .07, .10), dk); b.call(Vector3(.027, .02, .0), Vector3(.004, .012, .14), mat(Color(.05, .8, .75), 0, .3, 4))
	return n
