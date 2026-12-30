class_name Crowd extends Node3D
## Up to 300 fodder enemies: struct-of-arrays simulation, spatial hash, one MultiMesh per type, no nodes per enemy. Slots are the object pool.
const CAP := 300; const CELL := 1.6; const GN := 64
var run: Run; var n := 0; var alive := 0; var frame := 0
var px := PackedFloat32Array(); var pz := PackedFloat32Array(); var py := PackedFloat32Array(); var gy := PackedFloat32Array(); var vx := PackedFloat32Array(); var vz := PackedFloat32Array(); var vy := PackedFloat32Array(); var hp := PackedFloat32Array(); var ph := PackedFloat32Array(); var wary := PackedFloat32Array(); var nerve := 0.0; var fl := PackedFloat32Array(); var yaw := PackedFloat32Array(); var stun := PackedFloat32Array(); var frz := PackedFloat32Array(); var burn := PackedFloat32Array(); var bleed := PackedFloat32Array(); var dot := PackedFloat32Array(); var poss := PackedFloat32Array(); var cd := PackedFloat32Array(); var atk := PackedFloat32Array(); var dying := PackedFloat32Array(); var tilt := PackedFloat32Array(); var sx := PackedFloat32Array(); var sz := PackedFloat32Array(); var sc := PackedFloat32Array()
var ty := PackedInt32Array(); var st := PackedByteArray(); var mark := PackedByteArray(); var fade := PackedFloat32Array(); var rot := PackedFloat32Array(); var bowl := PackedFloat32Array(); var tgt := PackedInt32Array(); var head := PackedInt32Array(); var nxt := PackedInt32Array()
var types: Array = []; var ids := {}; var mms: Array = []; var bufs: Array = []; var hpmul := 1.0; var dmgmul := 1.0; var flee := false
var blobs: Array[MultiMesh] = []
func setup(r: Run, pool: Array) -> void:
	run = r
	for a in ["px", "pz", "py", "gy", "vx", "vz", "vy", "hp", "ph", "fl", "yaw", "stun", "frz", "burn", "bleed", "dot", "poss", "cd", "atk", "dying", "wary", "tilt", "sx", "sz", "sc", "ty", "st", "mark", "fade", "tgt", "nxt", "rot", "bowl"]: var arr = get(a); arr.resize(CAP); set(a, arr)
	head.resize(GN * GN); head.fill(-1); nxt.fill(-1); for id in pool: _type(id)
func _type(id: String) -> int:
	if ids.has(id): return ids[id]
	var d: Dictionary = Db.t.enemies[id].duplicate(); d.id = id; d.beh = ["chase", "swarm", "ranged", "charge", "burst"].find(d.behavior); ids[id] = types.size(); types.append(d)
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; var baked := Models.crowd(d.model); m.mesh = baked.mesh if baked else Models.mesh(d.model); m.instance_count = CAP; m.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = m; mi.custom_aabb = AABB(Vector3(-400, -10, -400), Vector3(800, 40, 800)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Game.setting("gfx", 1) >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = baked.mat if baked else ShaderMaterial.new(); if not baked: mat.shader = load("res://shaders/crowd.gdshader"); mat.set_shader_parameter("detail", Models.detail())
	if d.model in ["wolf", "crawler", "bats", "hound", "leech"]: mat.set_shader_parameter("lean", 0.0)
	if d.model in ["ghoul", "imp", "rogue"]: mat.set_shader_parameter("arm_base", 0.75)
	mi.material_override = mat; add_child(mi); mms.append(m); var b := PackedFloat32Array(); b.resize(CAP * 16); bufs.append(b)
	if Game.setting("gfx", 1) < 2: # real crowd shadows are High only
		var sm := MultiMesh.new(); sm.transform_format = MultiMesh.TRANSFORM_3D; sm.use_custom_data = true; var pm := PlaneMesh.new(); pm.size = Vector2(1.7, 1.7); sm.mesh = pm; sm.instance_count = CAP; sm.visible_instance_count = 0; var si := MultiMeshInstance3D.new(); si.multimesh = sm; si.custom_aabb = mi.custom_aabb; si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/blob.gdshader"); si.material_override = bm; add_child(si); blobs.append(sm)
	return ids[id]
func spawn(id: String, x: float, z: float) -> int:
	if alive >= CAP: return -1
	var k := _type(id); var i := -1
	for q in CAP: if st[q] == 0: i = q; break
	if i < 0: return -1
	var d: Dictionary = types[k]; n = maxi(n, i + 1); alive += 1; px[i] = x; pz[i] = z; py[i] = 0; gy[i] = run.forest.high(x, z); vx[i] = 0; vz[i] = 0; vy[i] = 0; hp[i] = d.hp * hpmul; ph[i] = randf() * 6.0; fl[i] = 0; wary[i] = 0; stun[i] = 0; frz[i] = 0; burn[i] = 0; bleed[i] = 0; dot[i] = 0; poss[i] = 0; cd[i] = randf() * 1.5; atk[i] = 0; dying[i] = 0; tilt[i] = 0; ty[i] = k; st[i] = 1; mark[i] = 0; fade[i] = 0; rot[i] = 0; bowl[i] = 0; tgt[i] = -1; sc[i] = d.scale * randf_range(0.9, 1.14); return i
func _cell(x: float, z: float) -> int: return (int(floor(x / CELL)) & 63) * GN + (int(floor(z / CELL)) & 63)
func near(x: float, z: float, r: float, out: PackedInt32Array) -> int: ## fills out with alive indices inside r
	var c := 0; var r2 := r * r; out.resize(CAP)
	if r > 8.0:
		for i in n: if st[i] == 1: var dx := px[i] - x; var dz := pz[i] - z; if dx * dx + dz * dz < r2: out[c] = i; c += 1
		return c
	var x0 := int(floor((x - r) / CELL)); var x1 := int(floor((x + r) / CELL)); var z0 := int(floor((z - r) / CELL)); var z1 := int(floor((z + r) / CELL))
	for a in range(x0, x1 + 1):
		for b in range(z0, z1 + 1):
			var i := head[(a & 63) * GN + (b & 63)]
			while i >= 0:
				if st[i] == 1 and c < CAP: var dx := px[i] - x; var dz := pz[i] - z; if dx * dx + dz * dz < r2: out[c] = i; c += 1
				i = nxt[i]
	return c
func step(d: float) -> void:
	frame += 1; var hero := run.hero; var hx := hero.pos.x; var hz := hero.pos.z; var blk := run.allies.blockers; var bn := blk.size(); var cf := 0.55 if run.mode != "" else 0.5
	head.fill(-1)
	for i in n: if st[i] == 1: var c := _cell(px[i], pz[i]); nxt[i] = head[c]; head[c] = i
	var par := frame & 1; var forest := run.forest; var hilly: bool = forest is Forest and forest.hill != null; var sg = run.sg if run.sg else run.wg
	for i in n:
		var s := st[i]
		if s == 0: continue
		fl[i] = maxf(0, fl[i] - d * 7.0)
		if s == 2 and run.grit: _corpse(i, d); continue
		if s == 2:
			dying[i] += d * 1.5; px[i] += vx[i] * d; pz[i] += vz[i] * d; vx[i] *= 0.94; vz[i] *= 0.94; vy[i] -= 22 * d; py[i] = maxf(0, py[i] + vy[i] * d); tilt[i] = minf(1.5, tilt[i] + d * 6)
			if dying[i] >= 1.0: st[i] = 0; alive -= 1
			continue
		var t: Dictionary = types[ty[i]]; var x := px[i]; var z := pz[i]; var spd: float = t.speed
		if burn[i] > 0 or bleed[i] > 0:
			burn[i] -= d; bleed[i] -= d; hp[i] -= dot[i] * d * (1.0 if burn[i] > 0 else 0.0) + dot[i] * d * (1.0 if bleed[i] > 0 else 0.0)
			if (frame + i) % 14 == 0: run.fx.burst(Vector3(x, 1.0, z), Color(1, 0.4, 0.1) if burn[i] > 0 else Color(0.7, 0.05, 0.05), 1, 3)
			if hp[i] <= 0: kill(i, 0, 0); continue
		if frz[i] > 0: frz[i] -= d; spd *= 0.35
		if wary[i] > 0: wary[i] -= d * 0.12
		if py[i] > 0 or vy[i] > 0: vy[i] -= 24 * d; py[i] = maxf(0, py[i] + vy[i] * d); tilt[i] = lerpf(tilt[i], 1.2, d * 6)
		elif tilt[i] > 0: tilt[i] = maxf(0, tilt[i] - d * 3)
		if run.grit and py[i] > 0 and (frame + i) % 3 == 0: _bowl(i); if st[i] != 1: continue
		var wx := 0.0; var wz := 0.0; var tx := hx - x; var tz := hz - z; var dist := sqrt(tx * tx + tz * tz) + 0.001
		if stun[i] > 0: stun[i] -= d
		elif flee:
			wx = -tx / dist * spd * 1.8; wz = -tz / dist * spd * 1.8; hp[i] -= d * types[ty[i]].hp * hpmul * 0.25
			if hp[i] <= 0 or dist > 34: kill(i, 0, 0, true); continue
		elif poss[i] > 0: # possessed: hunt their own
			poss[i] -= d; cd[i] -= d; var g := tgt[i]
			if g < 0 or st[g] != 1 or poss[g] > 0: tgt[i] = _seek(i); g = tgt[i]
			if g >= 0:
				var ax := px[g] - x; var az := pz[g] - z; var al := sqrt(ax * ax + az * az) + 0.001; yaw[i] = atan2(ax, az)
				if al > 1.1: wx = ax / al * spd * 1.6; wz = az / al * spd * 1.6
				elif cd[i] <= 0: cd[i] = 0.45; atk[i] = 1; run.hits += 1; hurt(g, run.hero.st.power * 0.9 * (1 + run.hero.st.get("s3_dmg", 0.0)), ax / al * 4, az / al * 4, Color(0.7, 0.4, 1))
		else:
			cd[i] -= d; var beh: int = t.beh; var stop := 1.15 + (0.6 if hero.mounted else 0.0)
			if beh == 2: stop = 7.5
			var gn := false; var bt := false; var sp := run.arts.spot
			if sp != Vector3.INF and (sp.x - x) * (sp.x - x) + (sp.z - z) * (sp.z - z) < run.arts.spot_r * run.arts.spot_r: tx = sp.x - x; tz = sp.z - z; dist = sqrt(tx * tx + tz * tz) + 0.001; bt = true; stop = 1.6
			if sg and dist > 5.0 and i % 5 < sg.share: var a: Vector3 = sg.aim(x, z); tx = a.x - x; tz = a.z - z; dist = sqrt(tx * tx + tz * tz) + 0.001; gn = true; stop = sg.stop if beh != 2 else 8.0
			for b in bn: # spirit sheep and dogs draw the front rank
				var bp: Vector3 = blk[b]; var bx := bp.x - x; var bz := bp.z - z; var bl := bx * bx + bz * bz
				if bl < 7.0 and bl < dist * dist: tx = bx; tz = bz; dist = sqrt(bl) + 0.001; stop = 1.2; if cd[i] <= 0 and dist < 1.6: cd[i] = 1.0; atk[i] = 1; run.allies.bite(b, t.dmg * dmgmul)
				if bl < 1.0: x -= bx * 0.5; z -= bz * 0.5
			if hilly and gy[i] > 0.6 and beh != 1: stop = 0.6; beh = 0 if beh == 2 else beh # nobody stands on a cliff and shoots: they come down first
			var ux := tx / dist; var uz := tz / dist; yaw[i] = lerp_angle(yaw[i], atan2(tx, tz), minf(1, d * 9))
			if beh == 1: var w := sin(run.time * 3.0 + i) * 0.9; wx = (ux - uz * w) * spd; wz = (uz + ux * w) * spd
			elif dist > stop: wx = ux * spd; wz = uz * spd; if beh == 3 and dist < 6.5 and cd[i] <= 0: cd[i] = 3.0; vx[i] = ux * 11; vz[i] = uz * 11; atk[i] = 1
			if dist <= stop + 0.35 and cd[i] <= 0 and py[i] <= 0:
				if gn: # besiegers go for the wood, not the hero
					cd[i] = randf_range(1.1, 1.7); atk[i] = 1; sg.gnaw(x, z, t.dmg / 7.0 * (3.0 if beh == 4 else 1.0), i); if beh == 4: hp[i] = 0; kill(i, 0, 0)
					if st[i] != 1: continue
				elif beh == 4: hp[i] = 0; kill(i, 0, 0); continue
				if gn: pass
				elif bt: cd[i] = randf_range(1.0, 2.0); atk[i] = 1
				elif beh == 2: cd[i] = randf_range(2.4, 4.0); atk[i] = 1; run.enemy_shot(Vector3(x, 1, z), Vector3(ux, 0, uz), 9.0, t.dmg * dmgmul, Color(1, 0.5, 0.15))
				else: cd[i] = randf_range(1.1, 1.9); atk[i] = 1; if tx * tx + tz * tz < 6.5 and not bt: hero.hurt(t.dmg * dmgmul, Vector3(x, 0, z), true)
		atk[i] = maxf(0, atk[i] - d * 2.6)
		if (i & 1) == par: # separation on alternate frames
			var ox := 0.0; var oz := 0.0; var gx := int(floor(x / CELL)); var gz := int(floor(z / CELL)); var cnt := 0; var rad: float = t.radius * 2.0
			for a in range(gx - 1, gx + 2):
				for b in range(gz - 1, gz + 2):
					var j := head[(a & 63) * GN + (b & 63)]
					while j >= 0 and cnt < 7:
						if j != i: var dx := x - px[j]; var dz := z - pz[j]; var q := dx * dx + dz * dz; if q < rad * rad and q > 0.0001: q = sqrt(q); var f := (rad - q) / q; ox += dx * f; oz += dz * f; cnt += 1
						j = nxt[j]
			sx[i] = ox * 5.0; sz[i] = oz * 5.0
		vx[i] *= 1.0 - minf(1, 6 * d); vz[i] *= 1.0 - minf(1, 6 * d); x += (wx + vx[i] + sx[i]) * d; z += (wz + vz[i] + sz[i]) * d
		if (i & 3) == (frame & 3) and t.beh != 1: var c: Vector2 = forest.push(x, z, 0.4, true); x = c.x; z = c.y
		px[i] = x; pz[i] = z; if hilly: var up := forest.high(x, z); gy[i] = move_toward(gy[i], up, d * (7.0 if up > gy[i] else 13.0))
		ph[i] += d * (2.0 + (absf(wx) + absf(wz)) * 1.9)
		if dist > 46 and not flee: _recycle(i, hx, hz)
	_draw()
func _recycle(i: int, hx: float, hz: float) -> void:
	if run.sg: var p := run.sg.edge(); px[i] = p.x; pz[i] = p.z; vx[i] = 0; vz[i] = 0; return
	var a := randf() * TAU; px[i] = hx + cos(a) * 27; pz[i] = hz + sin(a) * 27; vx[i] = 0; vz[i] = 0
func _seek(i: int) -> int:
	var best := -1; var bd := 400.0
	for q in 24: var j := randi() % maxi(1, n); if st[j] == 1 and poss[j] <= 0 and j != i: var dx := px[j] - px[i]; var dz := pz[j] - pz[i]; var e := dx * dx + dz * dz; if e < bd: bd = e; best = j
	return best
func _draw() -> void:
	var cnt := PackedInt32Array(); cnt.resize(types.size()); var hidden := run.hide_dist * run.hide_dist; var hx := run.hero.pos.x; var hz := run.hero.pos.z
	for k in types.size():
		var b: PackedFloat32Array = bufs[k]; var o := 0
		for i in n:
			if st[i] == 0 or ty[i] != k: continue
			var dx := px[i] - hx; var dz := pz[i] - hz; if dx * dx + dz * dz > hidden: continue
			var s := sc[i]; var cy := cos(yaw[i]) * s; var sy := sin(yaw[i]) * s; var ct := cos(tilt[i]); var sn := sin(tilt[i])
			b[o] = cy; b[o + 1] = -sy * sn; b[o + 2] = sy * ct; b[o + 3] = px[i]; b[o + 4] = 0; b[o + 5] = s * ct; b[o + 6] = s * sn; b[o + 7] = gy[i] + py[i] + 0.15 * minf(1.5, absf(tilt[i])); b[o + 8] = -sy; b[o + 9] = -cy * sn; b[o + 10] = cy * ct; b[o + 11] = pz[i]
			b[o + 12] = ph[i]; b[o + 13] = atk[i]; b[o + 14] = maxf(fl[i], 0.35 if poss[i] > 0 else (0.18 if mark[i] else 0.0)); b[o + 15] = dying[i] if fade[i] <= 0 or dying[i] > 0.1 else 0.0
			if run.grit and py[i] > 0.0: var h := 0.85 * minf(1, py[i] * 2.5); b[o + 3] -= b[o + 1] * h; b[o + 7] += (s - b[o + 5]) * h; b[o + 11] -= b[o + 9] * h # tumble about the middle, not the heels
			o += 16
		bufs[k] = b; mms[k].buffer = b; mms[k].visible_instance_count = o / 16; if k < blobs.size(): blobs[k].buffer = b; blobs[k].visible_instance_count = o / 16
func hurt(i: int, dmg: float, kx := 0.0, kz := 0.0, col := Color(1, 0.85, 0.6), launch := 0.0) -> bool: ## true if killed
	if st[i] != 1: return false
	if py[i] > 0.3: dmg *= 1.3; vy[i] = maxf(vy[i], 5.0) # juggled
	if run.grit: _flinch(i, kx, kz, launch)
	hp[i] -= dmg; fl[i] = 1.0; if types[ty[i]].has("heavy"): kx *= 0.3; kz *= 0.3; launch *= 0.5
	vx[i] += kx; vz[i] += kz; if launch > 0 and types[ty[i]].speed > 0: vy[i] = launch; py[i] = maxf(py[i], 0.05)
	if hp[i] <= 0: kill(i, kx, kz); return true
	return false
func kill(i: int, kx: float, kz: float, quiet := false) -> void:
	if st[i] != 1: return
	st[i] = 2; dying[i] = 0.02; vx[i] = kx * 1.5; vz[i] = kz * 1.5; vy[i] = 3.0 + randf() * 4.0 if not quiet else 0.0
	if run.grit and not quiet: _fling(i, kx, kz)
	if types[ty[i]].beh == 4 and not quiet: run.blast(Vector3(px[i], 0, pz[i]), types[ty[i]].dmg * dmgmul)
	if not quiet: run.fx.burst(Vector3(px[i], 1.0, pz[i]), Color(0.75, 0.06, 0.05), 4, 7); run.on_kill(i)
func resist(i: int, dur: float) -> float: ## later hordes learn: each time one is held it shakes the next hold off sooner
	if nerve <= 0: return dur
	var v := dur * maxf(0.62, 1.0 / (1.0 + wary[i] * nerve)); wary[i] = minf(3.0, wary[i] + 0.25 + dur * 0.2); return v
func status(i: int, k: String, dur: float, dps := 0.0) -> void:
	if k in ["freeze", "stun"]: dur = resist(i, dur)
	match k:
		"burn": burn[i] = maxf(burn[i], dur); dot[i] = maxf(dot[i], dps)
		"bleed": bleed[i] = maxf(bleed[i], dur); dot[i] = maxf(dot[i], dps)
		"freeze": frz[i] = maxf(frz[i], dur)
		"stun": stun[i] = maxf(stun[i], dur)
func pos(i: int) -> Vector3: return Vector3(px[i], 0, pz[i])
func clear_all() -> void: for i in n: if st[i] == 1: kill(i, 0, 0, true)

# --- weight (Grit): bodies fold, fly, tumble and knock each other down
func _flinch(i: int, kx: float, kz: float, launch: float) -> void:
	var hard := launch > 0 or kx * kx + kz * kz > 33; if hard: run.grit.broke(i, false)
	if types[ty[i]].has("heavy") or run.grit.leaps.has(i): return
	stun[i] = maxf(stun[i], (0.55 if hard else 0.24) / (1.0 + wary[i] * nerve)); wary[i] = minf(3.0, wary[i] + 0.12); tilt[i] = maxf(tilt[i], 0.62 if hard else 0.34)
	if not hard: vx[i] -= kx * 0.35; vz[i] -= kz * 0.35
func _fling(i: int, kx: float, kz: float) -> void: ## light blows drop them where they stand, heavy ones throw them
	var v := sqrt(kx * kx + kz * kz); run.grit.broke(i); fade[i] = 0.01
	if v < 5.5: vx[i] = kx * 0.9; vz[i] = kz * 0.9; vy[i] = 1.8; rot[i] = randf_range(2.5, 4.5); return
	var w := (0.35 if types[ty[i]].has("heavy") else 1.0) * randf_range(0.75, 1.35); vx[i] = kx * 1.35 * w; vz[i] = kz * 1.35 * w; vy[i] = maxf(vy[i], (4.5 + v * 0.35) * w); py[i] = maxf(py[i], 0.05); yaw[i] = atan2(-kx, -kz) + randf_range(-0.5, 0.5); rot[i] = randf_range(5, 12)
func _corpse(i: int, d: float) -> void:
	var sp := vx[i] * vx[i] + vz[i] * vz[i]; px[i] += vx[i] * d; pz[i] += vz[i] * d; vy[i] -= 24 * d; var was := py[i]; py[i] = maxf(0, py[i] + vy[i] * d); var air := py[i] > 0
	if fade[i] <= 0: dying[i] += d * 1.5; tilt[i] = minf(1.5, tilt[i] + d * 6) # left quietly
	elif air:
		tilt[i] += rot[i] * d
		if (frame + i) % 3 == 0: _bowl(i)
	else:
		if was > 0 and sp > 20: vy[i] = 2.2; py[i] = 0.03; vx[i] *= 0.55; vz[i] *= 0.55; rot[i] *= 0.6; run.fx.scar(Vector3(px[i], 0, pz[i]), randf_range(0.6, 1.1), Color(0.02, 0.0035, 0.003), 0, 30.0); run.fx.burst(Vector3(px[i], 0.2, pz[i]), Color(0.36, 0.3, 0.25), 2, 4)
		var k := pow(0.001, d); vx[i] *= k; vz[i] *= k; tilt[i] = move_toward(wrapf(tilt[i], -PI, PI), 1.52 if wrapf(tilt[i], -PI, PI) >= 0 else -1.52, d * 9); fade[i] += d; if fade[i] > 1.0: dying[i] += d * 1.6
	if sp > 25 and (frame + i) % 2 == 0: # into a tree, a rock, a wall
		var c: Vector2 = run.forest.push(px[i], pz[i], 0.4, gy[i] > 0.6); if absf(c.x - px[i]) + absf(c.y - pz[i]) > 0.02: px[i] = c.x; pz[i] = c.y; vx[i] *= -0.25; vz[i] *= -0.25; run.fx.burst(Vector3(c.x, 1.0, c.y), Color(0.5, 0.03, 0.03), 6, 6); Sfx.play("thud1", -1, 0.2, 80)
	if dying[i] >= 1.0: st[i] = 0; alive -= 1
func _bowl(i: int) -> void: ## a thrown body takes others with it
	if bowl[i] >= (9 if run.hero.flag("boon_weight") else 3) or py[i] > 1.9 or run.grit.leaps.has(i): return
	var v2 := vx[i] * vx[i] + vz[i] * vz[i]; if v2 < 22: return
	var gx := int(floor(px[i] / CELL)); var gz := int(floor(pz[i] / CELL)); var big := run.hero.flag("boon_weight")
	for a in range(gx - 1, gx + 2): for b in range(gz - 1, gz + 2):
		var j := head[(a & 63) * GN + (b & 63)]
		while j >= 0:
			var nx := nxt[j]
			if j != i and st[j] == 1 and py[j] <= 0.2:
				var dx := px[j] - px[i]; var dz := pz[j] - pz[i]
				if dx * dx + dz * dz < 1.1: bowl[i] += 1; bowl[j] = maxi(bowl[j], bowl[i]); hurt(j, run.hero.power() * (2.2 if big else 0.6), vx[i] * 0.6, vz[i] * 0.6, Color.WHITE, 4.0 if v2 > 50 else 0.0); vx[i] *= 0.7; vz[i] *= 0.7; Sfx.play("thud%d" % (randi() % 3), -5, 0.2, 60); if big: run.fx.burst(Vector3(px[j], 1, pz[j]), Color(0.6, 0.04, 0.03), 8, 8)
				if bowl[i] >= 9: return
			j = nx
