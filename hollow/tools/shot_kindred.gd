extends Node
## v0.9 Kindred screenshots (kinart).
## usage: godot --path . --resolution 2340x1080 -- --tool=res://tools/shot_kindred.gd [--w=road,back,r5,fx,fx2,wood] [--q=0|1|2]
##   road  the 8 companions lined up in road gear (front)   -> /tmp/kindred_road.png
##   back  the same from behind (packs, quivers)            -> /tmp/kindred_back.png
##   r5    road gear vs rank-5 (road5) look, side by side    -> /tmp/kindred_r5.png
##   home  refuge look vs rank-5 home look (home5)           -> /tmp/kindred_home.png
##   props kit props and the rank-5 keepsakes for the refuge  -> /tmp/kindred_props.png
##   fx    companion abilities mid-effect on a dark floor    -> /tmp/kindred_fx.png, kindred_fx2.png, kindred_fx3.png
##   wood  a companion beside the player in a real road      -> /tmp/kindred_wood.png, wood_close, wood_fx [--sid=<survivor>]
var main
var root: Node3D
var which: Array = ["road", "back", "r5", "home", "props", "fx", "fx2", "fx3", "wood"]
const SIDS := ["blacksmith", "physician", "carpenter", "occultist", "researcher", "cook", "scout", "quartermaster"]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w="): which = Array(a.substr(4).split(","))
		if a.begins_with("--q="): Props.force_quality = int(a.substr(4))
	Game.new_profile(); Game.new_character("judge", "Bot", false)
	for w in which:
		match w:
			"road": await _lineup("road", 0.25, false)
			"back": await _lineup("road", PI + 0.35, false, "back")
			"r5": await _r5()
			"home": await _r5("", "home5", "home")
			"props": await _props()
			"fx": await _fx(0)
			"fx2": await _fx(1)
			"fx3": await _fx(2)
			"wood": await _wood()
	get_tree().quit()

func _clear() -> void:
	if root: root.queue_free()
	await get_tree().process_frame
	root = Node3D.new(); add_child(root)
	Game.world = root

func _snap(nm: String, wait: float = 0.5) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/kindred_%s.png" % nm)
	print("shot /tmp/kindred_%s.png" % nm)

func _stage(floor_col := Color(0.16, 0.15, 0.14)) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.045, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.34, 0.42)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.fog_enabled = true; env.fog_light_color = Color(0.05, 0.06, 0.08); env.fog_density = 0.02
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.75, 0.8, 1.0); sun.light_energy = 1.0
	sun.rotation = Vector3(-0.8, 2.6, 0.0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.4); lamp.light_energy = 2.4; lamp.omni_range = 16.0
	lamp.position = Vector3(-3.0, 2.8, -4.0)
	root.add_child(lamp)
	var back := OmniLight3D.new()
	back.light_color = Color(0.5, 0.6, 1.0); back.light_energy = 1.4; back.omni_range = 14.0
	back.position = Vector3(3.0, 3.0, 4.0)
	root.add_child(back)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(80, 40); floor.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = floor_col; fm.roughness = 0.95
	floor.material_override = fm
	root.add_child(floor)

static func road_def(sid: String, kind := "road") -> Dictionary:
	var d := {"rig": "humanoid", "scale": 1.0, "skin": "#c8a888", "cloth": Data.survivors[sid].color, "hair": "#3a2a1a", "eyes": "#201010"}
	if kind != "": d["id"] = "npc_%s_%s" % [sid, kind]
	return d

func _lineup(kind: String, yaw: float, _r: bool, nm := "") -> void:
	await _clear(); _stage()
	var sp := 1.25
	for i in SIDS.size():
		var r: Rig = Models.build(road_def(SIDS[i], kind))
		root.add_child(r)
		r.position = Vector3(-(i - 3.5) * sp, 0, 0)
		r.rotation.y = yaw
		_label(SIDS[i], r.position + Vector3(0, 0.05, -0.75))
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = 30.0
	cam.position = Vector3(0, 1.45, -9.0)
	cam.look_at(Vector3(0, 1.0, 0), Vector3.UP)
	cam.current = true
	await _snap(nm if nm != "" else kind, 0.8)

func _label(t: String, p: Vector3) -> void:
	var l := Label3D.new(); l.text = Data.survivors[t].name; l.font_size = 40; l.pixel_size = 0.004
	l.modulate = Color(0.9, 0.85, 0.7); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(l); l.position = p

func _r5(a := "road", b := "road5", nm := "r5") -> void:
	await _clear(); _stage()
	for i in SIDS.size():
		for k in 2:
			var r: Rig = Models.build(road_def(SIDS[i], b if k == 1 else a))
			root.add_child(r)
			r.position = Vector3(-((i - 3.5) * 1.45 + (k - 0.5) * 0.6), 0, 0)
			r.rotation.y = 0.2
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = 32.0
	cam.position = Vector3(0, 1.45, -10.5)
	cam.look_at(Vector3(0, 1.05, 0), Vector3.UP)
	cam.current = true
	await _snap(nm, 0.8)

func _props() -> void:
	await _clear(); _stage(Color(0.2, 0.18, 0.16))
	var list := [["kin_barricade", 0.8], ["kin_spike_trap", 1.0], ["kin_lookout", 0.9], ["kin_jar", 2.0], ["kin_pie", 2.0], ["kin_snare", 1.0],
		["kin_cos_physician", 2.0], ["kin_cos_carpenter", 1.2], ["kin_cos_occultist", 0.6], ["kin_cos_researcher", 1.6], ["kin_cos_cook", 2.0], ["kin_cos_scout", 1.0], ["kin_cos_quartermaster", 2.0]]
	for i in list.size():
		var x := -((i % 7) - 3.0) * 2.0
		var z := 0.0 if i < 7 else 3.5
		var pos := Vector3(x, 0, z)
		if list[i][0] == "kin_cos_carpenter": pos.y = 1.6
		Props.add(root, list[i][0], pos, 0.0, list[i][1])
		var l := Label3D.new(); l.text = list[i][0].substr(4); l.font_size = 34; l.pixel_size = 0.005; l.modulate = Color(0.9, 0.85, 0.7)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; root.add_child(l); l.position = Vector3(x, 0.05, z - 1.0)
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = 40.0
	cam.position = Vector3(0, 4.5, -10.5)
	cam.look_at(Vector3(0, 0.6, 1.5), Vector3.UP)
	cam.current = true
	await _snap("props", 0.6)

## Each ability fired once on a dark stone floor and captured mid-effect.
func _fx(page: int) -> void:
	await _clear(); _stage(Color(0.12, 0.115, 0.11))
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = 40.0
	cam.position = Vector3(0, 7.5, -14.0)
	cam.look_at(Vector3(0, 0.8, 0.5), Vector3.UP)
	cam.current = true
	var names: Array = FX_PAGES[page]
	var n := names.size()
	# fire each effect `lead` seconds before the snap so every one is caught mid-effect
	var order := range(n)
	order.sort_custom(func(a, b): return LEAD.get(names[a], 0.15) > LEAD.get(names[b], 0.15))
	var tmax: float = LEAD.get(names[order[0]], 0.15)
	var t := 0.0
	for i in order:
		var at: float = tmax - LEAD.get(names[i], 0.15)
		if at > t:
			await get_tree().create_timer(at - t).timeout
			t = at
		_fire(names[i], Vector3(-(i - (n - 1) / 2.0) * 3.5, 0, 0.5))
	await get_tree().create_timer(maxf(tmax - t, 0.0)).timeout
	await _snap(["fx", "fx2", "fx3"][page], 0.0)

const LEAD := {"kin_bandage": 0.4, "kin_pie": 0.5, "kin_triage": 0.9, "kin_volley": 0.62, "kin_broth": 1.3, "kin_whisper": 0.55,
	"kin_jar": 0.62, "kin_hammer_crack": 0.25, "kin_temper": 0.1, "kin_rank_up": 0.45, "kin_tuning_ring": 0.3, "kin_snare": 0.08,
	"kin_barricade": 0.2, "kin_hex": 0.6, "kin_shield_wall": 0.6, "kin_mark": 0.6, "kin_salt_circle": 1.0, "kin_revive_beam": 0.5}

const FX_PAGES := [["kin_bandage", "kin_pie", "kin_barricade", "kin_hex", "kin_shield_wall", "kin_tuning_ring"],
	["kin_snare", "kin_revive_beam", "kin_rank_up", "kin_triage", "kin_mark", "kin_volley"],
	["kin_salt_circle", "kin_broth", "kin_whisper", "kin_jar", "kin_hammer_crack", "kin_temper"]]

func _dummy(pos: Vector3) -> Node3D:
	var e: Rig = Models.build(Data.creatures["shambler"].model)
	root.add_child(e); e.position = pos; e.rotation.y = 0.0
	return e

func _ally(pos: Vector3, sid: String, yaw := PI) -> Node3D:
	var r: Rig = Models.build(road_def(sid)); root.add_child(r); r.position = pos; r.rotation.y = yaw
	return r

## Fires one effect; returns nothing useful (the caller snaps after a common delay).
func _fire(nm: String, p: Vector3) -> void:
	var l := Label3D.new(); l.text = nm.substr(4); l.font_size = 40; l.pixel_size = 0.006; l.modulate = Color(0.9, 0.85, 0.7)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; root.add_child(l); l.position = p + Vector3(0, 0.1, -2.0)
	match nm:
		"kin_bandage":
			var a := _ally(p + Vector3(1.2, 0, 1.0), "physician", PI * 0.7)
			_ally(p + Vector3(-1.0, 0, -0.4), "scout", 0.4)
			Fx.kin_bandage(p + Vector3(1.2, 1.4, 1.0), p + Vector3(-1.0, 1.0, -0.4))
		"kin_pie":
			_ally(p + Vector3(1.4, 0, 1.2), "cook", PI * 0.75)
			Fx.kin_pie(p + Vector3(1.4, 1.4, 1.2), p + Vector3(-0.6, 0, -0.3), 2.2)
		"kin_barricade":
			_ally(p + Vector3(0, 0, 1.6), "carpenter", PI)
			Props.add(root, "kin_barricade", p + Vector3(0, 0, -0.2), 0.0, 0.8)
			Fx.kin_barricade(p + Vector3(0, 0, -0.2), 0.0, 3.5)
			Props.add(root, "kin_spike_trap", p + Vector3(-1.0, 0, -1.3), 0.3, 0.8)
		"kin_hex":
			var e := _dummy(p)
			Fx.kin_hex(e, 5.0)
			_ally(p + Vector3(1.2, 0, 1.4), "occultist", PI * 0.8)
		"kin_shield_wall":
			var b := _ally(p + Vector3(0, 0, 0.6), "blacksmith", PI)
			Fx.kin_shield_wall(b, 5.0)
			_dummy(p + Vector3(-0.4, 0, -1.4))
		"kin_tuning_ring":
			_ally(p + Vector3(0, 0, 0.4), "researcher", PI)
			Fx.kin_tuning_ring(p + Vector3(0, 0, 0.4), 3.5)
		"kin_snare":
			Props.add(root, "kin_snare", p, 0.0, 1.0)
			_dummy(p + Vector3(0, 0, -0.1))
			Fx.kin_snare(p)
			_ally(p + Vector3(1.3, 0, 1.4), "scout", PI * 0.8)
		"kin_revive_beam":
			var pl := _ally(p + Vector3(1.0, 0, 0.8), "physician", PI * 0.7)
			var dn := _ally(p + Vector3(-0.9, 0, -0.3), "blacksmith", 0.0)
			dn.rotation.x = -1.3; dn.position.y = 0.25
			Fx.kin_revive_beam(pl, dn)
			Fx.kin_downed(dn)
		"kin_rank_up":
			_ally(p, "cook", PI)
			Fx.kin_rank_up(p)
		"kin_triage":
			_ally(p + Vector3(0.6, 0, 0.3), "physician", PI)
			Fx.kin_triage(p, 2.4, 6.0)
		"kin_mark":
			var e := _dummy(p)
			Fx.kin_mark(e, 5.0)
		"kin_volley":
			_ally(p + Vector3(1.4, 0, 1.6), "scout", PI * 0.8)
			Fx.kin_volley(p + Vector3(1.4, 0, 1.6), p + Vector3(-0.5, 0, -0.5), 1.8, 10)
		"kin_salt_circle":
			Fx.kin_salt_circle(p, 2.3, 6.0)
			_ally(p, "occultist", PI)
		"kin_broth":
			Fx.kin_broth(p, 2.0, 6.0)
			_ally(p + Vector3(1.0, 0, 0.8), "cook", PI * 0.8)
		"kin_whisper":
			_ally(p + Vector3(1.4, 0, 1.4), "occultist", PI * 0.8)
			var e := _dummy(p + Vector3(-0.6, 0, -0.6))
			Fx.kin_whisper(p + Vector3(1.4, 1.6, 1.4), e)
		"kin_jar":
			_ally(p + Vector3(1.0, 0, 1.0), "researcher", PI * 0.8)
			Fx.kin_jar(p + Vector3(0.4, 0, 0.6), p + Vector3(-1.0, 0, -0.8))
		"kin_hammer_crack":
			_ally(p + Vector3(0, 0, 1.3), "blacksmith", PI)
			Fx.kin_hammer_crack(p + Vector3(0, 0, 1.0), Vector3(0, 0, -1), 3.0)
		"kin_temper":
			var pl: Rig = Models.player_rig("nazarite", {})
			root.add_child(pl); pl.position = p; pl.rotation.y = PI
			Fx.kin_temper(pl)
			_ally(p + Vector3(1.0, 0, 0.5), "blacksmith", PI * 0.7)

## A real road (pines) with the companion walking out beside the player, from the gameplay camera and a low close-up.
func _wood() -> void:
	var sid := "blacksmith"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sid="): sid = a.substr(6)
	if root: root.queue_free(); root = null
	Game.new_profile(); Game.new_character("nazarite", "Bot", false)
	Kindred.ensure(Game.profile)
	for s_ in Data.survivors:
		if not Game.has_survivor(s_): Game.profile.survivors.append(s_)
		var bld: String = str(Data.survivors[s_].get("building", ""))
		if bld != "": Game.profile.buildings[bld] = maxi(Game.btier(bld), 1)
	Kindred.choose(sid)
	var roads = Game.gen_roads()
	var r = roads[0].duplicate()
	r.biome = "pines"; r.tier = 2; r.seed = 4242
	main.go_run(r)
	await get_tree().create_timer(0.8).timeout
	var d = Game.world
	var p: Player = Game.player
	for e in get_tree().get_nodes_in_group("enemies"):
		e.asleep = true; e.global_position.y = -60.0
	var best = null
	for rm in d.gen.rooms:
		if rm.role in ["start", "boss"]: continue
		if best == null or rm.r > best.r: best = rm
	p.global_position = d.clamp_to_floor(d.gen.cell_to_world(best.c) + Vector3(0, 0, best.r * 1.5)) + Vector3(0, 0.1, 0)
	p.yaw = 0.0
	var cp = Kindred.current
	if cp and is_instance_valid(cp):
		cp.global_position = d.clamp_to_floor(p.global_position + Vector3(2.0, 0, 0.8)) + Vector3(0, 0.1, 0)
	await _snap("wood", 3.0)
	# a low close-up from in front of the pair, then one ability going off in the wood
	var fc := Camera3D.new(); d.add_child(fc); fc.fov = 50.0
	var mid: Vector3 = p.global_position + Vector3(1.0, 0, 0.4)
	fc.global_position = mid + Vector3(-1.2, 1.7, -4.6)
	fc.look_at(mid + Vector3(0, 1.1, 0), Vector3.UP)
	fc.current = true
	await _snap("wood_close", 0.6)
	if cp and is_instance_valid(cp):
		var me: Vector3 = cp.global_position
		Fx.kin_shield_wall(cp, 4.0)
		Fx.kin_temper(p)
		Fx.kin_hammer_crack(me + Vector3(0, 0, -1.2), Vector3(0, 0, -1), 3.0)
		await _snap("wood_fx", 0.3)
